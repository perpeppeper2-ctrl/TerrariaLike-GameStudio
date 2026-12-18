# Phase 8 Report — Platform Support

**Date:** 2026-12-19
**Phase status:** PARTIAL / HEADLESS SCOPE COMPLETE — **PC/Android binary exports and physical device tests remain BLOCKED** (missing Godot `4.8-stable` export templates, Android SDK, and signing keystore); independent review `APPROVE`, pending user gate `(ok)`
**Scope executed:** Android/desktop lifecycle save-on-background/resume/close deduplication, Android system back-request navigation (`NOTIFICATION_WM_GO_BACK_REQUEST`), multi-aspect/cutout safe-area verification across 7 profiles, secret-free export preset template, reproducible PC/Android export scripts that validate prerequisites honestly, build/export documentation, and Phase 8 headless tests. **No `.exe`, `.x86_64`, `.apk`, or `.aab` was built; no device install, real display/touch/audio test, or Android thermal/battery measurement was performed.**

## 1. Outcome summary

### 1.1 Runtime platform-support changes

- **`game/core/app.gd`**
  - Preserved the Phase 6 contract for `audio/pause_on_background` / `background_paused_changed` / `is_background_paused()`.
  - Added `background_save_requested`, `background_resumed`, `back_requested`, `close_requested` signals and `_in_background` / `is_in_background()` state.
  - Emits `background_save_requested` on every real `NOTIFICATION_APPLICATION_PAUSED` / `NOTIFICATION_APPLICATION_FOCUS_OUT` transition (`false → true`), even when `audio/pause_on_background` is `false`.
  - Emits `background_resumed` when returning from background (`NOTIFICATION_APPLICATION_RESUMED` / `NOTIFICATION_APPLICATION_FOCUS_IN`).
  - Emits `back_requested` on `NOTIFICATION_WM_GO_BACK_REQUEST` and `close_requested` on `NOTIFICATION_WM_CLOSE_REQUEST`.
- **`game/ui/game_session.gd`**
  - Connects `app.background_save_requested`, `app.background_resumed`, `app.back_requested`, and `app.close_requested`.
  - Saves once per background cycle when `in_world` and `save_service != null` (deduplicating `FOCUS_OUT` + `APPLICATION_PAUSED` and subsequent `CLOSE_REQUEST`); skips saving on main menu; resets dedupe flag on resume, `open_main_menu()`, and `set_background_paused(false)`.
  - Exposes `background_save_count` and `last_background_save_ok` for verification.
  - Added `handle_back_request()`: ignores during `"death"` countdown, opens `"pause"` from `"hud"`/`"tutorial_hint"`, resumes `"hud"` from `"pause"`, and delegates to `back()` otherwise.

### 1.2 Export scaffolding & documentation (secret-free)

- **`docs/export_presets.template.cfg`** — secret-free template for Godot `4.8-stable` (`Linux x86_64`, `Windows x86_64`, `Android arm64-v8a APK`, and `Android arm64-v8a AAB` with `min_sdk=26`, `permissions/internet=false`, `permissions/access_network_state=false`, empty keystore fields). `game/export_presets.cfg` remains gitignored.
- **`tools/export_pc.sh`** & **`tools/export_android.sh`** — validate Godot binary, export templates, Android SDK, `game/export_presets.cfg`, and env-var signing credentials before exporting; exit non-zero (`BLOCKED: ...`) when prerequisites are absent. Never fake artifacts or embed secrets.
- **`docs/PLATFORM_BUILD_GUIDE.md`** — prerequisites, preset setup, env-var signing instructions, exact verified host toolchain status, and pre-distribution security checklist.
- **`docs/PHASE_8_PLAN.md`** — Phase 8 task breakdown (P8-01…P8-07).

### 1.3 New headless test suite

