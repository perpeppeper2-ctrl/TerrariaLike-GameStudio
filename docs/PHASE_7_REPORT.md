# Phase 7 Report — Quality Assurance

**Date:** 2026-12-19
**Phase status:** COMPLETE (headless-verifiable scope) — independent review `APPROVE`, pending user gate `(ok)`
**Scope executed:** targeted QA bug fixes, expanded regression/integration tests, before/after profiling optimization (`InteractionService` wall→item lookup cache), headless B1–B6 and B8 benchmarks, 60-minute fixed-tick B7 soak test with periodic staged save/load, acceptance traceability validator and `docs/ACCEPTANCE_CRITERIA.md` audit, content/asset/localization validation, boot smoke, and documentation updates. **No GPU/display rendering, FPS targets, audio playback/loudness, Thai typography visuals, physical input hardware, Android thermal/battery checks, live `WorldRuntime` scene integration, or PC/Android exports are claimed.**

## 1. Outcome summary & bug closures

### 1.1 Targeted bugs fixed in Phase 7

| ID | Issue found | Fix | Files | Verification |
| --- | --- | --- | --- | --- |
| P7-BUG-01 | Background walls had definitions/items but no mining/placement runtime path | Added `wall_id` on `InteractionResult`, wall defs/creative flag and `mine_wall`/`place_wall` in `InteractionService` with tool/tier/reach/occupancy/unbreakable/drop/creative gating | `game/world/interaction_result.gd`, `game/world/interaction_service.gd` | `test_phase7_regression.gd` (wall suite) + `tools/benchmark_phase7.gd` (B4) |
| P7-BUG-02 | `InteractionService` scanned all item definitions linearly when resolving a wall's placeable item | Built cached wall→item map once when configuring wall/item defs | `game/world/interaction_service.gd` | Before/after measurement in §3.2 (`121.00 µs` linear avg → `0.87 µs` cached avg) |
| P7-BUG-03 | One-way platform landing/drop-through, swimming, and creative flight were missing from player motor/input | Added `tile_platforms()` (`ContentDB`), platform registry & `rect_has_liquid()` (`WorldState`), `swim_speed`/`swim_gravity_scale`/`platform_drop_time` (`MovementConfig` + `.tres`), `move_y` field (`InputIntent`, `InputRouter` keyboard S/DOWN + joypad Y + touch), one-way platform/swim/flight logic (`PlayerMotor`), `creative_flight` flag (`PlayerController`), platform registration (`test_map.gd`) | `game/core/content_db.gd`, `game/world/world_state.gd`, `game/world/test_map.gd`, `game/player/movement_config.gd`, `game/data/movement/movement_config.tres`, `game/player/input/input_intent.gd`, `game/player/input/input_router.gd`, `game/player/player_motor.gd`, `game/player/player_controller.gd` | `test_phase7_regression.gd` (movement/input/camera suite) |
| P7-BUG-04 | Respawning in `GameSession` did not apply the 60 s `status.weakened` penalty or tick active status expiry | Respawn applies `status.weakened` (60 s from `ContentDB`); `GameSession.tick()` invokes `_tick_statuses(delta)` | `game/ui/game_session.gd` | `test_phase7_regression.gd` (death/respawn/Weakened suite) |

Note: the 24-action `project.godot` input map and 1,116-key EN/TH localization catalogs were intentionally left unchanged (`move_y` is an `InputIntent` field, not a new action).

### 1.2 New QA tooling & tests

