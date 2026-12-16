# tests/ — Headless Test Runner (Phase 3)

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
| `selfcheck/test_intentional_failure.gd` | Deliberately failing test proving the runner exits non-zero (not run by default) |

Tests are deterministic pure-logic checks; no display, audio, or network is required. The main-scene
boot smoke is a separate command documented in `docs/PHASE_2_REPORT.md`. Never claim test coverage
that does not exist.
