# Development Status

**Last updated:** 2026-12-17
**Current phase:** Phase 4 — Gameplay Systems: **COMPLETE — approved by user `(ok)` (2026-12-17)**
**Next phase:** Phase 5 — World Content: **IN PROGRESS** (biomes, ores, structures, skyreach, time/weather, spawning, 20 enemies, 5 bosses, 6 NPCs, quests, crops/fish, ≥50 recipes)
**Build status:** Godot `4.8-stable` project boots headless on this device with the Phase 2 movement/collision test map plus Phase 3 pure world systems and Phase 4 pure gameplay systems (`InventoryContainer`, `EquipmentState`, `CraftingService`, `DamageResolver`/`HealthComponent`/`HazardSystem`, `EnemyRuntime`/`LootTableDef`, `PlayerProgression`/`SkillDef`). 71 headless unit tests (511,699 assertions) pass. No exported/playable release build, no display-verified gameplay, no `WorldRuntime` scene integration, no UI, and no full 1.0 content counts.

## Phase tracker

| Phase | Status | Notes |
| --- | --- | --- |
| 0 — Project Initialization | Complete — approved by user `(ok)` | Repository, docs, agents, skills, commands, ADR-0001 accepted |
| 1 — Game Design & Architecture | Complete — approved by user `(ok)` (2026-12-16) | GDD, world design, architecture, schemas, UI/art/audio/test plans, acceptance criteria, ADR-0002–0007 accepted; review evidence in `docs/PHASE_1_REPORT.md` |
| 2 — Core Foundation | Complete — continued into Phase 3 | Godot 4.8 verified headless; project skeleton, movement/collision test slice, chunk foundation, content/settings skeleton, runner, validator, baseline; independent review APPROVE; evidence in `docs/PHASE_2_REPORT.md` |
| 3 — World Systems | Complete — approved by user `(ok)` (2026-12-17) | Deterministic terrain generation (`TerrainGenerator`, `StableHash`), `ChunkStreamer` (load 3 / unload 5), `InteractionService` (tool/tier gating, mining/placing/drops), `SaveService`/`SaveRepository`/`SaveSchema`/`ChunkCodec` (4 slots, zstd chunks, atomic rotation, 2 backups, recovery, v0→v1 migration); independent review APPROVE (static); evidence in `docs/PHASE_3_REPORT.md` |
| 4 — Gameplay Systems | Complete — approved by user `(ok)` (2026-12-17) | Inventory/hotbar/equipment/chests (`InventoryContainer`, `EquipmentState`), crafting (`CraftingService`, `RecipeDef`), combat/statuses/hazards (`DamageResolver`, `HealthComponent`, `HazardSystem`), enemies/loot (`EnemyRuntime`, `LootTableDef`), progression/skills/respec (`PlayerProgression`, `SkillDef`), extended `ContentDB` validation; R1 review findings fixed & re-tested (R2 subagent hit 429 quota); evidence in `docs/PHASE_4_REPORT.md` |
| 5 — World Content | In progress | Started after Phase 4 `(ok)`; biomes/ores/structures/skyreach, time/weather, spawning, 20 enemies, 5 bosses, 6 NPCs, quests, crops/fish, ≥50 recipes |
| 6 — UI and Presentation | Not started | — |
| 7 — Quality Assurance | Not started | — |
| 8 — Platform Support | Not started | — |
| 9 — Release Preparation | Not started | — |

## What exists now (verified)

