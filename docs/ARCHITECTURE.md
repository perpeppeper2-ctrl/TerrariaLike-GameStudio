# Architecture — Planned Modular Design

**Status:** Planned architecture for Phase 1 refinement and Phase 2+ implementation. **No runtime code exists yet.** This document defines boundaries so implementation does not collapse into one script.

## 1. Engine and language

- **Engine:** Godot 4.x (target `4.8-stable`), pinned in Phase 2 after installation verification.
- **Language:** Typed GDScript 2.0 for gameplay and tooling. C# is not used initially (heavier build/runtime footprint on Android, no demonstrated need). Revisit only if profiling proves a hot path GDScript cannot meet.
- **Renderer:** Godot 2D renderer tuned for pixel art; avoid features that break pixel alignment or mobile GPU budgets.

## 2. Guiding principles

1. **Modular by gameplay domain.** Each module owns its data, logic, scenes, and tests; modules interact through small explicit interfaces, signals/events, or data payloads.
2. **Data-driven content.** Items, tiles, recipes, enemies, recipes, biomes, loot tables, and quests are definitions loaded by systems, not hard-coded spread across logic.
3. **Server/authority-ready boundaries.** Core simulation does not depend on rendering or input. This keeps single-player deterministic/testable and leaves room for authoritative multiplayer later.
4. **Performance first.** Chunk streaming, batched rendering, object pooling, culling, and dirty-only saves are architectural requirements.
5. **Save safety is non-negotiable.** Versioned, checksummed, atomic writes with backups and migrations.
6. **No premature frameworks.** Use engine features and small, clear scripts before inventing generic systems.

## 3. Planned repository/module layout

```text
game/
├── project.godot
├── core/            # app lifecycle, events, config, math/grid utilities, registry
├── player/          # input mapping, movement, camera, stats, interaction
├── world/           # world state, tile access API, world generation orchestration
├── terrain/         # tile definitions, biome/noise/terrain generators, tile rules
├── chunks/          # chunk data, loading/unloading, dirty tracking, meshing/rendering
├── inventory/       # inventory containers, hotbar, equipment slots, item stacks
├── items/           # item definitions, registry, pickup/use behavior hooks
├── crafting/        # recipes, workstations, recipe matching/crafting
├── combat/          # damage, hitboxes, health, status effects, projectiles
├── enemies/         # enemy definitions, spawn manager, enemy AI behaviors
├── npc/             # NPC schedules, dialogue/trade hooks, pathfinding helpers
├── ui/              # menus, HUD, inventory/crafting UI, touch controls, themes
├── audio/           # music/ambience/SFX buses and playback services
├── save_system/     # serialization, checksums, backups, migrations
├── networking/      # future: protocol, server authority, replication (not in first runtime)
└── assets/          # imported art/audio/fonts (with license registry)
```

`tests/` mirrors modules. `tools/` holds validation/import/build scripts. Exact file names are chosen in Phase 2 and documented before coding.

## 4. Module responsibilities and boundaries

| Module | Owns | Must not own |
| --- | --- | --- |
| Core | Bootstrapping, shared events, registry access, settings, time/world clock, deterministic RNG helpers | Gameplay rules, UI layout |
| Player | Player entity composition, movement/jump/collision controller, camera rig, input intent, interaction selection | Tile storage, inventory rules, enemy AI |
| World / Terrain / Chunks | World model, tile IDs, chunk data, generators, streaming, tile edits, collision queries, background/wall layers | Player state, item definitions, UI |
| Items / Inventory / Crafting | Item registry/definitions, stacks/containers, equipment, recipes, workstation rules | World generation, rendering internals |
| Combat | Damage calculation, hit/hurtboxes, status effects, projectiles, death events | Enemy-specific AI, UI bars |
| Enemies | Enemy instances, AI state machines/behaviors, spawn management, loot hooks | Global world generation, save file format |
| NPC | NPC definitions, schedule/interaction/trade hooks, simple bounded pathfinding | Server/network transport |
| UI | Screens/panels, HUD, input adaptation, localization bindings, UI-scale/safe-area handling | Gameplay state mutation without going through public interfaces |
| Audio | Buses, music/ambience crossfade, SFX pooling, volume settings | Gameplay decisions |
| SaveSystem | World/player save schema, serialization codecs, checksums, backup/restore, migrations | Ad-hoc gameplay logic |
| Networking (future) | Protocol versioning, session transport, replication/interests, server validation | Trusting client-authoritative state |

## 5. Dependency direction

```text
ui ──► player / inventory / crafting / world APIs ──► core
input ──► player
enemies / npc / combat ──► world query APIs, core
inventory / crafting / items ──► core (registry) + world API (for placement hooks)
save_system ──► serializable module APIs (no UI nodes)
networking (future) ──► simulation APIs, never reverse
```

Rules:

