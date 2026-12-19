# Architecture — v1.0 Phase 1

**Status:** Phase 1 architecture approved by user `(ok)` at the Phase 1 gate (2026-12-16). Phases 2–5 implement bounded pure-system/data subsets (see `docs/PHASE_2_REPORT.md` … `docs/PHASE_5_REPORT.md`); the rest of this document remains the blueprint for Phases 6–8. Changes require an ADR or documented architecture update.

## 1. Engine and language

- **Engine:** Godot **4.8-stable** (pinned; ADR-0001 accepted at Phase 0). Verification/installation is Phase 2.
- **Language:** typed **GDScript 2.0**, non-mono build (ADR-0002).
- **Renderer:** Godot 2D renderer; logical resolution 640×360, nearest-neighbor pixel filtering, aspect-aware scaling (`canvas_items`, aspect `expand`; validated on devices in Phase 2/8).
- **Physics/simulation:** 60 Hz physics tick; gameplay logic driven by explicit ticks/events, not render frame timing.

## 2. Principles

1. **Simulation separate from presentation.** World state, inventory, combat, AI, and saves must not depend on nodes/rendering/input devices.
2. **Modular by domain.** Each module owns its data, rules, scenes, and tests; cross-module access only through documented interfaces/events.
3. **Data-driven content.** Definitions are typed `.tres` resources with stable string IDs validated at startup/tool time (ADR-0003).
4. **Performance by construction.** Chunk streaming, batched rendering, pooling, interval-driven AI/automation, dirty-only saves.
5. **Save safety is non-negotiable.** Versioned, checksummed, atomic, backed-up, migratable (ADR-0004, `docs/SAVE_FORMAT.md`).
6. **No speculative frameworks.** Use engine features and small explicit code; no abstractions for deferred multiplayer/automation/modding.

## 3. Project layout (Phase 2+)

```text
game/
├── project.godot
├── data/                      # .tres definitions: tiles/, walls/, liquids/, items/, recipes/, stations/, biomes/, enemies/, bosses/, npcs/, skills/, statuses/, loot/, quests/, weather/, crops/, fish_tables/
├── core/                      # App autoload, ContentDB, GameEvents, SettingsStore, grid/math, hashing, RNG streams
├── player/                    # input router, movement controller, camera, player state, interaction
│   └── input/
├── world/                     # WorldState, WorldRuntime, TimeWeather, SpawnDirector, InteractionService, structure placement, housing validator
├── terrain/                   # pure TerrainGenerator pipeline (worker-safe), biome/ore/cave logic
├── chunks/                    # ChunkData, ChunkStreamer, ChunkRenderer, dirty tracking, ChunkCodec integration
├── inventory/                 # InventoryContainer, EquipmentState, slot moves
├── items/                     # ItemDef, ItemRegistry, pickup/use hooks
├── crafting/                  # RecipeDef, CraftingService, station proximity
├── combat/                    # HealthComponent, DamageResolver, projectiles, status effects
├── enemies/                   # EnemyDef, EnemyRuntime, behavior states, EnemyDirector (boss encounters/adds), spawning hooks
├── npc/                       # NpcDef, NpcRuntime, schedule, trade, quest hooks
├── quests/                    # QuestDef, QuestLog, objective tracking, notice board
├── ui/                        # UIRouter, screens, HUD, widgets, theme, touch controls, localization helpers
├── audio/                     # AudioDirector, buses, SFX pool, music/ambience
├── save_system/               # SaveService (autoload facade), SaveRepository, SaveCodec, atomic/backup/migration, snapshot serializers
├── networking/                # placeholder only in 1.0 (README; no protocol code)
└── assets/                    # font/, sprites/, tilesets/, backgrounds/, ui/, vfx/, audio/ (license-tracked)
tests/
├── unit/ ..., integration/ ..., fixtures/, run_tests.gd (Phase 2 runner)
tools/
└── validate_content.gd, build helpers, license/link checks (Phase 2+)
```

## 4. Module ownership and boundaries

