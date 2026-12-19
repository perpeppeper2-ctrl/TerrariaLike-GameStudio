# Phase 9 Implementation Plan — Release Preparation

**Status:** IN PROGRESS (headless audit scope) — release is **BLOCKED** by 462 placeholder assets, missing PC/Android export artifacts, and unverified device/display/audio/Thai-typography checks. Phase 8 was approved by user `(ok)` on 2026-12-19.

## Objectives

Prepare, audit, and document everything needed to publish a 1.0 release **without publishing one**, per `docs/ROADMAP.md` §Phase 9, `docs/WORKFLOW.md` §8, `docs/ACCEPTANCE_CRITERIA.md` (`AC-25`, `AC-27`, `AC-29`), and ADR-0006:

- Versioning and changelog policy that stays honest before 1.0 (no tag/release without approval).
- Release checklist with every blocker and evidence link.
- License/dependency audit: original/OFL assets, MIT project code, no secrets or signing material in git.
- Consolidated known-issues list (release blockers, technical risks, verification gaps).
- Reproducible clean-checkout verification of the headless suite.
- Draft GitHub release notes that are clearly unpublished and do not present placeholders as final.

## Tasks

| ID | Task | Depends on | Deliverable / acceptance |
| --- | --- | --- | --- |
| P9-01 | Release audit tool | — | `tools/validate_release.py` checks version/manifest/license/font hashes/export template/secret hygiene and reports `release_status: BLOCKED` honestly; exit 0 when consistent, 1 on audit errors |
| P9-02 | Release checklist | P9-01 | `docs/RELEASE_CHECKLIST.md` lists every blocker with evidence and the exact publish/tag steps that require user approval |
| P9-03 | Known issues | P9-01 | `docs/KNOWN_ISSUES.md` consolidates blockers, technical risks (including Round 2 review notes), and unverified areas with severity/status |
| P9-04 | License/dependency audit | P9-01 | `docs/ASSET_LICENSES.md` updated with the Phase 9 audit result, font SHA-256 re-verification, and dev-only dependency list; no third-party code beyond Godot |
| P9-05 | Release notes draft | P9-02 | `docs/RELEASE_NOTES_DRAFT.md` marked DRAFT/not published, describing only verified scope and limitations |
| P9-06 | Clean-checkout QA | — | Full headless suite, content validator, traceability, boot smoke, benchmark/soak rerun; clean-copy suite run recorded (with the documented device class-cache workaround) |
| P9-07 | Status/report | P9-01…P9-06 | `docs/PHASE_9_REPORT.md`, `DEVELOPMENT_STATUS.md`, `CHANGELOG.md`, `README.md`, `docs/ROADMAP.md`, `docs/ACCEPTANCE_CRITERIA.md`, `tools/README.md` updated; gate request issued in Thai |

## Out of scope (blocked or requires approval)

- Building `.exe`/`.x86_64`/`.apk`/`.aab` (missing Godot `4.8-stable` export templates, Android SDK, signing keystore).
- Publishing a git tag, GitHub release, or store listing (requires user approval and real artifacts).
- Replacing the 462 placeholder assets, native Thai review, or real-device display/input/audio/thermal testing.
- Wiring remaining live gameplay (combat/enemies/bosses, NPC schedules, crops/fishing, chest seeding, creative palette, worker-thread chunk generation).

## Exit criteria

Release checklist complete and consistent with the validator; every release blocker explicitly recorded as blocked (not passed); clean-checkout headless suite and validators pass; no secrets or artifacts in git; report and gate request delivered. **A release is not published in this phase.**
