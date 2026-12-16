# Phase 3 Report — World Systems

**Date:** 2026-12-17
**Phase status:** COMPLETE — approved by user `(ok)` (2026-12-17)
**Scope executed:** Deterministic hashing and procedural terrain baseline (`StableHash`, `TerrainGenerator`); chunk streaming with hysteresis and pending dirty persistence (`ChunkStreamer`); mining/placement interaction with reach and tool/tier gating (`InteractionService`); 4-slot local save/recovery/migration system (`SaveService`, `SaveRepository`, `SaveSchema`, `ChunkCodec`); extended tile/item content subset (11 tiles, 8 items); 6 new headless test suites and 2 synthetic save fixtures. **No `WorldRuntime` scene integration, ores/structures/skyreach, liquid flow simulation, inventory/combat/UI, background worker-thread saving, or export build.**

## 1. Outcome summary

Phase 3 delivered the pure world, streaming, interaction, and persistence modules required by `docs/ROADMAP.md` §Phase 3, verified headlessly on Godot `4.8-stable`:

- **Deterministic terrain (`StableHash`, `TerrainGenerator`):** Pure, static, worker-safe generation for Standard (`2048×512`, 64×16 chunks) and Large (`4096×768`, 128×24 chunks) worlds with independent seed streams (`terrain`, `caves`, `liquids`), unbreakable side/bottom boundaries (`tile.worldwall`, `tile.worldstone`), 4 shuffled surface biome regions with ≥128-tile minimum widths, depth bands (`sky`, `surface`, `shallow`, `deep`, `hollow`), cave carving, and bounded water/lava pockets.
- **Chunk streaming (`ChunkStreamer`, `ChunkData`, `WorldState`):** `LOAD_RADIUS = 3` / `UNLOAD_RADIUS = 5` hysteresis, nearest-first load queue with per-update budget, order-independent generation, unloaded-region solidity (`WorldState.is_solid` returns `true` outside loaded bounds), and dirty-pending memory on unload (`ChunkStreamer` never writes directly to disk; reverting edits to pristine omits the chunk from `collect_persisted_chunks()`).
- **Mining & placement (`InteractionService`, `InteractionResult`, `TileDef`, `ContentDB`):** 4-tile reach validation, `required_tool` and `required_tier` gating, unbreakable tile/target rejection, deterministic probabilistic drops into temporary `collected_items`, placement occupancy checks (solid tile or liquid), and `WorldState.world_tile_changed` emission on success only.
- **Save system (`SaveService` autoload, `SaveRepository`, `SaveSchema`, `ChunkCodec`):** 4 slots (`slot_1`..`slot_4`) with `survival`/`creative` mode tagging, `USAC` zstd dirty-chunk binary format (≤64 KiB file/payload, ≤255 palette entries with `PALETTE_OVERFLOW`, UTF-8 and bounds checks), manifest+state JSON validation with SHA-256/size verification, staging validation before atomic `main`/`backup_1`/`backup_2` rotation, `corrupt_<unix>` preservation and post-save cleanup, recovery candidate discovery, legacy `v0→v1` migration, and per-slot reentrant queuing/load blocking.

## 2. Verification executed

All commands below were run on 2026-12-17 from `/data/user/0/ai.antigem/files/home/projects/TerrariaLike-GameStudio` using the Godot `4.8-stable` Linux arm64 binary via the AntiGem glibc loader (`env -u LD_PRELOAD` required in this shell):

```sh
L=/data/data/ai.antigem/files/usr/glibc
G=/data/user/0/ai.antigem/files/home/tools/godot/Godot_v4.8-stable_linux.arm64
```

### 2.1 Unit and integration tests

