#!/usr/bin/env python3
"""Validate docs/ACCEPTANCE_CRITERIA.md traceability.

Checks:
- All AC-01..AC-29 rows exist with no duplicates and valid status prefixes.
- Referenced docs (including short names under docs/), ADRs, test files
  (including brace expansions like test_phase6_{core,ui_session}.gd), tools,
  and directories actually exist in the repository.

Exit codes:
- 0: no structural or broken-reference errors (status warnings do not fail).
- 1: missing/duplicate AC row, invalid status, or broken file/doc reference.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
AC_PATH = ROOT / "docs" / "ACCEPTANCE_CRITERIA.md"
VALID_STATUSES = ("planned", "in progress", "passed", "failed", "deferred")
EXPECTED_ACS = [f"AC-{i:02d}" for i in range(1, 30)]

BRACE_RE = re.compile(r"([A-Za-z0-9_./-]*)\{([^{}]+)\}([A-Za-z0-9_./-]*)")
BACKTICK_RE = re.compile(r"`([^`]+)`")
ADR_RE = re.compile(r"\bADR-(\d{4})\b")
FILE_EXTS = (".md", ".gd", ".py", ".json", ".tres", ".tscn", ".cfg", ".ttf")


def expand_braces(token: str) -> list[str]:
    match = BRACE_RE.search(token)
    if not match:
        return [token]
    prefix, body, suffix = match.groups()
    out: list[str] = []
    for part in body.split(","):
        expanded = f"{token[:match.start()]}{prefix}{part.strip()}{suffix}{token[match.end():]}"
        out.extend(expand_braces(expanded))
    return out


def resolve_ref(ref: str) -> Path | None:
    cleaned = ref.strip().rstrip(".,;:")
    if not cleaned:
        return None

    direct = ROOT / cleaned
    if direct.exists():
        return direct

    # Short doc references inside docs/ACCEPTANCE_CRITERIA.md (e.g., GDD.md)
    if cleaned.endswith(".md") and "/" not in cleaned:
        doc_path = ROOT / "docs" / cleaned
        if doc_path.exists():
            return doc_path

    # Short test references (e.g., test_save_system.gd)
    if cleaned.startswith("test_") and cleaned.endswith(".gd") and "/" not in cleaned:
        for base in (ROOT / "tests" / "unit", ROOT / "tests" / "selfcheck", ROOT / "tests"):
            cand = base / cleaned
            if cand.exists():
                return cand

    # Short tool references
    if "/" not in cleaned and cleaned.endswith((".gd", ".py")):
        cand = ROOT / "tools" / cleaned
        if cand.exists():
            return cand

    # Short asset manifest references (e.g., art_manifest.json)
    if cleaned == "art_manifest.json":
        cand = ROOT / "game" / "assets" / cleaned
        if cand.exists():
            return cand

    # Handle ADR-XXXX references
    adr_match = ADR_RE.fullmatch(cleaned)
    if adr_match:
        num = adr_match.group(1)
        matches = list((ROOT / "docs" / "decisions").glob(f"{num}*.md"))
        if matches:
            return matches[0]

    return None


def looks_like_path_ref(token: str) -> bool:
    t = token.strip()
    if not t or " " in t:
        return False
    if ADR_RE.fullmatch(t):
        return True
    if t.endswith("/"):
        return (ROOT / t).is_dir() or t.startswith(("docs/", "tests/", "tools/", "game/"))
    if any(t.endswith(ext) for ext in FILE_EXTS):
        return True
    return False


def main() -> int:
    if not AC_PATH.is_file():
        print(f"ERROR: missing {AC_PATH}")
        return 1

    text = AC_PATH.read_text(encoding="utf-8")
    seen: list[str] = []
    errors: list[str] = []
    status_counts: dict[str, int] = {s: 0 for s in VALID_STATUSES}
    refs_checked = 0

    for lineno, line in enumerate(text.splitlines(), start=1):
        stripped = line.strip()
        if not stripped.startswith("| AC-"):
            continue
        cols = [c.strip() for c in stripped.strip("|").split("|")]
        if len(cols) < 7:
            errors.append(f"line {lineno}: expected 7 columns, got {len(cols)}")
            continue
        ac_id, _req, design_ref, _owner, verify_ref, _phase, status = cols[:7]
        if ac_id in seen:
            errors.append(f"line {lineno}: duplicate row {ac_id}")
        seen.append(ac_id)

        status_lower = status.lower()
        matched_status = next(
            (s for s in VALID_STATUSES if status_lower == s or status_lower.startswith(s + " (")),
            None,
        )
        if matched_status is None:
            errors.append(f"line {lineno} ({ac_id}): invalid status '{status}'")
        else:
            status_counts[matched_status] += 1

        for cell_label, cell in (("design", design_ref), ("verification", verify_ref)):
            for raw_token in BACKTICK_RE.findall(cell):
                for token in expand_braces(raw_token):
                    if not looks_like_path_ref(token):
                        continue
                    refs_checked += 1
                    if resolve_ref(token) is None:
                        errors.append(
                            f"line {lineno} ({ac_id}, {cell_label}): unresolved ref `{token}`"
                        )

    missing = [ac for ac in EXPECTED_ACS if ac not in seen]
    extra = [ac for ac in seen if ac not in EXPECTED_ACS]
    for ac in missing:
        errors.append(f"missing expected row {ac}")
    for ac in extra:
        errors.append(f"unexpected row {ac}")

    print(
        "traceability: rows=%d expected=%d refs_checked=%d errors=%d"
        % (len(seen), len(EXPECTED_ACS), refs_checked, len(errors))
    )
    print(
        "statuses: "
        + " ".join(f"{k}={status_counts[k]}" for k in VALID_STATUSES)
    )
    if status_counts["planned"] or status_counts["in progress"] or status_counts["failed"]:
        print(
            "note: AC rows not yet 'passed' remain honestly marked "
            "(Phase 8/9 device/export/audit or remaining live-world/device evidence outstanding)."
        )
    for err in errors:
        print(f"ERROR: {err}")
    return 0 if not errors else 1


if __name__ == "__main__":
    sys.exit(main())
