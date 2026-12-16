# Game Design Document (GDD) — v1.0 Phase 1

**Status:** Phase 1 design approved by user `(ok)` at the Phase 1 gate (2026-12-16). No gameplay feature described here is implemented unless `DEVELOPMENT_STATUS.md` says so; Phase 2 delivered only the headless core-foundation subset. Implementation occurs in approved Phases 3–6 and must be verified in Phase 7.
**Working title:** Ultimate 2D Sandbox Adventure · **Repository:** `TerrariaLike-GameStudio`
**Genre:** Original 2D side-view pixel-art sandbox survival, crafting, building, exploration, and action RPG
**Platforms (1.0 target):** PC (Windows/Linux x86_64) and Android (arm64-v8a, Android 8.0+); exact export verification in Phase 8
**Mode (1.0):** Offline single-player only — Survival Adventure and Creative Mode

## 1. Vision and pillars

A warm, bright, handcrafted pixel-art world that rewards curiosity. Players dig into a layered world, build a home, survive hazards, craft and fight, grow a character, and leave visible marks on the world. Inspired by the sandbox genre only; no copied code, names, art, maps, or distinctive content.

1. **Dig, build, change the world** — every tile edit persists; the world remembers.
2. **Explore because something is always below or beyond** — layered biomes, ruins, secrets, and bosses reward curiosity.
3. **Grow a character, not just a base** — three disciplines, gear tiers, skills, and boss rewards support different play styles.
4. **A world that lives** — day/night, weather, hazards, NPC schedules, ecology, and quests respond to the player within bounded, testable rules.
5. **Runs well on the devices we ship to** — 60 FPS target on capable hardware, 30 FPS target on low-tier Android; measured, not assumed.
6. **Original identity and honest scope** — 1.0 ships the complete core loop below; the larger vision is an explicit post-1.0 backlog.

## 2. 1.0 scope and explicit deferrals

### Included in 1.0

| Area | 1.0 commitment |
| --- | --- |
| World | Finite seeded procedural world (Standard 2048×512 tiles; Large 4096×768); 5 biomes; 3 underground depth bands; skyreach islets; caves, ores, liquids, structures, secrets; chunk streaming; dirty-only persistence |
| Modes | Survival Adventure; Creative Mode (clearly separated saves, flight, invulnerability, instant mining, full item palette) |
| Player | Side-view movement, jump, collision, camera, health/stamina/mana, level cap 30, 3 disciplines with skill trees, 5 equipment slots, hotbar 10 + backpack 30, status effects, hazards, death/respawn |
| Combat | Real-time action combat; melee/ranged/magic weapon classes; readable telegraphs; 20 regular enemy types; 5 bosses |
| World content | 5 biomes (Verdant Woods, Sunscar Desert, Frostpeak Range, Cinder Peaks, Hollow Deep); day/night with weather and biome hazards; 3 structure families plus skyreach islets; 5 bosses (one per biome) |
| Gathering/crafting | Mining, chopping, placing blocks/walls, 6 material sets across tiers 0–4, 8 crafting stations (including hand crafting), 18 tiered tools + Driftwood Rod, 18 tiered weapons + 3 boss weapons, 18 armor pieces, 7 accessories, boss-unique rewards, ≥50 recipes |
| Daily life | Farming (4 crops), fishing (6 fish by biome/time), cooking (8 meals with buffs), alchemy (6 potions), basic NPC housing validation |
| NPC/world | 6 recruitable NPCs with daily schedules, fixed-price shops refreshed daily, housing requirement; main quest chain, one side quest per NPC, notice board tasks; no dynamic economy simulation in 1.0 |
| Presentation | Pixel-art direction, UI flows, English + Thai localization, touch/keyboard/mouse/controller input, accessibility options, original audio/VFX plan |
| Saves | 4 local save slots; autosave + manual save; atomic writes, checksums, 2 rotated backups, corruption recovery, migrations; offline-only |
| Platforms | PC + Android export targets; performance budgets and profiling plan |

