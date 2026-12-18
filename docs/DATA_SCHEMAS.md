# Content Data Schemas — 1.0

**Status:** Phase 1 design approved; updated through Phase 5 — all 1.0 content domains and the complete `.tres` dataset are implemented and validated by `ContentDB`/`tools/validate_content.gd` (see `docs/PHASE_2_REPORT.md` … `docs/PHASE_5_REPORT.md`). Runtime scene/render integration remains later-phase work.

## 1. General rules

- Content definitions are typed Godot `Resource` files (`.tres`) loaded by `ContentDB` at boot. Runtime state is never stored in definitions.
- **Stable IDs** are lowercase namespaced strings: `^(tile|wall|liquid|item|recipe|station|skill|status|biome|enemy|boss|npc|loot|quest|weather|crop|fish_table|projectile|telegraph)\.[a-z][a-z0-9_]*$`. IDs are immutable once a released save can reference them.
- **Reference targets:** art/audio refs (`atlas_ref`, `icon_ref`, `vfx_id`, `sfx_id`, `music_id`, `ambience_id`, `parallax_ref`) resolve to entries in the asset manifest (`docs/ART_PRODUCTION_PLAN.md` §4; `docs/AUDIO_VFX_PLAN.md`). `telegraph_id` resolves to a `TelegraphDef` (`game/data/telegraphs/telegraph_<name>.tres`: `id`, `schema_version`, `vfx_id`, `sfx_id`, `shape` (`line`, `circle`, `arc`), `length_px > 0`, `width_px > 0`); timings come from the owning `AttackDef`/`WeaponDef`. `projectile_id` is only **format-validated** against `^projectile\.[a-z][a-z0-9_]*$`: 1.0 ships no `ProjectileDef` resources or projectile scenes yet, so references are not resolved to definitions (that remains later-phase work).
- File path convention: `game/data/<domain>/<id with dots replaced by underscores>.tres` (for example `item.sunbrass_pickaxe` → `game/data/items/item_sunbrass_pickaxe.tres`).
- All player-visible text uses localization keys (`name_key`, `description_key`); 1.0 requires both `en` and `th` entries for every key. IDs are never shown directly to players.
- Every definition carries `schema_version: int`. Unknown or invalid values fail validation with a message naming the file and field.
- Load/CI validation checks: unique IDs, existing references, required localization keys for `en` and `th`, numeric ranges (counts non-negative, probabilities 0..1, tiers 0..4, damage/defense non-negative, phase thresholds strictly descending within 0..1), and referenced art/audio manifest entries.
- `tools/validate_content.gd` (Phase 2+) loads every `.tres`, runs all checks, and exits non-zero on error. Tests call the same validator.

## 2. Definitions

Nullable fields are written `StringName?` / `int?`. All fields not marked nullable are required.

### 2.1 `TileDef` (`tile.*`) and `WallDef` (`wall.*`)

| Field | Type | Rules / notes |
| --- | --- | --- |
| `id` | StringName | `tile.*` |
| `schema_version` | int | must equal the supported schema version |
| `name_key` | String | localization key |
| `kind` | enum | `block`, `platform`, `furniture`, `station`, `plant`, `door`, `decor` |
| `solid` | bool | full collision when true; false for platforms, plants, decor, and open doors |
| `collision_shape` | enum | `full`, `one_way`, `none` |
| `blocks_light` | bool | true for solid natural and crafted blocks unless defined otherwise |
| `hardness` | float | base seconds to mine; > 0 |
| `required_tool` | enum | `pickaxe`, `axe`, `hammer`, `none` |
| `required_tier` | int | 0..4; tool tier must be ≥ value |
| `drops` | Array[LootEntry] | `{item_id, min_count, max_count, chance}`; empty means no drop |
| `place_item_id` | StringName? | item that places this tile; required for player-placeable tiles |
| `light_emission` | int | 0..15 |
| `station_id` | StringName? | required for `station` kind; references `station.*` |
| `interact_action` | StringName? | optional: `open_chest`, `sleep`, `craft`, `till`, `harvest` |
| `tags` | Array[String] | e.g. `soil`, `tillable`, `liquid_container`, `unbreakable`, `natural` |
| `atlas_ref` | StringName | tileset/atlas key validated against the art manifest |