- Lower-level modules never import UI or scenes from higher-level modules.
- Cross-module communication uses explicit typed interfaces, signals/events, or plain data payloads. Avoid reaching across the scene tree with fragile absolute node paths.
- Global autoloads are limited to app-level services (for example GameState, EventBus, SaveService, ContentRegistry) and contain no domain rules that belong in a module. Final autoload list is fixed in Phase 2.
- Circular dependencies between modules are architectural defects and must be resolved before merge.
- Each module can be unit-tested headlessly without rendering where practical.

## 6. Data model (planned)

### Tiles and chunks

- Tile ID is an integer index into a content registry; invalid/air ID is explicit.
- A chunk stores tile layers (foreground block, background wall, liquid if used), damage/meta data, and a `dirty` flag.
- Chunk coordinates index fixed-size chunks (proposed 32×32 tiles; confirmed in Phase 1/2).
- Tile edits go through the World API, which marks the affected chunk dirty and updates collision/render data.
- World model is independent of the nodes that render it, enabling tests, save/load, and future server use.

### Content definitions

- Typed Godot `Resource` definitions (`.tres`) with stable string IDs for items, tiles, recipes, enemies, NPCs, biomes, loot tables. Registries validate duplicate IDs, missing references, and invalid ranges at startup and in CI/tool checks.
- Runtime state is kept separate from immutable definitions.
- Content additions should require data + minimal or no code.

### Entities

- Composition over deep inheritance: entities combine small components/behaviors (movement, health, hitbox, inventory, AI) where it reduces coupling.
- Enemy/NPC behavior is selected from reusable behavior units driven by timers/state machines, not a monolithic `_process` per type.
- Spawn/pathfinding work is budgeted and spread across frames or ticks; no unbounded per-frame searches across the world.

## 7. World generation and streaming

- Pipeline: seed → biome/climate map → surface height/terrain → caves/ores/features → structures/ruins → validation pass.
- Deterministic per-seed generation with separate RNG streams per subsystem so adding content does not reshuffle everything unexpectedly.
- Chunk manager loads/generates chunks around the player/camera with hysteresis; unloads far chunks after flushing dirty data to the save layer.
- Generation/loading work must be time-sliced or threaded where safe; render/collision readiness is handled explicitly so the player never falls through unloaded terrain.
- Off-screen chunks are not rendered. Only visible/modified chunks are saved; unchanged chunks are regenerated from seed + version.

## 8. Save system architecture

- Versioned schema with `save_version` and migration steps; unknown newer versions are rejected with a clear message instead of corrupting data.
- Writes go to a temporary file, are flushed, validated, then atomically replace the previous save; previous good save is retained as a backup/rotation slot.
- Integrity check (checksum) detects truncation/corruption; restore UI offers the newest valid backup.
- Save only changed chunks/state (dirty chunks) plus world metadata and player/world entities.
- Local saves work fully offline. Cloud saves, if added, use explicit sync metadata and conflict handling; never silently overwrite newer data.
- Saves are never modified in place while another save is in progress; load errors are recoverable, not crash-only.

## 9. Performance architecture

- Rendering: chunk-based batched tile drawing; texture atlases; cull off-screen tiles/entities/particles; avoid per-tile nodes.
- Simulation: tick-based CPU work with budgets; pooled projectiles/particles/damage numbers/spawned nodes; avoid per-frame allocations in hot loops.
- Lighting/weather/particles: optional quality tiers; mobile low tier reduces particle counts/lighting updates before touching gameplay logic.
- Automation/economy/AI: event/interval-driven simulation; sleep entities outside active range; never simulate every machine or NPC at full rate every frame.
- Save only dirty chunks; load only nearby chunks.
- Profiling gates: benchmark scenes/tests and record results before/after optimization in Phase 7+.

## 10. Input, UI, and localization

- Input intents abstract keyboard/mouse, controller, and touch/mobile controls; gameplay reads intents, not raw keys.
- UI scales with safe-area and aspect-ratio handling; portrait/landscape policy set in Phase 1/6; touch controls hide automatically when a physical controller/keyboard is active and can be configured manually.
- User-facing strings use translation keys from the start; layout tolerates longer translations.

## 11. Networking (future extension)

- Keep simulation/state queries separate from presentation now.
- If multiplayer enters scope, prefer server-authoritative simulation: clients send inputs/intents, server validates and replicates relevant state; clients predict/interpolate only where safe.
- Versioned protocol, interest management around players, delta chunk updates, rate limits, permission checks, and server-side validation of movement/inventory/crafting/combat. Never trust client-reported loot, damage, or currency.
- No credentials/secrets in the client. No network code is added before its phase is approved.

## 12. Architecture Decision Records

- [`decisions/0001-engine-selection.md`](decisions/0001-engine-selection.md) — Godot 4 selection (proposed).
- Further ADRs (data format, save format, input abstraction, multiplayer scope) are Phase 1 deliverables.