- `tests/unit/test_phase7_regression.gd` — 5 consolidated regression/integration tests covering:
  1. One-way platforms, drop-through, jump-through landing, swimming caps/up/down, creative flight/hover/descent, `move_y` input/touch routing, camera follow math.
  2. Wall mining/placement, tool/tier/reach/occupancy/unbreakable/drops/creative gating, torch light emission, workbench station proximity, alchemy table crafting, wall/tile chunk save+reload.
  3. Hazards (`Chilled`/campfire/clear), lava death→death screen, save preserved, items retained, 3 s respawn, `Weakened` 60 s saved/ticks/expires, creative death refusal/kit.
  4. Save rotation/recovery stress matrix (corrupt staging ignored, mode mismatch, corrupt backup/manifest/chunk, restore backup2, all-corrupt clean fail, invalid snapshot preserves existing slot).
  5. Time/weather 20-min cycle, weather warnings, dawn fan-out (crop advance, NPC restock, notice rotation), NPC schedule, fishing valid/Cinder refusal, trade sell price.
- `tools/benchmark_phase7.gd` — headless logic/state benchmark suite approximating `docs/TEST_PLAN.md` §3.5 B1–B6 and B8 (plus before/after wall→item lookup measurement). Reads `.git/HEAD` directly (no `OS.execute` pipe errors in Android sandbox).
- `tools/soak_phase7.gd` — 60-minute fixed-tick (60 Hz, 216,000 ticks) headless soak test (B7) with chunk streaming, reversible wall edits, bounded liquid stepping, dawn fan-out, NPC/enemy/hazard/presentation/audio ticking, and 12 periodic staged save/load checkpoints.
- `tools/validate_traceability.py` — validates `docs/ACCEPTANCE_CRITERIA.md` rows (`AC-01`..`AC-29`), statuses, and backticked doc/ADR/tool/test references (including short `docs/` names and brace-expanded test filenames).
- Removed temporary scratch script `tools/_tmp_wall_bench.gd`.

## 2. Verification executed

All Godot commands were run on 2026-12-19 from `/data/user/0/ai.antigem/files/home/projects/TerrariaLike-GameStudio` with Godot `4.8-stable` Linux arm64 headless through the glibc loader (`env -u LD_PRELOAD` required in this AntiGem shell):

```sh
L=/data/data/ai.antigem/files/usr/glibc
G=/data/user/0/ai.antigem/files/home/tools/godot/Godot_v4.8-stable_linux.arm64
```

| Check | Command (after `env -u LD_PRELOAD` + loader/binary) | Result |
| --- | --- | --- |
| Full headless unit/integration suite | `--headless --path game --script ../tests/run_tests.gd` | Exit `0` — `Tests: 131 passed, 0 failed \| Assertions: 548393 (0 failed) \| Files: 27`; no `SCRIPT ERROR` or leak lines (only expected negative-path `ERROR:` logs from `SettingsStore`/save-failure tests) |
| Content + asset/localization validator | `--headless --path game --script ../tools/validate_content.gd` | Exit `0` — `tiles=42 walls=4 items=141 recipes=99 statuses=15 skills=18 biomes=5 weather=10 enemies=20 bosses=5 loot=25 npcs=6 quests=17 crops=4 fish_tables=4 errors=0 min_errors=0 asset_loc_errors=0`; `1.0 content minimums: PASSED` |
| Acceptance traceability validator | `python3 tools/validate_traceability.py` | Exit `0` — `rows=29 expected=29 refs_checked=159 errors=0`; `statuses: planned=3 in progress=22 passed=4 failed=0 deferred=0` |
| Phase 7 headless benchmark (B1–B6, B8) | `--headless --path game --script ../tools/benchmark_phase7.gd` | Exit `0` — runtime ~25 s; results in §3.1–3.2 |
| Phase 7 headless soak (B7, 60 sim min) | `--headless --path game --script ../tools/soak_phase7.gd` | Exit `0` — `b7_result: PASS` in 13.09 s wall time; results in §3.3 |
| Boot smoke | `--headless --path game --fixed-fps 60 --quit-after 600` | Exit `0`; no `SCRIPT ERROR`/engine error/leak lines after filtering host fontconfig/xdg noise |
| Git hygiene & secret pattern scan | `git diff --check` + `git grep` secret patterns | Exit `0`; no whitespace errors, no matching key/token patterns |

## 3. Measured headless results