### Deferred to post-1.0 (still part of long-term vision)

Multiplayer/PvP/guilds/chat/trading, dedicated servers, server anti-cheat, cloud saves, community sharing, mod support, full World Editor/dungeon editor, custom dungeon sharing, full 136-boss roster (132 normal + 3 mega + 1 final) and their world effects, complex boss roster mechanics beyond the 5 launch bosses, automation/factories/conveyors/power networks, vehicles (boats/trains/airships/aircraft/spacecraft), space/off-world bases, additional dimensions/time travel, full seasons and large-scale ecology simulation, dynamic supply/demand economy, city/kingdom management, achievements/trophies, photo mode, replay, random world disasters/invasions beyond weather/hazards, rare creature taming/breeding/evolution, mounts/pets beyond any limited cosmetic scope (none promised in 1.0), full character body customization beyond palette/hair/armor layers as scoped in the art plan, extra languages beyond English/Thai.

**Boss roster rule:** The 136-boss target is retained for the long-term vision. 1.0 ships **5 original bosses** (section 6). Adding any further boss requires its own design table, telegraph/phase spec, original assets, tests, and an approved scope change; no unimplemented boss is counted as shipped.

## 3. Core loop and game modes

**Explore → Gather → Craft/Build → Survive/Combat → Progress → Unlock new areas → Explore again.**

- **Survival Adventure:** resource gathering, crafting, combat, hazards, NPCs/quests, bosses. Death respawns at the last bed or world spawn with all items kept; 60-second **Weakened** debuff (−10% damage dealt) then expires. No forced hunger or thirst bars; food provides positive buffs.
- **Creative Mode:** selected at world creation, stored in the save and never mixed with Survival state. Flight toggle, invulnerability to damage/hazards, instant mining/placing, full item palette. Creative saves do not grant Survival progression or quest credit.

## 4. Player systems

### 4.1 Attributes and progression

- Base at level 1: 100 max HP, 100 stamina, 50 mana, no defense.
- Each level gained (2–30): +5 max HP, +2 max stamina, +2 max mana; refill all three on level-up. Level 30 totals: 245 HP, 158 stamina, 108 mana.
- XP to next level from level `L` to `L+1`: `100 + 50 × (L − 1)`. XP sources: regular enemies (`8 + 6 × threat_tier`, tiers 1–5), bosses (250 / 400 / 550 / 700 / 1000), side quests (100–250), first-time boss/area discoveries as defined in data. Balance values are data-driven and may be tuned in Phase 7 with documented updates.
- Stamina is spent by tools (mining/chopping/hammering), dodges/dashes (Wayfarer), and heavy actions; it regenerates after a short delay when not spending it. Mana regenerates slowly and is spent by Arcanist skills. Exact costs live in data definitions and must be shown/testable.

### 4.2 Disciplines and skill trees

Three disciplines; the player chooses a starting discipline at character creation but may spend points in any tree (multi-discipline allowed). **29 skill points** total (1 per level from 2 to 30). Each discipline tree has 3 tiers × 2 nodes = 6 nodes; each node has up to 3 ranks (max 18 ranks per tree). Node prerequisites follow tier order. Respec is done at a lit Campfire station within interaction range (4 tiles) for a fixed **100 Lumen** fee (`RESPEC_COST_LUMEN` in the skills balance data resource) and refunds all spent skill points.

| Discipline | Role | Signature active skills | Passive focus |
| --- | --- | --- | --- |
| **Vanguard** | Melee bruiser / defense | Shield Bash (stagger + block window), Whirl Strike (area cleave) | Armor efficiency, knockback resistance, stamina recovery, retaliation |
| **Wayfarer** | Ranged skirmisher / mobility | Power Shot (piercing projectile), Tumble Dash (short dodge) | Move speed, ranged damage, ammo economy (no consumable ammo in 1.0), climbing/jump control |
| **Arcanist** | Magic / area control | Arcane Bolt (piercing magic projectile), Ember Ward (damage-absorbing ward) | Mana pool/regeneration, elemental damage, ward duration, utility light |

