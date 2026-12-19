# Phase 8 Report — Platform Support

**Date:** 2026-12-19
**Phase status:** PARTIAL / HEADLESS SCOPE COMPLETE + POST-PHASE 8 LIVE-WORLD CONTINUATION — **PC/Android binary exports and physical device tests remain BLOCKED** (missing Godot `4.8-stable` export templates, Android SDK, and signing keystore); Phase 8 independent review `APPROVE`, continuation independent review `APPROVE` (Round 2), **approved by user `(ok)` (2026-12-19)**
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

> **Later-tree note (post-Phase 8 continuation §7 and Phase 9 audit):** the trees after `802bed3` pass **140 tests / 548,593 assertions / 29 files**; `validate_content.gd` passes and `validate_traceability.py` reports `rows=29 expected=29 refs_checked=181 errors=0` (`planned=0 in progress=24 passed=5`, after AC-25 moved to passed in Phase 9). The rows above record the Phase 8 commit `802bed3` evidence; see §7 and `docs/PHASE_9_REPORT.md` for later evidence and current counts.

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
4. **Live `WorldRuntime` gap carried from Phase 7:** at the Phase 8 commit, `GameSession.build_snapshot()` still saved `chunks: {}` and `_apply_loaded()` set `world = null` (so background save persisted session/player/world-metadata state, not live chunk edits). **Addressed for headless terrain/editing scope in §7; live combat/NPC/crop/fishing/chest wiring and display/device verification remain open.**
5. **No active CI export workflow:** `.github/workflows` remains unconfigured; `tools/export_{pc,android}.sh` are ready to invoke once a runner provides templates/SDK/secrets.
6. **Package/download approval:** per workspace rules, no system packages, Godot export templates, or Android SDKs were downloaded automatically.

## 6. Files created / modified in Phase 8

- **Modified (`game/`):** `game/core/app.gd`, `game/ui/game_session.gd`.
- **Created:** `docs/export_presets.template.cfg`, `docs/PLATFORM_BUILD_GUIDE.md`, `docs/PHASE_8_PLAN.md`, `docs/PHASE_8_REPORT.md`, `tools/export_pc.sh`, `tools/export_android.sh`, `tests/unit/test_phase8_platform.gd`.
- **Updated docs:** `DEVELOPMENT_STATUS.md`, `CHANGELOG.md`, `README.md`, `docs/ROADMAP.md`, `docs/ACCEPTANCE_CRITERIA.md`, `tests/README.md`, `tools/README.md`.


## 7. Post-Phase 8 continuation — live `WorldRuntime` wiring (headless scope)

This section records the continuation work on top of Phase 8 (`802bed3`) to close the largest functional gap: a playable live world scene wired into `GameSession`/`TestMap`. The Phase 8 gate was approved by user `(ok)` on 2026-12-19; Phase 9 release preparation starts from that gate.

### 7.1 What changed

- **`game/world/world_runtime.gd` (new):** `WorldRuntime` scene node creates `WorldState` (dimensions from `TerrainGenerator.world_dimensions`), safe spawn position from `WorldStructures.plan_world`, `ChunkStreamer` (load 3/unload 5), `InteractionService`, `LiquidSimulator`, and one `ChunkRenderer` per loaded chunk with procedural tile/wall/liquid palette. Handles tile/wall place+mine from the selected hotbar item/tool, tracks target reach with Chebyshev parity to `InteractionService.REACH_TILES` (4), steps streaming/liquids, exposes `collect_persisted_chunks()`/`notify_saved()` to `GameSession`, draws the target highlight in an overlay child above chunk renderers, enforces the `0.22 s` interaction cooldown inside `interact_at_tile()`, and tears down renderers/session references cleanly. A rolling `_last_center_chunk` prevents redundant streamer recentering. `session.loaded_from_save` (explicit flag set by load, cleared by new world/menu) selects the saved player position/focus chunk even when `play_time_sec == 0`; the housing anchor initializes only for new worlds and is reset to the loaded player tile on load (not persisted in snapshots).
- **`game/world/test_map.gd`:** reacts to `GameSession.world_loaded`/`world_closed`, hides/restores demo renderers, binds `PlayerController.world` and camera limits to the live world, steps the runtime while in-world/unpaused, updates sky tint using a valid `TerrainGenerator.biome_at(...)` biome id → `TimeWeather.get_weather(...)` weather id → `PresentationDirector.world_tint(segment, weather_id)`, and resets the sky color on world close. Screen-touch press/drag aims only from a point outside the `TouchLayout.hit_test(...)` touch controls and tracks its originating finger index so a second finger on HUD controls cannot steal or clear world aim; drag also updates the runtime target immediately. Mouse events synthesized from touch (`event.device == InputEvent.DEVICE_ID_EMULATION`, `-1`) are ignored by both `TestMap` and `App._input`; physical desktop mouse aiming remains unfiltered while the touch overlay is for touch devices.
- **`game/ui/game_session.gd`:** persists `world_size` and dirty chunk overrides (`WorldRuntime.collect_persisted_chunks()`) in snapshots (`world_width`/`world_height` are echoed for load-side use; `SaveService` derives dimensions from `world_size`); calls `WorldRuntime.notify_saved(snap.chunks)` after successful saves (clearing dirty flags); clones loaded chunks into `pending_loaded_chunks`; sets `loaded_from_save` in `_apply_loaded()` and clears it in `new_world()`/`open_main_menu()`; `open_main_menu()` calls `clear_world()` on any active runtime even without a signal listener; `GameSession.tile_for_player_position()` is the shared feet-position→body-tile helper used by load restore and `WorldRuntime`; `simulation_paused()` honors background pause.
- **`game/chunks/chunk_renderer.gd`:** added 42-entry tile palette, 4 wall colors, liquid drawing, and procedural palette mode (`setup(..., true)` for runtime; legacy atlas path retained for tests/demo).
- **Raw asset loading without editor import (Android/proot host caveat):** `game/ui/game_ui.gd` loads TTF via `FontFile.data` and PNG via `Image.load_png_from_buffer`; `game/world/test_map.gd` loads the placeholder atlas via `load_png_from_buffer`; `game/audio/audio_director.gd` loads WAV via `AudioStreamWAV.load_from_buffer` with `load_from_file` fallback; `docs/export_presets.template.cfg` includes `*.png,*.wav` in all four presets. A headless asset probe verified raw byte loading of `Sarabun-Regular.ttf` (90,220 B) with `has_char` true for Latin `A` and Thai `ก` (glyph shaping/rendering not observed; `Silkscreen-Regular.ttf` is 32,220 B and was not separately glyph-probed), WAV stream length `0.09 s`, PNG image size `(80, 16)`.
- **Small integration fixes:** `game/core/app.gd` defaults `_current_device` to touch on Android/mobile and ignores emulated mouse events in `_input()` so touch does not toggle keyboard/mouse device mode or rebuild the UI; `game/player/player_controller.gd` sets creative flight from session mode and skips movement while `session.simulation_paused()`; `tools/benchmark_phase7.gd` handles the typed `load_all()` `PackedStringArray` return; `WorldRuntime.clear_world()` clears `session.world`/`session.world_runtime` and stale start attempts; fixed save clearing persisted chunk dirty flags.

