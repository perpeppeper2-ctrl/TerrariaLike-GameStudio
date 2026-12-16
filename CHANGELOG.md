# Changelog

All notable changes to this project are documented here. Format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses semantic versioning once versioned releases exist.

## [Unreleased]

### Added

- Phase 0 project bootstrap: MIT license, contributor guide, agent rules, OpenCode agent/skill/command definitions, initial design/architecture/technical/roadmap/workflow/standards documentation, issue and PR templates, and ADR-0001 (engine selection).
- Phase 1 design and architecture set (documentation only, nothing implemented):
  - Scope and design: `docs/GDD.md`, `docs/WORLD_DESIGN.md`, `docs/ACCEPTANCE_CRITERIA.md`.
  - Technical design: `docs/ARCHITECTURE.md`, `docs/DATA_SCHEMAS.md`, `docs/SAVE_FORMAT.md`, `docs/TECHNICAL_SPEC.md`.
  - Presentation/quality plans: `docs/UI_UX_SPEC.md`, `docs/ART_PRODUCTION_PLAN.md`, `docs/AUDIO_VFX_PLAN.md`, `docs/TEST_PLAN.md`.
  - Decisions: ADR-0002 (typed GDScript runtime), ADR-0003 (`.tres` content data), ADR-0004 (save format/recovery), ADR-0005 (input intent abstraction), ADR-0006 (offline single-player 1.0 scope/multiplayer deferral), ADR-0007 (engine-native headless test runner); ADR-0001 updated to accepted after Phase 0 approval.
  - Phase gate: `docs/PHASE_1_REPORT.md`, `docs/PHASE_2_PLAN.md`, status/roadmap/README updates.
- Phase 2 core foundation (runtime code and tests, headless verification only):
  - Godot `4.8-stable` Linux arm64 release archive downloaded, archive SHA-512 verified against `SHA512-SUMS.txt`, extracted binary run headless through the glibc loader (editor import/GUI rendering unverified on this device; binary hash in report).
  - `game/` project skeleton: `project.godot` (640×360 `canvas_items`/`expand`, nearest filter, 60 Hz physics, input actions); `SettingsStore`, `ContentDB`, `GameEvents` autoloads; `TileDef`/`ItemDef` partial resources; `ChunkData`, `ChunkRenderer`; `WorldState`/`EditResult`; `InputIntent`/`InputRouter`; `MovementConfig`, `PlayerMotor`, `PlayerController`, `CameraFollow`; test map scene; 4 tile + 2 item `.tres` files; `PLACEHOLDER_tileset.png`.
  - Engine-native headless test runner `tests/run_tests.gd` with 7 unit test files, duplicate/invalid/missing-required-field content fixtures, and an intentional-failure selfcheck; 34 tests / 468 assertions passing; failing selfcheck exits 1.
  - Tools `tools/validate_content.gd` (Phase 2 subset validation) and `tools/benchmark_baseline.gd` (headless logic baseline).
  - `docs/PHASE_2_REPORT.md` records commands, results, baseline numbers, limitations, and gate request.

- Phase 3 world systems (pure systems, headless verification only):
  - Deterministic hashing & generation: `game/core/stable_hash.gd` (`StableHash` SHA-256 helpers, seed derivation, 31-bit mix, 1D/2D value noise) and `game/terrain/terrain_generator.gd` (`TerrainGenerator` for Standard 2048×512 and Large 4096×768 worlds, 4 surface biomes, depth bands, caves, bounded water/lava pockets, unbreakable boundaries).
  - Chunk streaming & interaction: `game/chunks/chunk_streamer.gd` (`ChunkStreamer` load radius 3 / unload radius 5 hysteresis, pending dirty memory without disk writes), `ChunkData` liquid levels + `clone()`/`equals_content()`, `WorldState` chunk setters/liquid level, `InteractionService`/`InteractionResult` (4-tile reach, `required_tool`/`required_tier` gating, unbreakable guard, deterministic drops into temporary `collected_items`, placement).
  - Save system (`game/save_system/*`, `SaveService` autoload registered in `game/project.godot` v0.3.0): `SaveError`, `SaveResult`, `LoadResult`, `SlotInfo`, `ChunkCodec` (`USAC` zstd dirty-chunk binary format ≤64 KiB, ≤255 palette limit with `PALETTE_OVERFLOW`, bounded UTF-8/liquid checks), `SaveSchema`, `SaveRepository` (staging validation, atomic `main`/`backup_1`/`backup_2` rotation, `corrupt_<unix>` preservation and post-save cleanup), `SaveService` (4 slots, mode tagging, recovery candidates, v0→v1 migration, per-slot queue/load block).
  - Content subset extended: `TileDef` (`drops`, `place_item_id`) and `ContentDB` drop/place validation; 11 tile `.tres` and 8 item `.tres` files.
  - Tests & fixtures: `tests/unit/test_stable_hash.gd`, `test_terrain_generator.gd`, `test_chunk_streamer.gd`, `test_interaction_service.gd`, `test_chunk_codec.gd`, `test_save_system.gd`, plus `tests/fixtures/saves/legacy_v0/` and `corrupt_bad_magic/`; **62 tests / 511,451 assertions** passing across 13 files.
  - `docs/PHASE_3_REPORT.md` records commands, results, independent review findings/fixes, limitations, and gate request.