Exact node names, values, cooldowns, and prerequisites are defined as `skill.*` data resources in Phase 4 and must be covered by unit tests for prerequisites/rank limits/respec. Summons are post-1.0.

### 4.3 Equipment, inventory, and items

- Slots: **Head, Body, Legs, Accessory 1, Accessory 2**; hotbar 10 slots + backpack 30 slots (40 item slots total) plus equipment. Hotbar is a view of the first 10 backpack slots, not duplicated state.
- Stack limit: 200 for materials/consumables/placeables; 1 for tools/weapons/armor/accessories. Splitting, merging, swapping, shift/quick-move, dropping, and full-inventory behavior must preserve item counts (tests required).
- Item categories (enum values): `material`, `tool`, `weapon`, `armor`, `accessory`, `consumable`, `seed`, `placeable`, `fish`, `quest`. Rarity: common, uncommon, rare, epic, legendary (visual/cosmetic only; no hidden stat multipliers).
- Durability/repair is **not** in 1.0 (deferred) to avoid extra inventory/tool friction.
- Item IDs are stable strings namespaced by type (for example `item.wood_log`, `item.sunbrass_pickaxe`); schema in `docs/DATA_SCHEMAS.md`.

### 4.4 Health, damage, hazards, death

- Damage after defense: `max(1, round(base_damage × (1 − min(0.8, defense / (defense + 60)))))`. No random variance in the core formula; data may define explicit attack ranges per attack but tests use fixed values.
- Player invulnerability frames: 0.5 s after taking a hit (DoT ticks bypass i-frames at 1 Hz). Enemy hit cooldown: 0.2 s unless a boss phase defines invulnerability.
- **Cold (Frostpeak Range):** unprotected exposure at night or during snowfall/blizzard applies Chilled after 6 s; Chilled deals 2 HP/s (ignores defense) and slows movement 10%. Removed by cold protection, standing within 8 tiles of a lit campfire, or 2 s in a warm interior. **Sunbask Mantle** accessory or **Warming Tonic** (2 min) grants immunity.
- **Heat (Cinder Peaks):** unprotected exposure applies Scorched after 6 s with the same 2 HP/s + 10% slow. Removed by heat protection; **Frostward Charm** accessory or **Cooling Tonic** (2 min) grants immunity.
- **Drowning:** 20 s breath while submerged, then 5 HP/s; surfacing refills breath. **Lava:** 25 HP/s (ignores defense); lava does not destroy blocks or items. **Fall damage:** none below 15 tiles, otherwise `max(1, round((tiles − 15) × 4))`; no fall damage in Creative.
- **Death:** respawn at last used bed or world spawn after 3 s; all items retained; Weakened 60 s; no hardcore mode in 1.0. Game save data must never be deleted or overwritten by death.

### 4.5 Movement baseline

Walk/run, variable-height jump (full jump ~3 tiles, coyote time 0.1 s, jump buffer 0.1 s), drop-through one-way platforms, and swimming in liquid. Ladders and auto-step are not in 1.0. Collision is axis-separated. Exact tuning is validated in Phase 2; all values live in one movement config resource.

## 5. World and exploration

Detailed generation rules are in `docs/WORLD_DESIGN.md`. Summary:

- Finite seeded world; tile 16×16 px; chunk 32×32 tiles; Standard 2048×512 tiles (64×16 chunks), Large 4096×768 tiles (128×24 chunks); Standard is default.
- Sky band and Surface band, then three underground depth bands: **Shallow Caverns**, **Deep Caverns**, and **Hollow Deep**. Surface biomes: **Verdant Woods**, **Sunscar Desert**, **Frostpeak Range**, **Cinder Peaks**. **Hollow Deep** is the shared deep underground biome.
- Day/night cycle: 20 minutes total — day 12 min, dusk 1 min, night 6 min, dawn 1 min. Night raises hostile spawns and enables night fish/ambient changes. NPCs keep schedules.
- Weather: clear/rain in Verdant, clear/sandstorm in Sunscar, clear/snowfall/blizzard in Frostpeak, clear/ashfall in Cinder Peaks. Weather changes every **4–8 minutes of gameplay (240–480 s)** via seeded RNG, with warnings and visual/audio cues. Modifiers affect fishing, cold exposure, and visibility/particles. Plant growth is **not** weather-simulated.
- Structures: **Cabins** (NPC recruitment/chest/shelter), **Shrines** (lore, small puzzle-lite resource caches), **Ruined Works** (underground vaults with traps and loot), **Boss Arenas** (one per biome), plus **Skyreach Islets** above the surface with a shrine/chest and unique sky-themed resources.
- Visual world changes persist: mining, placing, crafting stations, crops, chests, doors, torches, and structures the player builds. Explosions do not exist in 1.0; no irreversible world-destruction hazards.

## 6. Combat, enemies, and bosses

- Real-time side-view combat; attacks have startup, active, recovery; telegraphs are readable at 640×360 scaled UI; damage numbers, hit flash, knockback, status effects (Chilled, Scorched, Weakened, Well-Fed, Glow). Elemental system in 1.0: physical, arcane, fire, frost (used for resistances/visuals only; no complex rock-paper-scissors).
- Enemies scale by biome/threat tier; spawn caps and despawn rules are bounded (see technical/world docs). 4 regular enemy types per biome = **20 regular enemy types**, each with distinct stats, attacks, and visuals; 18 behavior state machines cover them (Sporeling/Ash Wraith share `ranged_ground`; Glasswing/Echo Moth share `ranged_flyer`; see `docs/DATA_SCHEMAS.md` §2.6):
  - Verdant Woods: Mossling (hopper), Brambleback (armored charger), Sporeling (ranged spore), Sunwillow Wisp (night flyer).
  - Sunscar Desert: Sandskitter (burrower), Cactid (stationary ranged), Glasswing (ranged flyer), Dune Marauder (skirmisher).
  - Frostpeak Range: Rimefang (pack hunter), Glacier Crab (armored), Snowshade (caster), Icicle Bat (flyer).
  - Cinder Peaks: Cinder Imp (fast melee), Magma Tortoise (armored lava spit), Ash Wraith (ranged), Obsidian Hound (charger).
  - Hollow Deep: Gloam Crawler (ceiling ambusher), Crystal Sentinel (construct guard), Echo Moth (ranged flyer), Hollow Husk (melee undead).
- Bosses (5 launch bosses; difficulty 1–5; all original designs; full attack frame data belongs in Phase 4 data + Phase 6 art):

| # | Boss | Biome / gate | Difficulty | Phases | Signature mechanics (telegraph → response) | Unique reward direction |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | **Grovetusk, the Rootbound** | Verdant Woods / T1 gear | 1/5 | 2 | Root-line charge (stomp cue → jump/dodge), bramble ring waves (glow → gap), summon 2 Mosslings | Groveheart accessory (knockback resist + minor regen) |
| 2 | **Sirocco, the Duneclaw** | Sunscar Desert / T2 Sunbrass | 2/5 | 2 | Sand burrow dash (ripple marker → sidestep), glass shard fan (wing glow → gap), sand pillar zones | Sunbrass Talon accessory |
| 3 | **Rimewarden Colossus** | Frostpeak Range / T2 Frostforged | 3/5 | 3 | Ground stomp shockwaves (jump), ice shard volleys (strafe), frost breath sweep (get behind/ward) | Rimecore accessory + frost weapon |
| 4 | **Cinderhorn Magmaw** | Cinder Peaks / T3 Cindersteel | 3/5 | 3 | Horn charge, lava pool vents (telegraph floor glow), ember rain columns | Emberhorn Crest accessory + fire weapon |
| 5 | **Aurelith, the Gilded Husk** | Hollow Deep / T4 Hollowforged | 4/5 | 3 | Spectral slash pairs (blink cue → dash through gaps), echo afterimages (delayed repeats), gilded pillars + arena hazard | Hollow Crown accessory + legendary weapon; closes 1.0 story |

