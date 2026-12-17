# Development Status

**Last updated:** 2026-12-17
**Current phase:** Phase 5 — World Content: **COMPLETE — pending user gate review (2026-12-17)**
**Next phase:** Phase 6 — UI and Presentation: **NOT STARTED** (requires user `(ok)` at the Phase 5 gate)
**Build status:** Godot `4.8-stable` project boots headless on this device with the Phase 2 movement/collision test map plus Phase 3–4 pure world/gameplay systems and Phase 5 pure world-content systems and complete 1.0 `.tres` content dataset. 92 headless unit tests (540,266 assertions, 22 files) pass; `tools/validate_content.gd` passes with `errors=0 min_errors=0` and `1.0 content minimums: PASSED`. No exported/playable release build, no display-verified gameplay, no `WorldRuntime` scene integration, no UI, no worker-thread chunk offload, and no PC/Android export.

## Phase tracker

| Phase | Status | Notes |
| --- | --- | --- |
| 0 — Project Initialization | Complete — approved by user `(ok)` | Repository, docs, agents, skills, commands, ADR-0001 accepted |
| 1 — Game Design & Architecture | Complete — approved by user `(ok)` (2026-12-16) | GDD, world design, architecture, schemas, UI/art/audio/test plans, acceptance criteria, ADR-0002–0007 accepted; review evidence in `docs/PHASE_1_REPORT.md` |
| 2 — Core Foundation | Complete — continued into Phase 3 | Godot 4.8 verified headless; project skeleton, movement/collision test slice, chunk foundation, content/settings skeleton, runner, validator, baseline; independent review APPROVE; evidence in `docs/PHASE_2_REPORT.md` |
| 3 — World Systems | Complete — approved by user `(ok)` (2026-12-17) | Deterministic terrain generation (`TerrainGenerator`, `StableHash`), `ChunkStreamer` (load 3 / unload 5), `InteractionService` (tool/tier gating, mining/placing/drops), `SaveService`/`SaveRepository`/`SaveSchema`/`ChunkCodec` (4 slots, zstd chunks, atomic rotation, 2 backups, recovery, v0→v1 migration); independent review APPROVE (static); evidence in `docs/PHASE_3_REPORT.md` |
| 4 — Gameplay Systems | Complete — approved by user `(ok)` (2026-12-17) | Inventory/hotbar/equipment/chests, crafting/station proximity, combat/statuses/hazards, enemies/loot, progression/skills/respec, extended `ContentDB` validation; evidence in `docs/PHASE_4_REPORT.md` |
| 5 — World Content | Complete — pending user gate review (2026-12-17) | Full 1.0 dataset (5 biomes, 10 weather, 42 tiles, 30 telegraphs, 4 walls, 141 items, 99 recipes, 15 statuses, 18 skills, 20 enemies, 5 bosses, 25 loot, 6 NPCs, 17 quests, 4 crops, 4 fish tables), 8 new resource defs + `ContentDB` cross-validation + 1.0 minimums, `TimeWeather`, `SpawnDirector`, `LiquidSimulator`, `HousingValidator`, `CropSystem`, `FishingSystem`, `BossRuntime`, `NpcRuntime`, `TradeService`, `QuestLog`, `WorldStructures` + `TerrainGenerator` ores/structures/skyreach/arenas/Hollow shaft; 5 new test files + updated content/terrain tests; headless CPU measurements; evidence in `docs/PHASE_5_REPORT.md` |
| 6 — UI and Presentation | Not started | — |
| 7 — Quality Assurance | Not started | — |
| 8 — Platform Support | Not started | — |
| 9 — Release Preparation | Not started | — |

## What exists now (verified)

