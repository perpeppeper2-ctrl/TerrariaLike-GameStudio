# 1.0 Release Checklist — Phase 9

**Release status: BLOCKED — not released.** No git tag, GitHub release, store listing, or binary artifact exists.
**Project version:** `0.3.0` (`game/project.godot`), pre-release; semantic versioning is applied when the first tagged release is cut.
**Audit date:** 2026-12-19
**Machine check:** `python3 tools/validate_release.py` (exit 0 = metadata consistent; it always reports `release_status: BLOCKED` because device/Thai sign-off and user approval cannot be machine-verified)

Publishing anything (tag, GitHub release, upload) requires explicit user approval per `docs/WORKFLOW.md` §8. This checklist records readiness only.

## 1. Versioning and changelog

| Item | Status | Evidence / rule |
| --- | --- | --- |
| Version sites aligned | PASS | `game/project.godot` `config/version="0.3.0"`; `SaveSchema.GAME_VERSION` (`game/save_system/save_schema.gd`) = `0.3.0` (stamped into save manifests, not checked for equality on load); `docs/export_presets.template.cfg` `version/name="0.3.0"`; `tests/unit/test_project_config.gd` pins `0.3.0`; `tools/validate_release.py` checks the first three match (the test pin is enforced by the suite) |
| Versioning policy documented | PASS | SemVer `MAJOR.MINOR.PATCH`; tags `vMAJOR.MINOR.PATCH`; pre-1.0 stays `0.x.y`; 1.0.0 only after every blocker below clears |
| CHANGELOG follows Keep a Changelog | PASS | `CHANGELOG.md` keeps all work under `[Unreleased]` until a release is approved |
| Release cut procedure defined | PASS | Bump `config/version`, `SaveSchema.GAME_VERSION`, export template `version/name`, and version-pinned tests; rename `[Unreleased]` to `[x.y.z] - YYYY-MM-DD`; update status/docs; tag; publish release notes; open a new `[Unreleased]` |
| No unreleased tag or release exists | PASS | `git tag` empty; no GitHub release published |

## 2. Documentation

| Item | Status | Evidence |
| --- | --- | --- |
| Status/roadmap/workflow current | PASS | `DEVELOPMENT_STATUS.md`, `docs/ROADMAP.md`, `docs/WORKFLOW.md` |
| Build/export guide | PASS (blocked prerequisites) | `docs/PLATFORM_BUILD_GUIDE.md`, `tools/export_{pc,android}.sh` exit `BLOCKED` when templates/SDK/keystore are absent |
| Save format/migration documented | PASS | `docs/SAVE_FORMAT.md`, `test_save_system.gd` v0→v1 fixture, soak 12/12 save/load |
| Known issues published | PASS | `docs/KNOWN_ISSUES.md` |
| Release notes prepared | DRAFT | `docs/RELEASE_NOTES_DRAFT.md` — clearly unpublished, no final-release claims |
| Acceptance traceability | PASS | `python3 tools/validate_traceability.py` → `rows=29 expected=29 refs_checked=181 errors=0` (`planned=0 in progress=24 passed=5 failed=0 deferred=0`) |

## 3. License and dependency audit

| Item | Status | Evidence |
| --- | --- | --- |
| Project license | PASS | `LICENSE` is MIT |
| Asset registry covers every manifest entry | PASS | `docs/ASSET_LICENSES.md` + `game/assets/art_manifest.json` (464 entries: 462 placeholder + 2 final OFL fonts) |
| Every asset has provenance | PASS | Manifest requires `status`, `license`, `author`, `source_proof`; validator enforces it |
| Third-party fonts licensed and hashed | PASS | Silkscreen + Sarabun under SIL OFL 1.1 with committed license text; SHA-256 re-verified by `tools/validate_release.py` |
| Third-party code dependencies | PASS | Godot Engine 4.8-stable (MIT) only; no npm/pip/game addons. `PIL` is used only by the dev-time asset generator, not shipped |
| No copied IP / reference images | PASS | Registry rules; placeholders are deterministic original project work; no external art/audio committed |
| **Placeholders resolved before release** | **BLOCKED** | **462 of 464 manifest entries are `status: "placeholder"`; AC-29 cannot pass until they are replaced with final art/audio** |

## 4. Platform artifacts (Phase 8 exit criteria)