| Module | Owns | Does not own |
| --- | --- | --- |
| `core` | Boot, scene routing, settings, content registry, event bus, shared pure helpers | Gameplay rules, UI layout |
| `data` + domain registries | Typed definitions; IDs validated by `ContentDB` | Mutable runtime state |
| `player` | Input intents, movement/jump/collision/camera, player stats/skills/actions | World storage, inventory rules, enemy AI |
| `world` / `terrain` / `chunks` | World model, generation, streaming, tile/wall/liquid edits, collision queries, `InteractionService` (range/context dispatch), ambient spawning (`SpawnDirector`), time/weather, housing validation | Item definitions, UI, rendering of entities |
| `inventory` / `items` / `crafting` | Item defs, stacks/containers/equipment, recipes/stations, crafting atomicity | World storage, UI nodes |
| `combat` | Health, damage formula, hit/hurtboxes, status effects, projectiles, death events | Enemy AI, UI bars |
| `enemies` | Enemy runtimes/behaviors, `EnemyDirector` boss fights/adds/arena state, spawning hooks | Ambient spawn caps (`SpawnDirector`), save format internals, UI screens |
| `npc` / `quests` | NPC schedules/trade/recruitment, quest state/objectives | Save format internals, UI screens |
| `ui` | Screens/HUD/widgets, touch controls, localization display, UI scale/safe area | Direct gameplay state mutation |
| `audio` | Audio buses, music/ambience crossfades, pooled SFX, volume settings | Gameplay decisions |
| `save_system` | Save container schema, atomic writes, backups, integrity checks, migrations, slot listing | Ad-hoc gameplay logic; UI dialogs |
| `networking` (deferred) | Nothing in 1.0. Future: protocol, sessions, replication, server validation | — |

## 5. Autoloads (final for 1.0)

Exactly five autoloads, app-level only:

1. **`SettingsStore`** — loads/saves `user://settings.cfg` (video, audio, controls, accessibility, language); emits `setting_changed(key, value)`. No gameplay state.
2. **`ContentDB`** — loads all `.tres` definitions at boot, validates IDs/references/ranges, exposes read-only typed registries. No mutable runtime state.
3. **`GameEvents`** — typed signal bus only, no state and no logic. Signals include `world_tile_changed`, `inventory_changed`, `item_crafted`, `entity_damaged`, `entity_died`, `player_leveled_up`, `boss_defeated`, `quest_progressed`, `day_started`, `weather_changed`, `play_sfx`, `save_finished`.
4. **`SaveService`** — app-level facade for save/load/list/restore; delegates encoding/atomic IO to `save_system`. Never called from worker threads directly; snapshots are prepared on the main thread.
5. **`App`** — boot sequence, scene stack transitions (menu ↔ game), pause state, quit/background-save coordination. Loaded last.

Autoload order: `SettingsStore`, `ContentDB`, `GameEvents`, `SaveService`, `App`.

**Phase 3 implementation note:** `SettingsStore`, `ContentDB`, `GameEvents`, and `SaveService` (first four of the five autoloads) are registered in `game/project.godot`; `App` remains for Phase 4+. `SaveService` reads `/root/ContentDB` and emits to `/root/GameEvents` only when `is_inside_tree()` is true so pure/standalone unit tests remain decoupled.

**Phase 5 implementation note:** world/simulation content is implemented as pure `RefCounted`/static modules without scene nodes or autoloads: `BiomeDef`, `WallDef`, `WeatherDef`, `CropDef`, `FishTableDef`, `BossDef`, `NpcDef`, `QuestDef`, `TimeWeather`, `SpawnDirector`, `LiquidSimulator`, `HousingValidator`, `CropSystem`, `FishingSystem`, `BossRuntime`, `NpcRuntime`, `TradeService`, `QuestLog`, `WorldStructures`, and `TerrainGenerator` ore/structure integration. `WorldRuntime` (scene orchestration tick) and worker-thread chunk generation offload are not implemented yet.

**Phase 6 implementation note (2026-12-18):** `App` is registered as the fifth and final autoload (`SettingsStore`, `ContentDB`, `GameEvents`, `SaveService`, `App`). Added headless-testable modules `LocalizationService`, `InputBindings`, `TouchLayout`, `UiLayout`, `GameUI`, `GameSession`, `AudioDirector`, and `PresentationDirector`; `test_map.gd` mounts the UI layer and calls `GameSession.tick(delta)`. There is still no `WorldRuntime` scene orchestrator/live gameplay integration, worker-thread chunk generation, or real display/input/audio hardware verification; see `docs/PHASE_6_REPORT.md`.