- Boss arenas are generated set pieces with bounded bounds, no soft-lock; defeat flags persist; bosses do not respawn unless a data-defined rematch mechanism is added (post-1.0).

## 7. Items, crafting, and gear progression

### 7.1 Material sets and tiers

| Tier | Set | Source / gate | Examples |
| --- | --- | --- | --- |
| 0 | **Driftwood** | Starter / surface | Driftwood pickaxe/axe/hammer, starter weapon, plain clothes |
| 1 | **Barkbound** | Verdant Woods (T0 tools) | Sunwillow logs, fiber, stone; first crafted armor/tools/weapons |
| 2 | **Sunbrass** | Sunscar Desert (requires T1 pickaxe for sunstone) | Sunstone ore → Sunbrass bars; tools, weapons, armor; **Sunbask Mantle** |
| 2 | **Frostforged** | Frostpeak Range (requires T1 pickaxe for frostquartz; cold protection needed to operate) | Frostquartz, frost_silk; tools, weapons, armor; **Frostward Charm** |
| 3 | **Cindersteel** | Cinder Peaks (requires T2 pickaxe for ember ore; heat protection needed) | Ember ore + ash → Cindersteel bars; tools, weapons, armor |
| 4 | **Hollowforged** | Hollow Deep (requires T3 pickaxe for gloamite; final area) | Gloamite + hollow shards; best pre-final gear; Hollowforged set |

- Tools: pickaxe, axe, hammer per material set = **6 sets × 3 = 18 tiered tools**, plus the **Driftwood Rod** (fishing) for **19 tools total**. Pickaxe mines blocks, axe chops wood/cacti, hammer removes background walls/furniture, and crops are harvested by empty-hand interact. Tool tier gates block mining (`required_tier` in tile data). T0 inventory starts with Driftwood pickaxe, axe, hammer, and a starter weapon.
- Weapons: one base weapon per discipline per material set = **6 × 3 = 18 tiered weapons**, plus **3 boss-unique weapons** (Rimewarden frost weapon, Cinderhorn fire weapon, Aurelith legendary weapon). Vanguard: sword/maul family; Wayfarer: bow/crossbow family; Arcanist: staff/focus family. Each set has distinct stats/visuals.
- Armor: starter Driftwood set (3 pieces) + 5 crafted sets × 3 pieces = **18 armor pieces**.
- Accessories: 5 boss accessories — **Groveheart**, **Sunbrass Talon**, **Rimecore**, **Emberhorn Crest**, **Hollow Crown** — plus **Sunbask Mantle** and **Frostward Charm** = **7 accessories**.
- Rarity is cosmetic/trade-off labeling only; no random affixes/upgrade/refinement in 1.0 (post-1.0).
- Fuel/ammo: no consumable ammo in 1.0; bows/staves are stamina/mana/cooldown-based. No durability/repair.

### 7.2 Crafting stations (8 including hand)

Hand crafting; **Workbench** (basic tools/weapons/armor/stations/furniture); **Campfire** (meals, warmth); **Alchemy Table** (potions); **Sunforge** (Sunbrass); **Rime Loom** (Frostforged armor/gear); **Cinder Forge** (Cindersteel); **Hollow Altar** (Hollowforged + final-tier crafting). Stations must be placed in the world and within interaction range (4 tiles) to unlock recipes. At least **50 recipes** covering all tiered gear, stations, building blocks, meals, potions, and hazard accessories. No recipe unlock tree in 1.0: a recipe is craftable when ingredients + station + required progression flag are available; unknown ingredients shown as silhouettes in UI.

## 8. Survival, gathering, and daily life

