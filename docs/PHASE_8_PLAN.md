# Phase 8 Implementation Plan — Platform Support

**Status:** PARTIAL / HEADLESS SCOPE COMPLETE — independent review `APPROVE`, approved by user `(ok)` (2026-12-19); **actual PC/Android binary exports and physical device runs are BLOCKED** in this environment because Godot `4.8-stable` export templates, Android SDK, and release signing keystore are not installed (`2026-12-19`).

## Objectives

Prepare and verify all headless-verifiable platform support requirements per `docs/ROADMAP.md` §Phase 8, `docs/TECHNICAL_SPEC.md` §2/§6/§10, `docs/TEST_PLAN.md` §3.6, and `docs/ACCEPTANCE_CRITERIA.md` (`AC-23`, `AC-24`):

- Safe Android/desktop background pause, protective save-on-background, resume reset, and close deduplication.
- Android system back button / gesture handling (`NOTIFICATION_WM_GO_BACK_REQUEST`).
- Multi-aspect-ratio and cutout/notch safe-area adaptation across desktop, ultrawide, tablet, and Android profiles.
- Secret-free export preset template and reproducible PC/Android export scripts that validate prerequisites honestly.
- Clear build/signing documentation and honest tracking of blocked export/device verification.

## Tasks

| ID | Task | Owner(s) | Depends on | Deliverable / acceptance |
| --- | --- | --- | --- | --- |
| P8-01 | Toolchain & environment audit | Build & Release | Phase 7 `(ok)` | Record exact availability: Godot `4.8-stable` Linux arm64 present, OpenJDK 21 / `gradle` / `apksigner` / `keytool` / `adb` present; export templates, Android SDK (`sdkmanager`/`zipalign`), and signing keystore absent |
| P8-02 | Lifecycle save-on-background & close handling | Gameplay + UI | P8-01 | `App` emits `background_save_requested`, `background_resumed`, `close_requested` (preserving `audio/pause_on_background` Phase 6 contract); `GameSession` saves once per background cycle when in-world and deduplicates `FOCUS_OUT` + `PAUSED` / `CLOSE_REQUEST` |
| P8-03 | Android back-request handling | UI Programmer | P8-02 | `App` emits `back_requested` on `NOTIFICATION_WM_GO_BACK_REQUEST`; `GameSession.handle_back_request()` pauses HUD, resumes pause, closes sub-screens, and ignores during death countdown |
| P8-04 | Export template, scripts & build guide | Build & Release | P8-01 | `docs/export_presets.template.cfg` (secret-free, offline Android `permissions/internet=false`, `arm64-v8a`, `min_sdk=26`), `tools/export_pc.sh`, `tools/export_android.sh`, `docs/PLATFORM_BUILD_GUIDE.md`; `game/export_presets.cfg` remains gitignored |
| P8-05 | Headless platform verification suite | QA Engineer | P8-02…P8-04 | `tests/unit/test_phase8_platform.gd` covering lifecycle save/resume/close, back navigation, platform quality-tier matrix, 7 aspect/cutout safe-area profiles, and export security hygiene; full suite + validator + traceability + boot smoke green |
| P8-06 | Export builds & device smoke *(BLOCKED locally)* | Build & Release + QA | External templates/SDK/device | Linux x86_64, Windows x86_64, Android `arm64-v8a` APK/AAB builds, SHA-256 hashes, installs, touch/safe-area/audio-pause/thermal/battery checks on real hardware (must NOT be claimed until actually executed) |
| P8-07 | Docs, review & Phase 8 report/gate | Reviewer + Lead | P8-05 | `docs/PHASE_8_REPORT.md`, doc/status updates, independent read-only review until `APPROVE`, commit/push, Thai gate report asking `(ok)` |