**Post-Phase 8 live-world implementation note (2026-12-19):** `game/world/world_runtime.gd` is the active `WorldRuntime` node owned by `TestMap`, currently orchestrating `WorldState`, `ChunkStreamer`, `InteractionService`, `LiquidSimulator`, and `ChunkRenderer` nodes with player world binding, touch aiming filtered against `TouchLayout` (emulated touch-mouse events ignored; physical mouse aiming unfiltered), and chunk edit persistence through `GameSession`. `TimeWeather`/session state remain in `GameSession`; `SpawnDirector`, live enemies/bosses/projectiles, NPC schedules, crops/fishing, chests, and worker-thread chunk generation are not yet driven by `WorldRuntime`. Headless only; see `docs/PHASE_8_REPORT.md` §7.

Any additional singleton requires an architecture update and Lead approval. World/runtime systems (`WorldRuntime`, `AudioDirector`, `UIRouter`) are nodes owned by the active game scene, not autoloads.

## 6. Interfaces and data contracts

Names below are contracts; exact GDScript signatures are finalized in Phase 2 and documented in code/tests.

### World and chunks

- `WorldState` (pure data): `get_tile(pos) -> StringName`, `set_tile(pos, tile_id) -> EditResult`, `get_wall(pos)`, `set_wall(pos, wall_id)`, `get_liquid(pos)`, `set_liquid(pos, liquid)`, `is_solid(pos) -> bool`, `is_loaded(pos) -> bool`. Every tile/wall/liquid edit marks the chunk dirty and emits `world_tile_changed`.
  - **Phase 2 deviation (documented):** every `set_tile`/`set_wall`/`set_liquid` edit marks the chunk dirty, but only `set_tile` emits a change signal, and it is `WorldState`'s own `world_tile_changed` (the `GameEvents.world_tile_changed` autoload signal is declared for the Phase 3 runtime bridge and not emitted yet). Wall/liquid change events are deferred.
- `WorldRuntime` (scene node): owns `WorldState`, `ChunkStreamer`, `ChunkRenderer`, `TimeWeather`, `SpawnDirector`, `InteractionService`; coordinates the main-thread simulation tick. **Implementation note:** current `game/world/world_runtime.gd` owns `WorldState`/`ChunkStreamer`/`InteractionService`/`LiquidSimulator`/`ChunkRenderer`; `TimeWeather` remains in `GameSession` and `SpawnDirector` is not yet attached.
- `InteractionService`: validates context/reach (4 tiles for stations/chests/NPCs/doors/beds, plus tile till/harvest interactions) and dispatches requests to `WorldState`, `InventoryContainer`, `CraftingService`, or NPC/quest systems; never mutates UI state directly.
- `TerrainGenerator` (pure, worker-safe): `generate_chunk(seed, size, generator_version, chunk_coord) -> ChunkData`. No scene-tree/autoload access, no shared mutable state. Deterministic RNG streams per `docs/WORLD_DESIGN.md`.
- `ChunkData`: 32×32 tile/wall/liquid arrays + dirty flag + metadata; constants `TILE=16`, `CHUNK=32`. Save palette mapping handled by `ChunkCodec`.
- `ChunkStreamer`: load radius 3 chunks around camera, keep/unload after leaving radius 5 (hysteresis); load/generate priority nearest-first; unload only marks modified chunks as pending dirty data in memory and **never writes to disk directly** — chunk bytes reach disk only in the next staged save commit through `SaveService` (`docs/SAVE_FORMAT.md` §6); unloaded collision is treated as solid outside the loaded region to prevent falling through; world boundary tiles are unbreakable.
- Worker pipeline: generation/decompression/checksum via `WorkerThreadPool`; at most `min(4, CPU-1)` concurrent worker tasks on desktop and **2 on Android/iOS/mobile**; results applied on main thread only if chunk generation epoch/version still matches; render meshes built on main thread, max 2 chunk applies per frame to avoid hitches.

### Player input and movement