- **Farming:** empty-hand interact on grass/dirt tills farmland; planting a seed records the crop and `days_grown = 0`. Each dawn advances `days_grown` by 1. A crop is harvestable when `days_grown ≥ days_to_mature`; its 3 visual stages are derived from progress (`stage = min(2, floor(days_grown / days_to_mature × 3))`). No watering is required in 1.0. Harvest yields the produce and a chance of seed. Four crops: **Sunroot** (2 days), **Glowbean** (3 days), **Frostberry** (3 days), **Emberpepper** (4 days). Seeds come from wild plants, Orin, and harvest returns.
- **Fishing:** cast into water bodies at least 2 tiles wide (ponds, oasis, snow lakes, underground pools); lava fishing is not in 1.0. Fish tables exist for Verdant Woods, Sunscar Desert, Frostpeak Range, and Hollow Deep; **Cinder Peaks has no fishing table in 1.0**. A timing-bar catch minigame selects from a table based on biome, time, and weather. Six fish: Pond Skipper (Verdant), Dune Tetra (Sunscar), Snowfin (Frostpeak), Stormgill (Verdant during rain), Gloam Loach (Hollow Deep), Moonfin (night, any surface water). The **Driftwood Rod** is crafted at the Workbench.
- **Cooking (Campfire):** 8 meals from fish, crops, and materials: Grilled Skipper, Sunroot Mash, Glowbean Stew, Frostberry Tart, Emberpepper Skewer, Moonfin Soup, Miner's Hash, Trail Rations. Each grants **Well-Fed** (4–8 min) with regeneration and/or stamina/mana benefits; only one meal buff is active at a time and a new meal replaces the old one.
- **Alchemy (Alchemy Table):** 6 potions: Minor Healing (30 HP), Healing (70 HP), Mana (40 MP), Warming Tonic (2 min cold protection), Cooling Tonic (2 min heat protection), Glow Tonic (3 min light radius). Healing/mana share an 8 s cooldown; hazard tonics share a separate 10 s cooldown.
- **Building & decoration:** placeable natural blocks plus crafted building blocks and 20 crafted placeables: the 7 stations (Workbench, Campfire, Alchemy Table, Sunforge, Rime Loom, Cinder Forge, Hollow Altar) and 13 furniture/utility items — Bed, Chest, Door, Chair, Table, Torch, Lantern, Wood Platform, Wooden Fence, Sign, Planter Box, Stone Brazier, Glass Window.
- **Chests:** 20 slots each, with per-chest persistent inventory; chest UI transfers are atomic.

## 9. NPCs, housing, trade, and quests

- **6 recruitable NPCs** are found in cabin structures. Each needs a valid player-designated house checked by the housing validator: enclosed interior with background walls, no gaps to outside, a door, a light source, a table, and a chair; interior 24–300 tiles; door reachable. If no valid house exists after recruitment, the NPC waits at their cabin and a status message explains why. Once housed, an NPC follows a daily schedule: shop/work 06:00–18:00, social/move 18:00–22:00, sleep at home 22:00–06:00. Schedules are simple waypoint routines bounded within 24 tiles of home; they do not pathfind across the world. Inventory, crafting, trade, quest, and pause screens pause simulation in single-player Survival while the HUD remains visible.

| NPC | Role / service | Side quest direction | Shop |
| --- | --- | --- | --- |
| **Marlow** | Innkeeper & cook | Bring 3 cooked meals / gather herbs | Meals, seeds, campfire supplies |
| **Bryn** | Blacksmith | Bring ore/bars; defeat a biome elite | Basic tools/weapons/armor, building blocks |
| **Sable** | Alchemist | Gather cave reagents / test a tonic | Potions, alchemy ingredients |
| **Tessa** | Trader | Fetch lost caravan crate / trade goods | General materials, chests, furniture |
| **Orin** | Botanist | Grow and deliver crops | Seeds, planter boxes, fiber |
| **Wren** | Cartographer | Scout a shrine / map a structure | Maps/lanterns, notice board tasks |

