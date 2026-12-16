# World Design Specification — 1.0

**Status:** Phase 1 design approved at the Phase 1 gate (2026-12-16). Phase 3 implements the deterministic terrain baseline (`game/terrain/terrain_generator.gd`, `game/core/stable_hash.gd`, `game/chunks/chunk_streamer.gd`: Standard/Large sizes, boundaries, 4 surface biomes, depth bands, caves, bounded water/lava pockets, streaming load 3/unload 5). Ores, structures, skyreach islets, Hollow Deep arena, surface decor, liquid flow simulation, time/weather, and spawning remain Phase 4–5 work.

## 1. World model

- **View:** 2D side-view, integer tile grid. Tile size **16×16 px**. Tile coordinate origin top-left; +x right, +y down.
- **Chunk:** 32×32 tiles (512×512 px). World model is chunk-addressed; rendering/streaming never changes gameplay coordinates.
- **Finite worlds:**
  - **Standard:** 2048×512 tiles = 64 chunks wide × 16 chunks tall — default.
  - **Large:** 4096×768 tiles = 128 chunks wide × 24 chunks tall.
- **Boundaries:** left/right 8 columns and bottom 12 rows are unbreakable `tile.worldwall` / `tile.worldstone`; the top is open sky bounded by world y=0.
- **Surface baseline:** `surface_base_y = round(world_height × 0.22)` (Standard ≈ 113, Large ≈ 169), with noise amplitude ±24 tiles for hills/cliffs; guaranteed minimum sky clearance above peaks.
- **Depth bands** measured downward from local `surface_y(x)`:
  - Sky: `y < surface_y(x)` (skyreach islets occupy this band).
  - Surface: `surface_y(x) ≤ y < surface_y(x) + 24`.
  - Shallow Caverns: `+24 … +100`.
  - Deep Caverns: `+100 … +190`.
  - Hollow Deep: `+190 … world_height − 12` (shared deep biome regardless of surface biome; transitions over 12 tiles).
- **Layers per tile:** foreground block/air, background wall/air, liquid (type + level 0–8), plus light/meta where needed. Tile IDs in saves are stable string IDs referenced through a per-chunk palette (`docs/SAVE_FORMAT.md`).

## 2. Determinism and generation pipeline

- World generation is a pure function of `(seed_string, world_size, generator_version)`. Same inputs must produce identical tiles in tests across runs.
- Independent RNG streams derived from the world seed via stable hashing: `terrain`, `caves`, `ores`, `liquids`, `structures`, `skyreach`, `decor`, `weather`. Adding a feature must not reshuffle unrelated streams; bump `generator_version` only when generation semantics intentionally change.
- **Pipeline order:**
  1. Validate seed/size; initialize chunk grid filled with air/stone baseline.
  2. Surface biome regions and boundary blending.
  3. Surface height + soil/stone strata per biome.
  4. Cave carving (noise + worm tunnels, depth-scaled).
  5. Ore/resource veins and gem/crystal pockets by biome/depth table.
  6. Liquid fill (water/lava pools with bounded settling).
  7. Structures (cabins, shrines, ruined works), boss arenas, skyreach islets.
  8. Surface decoration (trees, plants, rocks), background walls in underground/structures, spawn-point safety clear.
  9. Validation pass: world spawn is safe; all 4 surface biomes exist; every biome has its required structures/boss altar; no structure overlaps spawn/boundaries incorrectly; connectivity checks where required.
- **Test fixture seeds:** `phase1-alpha`, `phase1-bravo`, `phase1-charlie` must generate and pass validation for both sizes; larger seeded fuzz runs in Phase 7.
- **Skyreach islets** are generated in the sky band, not as a separate biome: floating island platforms 20–44 tiles wide, 6–12 tiles thick, with `skybloom` plants, a small shrine/chest variant, and no permanent hazard. At least 2 per Standard world, 3 per Large world.

## 3. Surface biome regions

- The horizontal world is divided into `region_count = max(8, world_width / 256)` regions (Standard 8, Large 16) with boundaries jittered ±48 tiles by seeded RNG.
- Assign the 4 surface biomes by seeded shuffled bag: every 8 regions contain each biome at least twice; no region narrower than 128 tiles after jitter. Large repeats the balanced bag twice. Same-biome neighbors may merge visually.
- Biome edges blend over 8–16 tiles (surface block transitions); caves/ores apply per-tile biome rules.
- Each biome has distinct terrain, palette, vegetation, ambient audio, fishing/loot tables, enemies, and hazards.