- Local independent Git repository at `/data/user/0/ai.antigem/files/home/projects/TerrariaLike-GameStudio`; public GitHub repository `https://github.com/perpeppeper2-ctrl/TerrariaLike-GameStudio` (MIT, `main`).
- Phase 0/1 design, architecture, schema, plan, and ADR documents (ADR-0001–0007 accepted). Design content remains **planned, not implemented** unless stated below.
- **Godot `4.8-stable` runtime (outside repo):** official Linux arm64 non-mono release archive `Godot_v4.8-stable_linux.arm64.zip` downloaded from the official release, archive SHA-512 verified against `SHA512-SUMS.txt`, extracted to `~/tools/godot/Godot_v4.8-stable_linux.arm64` (binary SHA-512 recorded in report); runs headless on this device through the glibc loader (`ld-linux-aarch64.so.1`), version `4.8.stable.official.6b1d9928d`. Direct execution fails on Android bionic; editor import and GUI rendering are not verified (editor/import crashes in this environment, including a proot Ubuntu 24.04 import attempt). Exact commands/hashes in `docs/PHASE_2_REPORT.md`.
- **Godot project (`game/`):**
  - `project.godot`: main scene `res://world/test_map.tscn`, version `0.3.0`, 640×360 viewport, `canvas_items`/`expand`, nearest texture filter, 60 Hz physics, input map for default keyboard/mouse actions.
  - Autoloads registered: `SettingsStore`, `ContentDB`, `GameEvents`, `SaveService` (4 of the 5 final autoloads; `App` remains Phase 4+).
  - Core: `StableHash` (SHA-256 helpers, deterministic seed derivation, 31-bit mix, 1D/2D value noise).
  - Player: `InputIntent`, `InputRouter` (keyboard/mouse defaults → intent; no controller/touch/aim/rebinding yet), `MovementConfig` + `movement_config.tres` (move speed 110 px/s, gravity 950, jump velocity 315 ≈ 3-tile apex, variable jump cut, coyote 0.1 s, jump buffer 0.1 s), `PlayerMotor` (axis-separated tile collision), `PlayerController`, `CameraFollow`.
  - World/chunks/terrain: `ChunkData` (32×32 tile/wall/liquid arrays + liquid levels 0..8 + dirty flag + `clone()`/`equals_content()`), `ChunkRenderer` (one Node2D per chunk, batched `_draw()`, maps Phase 2 `grass`/`dirt`/`stone`/`wood` tiles), `ChunkStreamer` (load radius 3 / unload radius 5 hysteresis, nearest-first budget, pending dirty memory without disk writes), `TerrainGenerator` (pure static deterministic Standard 2048×512 & Large 4096×768 worlds, 4 surface biomes, depth bands, caves, bounded water/lava pockets, unbreakable boundaries), `WorldState`/`EditResult`, `InteractionService`/`InteractionResult` (4-tile reach, `required_tool`/`required_tier` gating, unbreakable guard, deterministic drops into `collected_items`, placement), `test_map.tscn` test map.
  - Save system: `SaveService` autoload + `SaveRepository` + `SaveSchema` + `ChunkCodec` (`USAC` zstd dirty-chunk binary format ≤64 KiB, ≤255 palette limit with `PALETTE_OVERFLOW`, manifest+state JSON with SHA-256/size checks, staging validation, atomic `main`/`backup_1`/`backup_2` rotation, `corrupt_<unix>` preservation and post-save cleanup, recovery candidates, v0→v1 migration, mode tagging, per-slot in-flight queue/load lock).
  - Gameplay systems (Phase 4): `InventoryContainer` (40 player slots = 10 hotbar + 30 backpack, 20-slot chests, stack 200/1, atomic remove, split/merge/swap/quick-move/drop, save serialization), `EquipmentState` (5 slots + stat aggregation), `CraftingService`/`RecipeDef` (atomic crafting, 4-tile station proximity), `DamageResolver`/`HealthComponent`/`HazardSystem`/`StatusEffectDef` (GDD defense/fall math, 0.5 s/0.2 s i-frames, 1 Hz DoT bypass, Well-Fed replace, cold/heat/drowning/lava), `EnemyRuntime`/`EnemyDef`/`LootTableDef` (fixed-tick AI/attacks, knockback decay, DoT death loot/XP), `PlayerProgression`/`SkillDef` (level 1–30 scaling, prerequisites, 100 Lumen campfire respec).
  - Content: `TileDef`, `ItemDef`, `RecipeDef`, `StatusEffectDef`, `SkillDef`, `EnemyDef`, `LootTableDef` loaded and cross-validated by `ContentDB` (13 tiles, 19 items, 6 recipes, 6 statuses, 5 skills, 1 enemy, 1 loot table); `PLACEHOLDER_tileset.png` (80×16) and placeholder notice.
  - Settings: `SettingsStore` defaults/validation/load/save with safe fallback for `user://settings.cfg` (video/audio/UI-scale keys), non-finite float rejection, atomic temp/`.bak` swap with backup recovery; not yet applied to engine window/audio at runtime.
- **Tests:** engine-native headless runner `tests/run_tests.gd`; 17 unit/integration test files (adding `test_inventory_equipment.gd`, `test_crafting_service.gd`, `test_combat_hazards.gd`, `test_progression_enemies_integration.gd`); content + save fixtures (`legacy_v0`, `corrupt_bad_magic`); intentional-failing selfcheck in `tests/selfcheck/`. **71 tests / 511,699 assertions pass**; selfcheck exits non-zero. Main-scene boot smoke passes 600 fixed frames headless with exit 0.
- **Tools:** `tools/validate_content.gd` (passes on Phase 4 sample data: tiles=13, items=19, recipes=6, statuses=6, skills=5, enemies=1, loot=1, errors=0; reports 1.0 content minimum not yet met) and `tools/benchmark_baseline.gd` (headless logic baseline).
- **Docs/status updated:** `README.md`, `CHANGELOG.md`, `DEVELOPMENT_STATUS.md`, `docs/ACCEPTANCE_CRITERIA.md`, `docs/ROADMAP.md`, `docs/PHASE_4_PLAN.md`, `docs/PHASE_4_REPORT.md`, `docs/DATA_SCHEMAS.md`.

## What does not exist yet