- **`tests/unit/test_phase8_platform.gd`** (5 tests / 93 assertions):
  1. `test_lifecycle_background_save_and_resume`: menu background does not save; `FOCUS_OUT` + `PAUSED` saves once and freezes `tick()`; resume does not double-save; `audio/pause_on_background=false` keeps audio/sim contract yet still runs protective save and resets cleanly for a second background cycle; `WM_CLOSE_REQUEST` deduplicates; persisted save loads cleanly with `play_time_sec` intact.
  2. `test_android_back_request_navigation`: HUD→pause, pause→HUD, inventory→HUD, death countdown ignores back.
  3. `test_platform_quality_tier_matrix`: desktop vs Android platform class, auto tiers across 2/4/8/16 GiB RAM, manual overrides, budget values.
  4. `test_multi_aspect_and_safe_area_layouts`: 7 profiles (`1280x720`, `1920x1080`, `2560x1080`, `1024x768` 4:3 tablet, `800x360` small Android, `2400x1080` notch, `2796x1290` high-DPI cutout) — verifies `TouchLayout.targets_ok` (≥48 px), zero touch overlaps, zero HUD overlaps, zero touch-vs-HUD overlaps, and all rects inside safe area.
  5. `test_export_security_hygiene`: verifies `.gitignore` excludes `export_presets.cfg`, `*.keystore`, `*.jks`, `*.apk`, `*.aab`, `*.exe`, `*.pck`, `keystore.properties`; verifies template has empty keystore path/password, `permissions/internet=false`, `arm64-v8a=true`, and `min_sdk="26"`.

## 2. Verification executed

All commands executed on 2026-12-19 on Android 16 userspace (aarch64, 8 cores, ~11 GiB RAM) with Godot `4.8-stable` Linux arm64 headless (`env -u LD_PRELOAD` + glibc loader):

| Check | Command | Result |
| --- | --- | --- |
| Phase 8 platform tests | `tests/run_tests.gd -- --filter=test_phase8_platform` | Exit `0` — `Tests: 5 passed, 0 failed \| Assertions: 93 (0 failed) \| Files: 1` |
| Full headless unit/integration suite | `tests/run_tests.gd` | Exit `0` — **`Tests: 136 passed, 0 failed \| Assertions: 548486 (0 failed) \| Files: 28`** (no `SCRIPT ERROR`/leak lines) |
| Content/asset/localization validator | `tools/validate_content.gd` | Exit `0` — `errors=0 min_errors=0 asset_loc_errors=0`, `1.0 content minimums: PASSED` |
| Boot smoke | `--headless --path game --fixed-fps 60 --quit-after 600` | Exit `0` (clean after filtering host fontconfig/xdg noise) |
| Export script syntax & honest failure | `bash -n tools/export_{pc,android}.sh` + dry checks | Syntax OK; both exited `3` (`BLOCKED: Missing Godot 4.8-stable export template`) |
| Acceptance traceability | `python3 tools/validate_traceability.py` | Exit `0` — `rows=29 expected=29 refs_checked=167 errors=0` (`planned=1 in progress=24 passed=4 failed=0 deferred=0`) |

## 3. Environment toolchain audit (verified 2026-12-19)

| Component | Status |
| --- | --- |
| Godot `4.8-stable` Linux arm64 | Installed (`~/tools/godot/Godot_v4.8-stable_linux.arm64`) |
| Godot `4.8-stable` export templates | **Missing** (`~/.local/share/godot/export_templates/` is empty) |
| OpenJDK 21 / `javac` / `keytool` / `gradle` / `apksigner` / `adb` | Present in Termux `PATH` |
| Android SDK (`ANDROID_HOME`, `sdkmanager`, `zipalign`) | **Missing** |
| Release signing keystore | **Not configured** |
| Disk free on `$HOME` | ~173 GiB |

## 4. Independent code review

Independent read-only reviewer (`1c26023a-d253-4386-95bb-8efb5287c37c`) reviewed the uncommitted Phase 8 tree vs `8f1e9d0`.

