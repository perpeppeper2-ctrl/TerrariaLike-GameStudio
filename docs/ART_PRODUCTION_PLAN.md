# Art Production Plan and Asset Manifest — 1.0

**Status:** Phase 1 plan approved at the Phase 1 gate (2026-12-16). Phase 2 added only one generated placeholder tileset (`game/assets/tilesets/PLACEHOLDER_tileset.png` + `game/assets/README.md`); no production art assets or asset manifest exist yet. Production is tied to approved phases (Phase 3 tiles, Phase 4–6 content/UI/VFX).

## 1. Rules

- All art is **original** and follows `docs/ART_BIBLE.md`; no copied sprites, maps, UI, characters, sounds, or recognizable content from existing games. Chat concept/reference images are guidance only and are never committed as assets.
- Every runtime asset has an entry in the asset manifest (future `game/assets/art_manifest.json`) and in `docs/ASSET_LICENSES.md` with source/author/license/proof before it is committed.
- **No asset is claimed to exist unless its file is in the repository, imported, and verified in-engine.** Until final art exists, development uses clearly labeled placeholder art (`PLACEHOLDER` in filename/manifest/status; e.g. `placeholder_player_idle.png`) that is never presented as final and is replaced before Phase 9 release approval.
- AI/tool-generated art may be used only when the tool's output/commercial terms are recorded and compatible with MIT project distribution and the asset is original/non-infringing; if terms are unclear, the asset is not used. Each asset's origin is recorded honestly.
- Reference/UI mockups stay outside `game/assets/`.
- Pixel grid and integer scaling are mandatory; textures import with nearest-neighbor filtering, no mipmaps, no runtime smoothing.

## 2. Baseline technical specs

| Category | Baseline spec |
| --- | --- |
| Tile | 16×16 px, 1 px grid, transparent where non-solid, no anti-aliased fringe |
| Chunk render tile atlas | 32×32 tile chunk source is tile-based; atlases power-of-two where practical, layout recorded in manifest |
| Autotile | For key terrain surfaces (grass/sand/snow/ash surfaces, dirt, stone, wood planks, crafted bricks): 16-frame orthogonal-neighbor bitmask (N/E/S/W). Other tiles use single-frame or documented variants. Rules validated by tileset layout tests in Phase 3/6 |
| Player sprite | 32×48 px frame, bottom-center pivot `(16, 48)`, faces right by default; mirror horizontally in engine |
| Player animations | idle, walk, run, jump, fall, land, attack (melee/ranged/magic share timing-driven base with weapon overlay or per-discipline frames), use/interact, hurt, death, swim. Suggested 8–12 fps, loop flags and frame counts per animation in manifest |
| NPC sprite | 32×48 px frame (same pivot convention), animations idle, walk, work, talk, sleep; profession-specific clothing/props |
| Regular enemy | Frame size by silhouette (32×32 to 64×64 typical), bottom-center or documented pivot, animations idle, move, attack/telegraph, hurt, death; collision/hurtboxes are gameplay data and not inferred from sprite bounds |
| Boss | 64×64 to 160×160 px frame set (documented per boss), pivot bottom-center, animations idle, move, telegraph(s), attack(s), hurt, phase transition, death; readable at 640×360 |
| Icon | 16×16 px item/status icon; 32×32 optional for boss/quest emphasis; readable at 640×360 and touch size |
| UI | 9-slice panels and widgets, 3-state buttons (normal/hover or focus/pressed/disabled), icon + text for touch; source dimensions in manifest |
| Background | Layered 640×360-parallax-friendly PNGs per biome; loop/seam rules documented; contrast kept lower than gameplay plane |
| VFX | Transparent PNG sprite sheets or shader-driven; frame size/count, blend mode, loop flag in manifest; telegraphs never rely on color alone |
| Font | OFL/redistributable; complete Latin + Thai glyph coverage required (see UI spec); license recorded |

## 3. Required asset list (1.0 minimum)

Counts are the content minimums from GDD/DATA_SCHEMAS. Manifest must contain one entry per asset file; icons may reuse a documented tile/sprite frame only if the manifest records the reuse. Frame counts are baseline targets to finalize in Phase 6 without reducing required animations.

### 3.1 Characters

| Asset group | Count | Notes / animations |
| --- | --- | --- |
| Player base | 1 body sheet + palette/hair variants as scoped | 32×48; all 12 states; armor layers or palette swaps per armor set; equipment overlays as needed; palette/hair options only (no full body customization in 1.0) |
| NPCs | 6 | Marlow (innkeeper/cook), Bryn (blacksmith), Sable (alchemist), Tessa (trader), Orin (botanist), Wren (cartographer); idle/walk/work/talk/sleep |
| Regular enemies | 20 | 4 per biome per GDD names; idle/move/attack/telegraph/hurt/death; distinct silhouette per behavior |
| Bosses | 5 | Grovetusk, Sirocco, Rimewarden Colossus, Cinderhorn Magmaw, Aurelith; all phase/attack telegraphs |
| Boss/quest extras | as data requires | Projectiles (per weapon/enemy/boss), summoned adds reuse Mossling, drops use item icons |

### 3.2 Tiles, terrain, and world dressing

