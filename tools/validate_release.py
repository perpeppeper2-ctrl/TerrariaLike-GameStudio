#!/usr/bin/env python3
"""Release-readiness audit for the pre-1.0 tree.

This does not decide that a release is allowed. It checks that the release
metadata is internally consistent and honest:

- project version matches SaveSchema.GAME_VERSION, the export template, and docs exist
- every manifest asset has status/license/author/provenance and a real file
- the two final OFL fonts match the SHA-256 values in the license registry
- the release checklist says BLOCKED while placeholders/artifacts are missing
- the release notes are marked DRAFT / not published
- no signing material, build artifacts, or secrets are tracked
- export presets are secret-free
- no hidden package manager / addon dependencies beyond the audited set

Exit codes: 0 = audit consistent (a release may still be BLOCKED, and is
always reported as BLOCKED while blockers exist or manual sign-off/user approval
cannot be machine-verified); 1 = inconsistent metadata or a hygiene violation.

Run: python3 tools/validate_release.py
"""

from __future__ import annotations

import ast
import hashlib
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ERRORS: list[str] = []
WARNINGS: list[str] = []

EXPECTED_MANIFEST_TOTAL = 464
EXPECTED_PLACEHOLDERS = 462
EXPECTED_FINAL = 2
REQUIRED_ASSET_KEYS = ("path", "category", "status", "license", "author", "source_proof", "asset_id")
VALID_ASSET_STATUSES = ("placeholder", "final")

FORBIDDEN_TRACKED_SUFFIXES = (
    ".keystore", ".jks", ".p12", ".pem", ".key", ".apk", ".aab", ".pck",
    ".exe", ".x86_64", ".dmg", ".log",
)
FORBIDDEN_TRACKED_NAMES = (
    "export_presets.cfg", "keystore.properties", "local.properties",
    "package.json", "package-lock.json", "yarn.lock", "requirements.txt",
    "Pipfile", "Pipfile.lock", "Cargo.toml",
)

SECRET_PATTERNS = (
    (re.compile(r"-----BEGIN (?:RSA |EC |OPENSSH |DSA )?PRIVATE KEY-----"), "private key block"),
    (re.compile(r"AKIA[0-9A-Z]{16}"), "AWS access key"),
    (re.compile(r"github_pat_[A-Za-z0-9_]{20,}"), "GitHub fine-grained token"),
    (re.compile(r"gh[pousr]_[A-Za-z0-9]{30,}"), "GitHub token"),
    (re.compile(r"sk-(?:proj-|ant-)?[A-Za-z0-9_-]{20,}"), "OpenAI-style API key"),
    (re.compile(r"xox[baprs]-[A-Za-z0-9-]{10,}"), "Slack token"),
    (re.compile(r'keystore/(?:release|debug)_password\s*=\s*"([^"]+)"'), "non-empty keystore password"),
    (re.compile(r'keystore/(?:release|debug)_user\s*=\s*"([^"]+)"'), "non-empty keystore user"),
)

STDLIB_IMPORTS = {
    "__future__", "hashlib", "json", "math", "os", "pathlib", "re", "struct",
    "sys", "wave", "typing", "subprocess", "collections", "dataclasses", "ast",
    "argparse", "configparser", "zipfile",
}


def err(message: str) -> None:
    ERRORS.append(message)


def warn(message: str) -> None:
    WARNINGS.append(message)