| Biome | Palette / feel | Surface & underground materials | Key resources / features | Hazard / weather | Regular enemies |
| --- | --- | --- | --- | --- | --- |
| **Verdant Woods** | layered greens, warm sun | grass, dirt, stone, clay, sunwillow trees, freshwater ponds | `sunwillow_log`, `fiber`, `resin`, Sunroot, clay; ponds with Pond Skipper | Rain (fishing/ambience); no temperature hazard | Mossling, Brambleback, Sporeling, Sunwillow Wisp |
| **Sunscar Desert** | gold, orange, cool shadows | sand, sandstone, stone; oasis ponds; buried sandstone chambers | `sunstone_ore` (Shallow+), sand, sandstone; Sunbrass crafting | Sandstorm reduces visibility/particles and modifies fishing; no temperature hazard in 1.0 | Sandskitter, Cactid, Glasswing, Dune Marauder |
| **Frostpeak Range** | pale blue, white, crisp shadows | snow, ice, frozen stone, snow pines (decor), rimebloom | `frostquartz` (Shallow+), `rimebloom` → `frost_silk`, Frostberry, snow/ice | Cold at night or during snowfall/blizzard (Chilled after 6 s unprotected); snow/blizzard weather | Rimefang, Glacier Crab, Snowshade, Icicle Bat |
| **Cinder Peaks** | deep purple/red/orange, lava glow | ash, basalt, charred stone, ember trees (decor), lava pools | `ember_ore` (Shallow+), `ash`, `cinderbark_log`, Emberpepper | Heat always (Scorched after 6 s unprotected); ashfall weather; lava 25 HP/s | Cinder Imp, Magma Tortoise, Ash Wraith, Obsidian Hound |
| **Hollow Deep** | dark blue-violet, cyan/gold crystal glow | gloam rock, crystal formations, moss, underground pools and lava lakes | `gloamite_ore` (≥ +190), `glowbean`, `glowcap` (alchemy), Gloam Loach, `glow_moss`; final altar | Lava, darkness (requires light), Gloam Crawler ambushes; no weather | Gloam Crawler, Crystal Sentinel, Echo Moth, Hollow Husk |

### Resource distribution (minimum guarantees per world; data-tuned in Phase 3)

- Every surface biome region has enough surface trees/plants for starter crafting in Verdant and its own key plant/fish.
- **Ores:** `sunstone_ore` only in Sunscar (Shallow+Deep; ≥ 8 veins per Standard region), `frostquartz` only in Frostpeak (≥ 8 veins/region), `ember_ore` only in Cinder Peaks (≥ 8 veins/region), `gloamite_ore` only in Hollow Deep band (≥ 20 veins/world-wide segment, more below +240). Vein size 2–6 tiles for key ores; no key ore within 12 tiles of world spawn.
- **Starter safety:** world spawn is on Verdant surface in a flat, lit clearing with a shallow pond within 80 tiles if possible; no hostile spawn within 16 tiles for the first 20 s of a new world; starter trees/stone/water within 60 tiles.
- **Chest loot:** cabins/shrines/ruined works use data-defined loot tables seeded per structure; key progression items (hazard accessories) are craftable, not chest-locked. Unique boss drops come only from bosses.

## 4. Caves, liquids, and underground

- **Caves:** combination of two 2D noise thresholds and seeded worm tunnels; density increases with depth. Surface entrances at least 1 per biome region (Standard) so underground is reachable without excessive digging. No cave cut through world spawn safe zone.
- **Liquids:** finite pools generated in basins. Liquid levels 1–8; limited flow simulation on edits in active chunks (4 updates/s, bounded updates per tick) so breaking a pool wall lets water/lava flow locally. No infinite water/lava sources; no liquid duplication. Liquids interact: water + lava turns the touched lava into `tile.basalt` (once per cell) with steam VFX/SFX; does not create obsidian farms in 1.0.
- **Depth scaling:** enemy tier/hazard values rise by band; cave darkness requires light (torches/lanterns/Glow Tonic); Hollow Deep (≥ +190) uses Hollow Deep tiles/enemies and contains the final boss arena.
- **Hollow Deep final arena:** generated set piece in the Hollow Deep band below the center of the world (x = world center ± 64, y = surface_y + 190, clamped above the bottom boundary) with a 40×16 flat arena, unbreakable boundary walls, an entry gate, and an access shaft carved up to the Deep Caverns boundary. The gate closes when the boss fight starts and opens on victory or player death. Validation uses a flood-fill to confirm the arena entrance connects through the access shaft to Deep Caverns cave air.

## 5. Structures

