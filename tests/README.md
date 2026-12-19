# tests/ — Headless Test Runner (Phase 8)

Engine-native headless GDScript tests (ADR-0007, `docs/TEST_PLAN.md`). No third-party test addon.

## Run

From the repository root (normal desktop checkout with Godot `4.8-stable` in `PATH`):

```sh
godot --headless --path game --import                              # once per checkout
godot --headless --path game --script ../tests/run_tests.gd        # exit 0 = pass, 1 = fail
godot --headless --path game --script ../tests/run_tests.gd -- --dir=tests/unit --filter=motor
godot --headless --path game --script ../tests/run_tests.gd -- --dir=tests/selfcheck  # must exit 1
```

On this Android device use the glibc-loader command and class-cache note in
`docs/PHASE_2_REPORT.md`. `--dir` and `--filter` are optional; the default directory is
`tests/unit`.

## Layout

| Path | Purpose |
| --- | --- |
| `run_tests.gd` | Runner: discovers `test_*.gd` in `tests/unit`, compiles/executes `test_*` methods, reports passed/failed/assertions/files, exits 1 on assertion/compile failure (GDScript runtime errors are not interceptable; tests assert state) |
| `unit/test_chunk_data.gd` | ChunkData defaults, bounds, tile/wall/liquid storage, dirty flag |
| `unit/test_world_state.gd` | Chunk coordinates, load/bounds semantics, solidity, rect collision, edit validation, signals |
| `unit/test_input_router.gd` | Input action map presence, pure intent mapping, clamps, hotbar selection, live poll defaults |
| `unit/test_player_motor.gd` | Landing/walking/friction, wall collision, axis-separated sliding, jump apex, variable jump, coyote, buffer |
| `unit/test_content_db.gd` | Project `.tres` data loads, TileDef/ItemDef validation rules, omitted-required-field sentinel tests, duplicate/invalid/missing-key fixture errors |
| `unit/test_settings_store.gd` | Defaults, commit/signal behavior, round-trip save/load, overwrite/failed-save safety, interrupted-swap `.bak` recovery, corrupt/out-of-range fallback, int→float coercion, NaN/infinite rejection |
| `unit/test_project_config.gd` | Project settings, autoload config, placeholder image load, chunk renderer setup (no per-tile nodes), camera offset |
| `unit/test_stable_hash.gd` | Deterministic SHA-256 fixtures, seed stream independence, 31-bit mix, 1D/2D value noise bounds |
| `unit/test_terrain_generator.gd` | Standard/Large dimensions, determinism across seeds/versions, biome regions, depth bands, unbreakable borders, caves & bounded liquids |
| `unit/test_chunk_streamer.gd` | Load 3 / unload 5 hysteresis, budget, order independence, unloaded solidity, dirty pending memory, revert-to-pristine, chunk boundaries |
| `unit/test_interaction_service.gd` | 4-tile reach, `required_tool`/`required_tier` gating, unbreakable guard, deterministic drops, placement occupancy & signal emission |
| `unit/test_chunk_codec.gd` | `USAC` zstd round-trip, palette order independence, writer `PALETTE_OVERFLOW`, decode corruption matrix & UTF-8 checks |
| `unit/test_save_system.gd` | World+streamer+interaction save/load round-trip, slot/mode isolation, rotation/recovery, corruption matrix, v0→v1 migration, reentrant queue/load block |
| `fixtures/saves/legacy_v0/` | Synthetic v0 save fixture (`save_version = 0`) for migration testing |
| `fixtures/saves/corrupt_bad_magic/` | Synthetic v1 save fixture with bad chunk magic bytes (`BSAC`) |
| `fixtures/content/duplicate/` | Duplicate tile ID fixture (expected 1 error) |
| `fixtures/content/invalid/` | Invalid tile + item fixture (expected 2 errors) |
| `fixtures/content/missing_keys/` | Tile + item omitting required fields (expected 2 errors) |
| `unit/test_phase6_core.gd` | `SettingsStore` defaults/sanitization/ranges/enums/resolution/bindings/touch layout/persistence/reset-prefix, `App` quality tiers and live setting propagation, `LocalizationService` EN/TH parity/fallback/placeholders/literal-`%` formatting, asset manifest + data/UI/caption key validation (including missing-manifest localization and final-only-font rejection) |
| `unit/test_phase6_input_layout.gd` | 24 actions, physical keyboard/mouse/controller defaults, validated rebind capture/conflict/reset/persist, hold/toggle + aim modes, hotbar cycle deltas, device merge/glyphs/prompts, touch edge contacts, `TouchLayout` safe areas/48 px targets/handedness/custom-position overlap rollback, `UiLayout` HUD non-overlap |
| `unit/test_phase6_audio_presentation.gd` | `AudioDirector` buses/SFX pool/stealing/crossfade/ambience/pause/caption dedupe + TTL refresh; `PresentationDirector` quality budgets, hard particle cap incl. critical eviction/rejection, weather multiplier, tint, shake/damage-number/flash/vibration/animation policy |
| `unit/test_phase6_ui_session.gd` | Headless `GameUI` + `GameSession` flow: main menu→slots→world setup→hints→HUD→inventory/crafting/chest/equipment/unequip errors→trade/NPC recruitment guard/per-unit sell display→quest map→pause/save/save-quit/delete/recovery→death→settings tabs/live apply/EN↔TH/rebind/reset/touch overlay/live session input polling/responsive scales |
| `unit/test_phase7_regression.gd` | Phase 7 consolidated regression/integration suite: one-way platforms/drop-through/swimming/creative flight/`move_y` input/camera math, wall mine/place/gating/drops/creative/torch/station/alchemy/chunk save-reload, hazards/lava death/respawn/Weakened 60 s, save rotation/recovery stress matrix, time/weather/dawn fan-out/NPC/fishing/trade |
| `unit/test_phase8_platform.gd` | Phase 8 platform support suite: pause/focus-out/resume/close lifecycle save deduplication (incl. `audio/pause_on_background=false`), Android `WM_GO_BACK_REQUEST` navigation, platform quality-tier matrix, 7 aspect/cutout safe-area layout profiles, and export/signing `.gitignore` + template hygiene |
| `unit/test_world_runtime.gd` | Live `WorldRuntime`/`GameSession` wiring: safe spawn grounding, real tile mine/place with inventory/drops, tile/wall place+mine and marker persistence round-trip, cooldown enforcement, saved-position restore with `play_time_sec == 0`, dirty chunk persistence across save/load, save clearing dirty flags, teardown clearing runtime/session refs, unloaded-dirty chunk override restore, wall place/hammer mine, Chebyshev aim-reach parity, `App`/`TestMap` emulated-mouse filtering, `TouchLayout` + per-finger touch aiming, active-runtime menu cleanup, direct `TestMap` `world_loaded`/`world_closed` lifecycle wiring |
| `selfcheck/test_intentional_failure.gd` | Deliberately failing test proving the runner exits non-zero (not run by default) |

Current suite: **140 tests / 548,593 assertions across 29 files** pass headlessly (exit 0). Phase 6–8 UI/regression/platform
and live-world runtime tests run in headless mode; **no display rendering, physical input/audio
output, thermal/battery, live combat/NPC/crop/fishing/chest runtime, or real exported device install is tested**. The main-scene boot smoke is a separate command documented in
`docs/PHASE_8_REPORT.md`; never claim test coverage that does not exist. GDScript runtime errors do not
fail the runner by themselves, so grep logs for `SCRIPT ERROR` after runs.