**Device/environment:** Android 16 userspace (Linux, aarch64), 8 CPU cores, 11,432 MiB physical RAM; Godot `4.8-stable` (official, non-mono), `display=headless`, `build_commit=968d200` (+ uncommitted Phase 7 changes). **Headless logic/state timings only — no GPU/display FPS, audio output, thermal throttling, or battery measurements.**

### 3.1 Benchmarks B1–B6 & B8 (`tools/benchmark_phase7.gd`)

| Benchmark | Key measurements |
| --- | --- |
| Content load | `errors=0`, `total_ms=152.49` |
| **B1** surface exploration (4 biomes, 960 frames, 45 active chunks, weather + presentation + HUD layout) | tick `avg=0.578 ms`, `p95=3.935 ms`, `min=0.067 ms`, `max=14.530 ms` (`avg_logic_tps=1729.2`); `max_particles=4 / 400`; mem delta `+3,520,396 B` |
| **B2** underground / Hollow Deep (16 sites, 2,400 frames, 45 active chunks, liquid pocket + hazards + presentation) | tick `avg=2.196 ms`, `p95=14.575 ms`, `min=0.064 ms`, `max=27.444 ms` (`avg_logic_tps=455.4`); `chunk_generate_ms` (16 samples): `avg=7.536`, `p95=9.821`, `max=9.821`; `liquid_processed_cells=119`; mem delta `+6,883,856 B` |
| **B3** synthetic combat stress (100 enemies / 100 projectiles / 100 drops / particles, 1,200 frames; bypasses spawner caps) | tick `avg=0.758 ms`, `p95=1.582 ms`, `min=0.448 ms`, `max=1.797 ms` (`avg_logic_tps=1318.7`); `attacks=31,230`, `damage_applied=31,230`, `max_vfx=12`, `max_particles=48 / 400`; mem delta `+44,292 B` |
| **B4** mass edits + liquid boundary + staged save (500 tile mine/place pairs, 500 wall place, 500 wall mine, 4 dirty chunks) | `tile_op` (per single mine or place op) `avg=29.82 µs` (`p95=31.50`, `max=74.00`); `wall_place` `avg=26.75 µs` (`p95=28.00`, `max=84.00`); `wall_mine` `avg=20.26 µs` (`p95=21.00`, `max=73.00`); `staged_save_ok=true`, `staged_save_ms=31.95`; `liquid`: 120 steps, 960 cells, `total_ms=60.78`, `avg_ms_per_step=0.507`, `units 160→160` (`conserved=true`) |
| **B5** 500 dirty chunks save/load + session autosave | `chunk_build_ms=3071.20`, `save_ms=5311.07`, `load_ms=1479.70`, `save_ok=true`, `load_ok=true`, `loaded_chunks=500`, `edit_ok=true`; mem `before=54,337,334`, `after_build=92,246,690`, `after_save=92,255,762`, `after_load=130,177,234`, `sampled_peak_delta=75,839,900 B` (~72.3 MiB holding both built and loaded maps simultaneously); `session.tick(300s)` autosave `save_status=ok`, `ms=6.49` |
| **B6** 5 bosses (fixed-tick phases, telegraphs, add cap +2 rejection) | `aurelith`: 1,465 ticks, 3/3 phases, 12 attacks, adds 4/4 (+2 rejected), `avg=4.21 µs`; `cinderhorn_magmaw`: 1,297 ticks, 3/3, 11 attacks, adds 3/3 (+2), `avg=4.90 µs`; `rimewarden_colossus`: 1,345 ticks, 3/3, 11 attacks, adds 3/3 (+2), `avg=4.62 µs`; `sirocco`: 1,273 ticks, 2/2, 11 attacks, adds 2/2 (+2), `avg=5.34 µs`; `grovetusk`: 1,081 ticks, 2/2, 9 attacks, adds 2/2 (+2), `avg=4.45 µs`; all 5 defeated, flag set, `telegraphed=true`, `vfx_max_particles=4 / 400` |
| **B8** in-process cold boot/load (excludes engine process startup & GPU) | `init_to_menu_ms=3924.83` (includes manifest/fonts/theme/UI construction), `menu_to_loaded_save_ms=6.42`, `streamed_initial_chunks=49`, `chunk_stream_ms=204.53`, `playable_total_ms=210.95`, `save_ok=true`, `load_ok=true` |
| Process static memory | `start=52,323,746 B`, `end=59,439,062 B`, `delta=+7,115,316 B` |