`WallDef` (`wall.*`): `id`, `schema_version`, `name_key`, `hardness`, `required_tool`, `required_tier`, `drops`, `blocks_light`, `atlas_ref`, `tags`. Boundary walls use the `unbreakable` tag.

Tool-tier gate: breaking a tile or wall requires the matching `required_tool` (or `none`) and a tool tier ≥ `required_tier`; a wrong tool/tier deals no break progress and yields no drop. Unbreakable tiles/walls cannot be broken or placed over. Background walls are placed by placeable items with `wall_id` and broken walls return their `drops` item; these rules are unit/integration-tested in Phase 3–4.

### 2.2 `ItemDef` (`item.*`)

Common fields: `id`, `schema_version`, `name_key`, `description_key`, `category` (`material`, `tool`, `weapon`, `armor`, `accessory`, `consumable`, `seed`, `placeable`, `fish`, `quest`), `max_stack` (200 or 1), `rarity` (`common`, `uncommon`, `rare`, `epic`, `legendary`; cosmetic only), `value` (integer Lumen; 0 = unsellable), `sellable` bool, `icon_ref`, `tags`.

Category-specific data (typed sub-resources; null for irrelevant categories):

- `tool`: `{tool_kind: pickaxe|axe|hammer|rod, tier: 0..4, use_stamina: float > 0, use_time_sec: float > 0}`. Tier gates `TileDef.required_tier`; the Driftwood Rod is tier 0.
- `weapon`: `{discipline: vanguard|wayfarer|arcanist, damage: int > 0, damage_type: physical|arcane|fire|frost, attack_kind: melee_arc|projectile|cone, windup_sec > 0, active_sec > 0, recovery_sec ≥ 0, resource: stamina|mana, resource_cost > 0, reach_px ≥ 0, speed_px_s ≥ 0, projectile_id: StringName?, knockback: float ≥ 0}`. `projectile_id` is required when `attack_kind` is `projectile`; `speed_px_s` is required for projectiles.
- `armor`: `{equip_slot: head|body|legs, defense: int ≥ 0, set_id: StringName}`. No set bonuses or hidden stats in 1.0.
- `accessory`: `{effects: {cold_immune: bool = false, heat_immune: bool = false, knockback_resist_pct: float 0..0.8, health_regen_per_sec: float ≥ 0, move_speed_pct: float -0.5..0.5}}`. Only these fields exist; every accessory documents its non-zero effects.
- `consumable`: `{effect_id: status.*, heal_hp: int ≥ 0, restore_mana: int ≥ 0, cooldown_group: heal|tonic|none, cooldown_sec ≥ 0}`. Meals reference `status.well_fed_*`; potions use heal/tonic groups and timers from the GDD.
- `seed`: `{crop_id: crop.*}`; `placeable`: `{tile_id: StringName?, wall_id: StringName?}` with **exactly one** non-null field (`tile_id` references `tile.*`, `wall_id` references `wall.*`) — this covers placing foreground blocks/furniture/stations and background walls; `fish` and `material`: no extra fields; `quest`: `sellable = false`, not droppable.

### 2.3 `RecipeDef` (`recipe.*`)

`id`, `schema_version`, `name_key`, `station_id` (`station.hand` or a placed station), `inputs: Array[{item_id, count}]` (≥1 entry, counts 1..200), `outputs: Array[{item_id, count}]` (1–2 entries, counts 1..200), `category` (`tools`, `weapons`, `armor`, `building`, `stations`, `cooking`, `alchemy`, `misc`), `sort_order: int`, `requires_flag: StringName?`, `tags`.

Validation: every item and station exists; non-hand stations resolve to a placed station tile; input/output counts fit item stack limits; duplicate input IDs are rejected (merge counts when authoring); duplicate recipe IDs are rejected. A recipe is craftable when inputs, station proximity, and any `requires_flag` are satisfied.