| Structure | Placement | Min count | Contents / purpose |
| --- | --- | --- | --- |
| **Cabin** | Surface, flat ground, away from spawn/boss arena; 6 NPC cabins plus 4 loot-only cabins on Large | 6 NPC cabins (Standard); +4 loot-only cabins (Large) | 1 recruitable NPC tied to biome/progression (NPC cabins only), bed spawn point (once claimed), chest with starter supplies, light, table/chair; generated valid room |
| **Shrine** | Surface (≥1 per surface biome) and skyreach (≥1 per skyreach islet) | ≥4 surface + ≥2 skyreach | Lore tablet, chest, small resource cache, waypoint marker on map after discovery |
| **Ruined Works** | Underground Shallow/Deep, 2–4 per Standard world | ≥ 2 | 3-room vault with traps (spike/ember vent/ice slick), 1 elite encounter, chest with rare materials; 3 layout variants |
| **Boss arena** | One per biome (5 total): Verdant grove, Sunscar flat, Frostpeak frozen plateau, Cinder caldera, Hollow Deep vault | 5 | Flat arena with altar/trigger; seals during fight, reopens on victory/death; defeat flag persisted |
| **Skyreach Islet** | Sky band, above surface biomes | ≥ 2 (Standard), ≥ 3 (Large) | Floating island with `skybloom`, shrine/chest variant; reachable by building/climbing |

- Structures use seeded templates with constrained random variants; no structure overwrites world spawn or cuts required boss access. Cabins/shrines are valid enclosed/lighted rooms where applicable; Ruined Works traps must have a visible telegraph tile and safe path.
- Structure loot is generated once and persisted as container state; not re-rolled on reload.

## 6. NPC placement and schedules

- 6 recruitable NPCs and their cabin placements: **Marlow** — Verdant cabin 1; **Orin** — Verdant cabin 2; **Tessa** — Sunscar cabin 1; **Bryn** — Sunscar cabin 2; **Sable** — Frostpeak cabin; **Wren** — Cinder Peaks cabin. Hollow Deep has no cabin; Wren provides Hollow Deep quests. Each cabin contains its NPC once the player reaches it; a short data-defined recruitment dialogue or task recruits them. After recruitment, the NPC waits at the cabin until the player designates a valid house; the schedule starts when housed.
- Schedules (in-game clock): 06:00–18:00 at assigned workstation/shop in or near home; 18:00–22:00 social waypoint within settlement; 22:00–06:00 sleep at home bed. Inventory, crafting, trade, quest, and pause screens pause simulation in single-player Survival while the HUD remains visible. NPC teleports to bed/home if blocked for more than 5 s (prevents soft-lock). No long-range pathfinding; movement is bounded within home radius 24 tiles.

## 7. Time, weather, spawning

- Clock starts at 08:00 day 1; 20-minute full cycle (day 12 min, dusk 1 min, night 6 min, dawn 1 min). Day counter increments at dawn; crop growth, shop restock, and notice-board refresh run once at dawn. Night triggers higher hostile spawn caps and night-only fish/ambient cues.
- Weather per biome: state changes every 4–8 minutes of gameplay (240–480 s; seeded); transitions include a 5 s warning cue; valid states: Verdant clear/rain, Sunscar clear/sandstorm, Frostpeak clear/snowfall/blizzard, Cinder clear/ashfall. Weather is visual/audio + fishing/visibility/snow cold; it never blocks saving/pausing.
- **Spawning:** regular enemies spawn out of sight (≥ 12 tiles from player, within loaded active chunks, on valid ground/air for type); caps: 8 surface daytime, 14 surface night, 12 underground, 18 Hollow Deep; per-type caps and biome lists in data. Attempts every 1 s with budget; entities despawn outside 48 tiles or after 10 s off-screen; no spawning within 12 tiles of a valid NPC house or 16 tiles of world spawn during the first 20 s. Boss fights pause regular spawns and cap adds at 6. Creative Mode disables automatic hostile spawns.
- **World events/disasters/invasions:** not in 1.0 (post-1.0). Weather and boss fights are the only 1.0 dynamic world events; do not present them as the full event/disaster system.

## 8. World validation checklist (implemented as tests in Phase 3)

- Same seed + size + generator version → identical chunk data (hash check).
- All 4 surface biomes present; region min width respected; boundaries and bottom are unbreakable.
- Surface baseline and spawn are safe; all 6 cabins, required shrines and ruined works, 5 boss arenas (including the Hollow Deep arena and access shaft), and the skyreach minimum exist; key ores meet distribution guarantees; no key progression item is chest-locked.
- Chunk coordinate boundaries do not corrupt tiles; generating chunk in any order yields identical world.
- NPC cabin references valid; boss arena enclosure/entry reachable; liquid pools settle and water+lava produces basalt without infinite creation.
- Save/load round-trip preserves all edited chunks and structure containers; regenerated unmodified chunks match generator output.