- `InputIntent` snapshot fields: `move_x: float`, `jump_pressed`, `jump_held`, `primary_pressed`, `primary_held`, `secondary_pressed`, `secondary_held`, `interact_pressed`, `dash_pressed`, `skill_1_pressed`, `skill_2_pressed`, `hotbar_select: int` (-1 when unchanged, 0–9 on direct selection), `hotbar_delta: int` (-1/0/+1 cycle step for prev/next, applied modulo 10), `inventory_pressed`, `map_pressed`, `pause_pressed`, `aim_pointer: Vector2?` (world position when pointer aiming is active), `aim_axis: Vector2` (right-stick aim direction, zero when inactive).
- `InputRouter` maps keyboard/mouse, controller, and touch controls to `InputIntent`. Gameplay code reads only `InputIntent`, never raw device events/InputMap actions. UI screens consume UI events directly.
- `PlayerController` consumes intents on physics ticks, calls `WorldState` collision queries, and never edits tiles/inventory directly — it issues requests to systems (e.g., `InteractionService`, `InventoryContainer`, `CraftingService`).

### Inventory, equipment, crafting

- `InventoryContainer` (RefCounted/Resource, UI-independent): slots array of `ItemStack {item_id: StringName, count: int}` or empty; methods `add_item(item_id, count) -> int` (returns remainder), `remove_item(item_id, count) -> bool`, `can_add(item_id, count) -> int`, `move_slot(from_index, to_index) -> bool`, `split_stack(index, count) -> bool`; signal `changed`.
- Player inventory is the single source of truth: first 10 slots = hotbar view + 30 backpack slots (40 total). `EquipmentState` holds 5 slots (head/body/legs/accessory_1/accessory_2) with validation by `equip_slot` in `ItemDef`; equipment stat aggregation is pure/testable.
- `CraftingService`: `check(recipe_id, inventory, station_ids: Array[StringName], flags) -> CraftCheck {ok, missing}`; `craft(recipe_id, ...) -> CraftResult`. Atomic rule: consume inputs only after all validation passes and output can fully fit; no partial crafting; one `item_crafted` event on success.
- Chests use the same `InventoryContainer` (20 slots) with persistent `container_id`; transfer operations are atomic and testable.

### Combat and entities

- `HealthComponent` holds `current_hp`, `max_hp`, `status_effects`; emits `damaged`/`died` through owning entity → `GameEvents`.
- `DamageRequest {source_id, target_id, base_damage, damage_type, knockback, status_effects, tags}`; `DamageResolver.apply(target_stats, request) -> DamageResult {final_damage, killed, applied_statuses}` using the GDD formula. Pure and unit-tested.
- Entities use composition (movement, health, hitbox, sprite, AI behavior) rather than deep inheritance. Enemy/NPC behaviors are state machines updated on tick intervals; bounded pathfinding (A* grid queries limited in nodes/time, no global scans).
- Boss fights are state machines with explicit phases/telegraph timers; `EnemyDirector` owns the encounter, adds (≤6), and arena seal state, while `WorldRuntime` applies collision gates and `WorldState` persists defeat flags.

### NPC, housing, quests, trade

- `HousingValidator.is_valid_room(region_rect or anchor_pos) -> HousingResult {valid, reason}`: pure grid flood-fill capped at 300 interior tiles, checks enclosure, background walls, door, light, table, chair, interior 24–300 tiles, reachable door. World edit events schedule revalidation (once per 0.5 s, not every frame).
- `NpcRuntime` state machine: `at_cabin` → `housed` → schedule phases (`work`, `social`, `sleep`); simple waypoint movement within 24 tiles of home, teleport-to-bed fallback if blocked >5 s. Trade stock restocked at `day_started`; prices fixed; `TradeService` validates items/gold atomically.
- `QuestLog` stores quest states (`hidden`, `available`, `active`, `complete`, `turned_in`) and objective progress; objective events are evaluated by data-driven handlers (kill/gather/craft/fish/talk/reach); notice board rotates one task per in-game day deterministically from world seed.

### Save system

- `SaveService.save_slot(slot, snapshot) -> SaveResult`, `load_slot(slot) -> LoadResult {ok, error, snapshot}`, `list_slots() -> Array[SlotInfo]`, `restore_backup(slot, backup_index) -> LoadResult`, `delete_slot(slot) -> bool` (only after explicit UI confirmation; never automated).
- Snapshot is a plain data dictionary of module sections built on the main thread; `save_system` validates and serializes it. Gameplay modules implement `to_save_data()`/`from_save_data()` with schema-version awareness in `save_system` migrations. Format/atomic behavior is specified in `docs/SAVE_FORMAT.md`; autosave every 5 minutes + on pause/quit/background.