- Local independent Git repository at `/data/user/0/ai.antigem/files/home/projects/TerrariaLike-GameStudio`; public GitHub repository `https://github.com/perpeppeper2-ctrl/TerrariaLike-GameStudio` (MIT, `main`).
- Phase 0/1 design, architecture, schema, plan, and ADR documents (ADR-0001–0007 accepted), plus Phase 2–5 plans/reports (`docs/PHASE_2_PLAN.md` … `docs/PHASE_5_PLAN.md`, `docs/PHASE_2_REPORT.md` … `docs/PHASE_5_REPORT.md`).
- **Godot `4.8-stable` runtime (outside repo):** official Linux arm64 non-mono release archive, archive SHA-512 verified against `SHA512-SUMS.txt`, extracted to `~/tools/godot/Godot_v4.8-stable_linux.arm64`; runs headless through the glibc loader. Editor import/GUI rendering remain unverified here (see `docs/PHASE_2_REPORT.md`).
- **Godot project (`game/`):**
  - `project.godot`: main scene `res://world/test_map.tscn`, version `0.3.0`, 640×360 viewport, `canvas_items`/`expand`, nearest texture filter, 60 Hz physics, input map for default keyboard/mouse actions.
  - Autoloads registered: `SettingsStore`, `ContentDB`, `GameEvents`, `SaveService` (4 of the 5 final autoloads; `App` remains Phase 6+).
  - Core: `StableHash` (SHA-256 helpers, deterministic seed derivation, 31-bit mix, 1D/2D value noise).
  - Player/movement (Phase 2): `InputIntent`, `InputRouter`, `MovementConfig`, `PlayerMotor`, `PlayerController`, `CameraFollow` on the test map.
  - World/chunks/save (Phase 3): `ChunkData`, `ChunkRenderer` (batched placeholder rendering for the original grass/dirt/stone/wood tile subset), `ChunkStreamer`, `TerrainGenerator`, `WorldState`/`EditResult`, `InteractionService`/`InteractionResult`, `SaveService`/`SaveRepository`/`SaveSchema`/`ChunkCodec`. Save service now accepts `db.walls` in `configure_known_ids`.
  - Gameplay (Phase 4): `InventoryContainer` (40 player slots = 10 hotbar + 30 backpack, 20-slot chests), `EquipmentState` (5 slots), `CraftingService`/`RecipeDef` (atomic crafting, 4-tile stations), `DamageResolver`/`HealthComponent`/`HazardSystem`/`StatusEffectDef`, `EnemyRuntime`/`EnemyDef`/`LootTableDef`, `PlayerProgression`/`SkillDef` (level 1–30, respec).
  - **Content definitions (`game/data/`, validated):** `tiles=42` (incl. 6 decor tiles), `walls=4`, `items=141` (19 tools, 21 weapons, 18 armor, 7 accessories, 6 fish, 4 seeds, 24 placeables, 8 meals, 6 potions), `recipes=99`, `statuses=15`, `skills=18`, `biomes=5`, `weather=10`, `enemies=20`, `bosses=5`, `loot=25`, `npcs=6`, `quests=17` (5 main, 6 side, 6 notice), `crops=4`, `fish_tables=4` (Cinder Peaks excluded). Generated deterministically by `tools/generate_phase5_content.gd`; cross-validated by `ContentDB`; 1.0 minimums enforced by `validate_1_0_minimums()`/`tools/validate_content.gd`.
  - **Phase 5 resource definitions:** `WallDef`, `BiomeDef`, `WeatherDef`, `CropDef`, `FishTableDef`, `BossDef`, `NpcDef`, `QuestDef`.
  - **Phase 5 simulation/content systems (pure `RefCounted`/static, no scene nodes):**
    - `TimeWeather`: 1200 s cycle (60 s dawn 05:00–06:00, 720 s day 06:00–18:00, 60 s dusk 18:00–19:00, 360 s night 19:00–05:00), start 08:00 day 1 = 180 s, day increments on wrap at dawn 05:00; shared `clock_hour_for` used by `NpcRuntime`; deterministic per-biome weather every 240–480 s with 5 s warning cue; Frostpeak cold rule; highest-weight weather tagged `clear` as default; save/load sanitization with seed/timer continuation.
    - `SpawnDirector`: caps surface day 8 / surface night 14 / underground 12 / Hollow Deep 18, boss add cap 6; safe zones (12 tiles from player, 12 tiles from house doors, 16 tiles around world spawn for first 20 s), 48-tile and 10 s offscreen despawn, weighted deterministic `pick_enemy_for` by biome/depth/time/caps, Creative block; `can_spawn_at` requires loaded air, no liquid, loaded solid below.
    - `LiquidSimulator`: 4 Hz with integer accumulated 0.25 s steps (max 8/call), bounded pending queue (≤64 processed cells/step), 8 liquid levels, horizontal flow only when neighbor is ≥2 levels lower, water+lava contact converts the lava cell to solid `tile.basalt` and re-enqueues neighbors.
    - `HousingValidator`: bounded exterior flood-fill (`OUTSIDE_FLOOD_CAP=4096`) + interior flood-fill with 300-tile cap, 24–300 interior tiles, enclosure, background wall coverage, reachable door (`door_pos`; sealed cavities fail `door_unreachable`), light, table, chair, with explicit rejection reasons; `test_p5_world_generation.gd` verifies every stamped cabin passes on all 3 fixture seeds × Standard/Large.
    - `CropSystem`: hand-till tillable grass (tagged `tillable`) → `tile.farmland`, plant seed with `days_grown = 0`, once-per-dawn advance capped at `days_to_mature`, derived stage `min(2, floor(days_to_mature progress × 3))`, harvest produce + bonus-seed roll, null-inventory rejection, save/load sanitization (unknown crops skipped, days capped, sorted output).
    - `FishingSystem`: validates biome table, `min_water_tiles`, enabled weather, day/night category and entry filters; deterministic weighted catch with optional `weather_def` `fishing_modifiers.weight_multipliers`; no table for Cinder Peaks.
    - `BossRuntime`: bool `start_encounter()` rejects dead/active; 2–3 phases with HP thresholds, timed 3 s phase invulnerability (normal hits rejected, `bypass_invuln` accepted), fixed-tick `windup → active → recovery → cooldown`, ranged rejection, adds hard-capped at `min(6, def.max_adds)`, arena seal/unseal, persistent defeat flag + rewards/XP, player death ends encounter and fully resets health/phase/attack/adds/invulnerability without defeat flag.
    - `NpcRuntime`: `at_cabin → housed`; recruitment/housing assignment with invalid-house wait at cabin; schedule `work` 06–18, `social` 18–22, `sleep` 22–06 via shared clock (schedule validated on load); bounded waypoint movement clamped radially to the 24-tile home radius (also clamps current position on `assign_house`); 5 s blocked fallback teleport; dawn `restock_shop`; save/load restores all fields incl. `blocked_timer_sec`, missing/invalid/non-finite pos falls back to home tile, stock keys/values sanitized.
    - `TradeService`: fixed buy prices; sell = explicit NPC `sell_price` (explicit 0 stays 0, unsellable; no min-1 floor), else `floor(buy_price × 0.25)` from matching NPC entry, else `floor(item value × 0.25)`; `sellable=false`/quest items sell for 0; atomic buy/sell checking lumen/stock/inventory capacity.
    - `QuestLog`: states hidden/available/active/complete/turned_in with setup reset; objective types `kill|gather|craft|fish|talk|reach|interact`; objective clamping and completion/reward atomicity; only `auto`/empty-prereq non-notice quests unlock initially, side/NPC quests unlock via `refresh_availability`; accepting/turning in requires the owning NPC (`wrong_npc`); Creative mode refuses/produces no credit; notice board rotates exactly one task per day deterministically (day guard/idempotent, resets available/active/complete notices, preserves `turned_in` history).
    - `WorldStructures` + `TerrainGenerator` integration: deterministic plans for Standard/Large — Standard: 6 cabins (all NPC cabins), 4 surface shrines, 2 skyreach islets, 3 Ruined Works, 5 boss arenas (4 surface + Hollow Deep vault with 5-wide access shaft); Large: 10 cabins (6 NPC + 4 loot cabins), 4 shrines, 3 skyreach islets, 4 Ruined Works, 5 arenas; safe Verdant spawn clearing with torch, starter pond, ore placement (Sunstone/Frostquartz/Ember/Gloamite) by biome and depth with 12-tile spawn exclusion; chunk-boundary-safe structure stamping; ore applied after structures only to ore host tiles, with seed-cell-validated retry/blocked-rect planning and tests asserting surviving generated key-ore cells.
