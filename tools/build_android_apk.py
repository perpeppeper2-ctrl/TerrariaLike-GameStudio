#!/usr/bin/env python3
"""Assemble a signed Android APK from the official Godot 4.8-stable release
template plus a regular project PCK, without launching the Godot editor.

Mirrors the non-gradle export in platform/android/export/export_plugin.cpp:
- patches AndroidManifest.xml (package, versionName/Code, provider authorities)
- patches resources.arsc app label ("godot-project-name*")
- keeps only lib/arm64-v8a (plus other template files), drops META-INF
- stores the PCK at assets/assets.sparsepck (a regular PCK is valid there:
  sparse mode is signalled by the PCK header flags)
- stores assets/_cl_ with the preset's command-line flags
- aligns stored entries (16 KiB for .so, 4 bytes otherwise) and signs with apksigner

Keystore secrets are read from the same env vars as tools/export_android.sh and
are never written to disk by this script.
"""
from __future__ import annotations

import argparse
import configparser
import hashlib
import os
import struct
import subprocess
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

CHUNK_STRING_POOL = 0x0001
CHUNK_XML_START_TAG = 0x0102
UTF8_FLAG = 0x0100


def u16(b: bytes, o: int) -> int:
    return struct.unpack_from("<H", b, o)[0]


def u32(b: bytes, o: int) -> int:
    return struct.unpack_from("<I", b, o)[0]


def put32(b: bytearray, o: int, v: int) -> None:
    struct.pack_into("<I", b, o, v)


def read_pool(buf: bytes, off: int):
    assert u16(buf, off) == CHUNK_STRING_POOL, "not a string pool"
    hs = u16(buf, off + 2)
    size = u32(buf, off + 4)
    count = u32(buf, off + 8)
    style_count = u32(buf, off + 12)
    flags = u32(buf, off + 16)
    strings_start = u32(buf, off + 20)
    styles_start = u32(buf, off + 24)
    utf8 = bool(flags & UTF8_FLAG)
    table = off + hs
    strings = []
    for i in range(count):
        p = off + strings_start + u32(buf, table + 4 * i)
        if utf8:
            # skip UTF-16 length, then UTF-8 byte length (each 1-2 bytes)
            p += 2 if (buf[p] & 0x80) else 1
            bl = buf[p]
            p += 1
            if bl & 0x80:
                bl = ((bl & 0x7F) << 8) | buf[p]
                p += 1
            strings.append(buf[p:p + bl].decode("utf-8"))
        else:
            n = u16(buf, p)
            p += 2
            if n & 0x8000:
                n = ((n & 0x7FFF) << 16) | u16(buf, p)
                p += 2
            strings.append(buf[p:p + 2 * n].decode("utf-16-le", errors="surrogatepass"))
    styles_raw = buf[off + styles_start:off + size] if style_count and styles_start else b""
    return {"off": off, "hs": hs, "size": size, "count": count, "style_count": style_count,
            "flags": flags, "strings": strings, "styles_raw": styles_raw}


def build_pool(pool, strings, src: bytes) -> bytes:
    count = len(strings)
    style_count = pool["style_count"]
    hs = pool["hs"]
    strings_start = hs + 4 * count + 4 * style_count
    body = bytearray()
    offs = []
    for s in strings:
        offs.append(len(body))
        units = s.encode("utf-16-le", errors="surrogatepass")
        n = len(units) // 2
        if n >= 0x8000:
            body += struct.pack("<HH", 0x8000 | (n >> 16), n & 0xFFFF)
        else:
            body += struct.pack("<H", n)
        body += units + b"\x00\x00"
    while len(body) % 4:
        body.append(0)
    styles = pool["styles_raw"]
    chunk_len = strings_start + len(body) + len(styles)
    out = bytearray()
    out += struct.pack("<HHIIIIII", CHUNK_STRING_POOL, hs, chunk_len, count, style_count,
                       pool["flags"] & ~UTF8_FLAG, strings_start,
                       (strings_start + len(body)) if style_count else 0)
    out += b"\x00" * (hs - 28)
    for o in offs:
        out += struct.pack("<I", o)
    # style offsets and data are unchanged; they only shift with the strings block
    if style_count:
        old_table = pool["off"] + hs
        for i in range(style_count):
            out += struct.pack("<I", u32(src, old_table + 4 * (pool["count"] + i)))
    out += body + styles
    return bytes(out)


def splice_string_pool(src: bytes, chunk_off: int, new_strings) -> bytearray:
    pool = read_pool(src, chunk_off)
    new_chunk = build_pool(pool, new_strings, src)
    out = bytearray(src[:chunk_off]) + new_chunk + src[chunk_off + pool["size"]:]
    while len(out) % 4:
        out.append(0)
    return out