### 7.2 Verification executed (2026-12-19, current tree)

All commands used the glibc loader (`env -u LD_PRELOAD $L/lib/ld-linux-aarch64.so.1 --library-path $L/lib $G --headless --path game ...`) as documented in `docs/PHASE_2_REPORT.md`.

| Check | Command / scope | Result |
| --- | --- | --- |
| Live-world tests | `tests/run_tests.gd -- --filter=test_world_runtime` | Exit `0` — `Tests: 4 passed, 0 failed \| Assertions: 107 (0 failed) \| Files: 1` (spawn/mine/place/save/reload incl. saved position with `play_time_sec == 0`, dirty-chunk unload/reload override, wall place+hammer mine, enforced cooldown, Chebyshev aim/interaction reach parity, teardown, `App`/`TestMap` emulated-mouse filtering, touch pointer-index + `TouchLayout` filtering, active-runtime menu cleanup, direct `TestMap` `world_loaded`/`world_closed` lifecycle wiring) |
| Full headless unit/integration suite | `tests/run_tests.gd` | Exit `0` — **`Tests: 140 passed, 0 failed \| Assertions: 548593 (0 failed) \| Files: 29`**; no `SCRIPT ERROR` or leak lines (expected negative-path `ERROR:` logs from `SettingsStore`/save-failure tests only) |
| Headless `TestMap` live-wiring probe | temp `SceneTree` script on frame 1 (`test_map.tscn`) | Exit `0` — `new_world` → `active=true renderers=49 loaded=49`; player bound (`player.world == runtime.world`, `player_pos=(4360.0, 1888.0)`, `camera_limit=32768`); biome/weather = `biome.verdant_woods` / `weather.clear_verdant`, sky tint equals expected `(0.42, 0.68, 0.9, 1.0)`; `open_main_menu()` → `active=false renderers=0 session_world=<null> in_world=false demo_visible=true` |
| Content/asset/localization validator | `tools/validate_content.gd` | Exit `0` — `tiles=42 walls=4 items=141 recipes=99 statuses=15 skills=18 biomes=5 weather=10 enemies=20 bosses=5 loot=25 npcs=6 quests=17 crops=4 fish_tables=4 errors=0 min_errors=0 asset_loc_errors=0`; `1.0 content minimums: PASSED` |
| Traceability validator | `python3 tools/validate_traceability.py` | Exit `0` — `rows=29 expected=29 refs_checked=174 errors=0`; `statuses: planned=1 in progress=24 passed=4 failed=0 deferred=0` |
| Phase 7 benchmark rerun | `tools/benchmark_phase7.gd` | Exit `0` — `content_load errors=0 total_ms=183.25`; B1 tick `avg=0.582 ms p95=3.777 max=16.780`; B2 tick `avg=2.190 ms`, chunk generate `avg=7.301 ms`; B3 `avg=0.747 ms`; B4 `staged_save_ok=true staged_save_ms=31.87`, tile op `avg=28.90 µs`, wall place `avg=26.36 µs`, wall mine `avg=20.28 µs`, liquid conserved; B5 `save_ok=true load_ok=true loaded_chunks=500 save_ms=3762.52 load_ms=1128.32`; B6 all 5 bosses defeated; B8 `init_to_menu_ms=3547.82 menu_to_loaded_save_ms=6.65 streamed_initial_chunks=49 chunk_stream_ms=207.12`; static mem delta `+7,115,776 B` |
| Phase 7 soak rerun | `tools/soak_phase7.gd` | Exit `0` — `b7_result: PASS`; 216,000 ticks (60 sim min) in `12.50 s`; `days_final=4`, `edits=3600`, `saves_ok=12 saves_fail=0 loads_ok=12 loads_fail=0`; `delta_mid_to_end=-12,276 B`; nodes `0→0`, orphans `8→8` (`orphans_delta=0`) |
| Boot smoke | `--headless --path game --fixed-fps 60 --quit-after 600` | Exit `0`; no `SCRIPT ERROR` lines |
| Hygiene | `git diff --check` | Exit `0` (whitespace clean); reviewer also verified `git status` and no logs/secrets/junk added (§7.4) |