### 3.2 Before/after profiling: wall→item lookup cache (`InteractionService`)

| Metric (500 lookups) | Before (linear scan over 141 `ItemDef`s) | After (cached wall→item map) |
| --- | --- | --- |
| Average | `121.00 µs` | `0.87 µs` (~139× faster) |
| p95 | `126.00 µs` | `1.00 µs` |
| Max | `227.00 µs` | `36.00 µs` |

Full `place_wall` call measured in B4 now averages `26.75 µs/call` (vs ~72–75 µs/call before caching in the initial ad-hoc probe); `mine_wall` averages `20.26 µs/call`.

### 3.3 B7 long-session soak (`tools/soak_phase7.gd`)

- **Duration:** 60 simulated minutes = **216,000 fixed ticks (60 Hz)** in **13.09 s** wall time.
- **Activity:** `days_final=4`, `dawn_events=3`, `edits=3,600`, `saves_ok=12`, `saves_fail=0`, `loads_ok=12`, `loads_fail=0`, `max_vfx=1`, `max_particles=4`.
- **Memory & node health:** `start=60,252,625 B`, `mid (30 min)=61,331,877 B`, `end (60 min)=61,319,601 B`, `peak=61,332,741 B`, **`delta_mid_to_end=-12,276 B`** (flat after warm-up; no steady-state leak observed). `nodes: 0→0`, `orphans: 8→8` (`orphans_delta=0`; the constant 8 unattached nodes are the non-tree test/director objects held for the duration of the soak).
- **Result:** `PASS`.

## 4. Independent code review

Independent read-only reviewer (`565c3a45-7a70-479a-af31-09843c9cab58`) reviewed the uncommitted Phase 7 tree vs `968d200`.

- **Review round 1 — CHANGES REQUIRED (no CRITICAL/HIGH bugs; 2 MEDIUM + 5 LOW):**
  - Fixed: stale Phase 6 lines in `DEVELOPMENT_STATUS.md` (126→131 tests, Phase 7 docs/tools, Phase 8 gate wording); renamed misleading `tile_pair` benchmark label to `tile_op` (per single op) in `tools/benchmark_phase7.gd` and this report; updated `docs/PHASE_7_PLAN.md` status line; cleared `on_platform`/`swimming`, skipped `rect_has_liquid`, and allowed `move_y < -0.1` in `PlayerMotor` creative flight; emitted `state_changed` when `GameSession._tick_statuses()` removes an expired status.
  - Noted (LOW, deferred to Phase 8 polish): `InputRouter` reads `KEY_S`/`KEY_DOWN` and `JOY_AXIS_LEFT_Y` with hardcoded `0.5` deadzone while the 24-action map is frozen; `InteractionService` creative-mode minor asymmetry (`place_tile` empty `place_item_id` check vs `place_wall`, and drops still credited in creative).
- **Review round 2 — APPROVE:** verified all Round 1 fixes (`DEVELOPMENT_STATUS.md`, `tile_op` label, `docs/PHASE_7_PLAN.md`, `PlayerMotor` creative flight, `GameSession._tick_statuses()` signal, deferred LOW notes) and `git diff 968d200 --check` clean; no blocking findings remain. Static read-only review verified code/tests/docs; Godot runtime tests/benchmarks were executed by the Lead and not re-run by the reviewer.

## 5. Known issues, limitations, and unverified checks