- Command: `env -u LD_PRELOAD timeout 90 $L/lib/ld-linux-aarch64.so.1 --library-path $L/lib $G --headless --path game --script ../tests/run_tests.gd`
- Exit code: `0`
- Output summary: `Tests: 62 passed, 0 failed | Assertions: 511451 (0 failed) | Files: 13`
- Phase 3 test files added/updated:
  - `tests/unit/test_stable_hash.gd` (SHA-256 fixtures, stream independence, 1D/2D value noise bounds/continuity)
  - `tests/unit/test_terrain_generator.gd` (Standard/Large dimensions, determinism across `phase1-alpha/bravo/charlie`, biome region counts/min widths, depth bands, unbreakable boundaries, caves & bounded liquid pockets)
  - `tests/unit/test_chunk_streamer.gd` (load 3 / unload 5 hysteresis, priority & budget, order independence, unloaded solidity, dirty pending unload/reload, revert-to-pristine, `notify_saved`, saved overrides, chunk boundary edits)
  - `tests/unit/test_interaction_service.gd` (reach & bounds, tool/tier matrix, unbreakable guard, placement occupancy & signals, deterministic probabilistic drops)
  - `tests/unit/test_chunk_codec.gd` (round-trip equality, palette order independence, writer `PALETTE_OVERFLOW`, decode corruption matrix incl. truncated/oversized/bad-magic/version/decompression/checksum/palette-overflow/invalid-UTF-8/invalid-liquid/trailing-bytes)
  - `tests/unit/test_save_system.gd` (WorldState+ChunkStreamer+InteractionService round-trip, dirty-only chunk persistence, velocity zeroed on load, slot/mode isolation, rotation/stale-staging/backup recovery + `corrupt_<unix>` cleanup, corruption matrix, `ItemDef.max_stack` enforcement, committed `legacy_v0` migration & `corrupt_bad_magic` fixtures, reentrant save queue & `LOAD_BLOCKED_DURING_SAVE` incl. post-`save_finished` unlock)
  - Updated `tests/unit/test_content_db.gd` (11 tiles / 8 items, drops & `place_item_id`) and `tests/unit/test_project_config.gd` (`SaveService` autoload, version `0.3.0`).
- Expected negative-test logs: `test_settings_store.gd` intentionally emits `ConfigFile` / `SettingsStore` `push_error` lines when testing invalid/corrupt inputs. All Phase 3 tests emit zero engine errors.

### 2.2 Selfcheck, content validation, boot smoke, baseline, diff check

| Check | Command (with glibc loader) | Result |
| --- | --- | --- |
| Intentional failure selfcheck | `... --script ../tests/run_tests.gd -- --dir=tests/selfcheck` | Exit `1` (`Tests: 0 passed, 1 failed \| Assertions: 1 (1 failed) \| Files: 1`) |
| Content validator | `... --script ../tools/validate_content.gd` | Exit `0` (`Content validation: tiles=11 items=8 errors=0`; prints 1.0 minimum not yet met) |
| Boot smoke (120 & 600 frames) | `... --fixed-fps 60 --quit-after 120` / `600` | Exit `0` |
| Logic baseline (`benchmark_baseline.gd`) | `... --script ../tools/benchmark_baseline.gd` | Exit `0` (world build 1.655 ms; 100k collision queries 7.21 µs/call; 3,600 motor ticks 22.67 µs/tick) |
| Git hygiene | `git diff --check` | Exit `0` (`DIFF_CHECK=OK`) |

## 3. Defects fixed during Phase 3 verification & review

1. **`StableHash.sha256_bytes` empty input error:** Added `if not data.is_empty(): context.update(data)` in `game/core/stable_hash.gd` so hashing an empty `PackedByteArray` returns SHA-256 without Godot's `Condition "len == 0"` error.
2. **Dirty-chunk manifest SHA-256 mismatch:** `SaveService._build_manifest_and_files` previously wrote `encoded.sha256` (uncompressed payload digest) into `manifest.json`, whereas `SaveRepository` verifies the SHA-256 of the compressed `.bin` file on disk (`StableHash.sha256_hex(chunk_bytes)`). Fixed in `game/save_system/save_service.gd`.
3. **Standalone `SaveService` scene-tree error:** Guarded `/root/ContentDB` and `/root/GameEvents` lookups in `SaveService._ready()` and `_emit_finished()` with `is_inside_tree()`.
4. **Chunk palette UTF-8 validation:** Added explicit UTF-8 byte validation (`_is_valid_utf8`) in `ChunkCodec.decode` so invalid UTF-8 palette bytes are rejected cleanly without replacement characters.
5. **Save schema bounds:** `SaveSchema.validate_manifest` now runs `validate_json_value`, and `_validate_player` enforces `ItemDef.max_stack` when `known_item_ids` maps to `ItemDef` resources.
6. **`load_slot` mode check ordering:** `SaveService.load_slot` now checks `expected_mode` before migrating and rotating a legacy v0 directory on disk.
7. **Post-review `save_finished` busy-state & backup cleanup:** Cleared `_busy[slot]` before emitting the final `save_finished` when `_pending` is empty; allowed `restore_backup` to validate unmigrated v0 `main` via `_load_dir_with_migrations`; added `SaveRepository.cleanup_corrupt_dirs(slot)` on successful commit; fixed negative `created_at_unix` fallback and `origin_pos != Vector2i(-99999, -99999)` sentinel check.