def patch_resources_table(data: bytes, label: str) -> bytes:
    hs = u16(data, 2)
    assert u32(data, 0) & 0xFFFF == 0x0002, "not a resources.arsc table"
    pool = read_pool(data, hs)
    strings = []
    for s in pool["strings"]:
        if s == "godot-project-name" or s.startswith("godot-project-name-"):
            # localized labels collapse to the preset's package/name (no localized names configured)
            strings.append(label)
        else:
            strings.append(s)
    out = splice_string_pool(data, hs, strings)
    put32(out, 4, len(out))
    return bytes(out)


def patch_android_manifest(data: bytes, package: str, version_name: str, version_code: int) -> bytes:
    file_hs = u16(data, 2)
    pool = read_pool(data, file_hs)
    strings = list(pool["strings"])
    pool_end = file_hs + pool["size"]
    buf = bytearray(data)

    # walk the XML tree chunks to find attributes that Godot's exporter patches
    o = pool_end
    while o + 8 <= len(buf):
        ctype = u16(buf, o)
        csize = u32(buf, o + 4)
        if ctype == CHUNK_XML_START_TAG:
            tname = strings[u32(buf, o + 20)]
            attr_start = u16(buf, o + 24)
            attr_size = u16(buf, o + 26)
            attr_count = u16(buf, o + 28)
            p = o + 16 + attr_start
            for _ in range(attr_count):
                name = strings[u32(buf, p + 4)]
                raw = u32(buf, p + 8)
                if tname == "manifest" and name == "package" and raw != 0xFFFFFFFF:
                    strings[raw] = package
                elif tname == "manifest" and name == "versionName" and raw != 0xFFFFFFFF:
                    strings[raw] = version_name
                elif tname == "manifest" and name == "versionCode":
                    put32(buf, p + 16, version_code)
                elif tname == "provider" and name == "authorities" and raw != 0xFFFFFFFF:
                    strings[raw] = package + ".fileprovider"
                p += attr_size
        if csize < 8:
            break
        o += csize

    out = splice_string_pool(bytes(buf), file_hs, strings)
    put32(out, 4, len(out))
    return bytes(out)


def encode_cl_flags(flags) -> bytes:
    out = bytearray(struct.pack("<I", len(flags)))
    for f in flags:
        b = f.encode("utf-8")
        out += struct.pack("<I", len(b)) + b
    return bytes(out)


def write_entry(zf: zipfile.ZipFile, name: str, data: bytes, compress_type: int, align: int, date_time) -> None:
    zinfo = zipfile.ZipInfo(name, date_time=date_time)
    zinfo.compress_type = compress_type
    zinfo.external_attr = 0o644 << 16
    pad = 0
    if compress_type == zipfile.ZIP_STORED:
        pos = zf.fp.tell()
        namelen = len(name.encode("utf-8"))
        pad = (align - (pos + 30 + namelen) % align) % align
        if pad:
            zinfo.extra = b"\x00" * pad
    zf.writestr(zinfo, data)


def verify_alignment(apk: Path) -> None:
    data = apk.read_bytes()
    o = 0
    checked = 0
    while data[o:o + 4] == b"PK\x03\x04":
        method = u16(data, o + 8)
        csize = u32(data, o + 18)
        nlen = u16(data, o + 26)
        elen = u16(data, o + 28)
        name = data[o + 30:o + 30 + nlen].decode("utf-8", errors="replace")
        doff = o + 30 + nlen + elen
        if method == 0:
            align = 16384 if name.endswith(".so") else 4
            assert doff % align == 0, f"unaligned {name}: {doff} % {align}"
            checked += 1
        o = doff + csize
    assert checked > 0, "no stored entries verified"


def read_preset(path: Path, preset_name: str):
    cp = configparser.ConfigParser(interpolation=None, strict=False)
    cp.read(path, encoding="utf-8")
    for sec in cp.sections():
        if cp[sec].get("name", "").strip('"') == preset_name and not sec.endswith(".options"):
            opts = cp[sec + ".options"] if (sec + ".options") in cp else {}
            get = lambda k, d="": opts.get(k, d).strip('"')
            return {
                "package": get("package/unique_name"),
                "app_name": get("package/name"),
                "version_name": get("version/name"),
                "version_code": int(get("version/code", "1") or 1),
                "immersive": get("screen/immersive_mode", "true") == "true",
                "background": get("screen/background_color", "Color(0, 0, 0, 1)"),
            }
    raise SystemExit(f"preset '{preset_name}' not found in {path}")