### UI, audio, time/weather

- `UIRouter` loads screen scenes under `ui/`; screens call public services (`CraftingService`, `SaveService`, `TradeService`, `SettingsStore`, `QuestLog`) and receive results; no direct world/tile/inventory array mutation. In Survival and Creative single-player, pause menu/inventory/crafting/trade/quest screens pause simulation via `get_tree().paused` with UI set to `PROCESS_MODE_ALWAYS`; HUD stays visible. Closing restores prior state safely.
- `AudioDirector` node listens to `GameEvents.play_sfx` and music/biome/weather state; buses `Master`, `Music`, `Ambience`, `SFX`, `UI`; max 16 desktop / 12 Android high-medium / 8 Android low simultaneous SFX voices, round-robin pool, no per-shot node allocation after warmup.
- `TimeWeather` owns clock (`day`, `time_of_day`), weather state per biome, emitted `day_started`/`weather_changed`; gameplay systems subscribe, UI displays. Clock advances only while gameplay simulation is unpaused.

## 7. Dependency direction

```text
core (no gameplay deps)
  ▲
data/registries, pure helpers
  ▲
world/terrain/chunks ──► inventory/items/crafting ──► player ──► ui
combat ──► enemies/npc/quests ──► player (queries)     audio (listens)
save_system ──► serializers of all modules (called through SaveService)
networking (future) ──► simulation APIs, never reverse
```

Rules:

- Lower modules never reference UI or higher-level scenes. No `get_node("/root/...")` cross-module lookups; use injected references, public APIs, or `GameEvents`.
- Circular module dependencies are defects; resolve before merge. Shared pure utilities live in `core` only when genuinely generic.
- UI/audio may depend on gameplay APIs/events; gameplay never depends on UI/audio nodes.
- `TerrainGenerator` and pure rules must not access autoloads (worker-safe/testable); pass needed data explicitly.

## 8. Rendering and performance architecture

- Tiles are rendered per chunk (batched tilemap/mesh or equivalent Godot 2D batched approach), never as one node per tile. Off-screen chunks are not drawn. Entities/particles outside the camera margin are culled.
- Textures use atlases; sprite frames imported with nearest filtering; layout per `docs/ART_PRODUCTION_PLAN.md`.
- Pool projectiles, particles, damage numbers, drops, and SFX players. Avoid per-frame allocations in hot paths. AI/spawn/liquid updates are budgeted/intervalled; enemies outside active range sleep/despawn per rules.
- Dirty-only saves, chunk streaming, and on-demand mesh rebuilds. Profiling gates in Phase 7 measure chunk streaming, mass tile edits, 100+ entities/projectiles, long sessions, save/load, and low-tier Android quality tiers (`docs/TEST_PLAN.md`).
- Android quality tiers: High/Medium/Low control particle counts, lights, background parallax layers, SFX voices, worker tasks, and render scale; gameplay collision/range/damage logic is identical across tiers.

## 9. Testing seams

- Pure systems (damage, crafting, inventory, housing, save codecs, generators with fixed seeds, time/weather) have deterministic unit tests with no scene tree.
- Integration tests mount headless scenes for world edit + save/load, gather → craft → equip → damage → loot, boss phase transitions with fixed tick steps, pause/save/resume.
- `tests/run_tests.gd` (Phase 2) is an engine-native headless runner; no third-party test addon initially (ADR-0007).
- Every module boundary has an owner in the team table; changes crossing modules require coordination through the Lead.

## 10. Deferred networking boundary

No networking code, protocol, or backend in 1.0. The simulation/presentation split, deterministic seed/versioned world model, and data-driven content IDs keep a future authoritative-server design possible. Any multiplayer feature requires a new ADR and approved scope; client authority is never assumed. See ADR-0006.

## 11. Related documents

`docs/GDD.md`, `docs/WORLD_DESIGN.md`, `docs/DATA_SCHEMAS.md`, `docs/SAVE_FORMAT.md`, `docs/UI_UX_SPEC.md`, `docs/TEST_PLAN.md`, `docs/ACCEPTANCE_CRITERIA.md`, `docs/decisions/0002`–`0007`.