- Trade uses fixed buy/sell prices in 1.0; stock refreshes at dawn; sell price is a fixed fraction (25%) of buy value, with quest/key items flagged unsellable. No dynamic supply/demand simulation in 1.0.
- **Quests:** 1 main chain (5 chapters: (1) survive the first night and craft first Barkbound gear; (2) defeat Grovetusk; (3) reach Sunscar, craft Sunbrass gear, and defeat Sirocco; (4) reach Frostpeak/Cinder, craft hazard protection and gear, and defeat Rimewarden Colossus and Cinderhorn Magmaw; (5) descend to Hollow Deep, craft Hollowforged gear, and defeat Aurelith) + 6 NPC side quests + rotating notice board with 6 task templates (hunt/gather/cook/fish/scout/deliver; one board task active at a time, a new task each in-game day, no real-time timers). Quest log UI tracks objectives; rewards are data-defined.
- No NPC relationship/romance/memory simulation, guilds, kingdoms, or economy simulation in 1.0; NPCs have a small set of contextual barks for time/weather/boss progression.

## 10. Presentation

- **Art:** Original pixel art per `docs/ART_BIBLE.md`; production manifest in `docs/ART_PRODUCTION_PLAN.md`. Placeholder art must be labeled; no reference images shipped as assets.
- **UI/UX:** Screen flow, controls, touch layout, settings, accessibility, localization in `docs/UI_UX_SPEC.md`.
- **Audio/VFX:** Original sound/music/VFX list and budgets in `docs/AUDIO_VFX_PLAN.md`.
- **Localization:** English and Thai in 1.0; all strings use translation keys; fonts must cover Thai glyphs and Latin; verify layout expansion.
- **Accessibility:** UI scale (80–150%), contrast/high-contrast options, colorblind-safe cues (icons/shapes + color), screen-shake toggle, damage-number toggle, subtitles/captions for key audio cues, vibration toggle, touch layout customization, rebindable keyboard keys/controller, hold/toggle options for mining/attack where feasible.

## 11. 1.0 content minimums (traceable targets)

| Category | Minimum 1.0 |
| --- | --- |
| Biomes / depth bands | 5 biomes (4 surface + Hollow Deep); Sky and Surface bands + 3 underground bands (Shallow Caverns, Deep Caverns, Hollow Deep) |
| Structures | Cabins, Shrines, Ruined Works + Skyreach Islets (variants in World Design) |
| Regular enemies / bosses | 20 / 5 |
| NPCs | 6 with schedules + housing + trade + 1 side quest each |
| Material sets / tiers | 6 sets across tiers 0–4 |
| Tools (incl. rod) | 18 tiered tools + Driftwood Rod = 19 |
| Weapons / armor / accessories | 18 base tiered weapons + 3 boss-unique weapons; 18 armor pieces; 7 accessories |
| Recipes / stations | ≥ 50 / 8 including hand crafting (7 placed stations) |
| Crafted placeables | 20 (7 stations + 13 furniture/utility) |
| Crops / fish / meals / potions | 4 / 6 / 8 / 6 |
| Quest content | 5-chapter main chain, 6 side quests, 6 notice-board templates |
| Save slots / backups | 4 slots / 2 rotated backups per slot |
| Localization | English + Thai |
| Boss roster | 5 shipped in 1.0; long-term target 136 documented as expansion backlog |

## 12. Post-1.0 vision (backlog, not promised in 1.0)

Multiplayer/co-op/PvP/guilds/chat/trading/marketplace and server security; cloud saves; community sharing/photo mode/replay; mod support/custom dungeon editor; full 136-boss roster including mega/final bosses and world-affecting bosses; advanced RPG systems (summons, pets/mounts with mechanics, breeding/evolution, random affixes/upgrades/repair, custom weapon crafting, PvP arena, achievements); expanded survival/ecosystem/season/dynamic economy/city-building; automation/conveyors/factories/power; vehicles, rail/sea/air/space, space stations/planets; extra dimensions/time travel/dynamic dungeons; additional biomes (deep ocean/underwater cities, floating sky biome, ancient civilizations, special realms); more languages; extra platforms. Each expansion requires its own design/ADR/phase approval; the architecture keeps content IDs and simulation/presentation separation to make this possible without implementing speculative systems now.