| Item | Status | Evidence |
| --- | --- | --- |
| Linux x86_64 export | **BLOCKED** | No Godot `4.8-stable` export templates installed |
| Windows x86_64 export | **BLOCKED** | Same; no `.exe` built |
| Android APK/AAB (`arm64-v8a`, `min_sdk=26`) | **BLOCKED** | No Android export templates/SDK/signing keystore; no `.apk`/`.aab` built |
| Install/launch smoke on target platforms | **BLOCKED** | Depends on artifacts above |
| Package sizes/performance recorded | **BLOCKED** | Depends on artifacts above |
| Export presets contain no secrets | PASS | `docs/export_presets.template.cfg` has empty keystore fields and `permissions/internet=false`; real presets are gitignored |
| Signing secrets excluded from git | PASS | `.gitignore` covers `*.keystore`, `*.jks`, `*.p12`, `*.pem`, `*.key`, `keystore.properties`, `local.properties`, `.env*`, `export_presets.cfg`; validator scans tracked files |

## 5. Quality assurance evidence

| Check | Status | Result |
| --- | --- | --- |
| Full headless suite | PASS | 140 tests, 0 failed, 548,593 assertions, 29 files, exit 0 |
| Clean-checkout suite (source-only copy) | PASS | Recorded in `docs/PHASE_9_REPORT.md` §2 |
| Content/asset/localization validator | PASS | `errors=0 min_errors=0 asset_loc_errors=0`, 1.0 minimums PASSED |
| Boot smoke | PASS | `--quit-after 600`, exit 0, no `SCRIPT ERROR` |
| Benchmark (headless logic) | PASS | `tools/benchmark_phase7.gd` exit 0 (see Phase 7/8 reports) |
| Soak / long-session | PASS (logic only) | `tools/soak_phase7.gd` 216,000 ticks, 12/12 save-load, `b7_result: PASS` |
| Save rotation/recovery/migration | PASS (headless) | `test_save_system.gd`, `test_phase7_regression.gd`, soak checkpoints |
| Real display/GPU rendering | **NOT VERIFIED** | Headless environment only |
| Physical touch/mouse/controller | **NOT VERIFIED** | Headless only |
| Audio output/loudness | **NOT VERIFIED** | Headless only |
| Thai typography/glyph shaping | **NOT VERIFIED** | Project-drafted Thai awaits native review |
| Android lifecycle/thermal/battery | **NOT VERIFIED** | No device run |
| Live combat/enemies/bosses/NPC/crops/fishing/chests | **NOT IMPLEMENTED / NOT WIRED** | See `docs/KNOWN_ISSUES.md` |
| CI | **PENDING** | Local-only; no GitHub Actions workflow runs the suite |

## 6. Repository and security hygiene

| Item | Status | Evidence |
| --- | --- | --- |
| No build outputs or caches tracked | PASS | `.godot/`, `build/`, `dist/`, `*.apk`, `*.aab`, `*.pck`, `*.exe`, `*.log` ignored; validator checks tracked files |
| No secrets/keys/tokens tracked | PASS | Validator scans tracked files for private-key blocks, cloud/GitHub tokens, and non-empty keystore credentials |
| Working tree clean before release | PENDING (check at cut) | Audit ran with the Phase 9 changes uncommitted; `git status --short` must be clean on the release commit |
| Reproducible source archive | PENDING (no release commit/archive yet) | Clean source-only copy passed the full suite (140/548,593/29; `docs/PHASE_9_REPORT.md` §2); a tagged release archive + documented invocation is verified at cut time |

## 7. GitHub release preparation (not executed)

Do **not** run these until every blocker above is cleared and the user approves:

1. Confirm `git status --short` is clean and the full suite/validators pass on the release commit.
2. Bump `config/version`, `SaveSchema.GAME_VERSION`, export template `version/name`, and version-pinned tests to `1.0.0`; move `[Unreleased]` to `[1.0.0] - YYYY-MM-DD`; update status/docs.
3. Build and verify PC/Android artifacts with `tools/export_{pc,android}.sh` on a machine with templates/SDK/keystore.
4. Create an annotated tag: `git tag -a v1.0.0 -m "1.0.0"` and push it.
5. Create the GitHub release from `docs/RELEASE_NOTES_DRAFT.md` (renamed to release notes), attaching verified artifacts and checksums.
6. Open a new `[Unreleased]` changelog section.
7. Record the published artifact checksums and package sizes in the release report.

## 8. Release decision

- **Ready for release:** NO.
- **Blocking reasons:** 462 placeholder assets; no PC/Android artifacts; no device/display/audio/Thai verification; remaining live-gameplay wiring; no CI.
- **Next action:** continue Phase 9 follow-up work only when the user approves a scope that can clear these blockers (asset replacement, export environment, device playtest). Do not publish a release without explicit approval.
