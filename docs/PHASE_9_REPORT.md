# Phase 9 Report — Release Preparation

**Date:** 2026-12-19
**Phase status:** IN PROGRESS / HEADLESS AUDIT COMPLETE — **RELEASE BLOCKED** (462 placeholder assets; no PC/Android export artifacts; no device/display/audio/Thai-typography verification). Phase 8 was approved by user `(ok)` on 2026-12-19.
**Scope executed:** release versioning/changelog policy, release checklist, known-issues register, license/dependency audit, reproducible clean-checkout headless verification, secret/artifact hygiene audit, unpublished release-notes draft, and a machine-checked release audit tool. **No git tag, GitHub release, store listing, or binary artifact was created.**

> **Addendum (2026-12-20):** several environment statements in this Phase 9 report were later found to be stale (official 4.8-stable export templates and Android SDK are installed on this host; editor mode still crashes). A follow-up pass built local unpublished PC/Android artifacts with a headless PCK/APK pipeline; the release remains BLOCKED. See `docs/RELEASE_PREP_REPORT.md` for current facts and evidence.

## 1. Outcome summary

### 1.1 New release-audit artifacts

- **`tools/validate_release.py`** — release audit tool. Checks project version (`0.3.0`) against `SaveSchema.GAME_VERSION` and the export template (requiring at least one template `version/name`), manifest provenance/path/counts (464 = 462 `placeholder` + 2 `final`), the four font/OFL SHA-256 values in `docs/ASSET_LICENSES.md`, required release docs, draft/not-published markings, secret-free export presets, absence of tracked secrets/keys/build artifacts/caches, and the audited dependency set via AST import parsing (Python stdlib + dev-only Pillow for the placeholder generator; no npm/pip/addons). Secret scanning streams files in chunks (no size skip) and covers private-key blocks, AWS, GitHub classic/fine-grained, Slack, and OpenAI-style keys, plus non-empty keystore credentials. Exits 0 only when metadata is consistent; always prints `release_status: BLOCKED (...)` while blockers remain (device/Thai sign-off and user approval cannot be machine-verified), and exits 1 on audit errors.
- **`docs/RELEASE_CHECKLIST.md`** — release status `BLOCKED`, versioning policy (SemVer, `vX.Y.Z` tags, 1.0.0 only after blockers clear and user approves), documentation/license/platform/QA/security checklists, and the not-executed GitHub release procedure.
- **`docs/KNOWN_ISSUES.md`** — 7 release blockers/deferred items (KI-01…KI-07) and 7 non-blocking technical risks/coverage notes from independent review (KI-08…KI-14), plus documented environment limitations.
- **`docs/RELEASE_NOTES_DRAFT.md`** — clearly marked `DRAFT — DO NOT PUBLISH`; describes only headless-verified scope and explicit non-verified items; checksums left blank rather than fabricated.
- **`docs/PHASE_9_PLAN.md`** — Phase 9 tasks P9-01…P9-07 and out-of-scope list.
- **`docs/ASSET_LICENSES.md`** — updated with the Phase 9 audit section (counts, font SHA-256 re-verification, dependency audit, secret/artifact scan outcome, release still blocked).

### 1.2 Gate and documentation updates

- Phase 8 gate approval (`(ok)`, 2026-12-19) recorded in `DEVELOPMENT_STATUS.md`, `docs/ROADMAP.md`, `docs/PHASE_8_REPORT.md`, and `docs/PHASE_8_PLAN.md`.
- Corrected the Phase 8 continuation wording: `GameSession` persists `world_size` + chunks; `world_width`/`world_height` are echoed for load-side use and derived by `SaveService` from `world_size` (independent review L7).
- Updated `README.md`, `CHANGELOG.md`, `DEVELOPMENT_STATUS.md`, `docs/ROADMAP.md`, `docs/ACCEPTANCE_CRITERIA.md`, `tools/README.md`.
- `docs/ACCEPTANCE_CRITERIA.md`: `AC-25` moved from `planned` to `passed (Phase 9 repo/license audit; no artifacts built)`; `AC-27` and `AC-29` keep `in progress` with Phase 9 evidence and explicit remaining blockers; status counts are now `planned=0 in progress=24 passed=5 failed=0 deferred=0`.

## 2. Verification executed