Headless-only caveat: benchmark/soak logic timings are not GPU/display FPS, audio output, thermal, or battery evidence; `TestMap`'s `_draw()` paths were compiled/exercised only as headless logic (Godot dummy renderer), so no pixel output, tile visual quality, or target highlight appearance has been inspected.

### 7.3 Known limitations / unverified in continuation

- No real display/GPU rendering, touch/mouse hardware input, audio output, Android lifecycle/thermal/battery check, or PC/Android export was run (exports remain blocked per §5). Touch/mouse input logic (TouchLayout filtering, touch-index tracking, emulated-mouse rejection) is covered by headless tests only.
- The live runtime covers terrain streaming, player world/camera binding, tile/wall mining+placement, water/liquid stepping, and chunk-edit persistence. **Not yet wired:** live combat/projectiles/enemies/bosses/hazards, NPC schedules/trade, crops/fishing, chest loot seeding/persistence, creative item-spawn palette UI, structure/cabin chest interactions, and worker-thread chunk generation.
- Procedural tile/wall/liquid rectangles are placeholder visuals, not final art; no visual review or performance profiling of real chunk rendering occurred.
- `ChunkRenderer` target highlight uses a `z_index=5` child overlay; its visual ordering is inferred from scene-tree/z-order, not observed on a display.

### 7.4 Independent review

Independent read-only reviewer reviewed the uncommitted continuation tree vs `802bed3` (including untracked `game/world/world_runtime.gd` and `tests/unit/test_world_runtime.gd`) without modifying files.

- **Round 1 — CHANGES REQUIRED:**
  - `[HIGH]` Touch-synthesized mouse events (`device == InputEvent.DEVICE_ID_EMULATION`) switched `App` device tracking to keyboard/mouse (rebuilding `GameUI` per touch event) and started unfiltered `TestMap` mouse aim over HUD buttons. Fixed by ignoring emulated mouse events in `App._input()` and `TestMap._unhandled_input()`; physical desktop mouse remains supported.
  - `[MEDIUM]` Docs overclaimed mouse aim was filtered through `TouchLayout`; fixed wording to match exact touch-filtered/physical-mouse behavior.
  - `[MEDIUM]` No committed tests for `App._input`/`TestMap._unhandled_input`; added headless tests for emulated-mouse rejection, `TouchLayout` button hits, per-finger touch tracking, drag/release, active-runtime menu cleanup, and direct `TestMap` `world_loaded`/`world_closed` lifecycle wiring.
  - `[LOW]` Housing-anchor wording corrected (loading resets anchor to player tile; not persisted); `_last_center_chunk` attributed to `WorldRuntime`; font probe sizes clarified (Sarabun 90,220 B probed; Silkscreen 32,220 B); `tests/README.md` wording corrected; `TestMap` world pointer keyed by touch index; `WorldRuntime.interact_at_tile()` enforces the `0.22 s` cooldown itself; sky color resets on world close; saved-position restore uses explicit `session.loaded_from_save` (not `play_time_sec > 0`); `open_main_menu()` clears an active runtime even without a listener; shared `GameSession.tile_for_player_position()` aligns load/runtime player tile.
- **Round 2 — APPROVE:** no blocking findings; reviewer verified every Round 1 item is fixed in code, docs counts/claims are consistent, read-only hygiene is clean (`git diff --check`, `git status -uall`, traceability exit 0, no logs/secrets/junk), and test assertions match the actual test suite (4 tests / 107 assertions in `test_world_runtime.gd`; 140 / 548,593 / 29 files overall). Non-blocking low-severity notes left for follow-up/device playtest: queued-save `notify_saved` guard, new-world `player_tile` assigned before first `step`, `is_instance_valid` on externally freed runtime, fixed 2-chunk/frame streaming budget and preload cost, per-edit full HUD refresh cost, and drag-over-HUD behavior. Reviewer did not rerun the full Godot suite (Lead ran it after final code changes).