## 4. Independent code review

An independent read-only **Senior Code Reviewer** subagent inspected all Phase 3 code, tests, fixtures, and docs. Initial verdict was **REJECT** due to: (1) lack of shell execution in the read-only subagent sandbox (re-executed independently by the Lead in §2 above), (2) `_busy[slot]` still set during the final `save_finished` signal (fixed in §3 #7 with regression test), and (3) missing `docs/PHASE_3_REPORT.md` / stale Phase 2 docs (resolved in this report and updated status docs).

A follow-up read-only **Senior Code Reviewer** pass inspected all modified code, test, fixture, and documentation files and issued **APPROVE** (conditional on the Lead's recorded runtime execution because the read-only subagent sandbox lacks shell access), confirming all blocker/major findings are resolved; the remaining 2 minor doc items and 2 doc nits raised in that pass were also fixed before the gate. Remaining documented scope limits (e.g. `SaveService.list_slots()` eager chunk verification cost, `ChunkRenderer` skipping the 7 new Phase 3 tiles, synchronous main-thread saving) are recorded in §5.

## 5. Known limitations, unresolved issues, and risks

1. **No `WorldRuntime` scene integration yet:** `test_map.tscn` remains the booted main scene; `TerrainGenerator`, `ChunkStreamer`, `InteractionService`, and `SaveService` are verified via headless tests and not yet wired into a playable streamed world scene (`App` autoload remains Phase 4+).
2. **Phase 5 world features deferred:** Ores, structures (cabins, shrines, ruined works, boss arenas), skyreach islets, trees/surface decor, and bounded liquid flow simulation are not implemented yet.
3. **Synchronous saves:** `SaveService` runs synchronously on the main thread (no `WorkerThreadPool`, 300 s autosave timer, or Android background pause trigger yet). `SaveService.list_slots()` validates backups eagerly by decoding dirty chunks.
4. **Temporary drop collection:** `InteractionService.collected_items` holds mined drops in memory until Phase 4 `InventoryContainer` replaces it.
5. **Visuals/rendering/exports unverified:** `ChunkRenderer` maps only the 4 Phase 2 placeholder tiles (`grass`/`dirt`/`stone`/`wood`); 7 new Phase 3 tiles are data-only. Display rendering, editor `--import`, and PC/Android exports remain unverified in this environment (handwritten local `.godot/global_script_class_cache.cfg` updated to 24 classes).

## 6. Files created / modified in Phase 3

- **Created (`game/`):** `game/core/stable_hash.gd`, `game/terrain/terrain_generator.gd`, `game/chunks/chunk_streamer.gd`, `game/world/interaction_result.gd`, `game/world/interaction_service.gd`, `game/save_system/{save_error.gd, save_result.gd, load_result.gd, slot_info.gd, chunk_codec.gd, save_schema.gd, save_repository.gd, save_service.gd}`, 7 new `game/data/tiles/*.tres`, 6 new `game/data/items/*.tres`.
- **Modified (`game/`):** `game/project.godot` (version `0.3.0`, `SaveService` autoload), `game/chunks/chunk_data.gd`, `game/world/world_state.gd`, `game/world/tile_def.gd`, `game/core/content_db.gd`, `game/data/tiles/tile_{grass,dirt,stone,wood}.tres`.
- **Created (`tests/`):** `tests/unit/{test_stable_hash.gd, test_terrain_generator.gd, test_chunk_streamer.gd, test_interaction_service.gd, test_chunk_codec.gd, test_save_system.gd}`, `tests/fixtures/saves/{legacy_v0, corrupt_bad_magic}/*`.
- **Modified (`tests/`, `tools/`, `docs/`):** `tests/unit/{test_content_db.gd, test_project_config.gd}`, `tools/validate_content.gd`, `docs/PHASE_3_REPORT.md`, `DEVELOPMENT_STATUS.md`, `CHANGELOG.md`, `README.md`, `game/README.md`, `tests/README.md`, `tools/README.md`, `docs/{ARCHITECTURE.md, ROADMAP.md, ACCEPTANCE_CRITERIA.md, TEST_PLAN.md, SAVE_FORMAT.md, WORLD_DESIGN.md}`.

## 7. Gate approval

Phase 3 (World Systems) was reviewed and approved by user `(ok)` on 2026-12-17. Phase 4 (Gameplay Systems) begins next.