def parse_color(s: str) -> str:
    if s.startswith("Color("):
        parts = [float(x) for x in s[6:-1].split(",")]
        r, g, b = (max(0, min(255, round(c * 255))) for c in parts[:3])
        return f"#{r:02x}{g:02x}{b:02x}"
    if s.startswith("#"):
        return "#" + s[1:7]
    return "#000000"


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--template", default=str(Path.home() / ".local/share/godot/export_templates/4.8.stable/android_release.apk"))
    ap.add_argument("--pck", default=str(ROOT / "dist" / "pck" / "TerrariaLikeGameStudio.pck"))
    ap.add_argument("--presets", default=str(ROOT / "game" / "export_presets.cfg"))
    ap.add_argument("--preset", default="Android arm64-v8a APK")
    ap.add_argument("--out", default=str(ROOT / "dist" / "android" / "TerrariaLikeGameStudio-arm64-v8a.apk"))
    ap.add_argument("--unsigned", action="store_true")
    args = ap.parse_args()

    preset = read_preset(Path(args.presets), args.preset)
    if not preset["package"] or not preset["app_name"] or not preset["version_name"]:
        raise SystemExit("preset is missing package/unique_name, package/name or version/name")
    template = Path(args.template)
    pck = Path(args.pck)
    out = Path(args.out)
    if not template.is_file():
        raise SystemExit(f"missing template: {template}")
    if not pck.is_file():
        raise SystemExit(f"missing PCK: {pck}")
    out.parent.mkdir(parents=True, exist_ok=True)

    cl = ["--xr_mode_regular", "--xr-mode", "off"]
    if preset["immersive"]:
        cl.append("--fullscreen")
    cl += ["--background_color", parse_color(preset["background"])]

    src = zipfile.ZipFile(template)
    tmp = out.with_suffix(".unaligned.apk")
    with zipfile.ZipFile(tmp, "w", allowZip64=True) as dst:
        for info in src.infolist():
            name = info.filename
            if name.endswith("/"):
                continue
            if name.startswith("META-INF/"):
                continue
            if name.startswith("lib/") and not name.startswith("lib/arm64-v8a/"):
                continue
            data = src.read(name)
            if name == "AndroidManifest.xml":
                data = patch_android_manifest(data, preset["package"], preset["version_name"], preset["version_code"])
            elif name == "resources.arsc":
                data = patch_resources_table(data, preset["app_name"])
            comp = info.compress_type
            if name.endswith(".so") or name == "resources.arsc":
                comp = zipfile.ZIP_STORED
            align = 16384 if (comp == zipfile.ZIP_STORED and name.endswith(".so")) else 4
            write_entry(dst, name, data, comp, align, info.date_time)
        write_entry(dst, "assets/assets.sparsepck", pck.read_bytes(), zipfile.ZIP_STORED, 4, (2026, 1, 1, 0, 0, 0))
        write_entry(dst, "assets/_cl_", encode_cl_flags(cl), zipfile.ZIP_STORED, 4, (2026, 1, 1, 0, 0, 0))
    src.close()
    verify_alignment(tmp)
    print(f"assembled {tmp} ({tmp.stat().st_size} bytes) package={preset['package']} label={preset['app_name']} version={preset['version_name']}({preset['version_code']})")

    if args.unsigned:
        if out.exists():
            out.unlink()
        tmp.rename(out)
        return 0

    ks = os.environ.get("GODOT_ANDROID_KEYSTORE_RELEASE_PATH", "")
    user = os.environ.get("GODOT_ANDROID_KEYSTORE_RELEASE_USER", "")
    pw = os.environ.get("GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD", "")
    if not (ks and user and pw):
        raise SystemExit("missing GODOT_ANDROID_KEYSTORE_RELEASE_PATH/USER/PASSWORD")
    if not Path(ks).is_file():
        raise SystemExit(f"keystore not found: {ks}")
    env = dict(os.environ)
    env["GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD"] = pw
    cmd = ["apksigner", "sign", "--ks", ks, "--ks-key-alias", user,
           "--ks-pass", "env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD",
           "--key-pass", "env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD",
           "--v1-signing-enabled", "true", "--v2-signing-enabled", "true", "--v3-signing-enabled", "true",
           "--out", str(out), str(tmp)]
    r = subprocess.run(cmd, env=env)
    if r.returncode != 0:
        raise SystemExit(f"apksigner sign failed: {r.returncode}")
    tmp.unlink(missing_ok=True)
    r = subprocess.run(["apksigner", "verify", "--verbose", "--print-certs", str(out)])
    if r.returncode != 0:
        raise SystemExit("apksigner verify failed")
    verify_alignment(out)
    print(f"SIGNED {out} sha256={hashlib.sha256(out.read_bytes()).hexdigest()}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