- **Tests:** engine-native headless runner `tests/run_tests.gd`; 22 test files including new Phase 5 files `test_time_weather_simulation.gd`, `test_p5_content.gd`, `test_p5_world_simulation.gd`, `test_p5_boss_npc_trade.gd`, `test_p5_world_generation.gd`, updated `test_content_db.gd`, and intentional-failing selfcheck in `tests/selfcheck/`. **92 tests / 540,266 assertions pass**; selfcheck exits non-zero (1).
- **Tools:** `tools/validate_content.gd` (passes: `tiles=42 walls=4 items=141 recipes=99 statuses=15 skills=18 biomes=5 weather=10 enemies=20 bosses=5 loot=25 npcs=6 quests=17 crops=4 fish_tables=4 errors=0 min_errors=0`, `1.0 content minimums: PASSED`), `tools/generate_phase5_content.gd` (deterministic dataset generator), `tools/benchmark_baseline.gd`, `tools/benchmark_phase5.gd` (headless logic measurements recorded in `docs/PHASE_5_REPORT.md`).
- **Docs/status updated:** `README.md`, `CHANGELOG.md`, `DEVELOPMENT_STATUS.md`, `docs/ROADMAP.md`, `docs/ARCHITECTURE.md`, `docs/ACCEPTANCE_CRITERIA.md`, `docs/PHASE_5_PLAN.md`, `docs/PHASE_5_REPORT.md`.

## What does not exist yet