| Asset group | Count target | Notes |
| --- | --- | --- |
| Natural terrain tilesets | 5 biomes | Per biome: surface tile, subsurface, stone/deep rock, hazards/liquid-adjacent tiles (water surface/liquid not baked as solid tiles), atlases |
| Ores and gems | 4 key ores + common stone variants | Sunstone, frostquartz, ember ore, gloamite; each with recognizable glow accent |
| Crafted building blocks | 6 material sets where applicable | Driftwood, Barkbound, Sunbrass, Frostforged, Cindersteel, Hollowforged building blocks; plus plain sand/stone/clay/wood |
| Liquids | 2 | Water and lava frames (surface/body) + flow/level cues |
| Trees/plants/crops | 5 biome tree/flora families + 4 crops | Sunwillow trees, snow pines, ember trees, desert cacti/scrub, Hollow crystals/glowcap/glow_moss, skybloom; crops have 3 growth stages + harvestable |
| Stations | 7 placed | Workbench, Campfire, Alchemy Table, Sunforge, Rime Loom, Cinder Forge, Hollow Altar |
| Furniture/utility placeables | 13 | Bed, Chest, Door, Chair, Table, Torch, Lantern, Wood Platform, Wooden Fence, Sign, Planter Box, Stone Brazier, Glass Window |
| Structures | 3 families + skyreach + arenas | Cabin, Shrine, Ruined Works tiles/props/traps; skyreach islet decor; 5 boss arena set pieces/skins |
| Backgrounds | 5 surface/biome + cave layers + sky | Parallax layers per biome/depth; minimal layers to fit mobile budgets |

### 3.3 Items and UI icons

| Group | Count | Notes |
| --- | --- | --- |
| Tools | 19 | 18 tiered pickaxe/axe/hammer + Driftwood Rod |
| Weapons | 21 | 18 base tiered weapons (3 disciplines × 6 sets) + 3 boss uniques (Rimewarden frost, Cinderhorn fire, Aurelith legendary) |
| Armor | 18 | 6 sets × head/body/legs, matching player visual change |
| Accessories | 7 | Groveheart, Sunbrass Talon, Rimecore, Emberhorn Crest, Hollow Crown, Sunbask Mantle, Frostward Charm |
| Consumables | 14 | 8 meals + 6 potions |
| Seeds / fish | 4 / 6 | Crop seeds and six fish |
| Materials | as content data defines | Logs, fiber, resin, stone, clay, bars, ash, frost_silk, hollow shards, etc. |
| Placeable/block item icons | reuse or dedicated | 20 crafted placeables + building blocks; documented reuse allowed; no missing item icon |
| UI icons | ~40–60 planned | Menu/navigation, HUD stat/status icons, station markers, map markers, control glyphs, warning/error; exact list frozen with UI screens in Phase 6 |
| VFX | per action/hazard/weather | See `docs/AUDIO_VFX_PLAN.md`; manifest entry per sheet/shader |

## 4. Manifest fields (future `game/assets/art_manifest.json`)

Each asset entry:

```json
{
  "asset_id": "sprite.player.idle",
  "path": "res://assets/sprites/player/player_idle_sheet.png",
  "category": "sprite",
  "status": "placeholder | final",
  "license": "MIT (original project work)",
  "author": "project",
  "source_proof": "original; created in project",
  "frame_size": [32, 48],
  "grid": [8, 1],
  "frames": 8,
  "animation": { "name": "idle", "fps": 8, "loop": true },
  "pivot": [16, 48],
  "facing": "right",
  "notes": "mirrored in engine; hurtbox from gameplay data"
}
```

- Required keys for every entry: `asset_id`, `path`, `category`, `status`, `license`, `author`, `source_proof`, plus category-specific fields (frame_size/grid/frames/animation/pivot for sprites; frame_count/blend for VFX; glyph coverage/license for fonts).
- `asset_id` naming: `<category>.<owner>.<asset>` lowercase; paths follow `game/assets/<category>/<group>/...` from `ART_BIBLE.md`.
- Validation (Phase 2+): every content `atlas_ref`, `icon_ref`, `vfx_id`, `sfx_id`, `parallax_ref`, font reference resolves to an existing manifest entry and file; every file has a license registry row; `status = final` is required for release; placeholders allowed only during development.

## 5. Production order and phase gates

| Phase | Art scope | Gate/evidence |
| --- | --- | --- |
| 2 | Minimal labeled placeholders for smoke test: player block, a few tiles, test UI; import/filter settings; manifest skeleton | Placeholder files clearly marked; engine smoke test uses them; no final-art claim |
| 3 | Natural tilesets for first biome/terrain test, liquids, autotile layouts, cave/underground base | Tileset/autotile layout and manifest validation tests |
| 4 | Item/weapon/armor/accessory/consumable icons, stations, player base states, first enemies | Every Phase 4 content ID has valid icon/atlas reference |
| 5 | All 5 biomes, 20 enemies, 5 bosses, structures, skyreach, crops/fish, NPCs, portraits/sprites | Content completeness check; gameplay/art review in Phase 6/7 |
| 6 | UI screens/panels/icons, touch controls, backgrounds, VFX, weather cues, accessibility states, Thai font rendering | UI flow + device-size review + accessibility checklist |
| 7 | Polish, clipping/alignment/budget fixes, final-art verification in-scene on target resolutions | No `PLACEHOLDER` left at release; performance particle/texture measurements |
| 9 | License/provenance audit, final manifest and registry consistency | All assets registered and original/licensed; no unregistered files |

- **Art not done in a phase is not counted as done.** Scope cuts require an approved GDD/content change and updated traceability.
- Texture memory budget check belongs to Phase 7/8 profiling; atlasing and reuse are preferred over per-item full-frame textures.
- Pixel review uses actual engine scenes at 640×360 logical scale and phone/PC window sizes, with lighting/weather overlays active, not only image-viewer previews.

## 6. Open art decisions for later phases (not blockers for Phase 1 gate)

- Exact source/authoring tool(s) and whether AI-generated drafts are used; must satisfy license/provenance rules before committing outputs.
- Final pixel font and Thai font pairing (must be OFL/redistributable, complete glyph coverage).
- Final frame counts/fps per animation after gameplay timing is implemented in Phase 2–4; manifest values must match actual sheets.
- Background layer count per biome after mobile performance profiling (Phase 7).