- No `App` autoload, `WorldRuntime` scene integration, player attack/hitbox scene nodes, projectile/telegraph scenes, or live streamed procedural world scene (`test_map.tscn` remains the main scene).
- No ores, structures (cabins, shrines, ruined works, boss arenas), skyreach islets, surface trees/decor, or liquid flow simulation (Phase 5).
- No full 1.0 content counts (20 enemies, 5 bosses, 6 NPCs, 18 skill nodes, ≥50 recipes, crops/fish/weather/quests) or `icon_ref`/`telegraph_id` asset manifest entries (Phase 5–6).
- No background worker-thread save encoding (`WorkerThreadPool`) or 300 s autosave / Android pause trigger wiring (saves run synchronously on the main thread in Phase 3).
- No UI screens/HUD/menus, touch/controller input mapping, aim pointer, rebinding, localization (English/Thai), audio, or VFX.
- No one-way platforms/drop-through, liquid swimming, dash, or run-speed differentiation (single horizontal speed).
- No full 1.0 content counts; `TileDef`/`ItemDef` implement only partial field subsets.
- No exported PC/Android build, install, or device test; no display/GPU rendering verification; no production assets (placeholder art only; 7 new Phase 3 tiles are data-only and skipped by `ChunkRenderer`).
- No active CI workflow; verification was local-only.
- The 136-boss roster, multiplayer, automation, vehicles, space, and other long-term features remain post-1.0 backlog only.

## Verified environment (2026-12-16)

- Host: Android 16 userspace, aarch64 (arm64-v8a), Linux kernel 6.1, 8 CPU cores, ~11 GiB RAM.
- Tools: Git 2.56.1, GitHub CLI 2.106.1, OpenCode 2.5.1, Node 26.14.0, npm 12.2.3, pnpm 12.29.0, Python 3.14.10, OpenJDK 21, `proot-distro` (Ubuntu 24.04 container present; used for one failed import attempt; `libfontconfig1` installed inside it).
- Engine: Godot `4.8-stable` Linux arm64 release archive downloaded from the official release, archive SHA-512 matched `SHA512-SUMS.txt` (extracted binary hash recorded in the report as provenance only); runs headless through glibc loader. See `docs/PHASE_2_REPORT.md` §2.
- Apple/Windows/macOS engines, Android export SDK/templates, PC export templates: not installed/verified.

## Verification status

- Automated tests: **71 passed, 0 failed** (`tests/run_tests.gd`, 511,699 assertions, 17 files); intentional failing selfcheck exits 1.
- Content validation: `tools/validate_content.gd` passes on Phase 4 sample subset (tiles=13, items=19, recipes=6, statuses=6, skills=5, enemies=1, loot=1, errors=0); 1.0 content minimum **not yet met** by design.
- Boot smoke: headless main scene, 600 frames, exit 0 (fixed-fps; not a performance or display test).
- Baseline: Phase 2/3 headless logic timings and Phase 4 combat/progression balance baseline recorded in `docs/PHASE_2_REPORT.md`, `docs/PHASE_3_REPORT.md`, and `docs/PHASE_4_REPORT.md`; **not** rendering/GPU/FPS measurements.
- Independent review: see `docs/PHASE_4_REPORT.md` §4.
- Device/display/export tests: not run (no display/GUI verification possible here; no exports built).

## Blockers / risks

1. **Phase gate:** Phase 5 cannot begin until the user replies `(ok)` after reviewing the Phase 4 report.
2. **Editor import/GUI unverified on this device:** Godot editor/import crashes with allocator errors (`free(): invalid size` / `double free or corruption`) in this Android/proot environment; headless game/tests work via glibc loader. A local handwritten `.godot/global_script_class_cache.cfg` (updated with 41 entries through Phase 4) is required here for `class_name` resolution; import of the PNG as a Godot resource is not exercised (runtime raw-image fallback is used). A normal PC checkout is expected to generate the cache via `--import`/editor, but that could not be verified here.
3. **Display/rendering/input not verified:** headless boot does not prove visuals, nearest-filter appearance, actual input mapping in a window, camera smoothness, or frame pacing. On-device display/keyboard/controller/touch verification is still pending.
4. **Android/PC export toolchain unverified:** export templates, Android SDK/JDK/signing are not set up; no APK/PC build exists.
5. **Content scope:** 1.0 minimums are large (20 enemies, 5 bosses, 6 NPCs, ≥50 recipes, full art/audio/localization); Phase 4 includes sample data only and full content authoring remains Phase 5/7 work.
6. **Performance targets:** budgets remain unmeasured goals; baseline here is logic-only headless timing on a phone userspace, not display FPS or desktop/Android target hardware.
7. **Pre-release saves:** v0→v1 migration is tested with a synthetic fixture (`tests/fixtures/saves/legacy_v0/`); full 1.0 release save compatibility begins at 1.0.

## Next step

On user `(ok)` at the Phase 4 gate: begin Phase 5 (World Content) per `docs/ROADMAP.md` — biomes/ores/structures/skyreach, weather/time/spawning, 20 enemies, 5 bosses, 6 NPCs/schedules/trade, quests/crops/fish, ≥50 recipes — then stop for the next `(ok)`.