All commands run on 2026-12-19 on this Android 16 userspace (aarch64, 8 cores, ~11 GiB RAM) with Godot `4.8-stable` Linux arm64 headless through the documented glibc loader (`env -u LD_PRELOAD`).

| Check | Command | Result |
| --- | --- | --- |
| Full headless suite (working tree) | `tests/run_tests.gd` | Exit `0` — **140 passed, 0 failed \| 548,593 assertions \| 29 files**; no `SCRIPT ERROR` |
| Clean-checkout headless suite | Fresh source-only copy of tracked + untracked non-ignored files (`git ls-files -co --exclude-standard`), plus the documented device-only `.godot/global_script_class_cache.cfg` workaround; `tests/run_tests.gd` | Exit `0` — **140 passed, 0 failed \| 548,593 assertions \| 29 files**; proves the suite does not depend on ignored build/cache/output files |
| Content/asset/localization validator | `tools/validate_content.gd` | Exit `0` — `tiles=42 walls=4 items=141 recipes=99 statuses=15 skills=18 biomes=5 weather=10 enemies=20 bosses=5 loot=25 npcs=6 quests=17 crops=4 fish_tables=4 errors=0 min_errors=0 asset_loc_errors=0`, `1.0 content minimums: PASSED` |
| Traceability validator | `python3 tools/validate_traceability.py` | Exit `0` — `rows=29 expected=29 refs_checked=181 errors=0`; `planned=0 in progress=24 passed=5 failed=0 deferred=0` |
| Release audit | `python3 tools/validate_release.py` | Exit `0` — `release audit: version=0.3.0 manifest=464 placeholder=462 final=2 ... errors=0`; `release_status: BLOCKED (462 placeholders; no exported artifacts; manual device/display/audio/Thai sign-off and user approval required)` |
| Benchmark | `tools/benchmark_phase7.gd` | Exit `0` — B1–B6/B8 logic timings recorded; B5 save/load OK (`save_ok=true load_ok=true`); B8 `init_to_menu_ms=3595.37`, `menu_to_loaded_save_ms=7.05`, `chunk_stream_ms=205.76`, `streamed_initial_chunks=49` (headless, no GPU/display) |
| 60-minute soak | `tools/soak_phase7.gd` | Exit `0` — `b7_result: PASS`; 216,000 ticks in `12.32 s`, `saves_ok=12 saves_fail=0 loads_ok=12 loads_fail=0`, `delta_mid_to_end=-12,276 B` |
| Boot smoke | `--headless --path game --fixed-fps 60 --quit-after 600` | Exit `0`, 0 `SCRIPT ERROR` |
| Export scripts | `tools/export_pc.sh`, `tools/export_android.sh` on this host | `BLOCKED` (no Godot `4.8-stable` export templates / Android SDK / keystore) — no artifacts fabricated |

> **Scope note:** benchmark/soak numbers are headless CPU logic measurements on this device, not GPU/FPS/thermal/battery measurements. The clean-checkout run used the device-only class-cache workaround; a normal desktop `--import` path remains unverified here.

## 3. License and dependency audit (AC-25)

- **Project license:** MIT (`LICENSE`).
- **Manifest:** 464 entries, every entry has `status`, `license`, `author`, `source_proof`, `category`, and an existing `res://` file; 462 are original MIT `placeholder` assets, 2 are `SIL OFL 1.1` fonts (`Silkscreen-Regular.ttf`, `Sarabun-Regular.ttf`).
- **Fonts:** SHA-256 of both TTFs and both committed OFL text files matches `docs/ASSET_LICENSES.md`; verified programmatically.
- **Dependencies:** Godot Engine `4.8-stable` (MIT, outside the repo) is the only runtime engine dependency. No npm/pip/game addons, no vendored third-party code. Python tools use only the standard library except `tools/generate_phase6_assets.py`, which uses Pillow (`PIL`) at development time to generate placeholder PNGs; Pillow is not shipped.
- **Hygiene:** tracked/untracked non-ignored file scan found no private keys, cloud/GitHub tokens, non-empty keystore credentials, signing material, or build artifacts; export template keeps keystore fields empty and disables internet/network-state permissions.
- **Result:** `AC-25` passed for the current repository/audit scope. No build artifacts exist to inspect.

## 4. Release blockers and remaining gaps

