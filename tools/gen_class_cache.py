#!/usr/bin/env python3
"""Regenerate game/.godot/global_script_class_cache.cfg from class_name scripts.

Needed before running tools/pack_pck.gd (or headless scripts) on a checkout
without an editor-generated cache, since Godot editor import crashes on this host.
"""
from __future__ import annotations

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GAME = ROOT / "game"
RX_CLASS = re.compile(r"^class_name\s+(\w+)", re.M)
RX_EXTENDS = re.compile(r"^extends\s+(\w+)", re.M)


def main() -> int:
    entries = []
    for path in sorted(GAME.rglob("*.gd")):
        if ".godot" in path.parts:
            continue
        text = path.read_text(encoding="utf-8", errors="replace")
        cls = RX_CLASS.search(text)
        if not cls:
            continue
        base_match = RX_EXTENDS.search(text)
        base = base_match.group(1) if base_match else "RefCounted"
        entries.append((path.relative_to(GAME).as_posix(), base, cls.group(1)))
    bodies = []
    for rel, base, cls in entries:
        bodies.append(
            '{\n"base": &"%s",\n"class": &"%s",\n"icon": "",\n"is_abstract": false,\n'
            '"is_tool": false,\n"language": &"GDScript",\n"path": "res://%s"\n}' % (base, cls, rel)
        )
    out_dir = GAME / ".godot"
    out_dir.mkdir(parents=True, exist_ok=True)
    (out_dir / "global_script_class_cache.cfg").write_text("list=[" + ",\n".join(bodies) + "]\n", encoding="utf-8")
    print(f"class cache: {len(entries)} classes -> game/.godot/global_script_class_cache.cfg")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
