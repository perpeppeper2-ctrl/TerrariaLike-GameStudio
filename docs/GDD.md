# Game Design Document (GDD) — Draft

**Status:** Phase 0 baseline draft. Detailed design, numbers, and vertical-slice scope are Phase 1 deliverables. Nothing in this document is implemented.
**Working title:** Ultimate 2D Sandbox Adventure
**Genre:** Original 2D side-view pixel-art sandbox survival, crafting, building, exploration, and action RPG
**Platforms:** PC and Android
**Mode:** Offline single-player is the foundation. Online multiplayer is a vision requirement; its release scope is an open Phase 1 decision.

## 1. Vision

A warm, bright, handcrafted pixel-art world that rewards curiosity. Players dig into a layered world, build a home, master survival and crafting, grow a character through combat and exploration, and leave visible marks on the world. The experience must feel original in its world, art, progression, and systems — inspired by the sandbox genre, never copied from another game.

### Design pillars

1. **Dig, build, and change the world.** Every tile matters; the world remembers what the player changes.
2. **Explore because there is always something below or beyond.** Layered biomes, secrets, ruins, and rare events reward curiosity, not grinding.
3. **Grow a character, not just a base.** Classes, skills, equipment, pets, and encounters give multiple viable play styles.
4. **A world that lives.** NPC routines, ecology, weather, seasons, economy, and consequences make the world respond to the player.
5. **Runs well everywhere it ships.** Performance and mobile ergonomics are design constraints from day one, not post-launch fixes.
6. **Original identity.** Original art, names, creatures, story, music, and code only.

## 2. Core gameplay loop

**Explore → Gather → Craft/Build → Survive/Combat → Progress → Unlock new places and systems → Explore again.**

- Moment-to-moment: move, jump, mine, place, fight, loot, interact.
- Session-to-session: craft better gear, expand the base, complete quests, level up, discover biomes and bosses.
- Long-term: master classes, automate production, develop settlements, defeat world threats, and shape the world.

### Game modes

- **Survival Adventure (default):** resources matter, enemies are dangerous, progression is earned, saving and recovery are robust.
- **Creative Mode (clearly separated):** unrestricted building and editing, no survival pressure, separate saves/character state from Survival.
- Additional challenge/PvP modes are expansion scope.

## 3. Player systems

- **Movement:** side-view run, jump, fall, swim, climb/mount later; responsive keyboard/mouse, controller, and touch controls.
- **Health and resources:** health, stamina/energy as needed, mana or class resource, hunger/survival pressures only if they add meaningful decisions (Phase 1 decision).
- **Status effects:** buffs, debuffs, elemental effects, food/potion effects, environmental exposure.
- **Character progression:** levels/experience, class or skill trees, attribute choices, equipment tiers, pet/companion progression, achievements.
- **Character customization:** body/skin tones, hair, clothing, visible armor, accessories, pets and mounts. Cosmetic options must not create unfair advantages.
- **Inventory:** hotbar, inventory slots, equipment slots, stacking, sorting, quick transfer, item rarity/affinity display.
- **Death and recovery:** no permanent data loss; death penalties are balanced and documented; save recovery is separate from gameplay penalties.

## 4. World and exploration

### World structure

- Procedural side-view world with a deterministic seed.
- Surface biomes with distinct terrain, vegetation, enemies, weather, and palettes.
- Layered underground: soil/caves, mineral zones, deep caverns, lava/hell layers, underground biomes and dungeons.
- Special areas: sky islands, oceans and underwater ruins/cities, floating islands, ancient civilizations and abandoned cities, secret locations and treasure, special dimensions/realms.
- Structures and set pieces: villages, houses, camps, ruins, temples, dungeons, arenas, portals.
- Dynamic world: day/night, weather, seasons, hazards/disasters (meteors, earthquakes, storms, eruptions), random/festival events, invasions, and persistent changes caused by the player with restoration options where appropriate.

### Biome identity target

At minimum: deep forest, plains/meadow, desert, snow/mountain, volcanic/hell, cave/mine, ocean/underwater, sky islands, space/alien worlds, and special dimensions. Each biome needs a distinct silhouette, tileset, flora/fauna, hazards, soundscape, and resource set.

### Ecology and discovery

- Rare creatures and hidden species with specific discovery conditions.
- Taming, breeding, training, and evolution of creatures/pets; mounts with distinct handling.
- Monsters can adapt/evolve based on environment; ecosystems react to hunting, harvesting, building, and destruction within tested bounds.
- NPCs have professions, schedules, relationships, memory of events, and reactions; they must run locally without external AI services.

## 5. Survival, gathering, and daily life

- Mining, chopping, harvesting, fishing (location/time/weather-dependent fish), farming, animal husbandry, cooking (recipes, ingredient quality, buffs), alchemy (potions, reagents, effects), and home decoration/furniture/lighting.
- Museum/collection systems for fossils, relics, and rare items.
- Fishing, farming, cooking, and alchemy are optional paths that still feed combat, exploration, and economy.

## 6. Building, technology, and engineering