1. **462/464 manifest assets are placeholders** — not final art/audio (AC-29, KI-01).
2. **No exported PC/Android build** — templates, Android SDK, and signing keystore are missing (AC-23/24, KI-02/03).
3. **No real-device/display/audio/Thai verification** — all evidence is headless; Thai translation awaits native review (AC-18/19/20/22/24, KI-04/06).
4. **Live gameplay wiring gaps** — combat/enemies/bosses, NPC schedules, crops/fishing, chest seeding, creative palette, worker-thread chunk generation (KI-05).
5. **No CI workflow** — verification is local-only (KI-07).
6. **Non-blocking technical risks** — queued-save `notify_saved`, new-world `player_tile`, `is_instance_valid`, 2-chunk/frame streaming spikes + sync preload, per-edit full HUD rebuild, drag-over-HUD aim, coverage gaps (KI-08…KI-14).

### 5.1 Independent review

Independent read-only reviewer reviewed the uncommitted Phase 9 tree vs `bbcb96a` without modifying files.

- **Round 1 — CHANGES REQUIRED:**
  - `[MEDIUM]` Checklist claimed `config/version` was the only version site; `SaveSchema.GAME_VERSION` also stamps saves and version-pinned tests exist. Fixed the checklist/procedure and made `tools/validate_release.py` require `SaveSchema.GAME_VERSION` to match `config/version`.
  - `[LOW]` Phase 8 evidence sentence was orphaned in the README Phase 9 bullet; stale `refs_checked=174` in checklist/Phase 8 note; checklist marked dirty-tree/reproducible-archive items PASS and license wording mis-described OFL sidecars; validator skipped multi-module imports, zero template version lines, and >2 MB secret scans, and lacked fine-grained GitHub/API-key patterns; always-BLOCKED semantics were understated. All fixed (`ast` dependency parsing, streaming secret scan with overlap, expanded token patterns, explicit version/match checks, PENDING statuses, wording updates).
- **Round 2 — APPROVE:** all 11 Round 1 items verified fixed in the working tree; no new inaccuracies or regressions; validator mutation tests (multi-import, missing/mismatched `GAME_VERSION`, zero template version lines, >2 MB private key, boundary-split token, `github_pat_`, bad import) correctly exit 1; baseline exits 0 with `release_status: BLOCKED`; `git diff --check` and `git status` clean of junk. Non-blocking nits (README "always BLOCKED" wording, CHANGELOG specificity) were applied after review. Reviewer did not rerun the Godot suite/benchmark/soak/boot smoke (Lead ran them on the final tree) or query GitHub online.

## 5. Exit criteria assessment (`docs/ROADMAP.md` §Phase 9)

| Criterion | Status | Evidence |
| --- | --- | --- |
| Release checklist complete | Met | `docs/RELEASE_CHECKLIST.md`, `tools/validate_release.py` exit 0 |
| Versioning/changelog policy documented | Met | `docs/RELEASE_CHECKLIST.md` §1, `CHANGELOG.md` `[Unreleased]` |
| Documentation updated | Met | `README.md`, `DEVELOPMENT_STATUS.md`, `docs/ROADMAP.md`, `docs/ACCEPTANCE_CRITERIA.md`, `docs/ASSET_LICENSES.md` |
| License/dependency audit | Met for current repo | `docs/ASSET_LICENSES.md` Phase 9 audit, validator |
| Known-issues list | Met | `docs/KNOWN_ISSUES.md` |
| Backups/migrations tested | Met (headless) | `test_save_system.gd`, `test_phase7_regression.gd`, soak 12/12 |
| No placeholder presented as final | Met (honest marking) | Manifest statuses, draft notes, checklist BLOCKED; 462 placeholders still open as blocker |
| Clean reproducible build/checkout | Partial | Clean source-checkout headless suite passes; exported builds remain blocked |
| Release artifacts reproducible/documented | **Not met** | No PC/Android artifacts; GitHub release procedure documented but not executed |
| Approval obtained / release published | **Not met / intentionally not done** | Publishing requires user approval and cleared blockers |

**Phase 9 outcome:** headless release-preparation audit is complete and consistent, but the phase cannot claim a releasable 1.0 because the release itself is blocked. No tag or GitHub release was created.

## 6. Gate request

Present this report to the user in Thai and ask for a decision: accept the headless release-audit closure with release still blocked, or direct the next scope (e.g., export environment/templates, placeholder replacement, or device playtest). Do not publish a release or start further scope without user approval.