1. **No display/GPU/audio/input hardware verification:** all tests, benchmarks, and soak run `--headless`. Real 60 FPS desktop / 30 FPS low-tier Android frame rates, frame pacing, visual layout/contrast/UI scaling (80–150%), Thai glyph/tone-mark shaping, real multi-touch/controller hardware, and audio playback/loudness remain unverified (Phase 8).
2. **Android thermal & battery checks blocked:** no exported APK/AAB, no Android SDK/export templates, and no physical runtime session on device GPU/display. Blocked until Phase 8 exports/device runs.
3. **B5 500-chunk save/load latency:** synchronous `save_slot(4)` took `5.31 s` and `load_slot(4)` took `1.48 s` on this device (headless single-thread; no worker-thread offload yet). Real gameplay should rely on incremental dirty-chunk autosaves (`staged_save_ms=31.95 ms` for 4 dirty chunks in B4) or background save offload in future work.
4. **B8 `init_to_menu_ms=3924.83 ms`:** headless in-process initialization (loading manifest/fonts/theme/UI) took ~3.9 s on this device; worth profiling/optimizing during Phase 8 device tuning.
5. **Unintegrated live-world gaps (documented honestly, not fixed in Phase 7):**
   - `GameSession.build_snapshot()` saves `chunks: {}` and `_apply_loaded()` sets `world = null` (live `WorldRuntime` chunk/edit persistence is not wired through `GameSession`; `SaveService` supports chunks directly and is tested with chunks in B4/B5/B7/`test_save_system.gd`).
   - Chests in `GameSession` are ephemeral and not persisted through session save/load.
   - Creative Mode full item-palette UI is not built yet.
   - `status.weakened` is applied/saved/ticked/expired in `GameSession`, but its combat stat modifier is not yet applied inside session-level combat wiring (no live combat loop in `GameSession`).
6. **Placeholders & Thai review:** 462 of 464 manifest entries remain labeled placeholders and Thai strings remain project-drafted pending native review (Phase 9 / AC-25, AC-29).
7. **Acceptance criteria not yet `passed`:** `AC-23`/`AC-24` (Phase 8 PC/Android exports), `AC-25` (Phase 9 final originality/license audit & placeholder replacement), and `in progress` rows awaiting live `WorldRuntime`, display, audio, Thai review, or device evidence remain honestly marked in `docs/ACCEPTANCE_CRITERIA.md`.
8. **CI & packaging:** no active `.github/workflows` CI yet; editor `--import` remains unusable on this host; tests rely on the local gitignored `.godot/global_script_class_cache.cfg`.
9. **Minor Phase 8 polish notes (LOW):** `InputRouter` reads `KEY_S`/`KEY_DOWN` directly (bypassing rebinding) and uses a hardcoded `0.5` deadzone on `JOY_AXIS_LEFT_Y` because the 24-action input map is frozen; `InteractionService` creative mode still rejects empty `place_item_id` on `place_tile()` (unlike `place_wall()`) and credits drops on mine.

## 6. Files created / modified in Phase 7

- **Modified (`game/`):** `game/core/content_db.gd`, `game/data/movement/movement_config.tres`, `game/player/input/input_intent.gd`, `game/player/input/input_router.gd`, `game/player/movement_config.gd`, `game/player/player_controller.gd`, `game/player/player_motor.gd`, `game/ui/game_session.gd`, `game/world/interaction_result.gd`, `game/world/interaction_service.gd`, `game/world/test_map.gd`, `game/world/world_state.gd`.
- **Created:** `tests/unit/test_phase7_regression.gd`, `tools/benchmark_phase7.gd`, `tools/soak_phase7.gd`, `tools/validate_traceability.py`, `docs/PHASE_7_PLAN.md`, `docs/PHASE_7_REPORT.md`.
- **Updated docs:** `docs/ACCEPTANCE_CRITERIA.md`, `docs/ROADMAP.md`, `DEVELOPMENT_STATUS.md`, `CHANGELOG.md`, `README.md`, `tests/README.md`, `tools/README.md`.
- **Removed:** temporary scratch script `tools/_tmp_wall_bench.gd`.