### 2.4 `SkillDef` (`skill.*`) and `StatusEffectDef` (`status.*`)

`SkillDef`: `id`, `schema_version`, `name_key`, `description_key`, `discipline` (`vanguard`, `wayfarer`, `arcanist`), `tier` 1..3, `node_index` 0..1, `max_rank` 1..3, `prerequisites: Array[StringName]` (skill IDs from lower tiers only), `kind` (`active`, `passive`), `cooldown_sec ≥ 0`, `resource: stamina|mana|none`, `resource_cost ≥ 0`, `effects` (documented stat/ability parameters used by player/combat code).

Validation: exactly 2 nodes per tier per discipline (6 nodes per discipline, 18 total); one node per `(discipline, tier, node_index)`; prerequisites exist, are from lower tiers, and form no cycles; numeric values finite and within documented ranges.

`StatusEffectDef`: `id`, `schema_version`, `name_key`, `description_key`, `duration_default_sec ≥ 0`, `stack_rule` (`refresh`, `replace`, `extend_to_max`, `none`), `tick_interval_sec` (0 = no tick), `hp_delta_per_tick` (may be negative; 0 = none), `stat_modifiers` (`move_speed_pct`, `damage_dealt_pct`), `tags`, `icon_ref`.

1.0 statuses: `status.well_fed_*` (one per meal), `status.weakened`, `status.chilled`, `status.scorched`, `status.glow`, `status.cold_immune`, `status.heat_immune`. Meal Well-Fed buffs use `replace` so only one meal buff is active.

Respec rule: the skills balance data resource defines `RESPEC_COST_LUMEN` (non-negative int; **100** in 1.0). Respec requires a lit `station.campfire` within interaction range (4 tiles), deducts the fee atomically, and refunds all spent skill points; insufficient Lumen or missing campfire fails with no change. Covered by unit tests.

### 2.5 `BiomeDef` (`biome.*`) and `WeatherDef` (`weather.*`)

`BiomeDef`: `id`, `schema_version`, `name_key`, `layer` (`surface`, `underground`), `min_region_width` (≥128), `surface_tile_id`, `subsurface_tile_id`, `stone_tile_id`, `tree_tile_id: StringName?`, `decor_ids: Array[StringName]`, `plant_ids: Array[StringName]`, `water_fish_table_id`, `enemy_spawn_entries: Array[{enemy_id, weight > 0, min_depth_band, max_depth_band, time: any|day|night}]`, `music_id`, `ambience_id`, `weather_ids`, `surface_color`, `parallax_ref`, `tags`.

Validation: all tile/item/enemy/weather/fish-table references exist; `decor_ids` entries are tiles of kind `decor` and `plant_ids` entries are tiles of kind `plant` (empty IDs rejected); surface biomes use `layer = surface`; Hollow Deep uses `layer = underground`; every enemy spawn entry's depth band is within its biome range — surface biomes accept bands within `sky..deep` (never `hollow`), underground/Hollow biomes accept only `hollow`; each weather in `biome.weather_ids` must also list this biome in its `weather.biome_ids` (mutual listing).

`WeatherDef`: `id`, `schema_version`, `name_key`, `biome_ids`, `weight > 0`, `duration_min_sec`, `duration_max_sec` (both within 240–480 s / 4–8 minutes of gameplay, min ≤ max), `fishing_modifiers`, `visibility_modifier` (visual only), `applies_cold` bool, `vfx_id`, `sfx_id`, `tags`.