- **Review round 1 — CHANGES REQUIRED (1 HIGH, 2 MEDIUM, 4 LOW, 3 NOTE):**
  - Fixed `[HIGH]`: added distinct `"Android arm64-v8a AAB"` preset (`gradle_build/use_gradle_build=true`, `gradle_build/export_format=1`) in `docs/export_presets.template.cfg`; updated `tools/export_android.sh` to validate `apk|aab` before prerequisite checks, select the matching preset, require `android_source.zip` for AAB, and verify `java` is present.
  - Fixed `[MEDIUM]`: `GameSession.handle_back_request()` now delegates `pending_save_quit` / `pending_delete_slot` cancellation to `back()` before resuming HUD from Pause (regression assertion added).
  - Fixed `[MEDIUM]`: updated stale `AC-27` count in `docs/ACCEPTANCE_CRITERIA.md` (`131` → `136 tests, 0 failed`).
  - Fixed `[LOW]`: `GameSession._on_background_save_requested()` now latches `_background_saved_this_pause` only when `save_game()` succeeds; `tools/export_pc.sh` also computes SHA-256 for the companion `.pck` when present.
  - Noted (LOW/NOTE, deferred): toggling `audio/pause_on_background=false` while backgrounded clears `_background_saved_this_pause` (allowing an extra save on close); `GameSession` autoload signal connections have no disconnect helper yet (safe while `TestMap` is the single root scene); replace placeholder `package/unique_name="com.example.terrarialikegamestudio"` before store distribution.
- **Review round 2 — APPROVE:** verified all Round 1 fixes (distinct AAB preset + `export_android.sh` arg/preset/`android_source.zip`/`java` checks, `handle_back_request()` cancelling prompts first + regression test, `AC-27` count `136`, `_background_saved_this_pause` latching only on save success, `export_pc.sh` `.pck` checksum, consistent `93`/`548,486` totals) and `git diff 8f1e9d0 --check` clean; no blocking findings remain. Static read-only review verified code/scripts/docs; Godot runtime tests were executed by the Lead and not re-run by the reviewer.

## 5. Blocked items, known issues, and unverified checks

1. **PC exports (`AC-23`) — BLOCKED locally:** Linux x86_64 and Windows x86_64 builds cannot be exported until Godot `4.8-stable` export templates are installed (or run on a CI/desktop host with templates).
2. **Android exports (`AC-24`) — BLOCKED locally:** `arm64-v8a` APK/AAB builds cannot be exported until Godot `4.8-stable` Android templates (`android_release.apk`, plus `android_source.zip` for AAB), Android SDK, and a signing keystore outside git are configured. Replace placeholder `package/unique_name` before store distribution.
3. **Real device/platform verification unverified:** install/launch, real display/cutout rendering, multi-touch/controller hardware, real OS pause/resume save timing, audio pause/loudness, Thai typography rendering, PC/Android FPS targets, and Android thermal/battery checks remain unverified until exports run on real hardware.
4. **Live `WorldRuntime` gap carried from Phase 7:** `GameSession.build_snapshot()` still saves `chunks: {}` and `_apply_loaded()` sets `world = null` (so background save currently persists session/player/world-metadata state, not live chunk edits yet).
5. **No active CI export workflow:** `.github/workflows` remains unconfigured; `tools/export_{pc,android}.sh` are ready to invoke once a runner provides templates/SDK/secrets.
6. **Package/download approval:** per workspace rules, no system packages, Godot export templates, or Android SDKs were downloaded automatically.

## 6. Files created / modified in Phase 8

- **Modified (`game/`):** `game/core/app.gd`, `game/ui/game_session.gd`.
- **Created:** `docs/export_presets.template.cfg`, `docs/PLATFORM_BUILD_GUIDE.md`, `docs/PHASE_8_PLAN.md`, `docs/PHASE_8_REPORT.md`, `tools/export_pc.sh`, `tools/export_android.sh`, `tests/unit/test_phase8_platform.gd`.
- **Updated docs:** `DEVELOPMENT_STATUS.md`, `CHANGELOG.md`, `README.md`, `docs/ROADMAP.md`, `docs/ACCEPTANCE_CRITERIA.md`, `tests/README.md`, `tools/README.md`.