- Block/tile building, background walls, doors, furniture, lighting, stations, signs, storage, mechanisms.
- Wiring and machines, factories, conveyors, automated miners, transport networks, power generation/storage/distribution.
- Automation must be event/interval-driven where possible, not every machine simulated every frame.
- Vehicles: land vehicles, boats/submarines, trains, airships, aircraft, spacecraft; aerial combat is expansion scope.
- Space stations and off-world bases; alien biomes and creatures.
- World Editor / Creative editing tools, blueprint/schematic save-load, and mod support are planned extensions with versioned file formats.

## 7. Items, crafting, equipment, and combat

- Data-driven item database: materials, tools, weapons, armor, accessories, consumables, placeables, quest items, rare drops.
- Crafting recipes at hand or workstations; recipe discovery/availability; crafting UI shows missing ingredients.
- Equipment tiers, rarity, random affixes/properties, upgrade/repair/refinement, and player-crafted custom weapons from combined materials (advanced system).
- Combat: readable hitboxes, attack windup/active/recovery, knockback, damage types, elemental/magic systems, summons, dodges/blocks as appropriate per class.
- Enemy design: clear silhouettes and attack telegraphs; melee, ranged, flying, casters, elites, summoned adds, environmental threats.
- Bosses: mechanics-driven fights with phases, telegraphs, arena/world effects, unique rewards. **Roster target:** 136 bosses = 132 normal + 3 mega bosses + 1 final boss. Difficulty scale 1–5. No boss is designed or implemented yet; the roster will be built progressively across phases and documented in data tables before implementation.
- PvP/arena, duels, tournaments, guild wars are expansion/online scope.

## 8. Living world, civilization, and economy

- NPC professions and schedules, shops, buying/selling, dynamic prices based on supply/demand within bounded rules.
- Settlements/cities/kingdoms: population, resource administration, defense, development, diplomacy, guilds/factions/alliances/wars (expanded scope).
- Quests: main, side, daily, notice boards; achievements, trophies, secret achievements.
- World events, invasions, catastrophes, restoration choices, and visible consequences of player actions. Multiplayer state conflicts must be prevented by server authority when online.

## 9. Multiplayer, community, and online services (vision; scope decision in Phase 1)

- Online co-op and PvP, host/join, dedicated server or host model, chat, item trading, cross-platform Android/PC, world/map sharing, permissions/moderation, anti-cheat at server authority.
- Community sharing: worlds, maps, builds, custom dungeons/challenges, photo mode.
- Local-first: offline play must not require an account or cloud service. Cloud save is optional and must handle version conflicts, backup, and restore.
- Security: server validates important state; no secrets embedded in the client; rate limiting; report/block/moderation tools; minimal personal data collection.
- Network bandwidth is budgeted: interest-managed chunk/tile sync, compression, delta updates, interpolation/prediction where safe, throttled updates.

## 10. UI, UX, audio, and accessibility

- Main menu, world/character creation, loading, pause, settings, HUD, hotbar, inventory, crafting, equipment, map/minimap, quests, skills, NPC trade, chat, photo mode, Creative/World Editor panels.
- Touch-first mobile controls (movable virtual stick/buttons, configurable layout, safe areas, notches, multiple aspect ratios) plus keyboard/mouse and controller.
- Responsive UI scaling, readable contrast, colorblind-safe signals beyond color alone, subtitle options, vibration toggle, rebindable controls, text size, screen shake toggle.
- Original music and sound effects per biome/state; ambience, weather, combat feedback, UI sounds. Audio must be optional and performance-aware.

## 11. Art direction

Original 2D pixel art with a clear grid, readable silhouettes, strong biome color language, layered parallax backgrounds, restrained particles/lighting, and a consistent UI icon family. Full details are in `docs/ART_BIBLE.md`. Concept/mockup images are references only; only engine-ready files in `game/` with documented licenses count as real assets.

## 12. Delivery strategy

The full vision is long-term. The first shippable version should be a polished **vertical slice** of the core loop on PC and Android before expanding breadth. Proposed progression (subject to Phase 1 approval):

1. **Playable core:** movement, collision, camera, tile world, mining/placing, one biome, day/night, basic inventory/hotbar, one enemy, health/death/respawn, save/load, minimal HUD and menus.
2. **First loop:** crafting, equipment, a few resources, world-generation variety, a cave layer, a simple boss or elite encounter, basic audio/VFX.
3. **Content breadth:** more biomes, enemies/NPCs, farming/cooking, quests, etc., added in vertical increments with tests and profiling.
4. **Advanced systems:** automation, vehicles, multi-dimension travel, civilization/economy, multiplayer, community features, mod support — only after the core is stable and performance budgets are verified.

## 13. Open design decisions for Phase 1

- Exact scope of the first vertical slice and 1.0 release.
- Whether multiplayer is in 1.0 or a post-1.0 expansion; server/host architecture choice if in scope.
- Survival pressure model (hunger/thirst/stamina) and death penalties.
- Combat feel: real-time action baseline, targeting/aiming on touch, class/skill tree structure.
- World scale, chunk size, biome count, and boss roster sequencing for 1.0.
- Data authoring format and modding boundaries.
- Target Android hardware tiers and measurable FPS/memory budgets.