Validation: `fishing_modifiers` is a dictionary whose only allowed key is `weight_multipliers`, mapping fish `item_id`s (valid ID format, existing items of category `fish`) to finite numeric multipliers in `0..10` (consumed by `FishingSystem.catch_fish` via its optional `weather_def` argument; missing = no modifier). `applies_cold` is allowed only for `weather.snowfall`/`weather.blizzard`. Weather ↔ biome listings are mutual (`weather.biome_ids` must be listed in each biome's `weather_ids` and vice versa). Per biome, a weather tagged `clear` must exist, the highest-weight weather listed by that biome must be clear, and clear weather weight must strictly exceed every non-clear weather weight (so the default weather is always clear).

1.0 weather: clear per biome plus `weather.rain` (Verdant, rain weight multipliers `{"item.stormgill": 2.0}`), `weather.sandstorm` (Sunscar), `weather.snowfall` and `weather.blizzard` (Frostpeak, blizzard `{"item.snowfin": 0.5}`), `weather.ashfall` (Cinder Peaks). Clear is the highest-weight default for every biome and is always a valid state.

### 2.6 `EnemyDef` (`enemy.*`) and `BossDef` (`boss.*`)

`EnemyDef`: `id`, `schema_version`, `name_key`, `biomes`, `threat_tier` 1..5, `max_hp > 0`, `defense ≥ 0`, `move_speed > 0`, `hurtbox` (`Vector2` with positive components), `behavior_id` (one of these 18 specified state machines: `hopper`, `armored_charger`, `ranged_ground`, `night_flyer`, `burrower`, `stationary_ranged`, `ranged_flyer`, `skirmisher`, `pack_hunter`, `armored_walker`, `caster`, `flyer`, `fast_melee`, `armored_spitter`, `charger`, `ceiling_ambusher`, `construct_guard`, `melee_undead`), `attacks: Array[AttackDef]`, `loot_table_id`, `xp_override: int?` (default `8 + 6 × threat_tier`), `spawn_weight > 0`, `max_alive ≥ 1`, `resistances` (`physical`, `arcane`, `fire`, `frost` multipliers 0..2, default 1.0), `tags`.

Behavior mapping for the 20 regular enemies: each type has a distinct stat/attack/visual identity; 18 behavior machines cover them because **Sporeling** and **Ash Wraith** share `ranged_ground`, and **Glasswing** and **Echo Moth** share `ranged_flyer`. The remaining 16 types each use a unique `behavior_id` (e.g., Magma Tortoise = `armored_spitter`, Icicle Bat = `flyer`, Glacier Crab = `armored_walker`, Obsidian Hound = `charger`).

`AttackDef`: `{id, damage > 0, damage_type: physical|arcane|fire|frost, windup_sec > 0, active_sec > 0, recovery_sec ≥ 0, cooldown_sec ≥ windup + active + recovery, range > 0, knockback ≥ 0, telegraph_id, status_effect_id: StringName?, projectile_id: StringName?}`. Enemy and boss attacks must define a `telegraph_id` that resolves to an existing `TelegraphDef`; optional status and loot references must resolve. `projectile_id` is format-validated only (`^projectile\.[a-z][a-z0-9_]*$`) because no `ProjectileDef` resources exist in 1.0. HP/speeds/timings must be positive where required. 1.0 ships 30 telegraph definitions: 10 boss telegraphs plus `telegraph.enemy_<enemy_key>` for each of the 20 regular enemies.

`BossDef`: `schema_version`, `id`, `name_key`, `biomes`, `threat_tier`, `difficulty` 1..5, `max_hp > 0`, `defense ≥ 0`, `move_speed > 0`, `hurtbox` (`Vector2` positive), `behavior_id`, `attacks: Array[AttackDef]`, `resistances`, `loot_table_id`, `xp_override: int?`, `phases: Array[{threshold: float, behavior_ids: Array[StringName], invulnerable: bool, banner_key}]` (≥2 phases; thresholds strictly descending in (0, 1]), `arena_kind` (`verdant_grove`, `desert_flat`, `frozen_plateau`, `cinder_caldera`, `hollow_vault`), `intro_key`, `defeat_flag` (unique stable StringName), `rewards: Array[{item_id, count ≥ 1}]` (≥1 guaranteed reward), `music_id`, `max_adds ≤ 6`.

Validation: defeat flags unique; rewards, behaviors, music, and telegraphs resolve; add cap ≤6; phases valid. The canonical 5 boss IDs are `boss.grovetusk`, `boss.sirocco`, `boss.rimewarden_colossus`, `boss.cinderhorn_magmaw`, `boss.aurelith` with defeat flags `flag.boss.grovetusk_defeated`, `flag.boss.sirocco_defeated`, `flag.boss.rimewarden_defeated`, `flag.boss.cinderhorn_defeated`, `flag.boss.aurelith_defeated`; their display names/biomes/gates are defined in `docs/GDD.md` §6 and their arenas in `docs/WORLD_DESIGN.md` §5.

### 2.7 `LootTableDef` (`loot.*`)

`id`, `schema_version`, `rolls_min`, `rolls_max` (0..10, min ≤ max), `entries: Array[{item_id, weight > 0, min_count ≥ 1, max_count ≥ min_count, chance 0..1}]`, `guaranteed: Array[{item_id, min_count ≥ 1, max_count ≥ min_count}]`, `empty_weight` (0..100). Selection uses the caller's seeded RNG stream. Validation: entries/rewards resolve to items; counts do not exceed item stack limits where a single stack is granted; tests check bounds and determinism. Container loot is rolled once and stored in save state.

### 2.8 `NpcDef` (`npc.*`) and `TradeEntry`

`NpcDef`: `id`, `schema_version`, `name_key`, `role` (`innkeeper`, `blacksmith`, `alchemist`, `trader`, `botanist`, `cartographer`), `cabin_id` (unique structure slot), `cabin_biome_id`, `recruit_dialogue_keys`, `side_quest_id`, `dialogue_keys` (greeting variants by time of day, weather, and boss progress), `shop_entries: Array[TradeEntry]`, `stock_refresh: daily`, `home_radius_tiles` (default 24, range 8..32), `tags`.

`TradeEntry`: `{item_id, stock 0..200, buy_price > 0, sell_price: int?}`. Sell price resolution (`TradeService.sell_price_for`): an explicit `sell_price` is used verbatim, including explicit `0` (which makes the entry unsellable; no min-1 floor); when `sell_price` is null/absent the price is `floor(buy_price × 0.25)` of the matching NPC shop entry, or `floor(item_def.value × 0.25)` when no matching entry exists. Items with `sellable = false` or category `quest` always sell for `0`. Validation: exactly 6 NPCs; each has a unique `cabin_id`, `stock_refresh == "daily"`, non-empty valid `cabin_biome_id`, and references an existing side quest, valid items, and a biome; stock 0..200, `buy_price > 0`, explicit `sell_price >= 0` when present.

### 2.9 `QuestDef` (`quest.*`)

`id`, `schema_version`, `title_key`, `description_key`, `kind` (`main`, `side`, `notice`), `chapter` (1..5 required for `main`, null otherwise), `objectives: Array[QuestObjective]` (≥1), `rewards: Array[{type: item|lumen|xp, item_id: StringName?, count: int?, amount: int?}]` (≥1), `prerequisites: Array[StringName]` (quest IDs and/or progression flags), `turn_in_npc_id: StringName?`, `repeatable` bool (true only for notice tasks), `available_from` (`npc`, `board`, `auto`), `sort_order: int`.

`QuestObjective`: `{type: kill|gather|craft|fish|talk|reach|interact, target_id: StringName, count ≥ 1, description_key}`. Every `target_id` resolves to an existing entity/item/quest/NPC/place by objective type. Notice tasks are concrete `notice` quests with fixed target IDs; daily rotation selects one available repeatable notice quest from the data list. Validation: acyclic prerequisites; valid chapter/kind combinations (`main` chapter 1..5, non-main quests must have chapter 0/null); at least one reward; every item reward resolves with count ≥ 1 and lumen/xp rewards have amount ≥ 1; objective count bounds.

### 2.10 `CropDef` (`crop.*`) and `FishTableDef` (`fish_table.*`)

`CropDef`: `id`, `schema_version`, `name_key`, `seed_item_id`, `produce_item_id`, `days_to_mature` 2..4, `stages` = 3, `harvest_min ≥ 1`, `harvest_max ≥ harvest_min`, `bonus_seed_chance` 0..1, `plant_tile_id` (farmland/soil), `tags`. Validation: seed item references this crop; produce item exists; tile exists and is tillable soil/farmland.

Crop growth rule: planting sets `days_grown = 0`; each dawn increments `days_grown` by 1 (capped at `days_to_mature`); the crop is harvestable when `days_grown ≥ days_to_mature`. Visual stage is derived, not authored per crop: `stage = min(2, floor(days_grown / days_to_mature × 3))` (0 = seedling, 1 = growing, 2 = mature). No watering in 1.0; harvest yields `harvest_min..harvest_max` produce and bonus seeds with `bonus_seed_chance`.

`FishTableDef`: `id`, `schema_version`, `biome_id`, `min_water_tiles` (≥2), `enabled_weather_ids: Array[StringName]` (weather in which fishing is enabled; empty = weather-independent, e.g., Hollow Deep; IDs must be valid for the biome), `entries: Array[{item_id (category `fish`), weight > 0, time: any|day|night, weather_ids: Array[StringName]}]` (`weather_ids` empty = any enabled weather; time categories: `day` = day/dusk/dawn, `night` = night, `any` satisfies both). Validation: biome, fish items, enabled weather IDs, and entry weather IDs resolve; each entry's `weather_ids` is a subset of `enabled_weather_ids` (or empty); at most one table per biome; **for every biome that has a fish table**, every enabled weather state (or the single weather-independent case) and every time category that can occur (day and night) has at least one matching entry. Fish tables exist only for Verdant Woods, Sunscar Desert, Frostpeak Range, and Hollow Deep in 1.0; **Cinder Peaks has no fish table** and is exempt from fish-table requirements.

### 2.11 Stations and registries

Station IDs: `station.hand` (virtual, no tile), `station.workbench`, `station.campfire`, `station.alchemy_table`, `station.sunforge`, `station.rime_loom`, `station.cinder_forge`, `station.hollow_altar`. Placed stations are `TileDef.kind = station` with a matching `station_id` and `interact_action = craft`. `station.hand` is a built-in registry entry.

`ContentDB` registries: `tiles`, `walls`, `liquids`, `items`, `recipes`, `stations`, `skills`, `statuses`, `biomes`, `weather`, `enemies`, `bosses`, `loot`, `npcs`, `quests`, `crops`, `fish_tables`, `telegraphs`. Definitions load and validate before the main menu; in development a validation failure shows a clear error and refuses to start a world (CI also catches it).

## 3. Content sizing targets (1.0 minimum)

Aligned with GDD section 11: 5 biomes; 20 regular enemies; 5 bosses; 6 NPCs; 3 disciplines × 6 skill nodes = 18 nodes; 8 meal statuses plus weakened, chilled, scorched, glow, cold_immune, heat_immune (15 statuses total); clear per biome + 5 weather effects (rain, sandstorm, snowfall, blizzard, ashfall; 10 weather definitions); 19 tools; 18 base weapons + 3 boss weapons; 18 armor pieces; 7 accessories; 4 crops; 6 fish plus 4 fish tables; 8 meals; 6 potions; ≥50 recipes; 20 crafted non-wall placeables (7 placed stations + 13 furniture/utility) and 24 placeable-category items including 4 wall items; 8 stations including `station.hand`; 5 main quests, 6 side quests, and 6 repeatable notice task definitions; 10 boss + 20 enemy telegraphs; ≥25 loot tables. `validate_1_0_minimums()` also enforces ≥15 statuses, ≥10 weather, ≥10 telegraphs, ≥25 loot tables, ≥4 walls/fish tables, ≥20 placeables and ≥20 non-wall crafted placeables, and ≥8 stations including hand. Exact IDs and numbers are fixed in content tables during Phases 4–5; any reduction requires an approved scope change.

## 4. Phase 6 presentation, settings, localization, and input schemas

### 4.1 `SettingsStore` (`user://settings.cfg`, schema_version 1)

Format: `ConfigFile` with `section/name` keys; missing/invalid keys fall back to defaults per-key, atomic `.tmp` → target with one `.bak` recovery, and invalid values are rejected without partial writes.

| Key | Default | Values / range |
| --- | --- | --- |
| `meta/schema_version` | `1` | must equal `1` |
| `display/window_mode` | `windowed` | `windowed`, `borderless`, `fullscreen` |
| `display/resolution` | `1280x720` | `<w>x<h>`, 640≤w≤7680, 360≤h≤4320 (validated integers) |
| `display/vsync` | `true` | bool |
| `display/quality_tier` | `auto` | `auto`, `high`, `medium`, `low` |
| `display/screen_shake` | `on` | `on`, `reduced`, `off` |
| `display/damage_numbers` | `true` | bool |
| `ui/ui_scale` | `1.0` | 0.8–1.5 |
| `ui/touch_button_size` | `1.0` | 0.9–1.5 |
| `ui/touch_button_alpha` | `0.75` | 0.2–1.0 |
| `audio/master_volume`, `music_volume`, `ambience_volume`, `sfx_volume`, `ui_volume` | `0.8`, `0.7`, `0.8`, `0.9`, `0.8` | 0.0–1.0 linear (converted to dB on buses; 0 mutes) |
| `audio/pause_on_background` | `true` | bool |
| `controls/primary_mode` | `hold` | `hold`, `toggle` |
| `controls/aim_mode` | `cursor` | `cursor`, `stick`, `drag` |
| `controls/touch_handedness` | `left` | `left`, `right` |
| `controls/touch_layout` | `{}` | dictionary of optional normalized `Vector2` positions in 0..1 for `move_pad`, `jump`, `primary`, `secondary`, `interact`, `dash`, `skill_1`, `skill_2`, `bag`, `map`, `pause`; unknown keys/non-finite/out-of-range rejected |
| `controls/keyboard_bindings` | `{}` | action name from the 24 rebindable actions → `{"kind": "key"|"mouse", "code": int}` (key 1..0x7FFFFFFF, mouse 1..5); invalid entries reject the whole dictionary |
| `controls/controller_bindings` | `{}` | rebindable action name → integer button index 0..41 |
| `accessibility/high_contrast`, `colorblind_cues`, `captions`, `vibration`, `flashing_reduction` | `false`, `true`, `true`, `true`, `true` | bool |
| `language/locale` | `en` | `en`, `th` |
| `gameplay/confirm_delete`, `tutorial_hints` | `true`, `true` | bool |

`reset_prefix(prefix)` resets every default key under a prefix and emits changes. `App` resolves quality tiers from platform class (desktop/Android) and memory (Android `auto`: ≥6144 MiB high, ≥3072 MiB medium, else low; desktop `auto` = high) to `{particles, lights, sfx_voices, weather_multiplier, parallax_layers}`: desktop high `400/48/16/1.0/3`, medium `250/24/12/0.75/2`, low `80/12/8/0.25/1`; Android high `250/24/12/0.75/2`, medium `250/24/12/0.5/1`, low `80/12/8/0.25/1`.

### 4.2 Asset manifest (`game/assets/art_manifest.json`)

Top-level `{ "schema_version": ..., "assets": { "<asset_id>": entry } }`. Entry fields: `asset_id`, `path` (res:// path that must exist), `category` (`item_icon`, `status_icon`, `ui_icon`, `ui_panel`, `tileset`, `parallax`, `sprite`, `vfx`, `sfx`, `music`, `ambience`, `font`), `status` (`placeholder` | `final`), `license`, `author`, `source_proof`; optional category fields (`loop`, `duration_sec`, `bus`, `family`, `glyph_coverage`, `icon_ref` wiring, etc.). Phase 6 manifest totals: 464 entries, 462 placeholders (original MIT project work) + 2 final OFL fonts; `icon_ref` on 141 items and 15 statuses resolves to `item_icon`/`status_icon` entries. `validate_assets_and_localization(asset_root)` in `ContentDB` (invoked by `tools/validate_content.gd`) checks manifest structure, file existence, data/project referenced asset IDs, and localization keys for `ui.*`/`caption.*` plus content `*_key` fields. `status: "final"` is allowed only for `category == "font"`; localization validation runs even when the manifest is missing/invalid; an empty `assets` object is rejected and still validated; `.gd` key discovery excludes `res://tests/` and `res://tools/`. Release (Phase 9) must replace/audit all `placeholder` entries.

### 4.3 Localization catalogs (`game/assets/localization/strings.{en,th}.json`)

Flat JSON object `{ "<key>": "<localized string>" }`, UTF-8. Required key families: content `*_key` references from `.tres` data (names/descriptions/dialogue/banners), `ui.*` (all player-visible UI text), and `caption.*` (accessibility captions for critical audio). Format placeholders use `%`-style format with an argument array (e.g. `%s`, `%d`, `%.1f`); EN/TH key-set parity and format-placeholder parity are enforced. Literal percent signs are `%%` in catalogs; runtime formats only when a real placeholder token is present after removing `%%` escapes and unescapes `%%` otherwise, so strings with literal `10%` never crash or misformat when args are omitted or ignored. Runtime `LocalizationService.t(key, args)` looks up active locale → English → returns key and records the missing key in `missing_keys` (and logs an error in development). Phase 6 catalogs: 1116 keys each (660 content, 416 `ui.*`, 40 `caption.*`); Thai strings are project-drafted and pending native review.

### 4.4 Input bindings, touch layout, and UI layout contracts

- **Actions (24):** `move_left`, `move_right`, `jump`, `primary`, `secondary`, `interact`, `dash`, `skill_1`, `skill_2`, `inventory`, `map`, `pause`, `hotbar_1`…`hotbar_10`, `hotbar_prev`, `hotbar_next`. Physical defaults come from `project.godot` `InputMap` (keyboard/mouse/controller); `InputBindings` snapshots those descriptors as the reset baseline, applies validated single overrides per action (all 24 actions, including `hotbar_prev`/`hotbar_next`, are rebindable; key code > 0, mouse 1..5, controller 0..41), rejects duplicate/conflicting binding descriptors (`conflict_action`), and exposes `effective_descriptors(action, group)` plus apply/persist/reset. `SettingsStore` sanitization shares the same validation helpers.
- **Input modes:** `primary_mode` hold (primary active only while held) or toggle (each fresh press toggles active state; touch edge resets after release); `aim_mode` cursor (mouse cursor direction), stick (right-stick vector), or drag (touch/pointer drag vector). `InputRouter` merges keyboard/mouse state, controller state (left stick/right stick/buttons mapped from physical descriptors), and touch contacts through `TouchLayout`, returning `InputIntent`; device glyph/prompt strings are device-appropriate and localized via keys.
- **Touch layout (`TouchLayout.compute_layout`):** inputs viewport logical size, safe-area rect (clipped to viewport; full viewport if too small), and `{handedness, button_size, button_alpha, custom_positions}`; returns `bounds`, `rects` for 11 controls (`move_pad`, `jump`, `primary`, `secondary`, `interact`, `dash`, `skill_1`, `skill_2`, `bag`, `map`, `pause`), `handedness`, `button_px`, `stick_px`, `alpha`, `clamped`, `custom_rejected`. Minimum target 48 logical px (`MIN_TARGET`), max button 72 px, stick 96–168 px, 8 px margin/gap; at Android 2400×1080 physical with safe rect (60,0,2280,1080), logical viewport is 800×360 with safe inset 20 logical px. `targets_ok(layout)` rejects tiny/out-of-bounds/clipped targets; `overlapping_pairs(layout)` reports intersecting controls; `hit_test(layout, pos)` resolves touch contact to control name. Custom positions that intersect another control are rolled back to the default rect and counted in `custom_rejected` (sorted key order), guaranteeing no overlaps.
- **UI/HUD layout (`UiLayout`):** base logical viewport 640×360 expanded to device aspect; `hud_layout(viewport, safe_area, ui_scale, touch_layout)` returns `{inner, rects, scale, ...}` with clamped UI scale 0.8–1.5 and guarded non-overlap for HUD rows; touch layout shrinks usable HUD rects away from system buttons (and desktop `HudSystemButtons` sits below `quest_tracker` inside the safe inner rect).