- No `App` autoload, `WorldRuntime` scene integration, live streamed procedural world scene, or gameplay coordinator wiring `TimeWeather`/`SpawnDirector`/`LiquidSimulator`/`CropSystem`/`FishingSystem`/`NpcRuntime`/`BossRuntime`/`QuestLog`/`TradeService` into ticks, dawn events, or saves (`test_map.tscn` remains the main scene).
- No rendered/visible Phase 5 tiles, walls, ores, structures, skyreach islets, furniture, liquids, crops, enemies, bosses, NPCs, projectiles, telegraphs, or particles; `ChunkRenderer` still draws only the original placeholder subset. No asset-manifest wiring for placeholder `icon_ref` or telegraph `vfx_id`/`sfx_id` values; no `ProjectileDef` resources exist (`projectile_id` is format-only).
- No `WorldRuntime` snapshot integration for Phase 5 `to_save_data()`/`from_save_data()` state (time/weather, crops, NPCs, quests, boss flags, housing) — those systems serialize internally and are unit-tested, but are not yet wired into `SaveSchema`/`SaveService` game saves.
- No background worker-thread chunk generation (`WorkerThreadPool`) wired — `TerrainGenerator.generate_chunk` runs on the caller thread in tests/benchmark; no 300 s autosave timer or Android background-save lifecycle.
- No UI screens/HUD/menus, touch/controller input mapping, aim pointer, accessibility options, English/Thai localization tables, audio, or VFX; no player death/respawn 3 s scene flow; fishing timing minigame UI; meal/potion use-trigger flow; campfire lit state.
- No exported PC/Android build, install, or device test; no display/GPU rendering verification; no production assets (placeholder art only); no active CI workflow.
- Multiplayer, world events/disasters, automation, vehicles, space, and other long-term features remain post-1.0 backlog only.

## Verified environment (2026-12-16, unchanged)

- Host: Android 16 userspace, aarch64 (arm64-v8a), Linux kernel 6.1, 8 CPU cores, ~11 GiB RAM.
- Tools: Git, GitHub CLI, OpenCode, Node, npm, pnpm, Python, OpenJDK 21, `proot-distro` (Ubuntu 24.04 container).
- Engine: Godot `4.8-stable` Linux arm64 release archive (official, SHA-512 verified), run headless through the glibc loader.
- Apple/Windows/macOS engines, Android export SDK/templates, PC export templates: not installed/verified.

## Verification status

- Automated tests: **92 passed, 0 failed** (`tests/run_tests.gd`, 540,266 assertions, 22 files, exit 0); intentional failing selfcheck exits 1.
- Content validation: `tools/validate_content.gd` exit 0 with `errors=0 min_errors=0` and `1.0 content minimums: PASSED`.
- Boot smoke: headless main scene, 600 frames at fixed-fps 60, exit 0 (not a display/performance test).
- Headless CPU logic benchmark: `tools/benchmark_phase5.gd` exit 0 (values and device caveats in `docs/PHASE_5_REPORT.md`); **not** rendering/GPU/FPS measurements.
- Independent review: see `docs/PHASE_5_REPORT.md` §4.
- Device/display/export tests: not run (no display/GUI verification possible here; no exports built).

## Blockers / risks

1. **Phase gate:** Phase 6 cannot begin until the user replies `(ok)` after reviewing the Phase 5 report.
2. **Editor import/GUI unverified on this device:** Godot editor/import crashes in this Android/proot environment; headless game/tests work via glibc loader. A local handwritten `.godot/global_script_class_cache.cfg` (updated locally to 61 entries including `TelegraphDef`) is required here for `class_name` resolution; PNG import is not exercised (runtime raw-image fallback is used).
3. **Display/rendering/input not verified:** headless boot does not prove visuals, pixel-art appearance, actual input mapping in a window, camera smoothness, or frame pacing.
4. **Android/PC export toolchain unverified:** export templates and Android SDK/JDK/signing are not set up; no APK/PC build exists.
5. **Content scope:** 1.0 data minimums now pass the validator and are covered by tests, but content integration (UI text keys, art/audio manifests, item use triggers, progression/balance tuning) remains Phase 6–7 work; no placeholder logic is claimed as complete.
6. **Performance targets:** budgets remain unmeasured goals on target PC/Android hardware; Phase 5 numbers are headless logic timings on this device, not display FPS.
7. **Pre-release saves:** Phase 5 system save/load methods are unit-tested, but full save integration for Phase 5 state and release save compatibility remain Phase 6+/1.0 work.

## Next step

On user `(ok)` at the Phase 5 gate: begin Phase 6 (UI and Presentation) per `docs/ROADMAP.md` — menus/HUD/screens, input & touch controls, animation/audio/VFX integration, localization scaffolding, and `WorldRuntime` scene wiring — then stop for the next `(ok)`. Until then, Phase 6 is not started.