def read(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8")
    except OSError as exc:
        err(f"cannot read {path.relative_to(ROOT)}: {exc}")
        return ""


def tracked_files() -> list[Path]:
    try:
        # -co --exclude-standard: tracked plus untracked non-ignored files, i.e.
        # exactly what a commit could include in the current working tree.
        out = subprocess.run(
            ["git", "-C", str(ROOT), "ls-files", "-co", "--exclude-standard", "-z"],
            check=True, capture_output=True,
        ).stdout
        names = [n for n in out.decode("utf-8", "replace").split("\0") if n]
        return [ROOT / n for n in names]
    except (OSError, subprocess.CalledProcessError):
        # Clean archive without .git: walk the tree, skipping ignored output dirs.
        skip = {".git", ".godot", "build", "dist", "__pycache__"}
        files: list[Path] = []
        for path in ROOT.rglob("*"):
            if path.is_file() and not any(part in skip for part in path.relative_to(ROOT).parts):
                files.append(path)
        return files


def check_version() -> str:
    project = read(ROOT / "game" / "project.godot")
    match = re.search(r'^config/version="([^"]+)"', project, re.MULTILINE)
    if not match:
        err("game/project.godot has no config/version")
        return ""
    version = match.group(1)
    if not re.fullmatch(r"\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)?", version):
        err(f"project version is not semver-like: {version!r}")
    template = read(ROOT / "docs" / "export_presets.template.cfg")
    template_versions = re.findall(r'^version/name="([^"]*)"', template, re.MULTILINE)
    if not template_versions:
        err("export template has no version/name entries")
    for found in template_versions:
        if found != version:
            err(f"export template version/name={found!r} != project version {version!r}")
    schema = read(ROOT / "game" / "save_system" / "save_schema.gd")
    schema_match = re.search(r'^const GAME_VERSION\s*:?=\s*"([^"]+)"', schema, re.MULTILINE)
    if not schema_match:
        err("game/save_system/save_schema.gd has no GAME_VERSION constant")
    elif schema_match.group(1) != version:
        err(
            f"SaveSchema.GAME_VERSION={schema_match.group(1)!r} != project version {version!r}"
        )
    return version


def check_manifest() -> tuple[int, int, int]:
    path = ROOT / "game" / "assets" / "art_manifest.json"
    try:
        manifest = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        err(f"cannot load art_manifest.json: {exc}")
        return 0, 0, 0
    assets = manifest.get("assets")
    if not isinstance(assets, dict):
        err("art_manifest.json has no assets object")
        return 0, 0, 0

    counts = {"placeholder": 0, "final": 0}
    for key, entry in assets.items():
        if not isinstance(entry, dict):
            err(f"manifest {key}: entry is not an object")
            continue
        for required in REQUIRED_ASSET_KEYS:
            if not entry.get(required):
                err(f"manifest {key}: missing {required}")
        status = entry.get("status")
        if status not in VALID_ASSET_STATUSES:
            err(f"manifest {key}: invalid status {status!r}")
            continue
        counts[status] += 1
        if entry.get("asset_id") != key:
            err(f"manifest {key}: asset_id {entry.get('asset_id')!r} does not match key")
        rel = str(entry.get("path", "")).removeprefix("res://")
        if not rel or not (ROOT / "game" / rel).is_file():
            err(f"manifest {key}: missing file {entry.get('path')!r}")

    total = len(assets)
    if total != EXPECTED_MANIFEST_TOTAL:
        err(f"manifest total {total} != audited {EXPECTED_MANIFEST_TOTAL}")
    if counts["placeholder"] != EXPECTED_PLACEHOLDERS:
        err(f"placeholder count {counts['placeholder']} != audited {EXPECTED_PLACEHOLDERS}")
    if counts["final"] != EXPECTED_FINAL:
        err(f"final count {counts['final']} != audited {EXPECTED_FINAL}")
    for key, entry in assets.items():
        if entry.get("status") == "final" and "OFL" not in str(entry.get("license", "")):
            err(f"manifest {key}: final asset license is not OFL ({entry.get('license')!r})")
    return total, counts["placeholder"], counts["final"]


def check_font_hashes() -> None:
    registry = read(ROOT / "docs" / "ASSET_LICENSES.md")
    checked = 0
    for line in registry.splitlines():
        if "game/assets/fonts/" not in line or ".ttf" not in line:
            continue
        names = re.findall(r"(?:game/assets/fonts/)?([A-Za-z0-9_.-]+\.(?:ttf|txt))", line)
        hashes = re.findall(r"\b([0-9a-f]{64})\b", line)
        if len(names) != len(hashes):
            err(f"font registry row has {len(names)} files but {len(hashes)} SHA-256 values")
            continue
        for name, expected in zip(names, hashes):
            font = ROOT / "game" / "assets" / "fonts" / name
            if not font.is_file():
                err(f"font registry references missing file {font.relative_to(ROOT)}")
                continue
            actual = hashlib.sha256(font.read_bytes()).hexdigest()
            if actual != expected:
                err(f"SHA-256 mismatch for {font.relative_to(ROOT)}: {actual} != {expected}")
            checked += 1
    if checked != 4:
        err(f"expected 4 font/license hashes in registry, verified {checked}")


def check_docs(placeholders: int, artifacts: list[Path]) -> None:
    required = (
        "docs/PHASE_9_PLAN.md",
        "docs/PHASE_9_REPORT.md",
        "docs/RELEASE_CHECKLIST.md",
        "docs/KNOWN_ISSUES.md",
        "docs/RELEASE_NOTES_DRAFT.md",
        "docs/ASSET_LICENSES.md",
        "docs/PLATFORM_BUILD_GUIDE.md",
    )
    for rel in required:
        if not (ROOT / rel).is_file():
            err(f"missing release document {rel}")

    checklist = read(ROOT / "docs" / "RELEASE_CHECKLIST.md")
    notes = read(ROOT / "docs" / "RELEASE_NOTES_DRAFT.md")
    changelog = read(ROOT / "CHANGELOG.md")
    known = read(ROOT / "docs" / "KNOWN_ISSUES.md")
    registry = read(ROOT / "docs" / "ASSET_LICENSES.md")

    if "## [Unreleased]" not in changelog:
        err("CHANGELOG.md has no [Unreleased] section")
    if "DRAFT" not in notes or "DO NOT PUBLISH" not in notes:
        err("release notes draft is not clearly marked DRAFT / DO NOT PUBLISH")
    if "PLACEHOLDER" not in registry and "placeholder" not in registry:
        err("asset license registry does not mark placeholder assets")

    blockers: list[str] = []
    if placeholders:
        blockers.append(f"{placeholders} placeholder assets")
    if not artifacts:
        blockers.append("no exported PC/Android artifacts")
    if blockers:
        if "Release status: BLOCKED" not in checklist:
            err("checklist must say 'Release status: BLOCKED' while release blockers exist")
        if not re.search(r"KI-\d+", known):
            err("KNOWN_ISSUES.md has no issue rows")
    else:
        warn("no placeholders or artifacts detected; confirm the checklist release decision manually")
        if "Release status: BLOCKED" in checklist:
            warn("checklist still says BLOCKED although no blockers were detected")

    if "Godot" not in registry or "MIT" not in registry:
        err("asset license registry has no Godot MIT dependency row")


def check_export_template() -> None:
    template = read(ROOT / "docs" / "export_presets.template.cfg")
    checks = {
        'keystore/release=""': "keystore/release must be empty",
        'keystore/release_user=""': "keystore/release_user must be empty",
        'keystore/release_password=""': "keystore/release_password must be empty",
        "permissions/internet=false": "internet permission must be false",
        "architectures/arm64-v8a=true": "Android arm64-v8a must be enabled",
        'gradle_build/min_sdk="26"': "Android min_sdk must be 26",
    }
    for needle, message in checks.items():
        if needle not in template:
            err(f"export template: {message}")


def check_hygiene(files: list[Path]) -> None:
    for path in files:
        rel = path.relative_to(ROOT)
        if path.name in FORBIDDEN_TRACKED_NAMES:
            err(f"forbidden tracked file: {rel}")
        if path.suffix in FORBIDDEN_TRACKED_SUFFIXES:
            err(f"forbidden tracked artifact: {rel}")
        if ".godot" in rel.parts or "__pycache__" in rel.parts:
            err(f"tracked cache file: {rel}")
            continue
        try:
            labels = _secret_hits(path)
        except OSError:
            continue
        for label in sorted(labels):
            err(f"possible {label} in {rel}")


def _secret_hits(path: Path) -> set[str]:
    """Stream-scan a file in chunks so large files are never skipped."""
    hits: set[str] = set()
    overlap = ""
    with path.open("rb") as handle:
        while True:
            chunk = handle.read(1_000_000)
            if not chunk:
                break
            text = overlap + chunk.decode("utf-8", "ignore")
            for pattern, label in SECRET_PATTERNS:
                if label in hits:
                    continue
                match = pattern.search(text)
                if not match:
                    continue
                if "keystore" in label and match.group(1).startswith("$"):
                    continue  # env-var placeholder, not a secret
                hits.add(label)
            overlap = text[-512:]
    return hits


def check_dependencies() -> None:
    for py in sorted((ROOT / "tools").glob("*.py")):
        try:
            tree = ast.parse(py.read_text(encoding="utf-8", errors="ignore"))
        except SyntaxError as exc:
            err(f"cannot parse {py.relative_to(ROOT)}: {exc}")
            continue
        modules: set[str] = set()
        for node in ast.walk(tree):
            if isinstance(node, ast.Import):
                modules.update(alias.name.split(".")[0] for alias in node.names)
            elif isinstance(node, ast.ImportFrom) and node.module:
                modules.add(node.module.split(".")[0])
        for root_name in sorted(modules):
            if root_name in STDLIB_IMPORTS:
                continue
            if root_name == "PIL" and py.name == "generate_phase6_assets.py":
                continue
            err(f"unexpected dependency {root_name!r} in {py.relative_to(ROOT)}")
    for rel in ("game/addons", "addons"):
        if (ROOT / rel).exists():
            err(f"unexpected addon directory {rel}")


def find_artifacts() -> list[Path]:
    suffixes = (".apk", ".aab", ".pck", ".exe", ".x86_64", ".dmg")
    out: list[Path] = []
    for folder in (ROOT / "dist", ROOT / "build"):
        if folder.is_dir():
            out.extend(p for p in folder.rglob("*") if p.is_file() and p.suffix in suffixes)
    return out


def main() -> int:
    version = check_version()
    total, placeholders, finals = check_manifest()
    check_font_hashes()
    check_export_template()
    files = tracked_files()
    check_hygiene(files)
    check_dependencies()
    artifacts = find_artifacts()
    check_docs(placeholders, artifacts)

    reasons: list[str] = []
    if placeholders:
        reasons.append(f"{placeholders} placeholders")
    if not artifacts:
        reasons.append("no exported artifacts")
    reasons.append("manual device/display/audio/Thai sign-off and user approval required")

    print(
        "release audit: version=%s manifest=%d placeholder=%d final=%d tracked=%d errors=%d"
        % (version or "?", total, placeholders, finals, len(files), len(ERRORS))
    )
    for warning in WARNINGS:
        print(f"WARN: {warning}")
    for error in ERRORS:
        print(f"ERROR: {error}")
    if ERRORS:
        print("release_status: AUDIT FAILED")
        return 1
    print("release_status: BLOCKED (" + "; ".join(reasons) + ")")
    print("note: this audit always reports BLOCKED (manual/device sign-off and user approval cannot be machine-verified); exit 0 only means metadata is consistent.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