### Changed

- Phase 1 finalized 1.0 scope: offline single-player (PC + Android), Survival Adventure + Creative Mode, 5 biomes, 20 regular enemies, 5 bosses, 6 NPCs, 6 material sets, 19 tools, 21 weapons (18 base + 3 boss-unique), 18 armor pieces, 7 accessories, 4 crops, 6 fish, 8 meals, 6 potions, ≥50 recipes, 20 crafted placeables, English + Thai, 4-slot local save system. Long-term vision items are explicitly deferred to the post-1.0 backlog.
- ADR-0001 engine selection marked accepted following the user's Phase 0 `(ok)`.
- ADR-0002–0007 marked accepted and Phase 1 marked approved following the user's Phase 1 `(ok)` (2026-12-16).
- Architecture/schema/coding standards/test-plan status notes updated: Phase 2 registers three of the five final autoloads (`SaveService`/`App` deferred), `TileDef`/`ItemDef` are partial subsets, and CI remains planned only (P2-09 local-only, no fake workflow).
- `README.md`, `DEVELOPMENT_STATUS.md`, `docs/ROADMAP.md`, `docs/PHASE_2_PLAN.md`, `game/README.md`, `tests/README.md`, `tools/README.md`, `docs/ASSET_LICENSES.md`, `AGENTS.md` updated for Phase 2 state and commands.

- `README.md`, `DEVELOPMENT_STATUS.md`, `docs/ROADMAP.md`, `docs/ARCHITECTURE.md`, `docs/TEST_PLAN.md`, `docs/ACCEPTANCE_CRITERIA.md`, `docs/SAVE_FORMAT.md`, `docs/WORLD_DESIGN.md`, `game/README.md`, `tests/README.md`, `tools/README.md` updated for Phase 3 state and commands.

### Fixed

- Phase 3 defects uncovered by test execution and independent code review: guarded empty `PackedByteArray` in `StableHash.sha256_bytes`; fixed `SaveService` dirty-chunk manifest SHA-256 to hash compressed `.bin` bytes instead of uncompressed payload; checked `expected_mode` before migrating v0 saves on disk; guarded `/root/*` autoload lookups with `is_inside_tree()`; cleared `_busy[slot]` before emitting the final `save_finished` signal when no pending save remains; allowed `restore_backup` to validate unmigrated v0 `main` and cleaned up `corrupt_<unix>` on the next successful save; rejected invalid UTF-8 palette IDs in `ChunkCodec` and non-finite manifest values / `ItemDef.max_stack` overflows in `SaveSchema`.

- No runtime defects were fixed; Phase 2 created the first runtime code. Two initial player-motor test expectations (wall-side geometry) were corrected before the suite passed.
- Independent Phase 2 review findings resolved before the gate: required `TileDef`/`ItemDef` fields use invalid sentinel defaults so omitted keys fail validation (with missing-key fixtures/tests); `SettingsStore.save_settings` uses a temp/`.bak` atomic swap with backup recovery instead of deleting the target first, and coerces integer values for float settings; runner compile failures are counted and documented accurately; docs/report corrected for hashes, test counts, proot wording, event/input claims, and asset registry status.

### Removed

- Nothing yet.

### Notes

- Phase 0 completed and approved on 2026-12-16. Phase 1 documentation completed and approved by user `(ok)` on 2026-12-16. Phase 2 core foundation completed headless on 2026-12-16 and continued into Phase 3 (World Systems) on 2026-12-17, approved by user `(ok)` on 2026-12-17. Phase 4 (Gameplay Systems) started.
- No playable release/exported build, `WorldRuntime` scene integration, inventory, combat, UI, 1.0 content, or active CI workflow exists yet. Display/GPU rendering and Android/PC export are unverified.
