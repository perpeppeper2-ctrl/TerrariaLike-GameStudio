extends Node
## Content definition registry (ARCHITECTURE.md §5, docs/DATA_SCHEMAS.md §2.11).
## Loads and cross-validates tiles, items, recipes, statuses, skills, enemies, and loot tables.
## Definitions load from res://data/<domain>/<id with dots replaced by underscores>.tres.

const TILE_ID_PATTERN := "^tile\\.[a-z][a-z0-9_]*$"
const WALL_ID_PATTERN := "^wall\\.[a-z][a-z0-9_]*$"
const ITEM_ID_PATTERN := "^item\\.[a-z][a-z0-9_]*$"
const RECIPE_ID_PATTERN := "^recipe\\.[a-z][a-z0-9_]*$"
const STATUS_ID_PATTERN := "^status\\.[a-z][a-z0-9_]*$"
const SKILL_ID_PATTERN := "^skill\\.[a-z][a-z0-9_]*$"
const ENEMY_ID_PATTERN := "^enemy\\.[a-z][a-z0-9_]*$"
const BOSS_ID_PATTERN := "^boss\\.[a-z][a-z0-9_]*$"
const BIOME_ID_PATTERN := "^biome\\.[a-z][a-z0-9_]*$"
const WEATHER_ID_PATTERN := "^weather\\.[a-z][a-z0-9_]*$"
const NPC_ID_PATTERN := "^npc\\.[a-z][a-z0-9_]*$"
const QUEST_ID_PATTERN := "^quest\\.[a-z][a-z0-9_]*$"
const CROP_ID_PATTERN := "^crop\\.[a-z][a-z0-9_]*$"
const FISH_TABLE_ID_PATTERN := "^fish_table\\.[a-z][a-z0-9_]*$"
const TELEGRAPH_ID_PATTERN := "^telegraph\\.[a-z][a-z0-9_]*$"
const PROJECTILE_ID_PATTERN := "^projectile\\.[a-z][a-z0-9_]*$"
const LOOT_ID_PATTERN := "^loot\\.[a-z][a-z0-9_]*$"
const TILE_KINDS: Array[String] = [
	"block", "platform", "furniture", "station", "plant", "door", "decor"
]
const REQUIRED_TOOLS: Array[String] = ["pickaxe", "axe", "hammer", "none"]
const ITEM_CATEGORIES: Array[String] = [
	"material", "tool", "weapon", "armor", "accessory", "consumable",
	"seed", "placeable", "fish", "quest"
]
const ITEM_RARITIES: Array[String] = ["common", "uncommon", "rare", "epic", "legendary"]
const RECIPE_CATEGORIES: Array[String] = [
	"tools", "weapons", "armor", "building", "stations", "cooking", "alchemy", "misc"
]
const STACK_RULES: Array[String] = ["refresh", "replace", "extend_to_max", "none"]
const DISCIPLINES: Array[String] = ["vanguard", "wayfarer", "arcanist"]
const DAMAGE_TYPES: Array[String] = ["physical", "arcane", "fire", "frost"]
const COOLDOWN_GROUPS: Array[String] = ["heal", "tonic", "none"]
const BEHAVIOR_IDS: Array[StringName] = [
	&"hopper", &"armored_charger", &"ranged_ground", &"night_flyer",
	&"burrower", &"stationary_ranged", &"ranged_flyer", &"skirmisher",
	&"pack_hunter", &"armored_walker", &"caster", &"flyer",
	&"fast_melee", &"armored_spitter", &"charger", &"ceiling_ambusher",
	&"construct_guard", &"melee_undead",
]

const NPC_ROLES: Array[String] = [
	"innkeeper", "blacksmith", "alchemist", "trader", "botanist", "cartographer"
]
const ARENA_KINDS: Array[String] = [
	"verdant_grove", "desert_flat", "frozen_plateau", "cinder_caldera", "hollow_vault"
]
const BOSS_BEHAVIOR_IDS: Array[StringName] = [
	&"boss_basic", &"boss_phase_0", &"boss_phase_1", &"boss_phase_2", &"boss_phase_3",
]
const MUSIC_IDS: Array[StringName] = [
	&"music.menu",
	&"music.biome.verdant", &"music.biome.sunscar", &"music.biome.frostpeak",
	&"music.biome.cinder", &"music.biome.hollow",
	&"music.boss.grovetusk", &"music.boss.sirocco", &"music.boss.rimewarden",
	&"music.boss.cinderhorn", &"music.boss.aurelith",
]

var tiles: Dictionary = {}
var walls: Dictionary = {}
var items: Dictionary = {}
var recipes: Dictionary = {}
var statuses: Dictionary = {}
var skills: Dictionary = {}
var biomes: Dictionary = {}
var weather: Dictionary = {}
var enemies: Dictionary = {}
var bosses: Dictionary = {}
var loot_tables: Dictionary = {}
var npcs: Dictionary = {}
var quests: Dictionary = {}
var crops: Dictionary = {}
var fish_tables: Dictionary = {}
var telegraphs: Dictionary = {}
var errors: PackedStringArray = PackedStringArray()


func _ready() -> void:
	var load_errors := load_all()
	for message: String in load_errors:
		push_error("ContentDB: " + message)


func is_valid() -> bool:
	return errors.is_empty()


func load_all(data_root: String = "res://data") -> PackedStringArray:
	tiles.clear()
	walls.clear()
	items.clear()
	recipes.clear()
	statuses.clear()
	skills.clear()
	biomes.clear()
	weather.clear()
	enemies.clear()
	bosses.clear()
	loot_tables.clear()
	npcs.clear()
	quests.clear()
	crops.clear()
	fish_tables.clear()
	telegraphs.clear()
	errors.clear()
	var tile_defs: Array = _load_domain(data_root.path_join("tiles"), true)
	for def: Resource in tile_defs:
		var message := validate_tile(def)
		if message.is_empty() and tiles.has(def.id):
			message = "duplicate tile id '%s'" % def.id
		if message.is_empty():
			tiles[def.id] = def
		else:
			errors.append("%s: %s" % [def.resource_path, message])
	for def: Resource in _load_domain(data_root.path_join("walls"), false):
		var message := validate_wall(def)
		if message.is_empty() and walls.has(def.id):
			message = "duplicate wall id '%s'" % def.id
		if message.is_empty():
			walls[def.id] = def
		else:
			errors.append("%s: %s" % [def.resource_path, message])
	var item_defs: Array = _load_domain(data_root.path_join("items"), true)
	for def: Resource in item_defs:
		var message := validate_item(def)
		if message.is_empty() and items.has(def.id):
			message = "duplicate item id '%s'" % def.id
		if message.is_empty():
			items[def.id] = def
		else:
			errors.append("%s: %s" % [def.resource_path, message])
	for def: Resource in _load_domain(data_root.path_join("statuses"), false):
		var message := validate_status(def)
		if message.is_empty() and statuses.has(def.id):
			message = "duplicate status id '%s'" % def.id
		if message.is_empty():
			statuses[def.id] = def
		else:
			errors.append("%s: %s" % [def.resource_path, message])
	var seen_skill_slots: Dictionary = {}
	for def: Resource in _load_domain(data_root.path_join("skills"), false):
		var message := validate_skill(def)
		if message.is_empty() and skills.has(def.id):
			message = "duplicate skill id '%s'" % def.id
		if message.is_empty():
			var sdef := def as SkillDef
			var slot_key := "%s:%d:%d" % [sdef.discipline, sdef.tier, sdef.node_index]
			if seen_skill_slots.has(slot_key):
				message = "duplicate skill slot '%s'" % slot_key
			else:
				seen_skill_slots[slot_key] = true
		if message.is_empty():
			skills[def.id] = def
		else:
			errors.append("%s: %s" % [def.resource_path, message])
	for def: Resource in _load_domain(data_root.path_join("loot"), false):
		var message := validate_loot_table(def)
		if message.is_empty() and loot_tables.has(def.id):
			message = "duplicate loot table id '%s'" % def.id
		if message.is_empty():
			loot_tables[def.id] = def
		else:
			errors.append("%s: %s" % [def.resource_path, message])
	for def: Resource in _load_domain(data_root.path_join("recipes"), false):
		var message := validate_recipe(def)
		if message.is_empty() and recipes.has(def.id):
			message = "duplicate recipe id '%s'" % def.id
		if message.is_empty():
			recipes[def.id] = def
		else:
			errors.append("%s: %s" % [def.resource_path, message])
	for def: Resource in _load_domain(data_root.path_join("biomes"), false):
		var message := validate_biome(def)
		if message.is_empty() and biomes.has(def.id):
			message = "duplicate biome id '%s'" % def.id
		if message.is_empty():
			biomes[def.id] = def
		else:
			errors.append("%s: %s" % [def.resource_path, message])
	for def: Resource in _load_domain(data_root.path_join("weather"), false):
		var message := validate_weather(def)
		if message.is_empty() and weather.has(def.id):
			message = "duplicate weather id '%s'" % def.id
		if message.is_empty():
			weather[def.id] = def
		else:
			errors.append("%s: %s" % [def.resource_path, message])
	for def: Resource in _load_domain(data_root.path_join("enemies"), false):
		var message := validate_enemy(def)
		if message.is_empty() and enemies.has(def.id):
			message = "duplicate enemy id '%s'" % def.id
		if message.is_empty():
			enemies[def.id] = def
		else:
			errors.append("%s: %s" % [def.resource_path, message])
	for def: Resource in _load_domain(data_root.path_join("telegraphs"), false):
		var message := validate_telegraph(def)
		if message.is_empty() and telegraphs.has(def.id):
			message = "duplicate telegraph id '%s'" % def.id
		if message.is_empty():
			telegraphs[def.id] = def
		else:
			errors.append("%s: %s" % [def.resource_path, message])
	var seen_boss_flags: Dictionary = {}
	for def: Resource in _load_domain(data_root.path_join("bosses"), false):
		var message := validate_boss(def)
		if message.is_empty() and bosses.has(def.id):
			message = "duplicate boss id '%s'" % def.id
		if message.is_empty():
			var bdef := def as BossDef
			if seen_boss_flags.has(bdef.defeat_flag):
				message = "duplicate boss defeat_flag '%s'" % bdef.defeat_flag
			else:
				seen_boss_flags[bdef.defeat_flag] = true
		if message.is_empty():
			bosses[def.id] = def
		else:
			errors.append("%s: %s" % [def.resource_path, message])
	for def: Resource in _load_domain(data_root.path_join("quests"), false):
		var message := validate_quest(def)
		if message.is_empty() and quests.has(def.id):
			message = "duplicate quest id '%s'" % def.id
		if message.is_empty():
			quests[def.id] = def
		else:
			errors.append("%s: %s" % [def.resource_path, message])
	var seen_cabins: Dictionary = {}
	for def: Resource in _load_domain(data_root.path_join("npcs"), false):
		var message := validate_npc(def)
		if message.is_empty() and npcs.has(def.id):
			message = "duplicate npc id '%s'" % def.id
		if message.is_empty():
			var ndef := def as NpcDef
			if seen_cabins.has(ndef.cabin_id):
				message = "duplicate npc cabin_id '%s'" % ndef.cabin_id
			else:
				seen_cabins[ndef.cabin_id] = true
		if message.is_empty():
			npcs[def.id] = def
		else:
			errors.append("%s: %s" % [def.resource_path, message])
	for def: Resource in _load_domain(data_root.path_join("crops"), false):
		var message := validate_crop(def)
		if message.is_empty() and crops.has(def.id):
			message = "duplicate crop id '%s'" % def.id
		if message.is_empty():
			crops[def.id] = def
		else:
			errors.append("%s: %s" % [def.resource_path, message])
	var seen_fish_biomes: Dictionary = {}
	for def: Resource in _load_domain(data_root.path_join("fish_tables"), false):
		var message := validate_fish_table(def)
		if message.is_empty() and fish_tables.has(def.id):
			message = "duplicate fish_table id '%s'" % def.id
		if message.is_empty():
			var fdef := def as FishTableDef
			if seen_fish_biomes.has(fdef.biome_id):
				message = "duplicate fish_table for biome '%s'" % fdef.biome_id
			else:
				seen_fish_biomes[fdef.biome_id] = true
		if message.is_empty():
			fish_tables[def.id] = def
		else:
			errors.append("%s: %s" % [def.resource_path, message])
	_run_cross_reference_checks()
	return errors


func get_tile(id: StringName) -> TileDef:
	return tiles.get(id) as TileDef


func get_item(id: StringName) -> ItemDef:
	return items.get(id) as ItemDef


func tile_solids() -> Dictionary:
	var result: Dictionary = {&"air": false}
	for id: StringName in tiles:
		result[id] = (tiles[id] as TileDef).solid
	return result


func tile_platforms() -> Dictionary:
	var result: Dictionary = {}
	for id: StringName in tiles:
		var def := tiles[id] as TileDef
		if def != null and (def.kind == "platform" or def.tags.has("platform")):
			result[id] = true
	return result


func validate_tile(def: Resource) -> String:
	if def == null or not (def is TileDef):
		return "not a TileDef"
	var tile := def as TileDef
	if not _matches(tile.id, TILE_ID_PATTERN):
		return "invalid tile id '%s'" % tile.id
	if tile.schema_version != TileDef.SCHEMA_VERSION:
		return "unsupported schema_version %d" % tile.schema_version
	if tile.name_key.is_empty():
		return "missing name_key"
	if not (tile.kind in TILE_KINDS):
		return "invalid kind '%s'" % tile.kind
	if tile.hardness <= 0.0:
		return "hardness must be > 0"
	if not (tile.required_tool in REQUIRED_TOOLS):
		return "invalid required_tool '%s'" % tile.required_tool
	if tile.required_tier < 0 or tile.required_tier > 4:
		return "required_tier must be 0..4"
	if tile.atlas_ref.is_empty():
		return "missing atlas_ref"
	for drop: Variant in tile.drops:
		var drop_error := _validate_drop(drop)
		if not drop_error.is_empty():
			return drop_error
	if not tile.place_item_id.is_empty() and not _matches(tile.place_item_id, "^item\\.[a-z][a-z0-9_]*$"):
		return "invalid place_item_id '%s'" % tile.place_item_id
	return ""


func _validate_drop(raw: Variant) -> String:
	if typeof(raw) != TYPE_DICTIONARY:
		return "drop entry must be a dictionary"
	var drop: Dictionary = raw
	var item_id: Variant = drop.get("item_id")
	if typeof(item_id) != TYPE_STRING and typeof(item_id) != TYPE_STRING_NAME:
		return "drop item_id must be a string"
	if not _matches(StringName(item_id), "^item\\.[a-z][a-z0-9_]*$"):
		return "invalid drop item_id '%s'" % str(item_id)
	var min_count: Variant = drop.get("min_count")
	var max_count: Variant = drop.get("max_count")
	if not _is_int_number(min_count) or not _is_int_number(max_count):
		return "drop counts must be integers"
	if int(min_count) < 1 or int(max_count) < int(min_count):
		return "invalid drop count range"
	var chance: Variant = drop.get("chance")
	if typeof(chance) != TYPE_FLOAT and typeof(chance) != TYPE_INT:
		return "drop chance must be numeric"
	var chance_value := float(chance)
	if is_nan(chance_value) or is_inf(chance_value) or chance_value < 0.0 or chance_value > 1.0:
		return "drop chance must be 0..1"
	return ""


func _validate_tile_references(tile: TileDef) -> String:
	for drop: Variant in tile.drops:
		var item_id := StringName(str((drop as Dictionary).get("item_id")))
		if not items.has(item_id):
			return "drop references unknown item '%s'" % item_id
	if not tile.place_item_id.is_empty() and not items.has(tile.place_item_id):
		return "place_item_id references unknown item '%s'" % tile.place_item_id
	return ""


static func _is_int_number(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	if typeof(value) == TYPE_FLOAT:
		return is_finite(value) and floor(value) == value
	return false


func validate_item(def: Resource) -> String:
	if def == null or not (def is ItemDef):
		return "not an ItemDef"
	var item := def as ItemDef
	if not _matches(item.id, ITEM_ID_PATTERN):
		return "invalid item id '%s'" % item.id
	if item.schema_version != ItemDef.SCHEMA_VERSION:
		return "unsupported schema_version %d" % item.schema_version
	if item.name_key.is_empty():
		return "missing name_key"
	if item.description_key.is_empty():
		return "missing description_key"
	if not (item.category in ITEM_CATEGORIES):
		return "invalid category '%s'" % item.category
	if not (item.max_stack in [1, 200]):
		return "max_stack must be 1 or 200"
	if not (item.rarity in ITEM_RARITIES):
		return "invalid rarity '%s'" % item.rarity
	if item.value < 0:
		return "value must be >= 0"
	if item.category == "quest" and item.sellable:
		return "quest items must have sellable = false"
	if item.category == "tool":
		if item.tool_data.is_empty():
			return "tool category requires tool_data"
		var kind := str(item.tool_data.get("tool_kind", ""))
		if not (kind in ["pickaxe", "axe", "hammer", "rod"]):
			return "invalid tool_kind '%s'" % kind
		var tier := int(item.tool_data.get("tier", -1))
		if tier < 0 or tier > 4:
			return "tool tier must be 0..4"
		if float(item.tool_data.get("use_stamina", 0.0)) <= 0.0 or float(item.tool_data.get("use_time_sec", 0.0)) <= 0.0:
			return "tool use_stamina and use_time_sec must be > 0"
	elif not item.tool_data.is_empty():
		return "non-tool item must not define tool_data"
	if item.category == "weapon":
		if item.weapon_data.is_empty():
			return "weapon category requires weapon_data"
		var disc := str(item.weapon_data.get("discipline", ""))
		if not (disc in DISCIPLINES):
			return "invalid weapon discipline '%s'" % disc
		if int(item.weapon_data.get("damage", 0)) <= 0:
			return "weapon damage must be > 0"
		if not (str(item.weapon_data.get("damage_type", "")) in DAMAGE_TYPES):
			return "invalid weapon damage_type"
		if not (str(item.weapon_data.get("attack_kind", "")) in ["melee_arc", "projectile", "cone"]):
			return "invalid weapon attack_kind"
		if float(item.weapon_data.get("windup_sec", 0.0)) <= 0.0 or float(item.weapon_data.get("active_sec", 0.0)) <= 0.0 or float(item.weapon_data.get("recovery_sec", -1.0)) < 0.0:
			return "invalid weapon timing values"
		if not (str(item.weapon_data.get("resource", "")) in ["stamina", "mana"]) or float(item.weapon_data.get("resource_cost", 0.0)) <= 0.0:
			return "invalid weapon resource/resource_cost"
	elif not item.weapon_data.is_empty():
		return "non-weapon item must not define weapon_data"
	if item.category == "armor":
		if item.armor_data.is_empty():
			return "armor category requires armor_data"
		var eq := str(item.armor_data.get("equip_slot", ""))
		if not (eq in ["head", "body", "legs"]):
			return "invalid armor equip_slot '%s'" % eq
		if int(item.armor_data.get("defense", -1)) < 0:
			return "armor defense must be >= 0"
	elif not item.armor_data.is_empty():
		return "non-armor item must not define armor_data"
	if item.category == "accessory":
		if item.accessory_data.is_empty():
			return "accessory category requires accessory_data"
		var effects: Variant = item.accessory_data.get("effects", item.accessory_data)
		if typeof(effects) != TYPE_DICTIONARY:
			return "accessory effects must be a dictionary"
		var eff: Dictionary = effects
		var kbr := float(eff.get("knockback_resist_pct", 0.0))
		var msp := float(eff.get("move_speed_pct", 0.0))
		var regen := float(eff.get("health_regen_per_sec", 0.0))
		if kbr < 0.0 or kbr > 0.8 or msp < -0.5 or msp > 0.5 or regen < 0.0:
			return "accessory effect values out of range"
	elif not item.accessory_data.is_empty():
		return "non-accessory item must not define accessory_data"
	if item.category == "consumable":
		if item.consumable_data.is_empty():
			return "consumable category requires consumable_data"
		if int(item.consumable_data.get("heal_hp", -1)) < 0 or int(item.consumable_data.get("restore_mana", -1)) < 0:
			return "consumable heal_hp/restore_mana must be >= 0"
		if not (str(item.consumable_data.get("cooldown_group", "")) in COOLDOWN_GROUPS):
			return "invalid consumable cooldown_group"
		if float(item.consumable_data.get("cooldown_sec", -1.0)) < 0.0:
			return "consumable cooldown_sec must be >= 0"
	elif not item.consumable_data.is_empty():
		return "non-consumable item must not define consumable_data"
	if item.category == "placeable":
		if item.placeable_data.is_empty():
			return "placeable category requires placeable_data"
		var has_tile := not String(item.placeable_data.get("tile_id", "")).is_empty()
		var has_wall := not String(item.placeable_data.get("wall_id", "")).is_empty()
		if has_tile == has_wall:
			return "placeable_data must specify exactly one of tile_id or wall_id"
	elif not item.placeable_data.is_empty():
		return "non-placeable item must not define placeable_data"
	if item.category == "seed":
		if item.seed_data.is_empty():
			return "seed category requires seed_data"
		if not _matches(StringName(str(item.seed_data.get("crop_id", ""))), CROP_ID_PATTERN):
			return "seed_data missing/invalid crop_id"
	elif not item.seed_data.is_empty():
		return "non-seed item must not define seed_data"
	return ""


func validate_recipe(def: Resource) -> String:
	if def == null or not (def is RecipeDef):
		return "not a RecipeDef"
	var recipe := def as RecipeDef
	if not _matches(recipe.id, RECIPE_ID_PATTERN):
		return "invalid recipe id '%s'" % recipe.id
	if recipe.schema_version != RecipeDef.SCHEMA_VERSION:
		return "unsupported schema_version %d" % recipe.schema_version
	if recipe.name_key.is_empty():
		return "missing name_key"
	if not _matches(recipe.station_id, "^station\\.[a-z][a-z0-9_]*$"):
		return "invalid station_id '%s'" % recipe.station_id
	if not (recipe.category in RECIPE_CATEGORIES):
		return "invalid recipe category '%s'" % recipe.category
	if recipe.inputs.is_empty():
		return "recipe must have >= 1 input"
	if recipe.outputs.is_empty() or recipe.outputs.size() > 2:
		return "recipe must have 1..2 outputs"
	var seen_inputs: Dictionary = {}
	for entry: Variant in recipe.inputs:
		if typeof(entry) != TYPE_DICTIONARY:
			return "recipe input must be a dictionary"
		var item_id := StringName(str((entry as Dictionary).get("item_id", "")))
		var count := int((entry as Dictionary).get("count", 0))
		if not _matches(item_id, ITEM_ID_PATTERN) or count < 1 or count > 200:
			return "invalid recipe input"
		if seen_inputs.has(item_id):
			return "duplicate recipe input '%s'" % item_id
		seen_inputs[item_id] = true
	for entry: Variant in recipe.outputs:
		if typeof(entry) != TYPE_DICTIONARY:
			return "recipe output must be a dictionary"
		var item_id := StringName(str((entry as Dictionary).get("item_id", "")))
		var count := int((entry as Dictionary).get("count", 0))
		if not _matches(item_id, ITEM_ID_PATTERN) or count < 1 or count > 200:
			return "invalid recipe output"
	return ""


func validate_status(def: Resource) -> String:
	if def == null or not (def is StatusEffectDef):
		return "not a StatusEffectDef"
	var status := def as StatusEffectDef
	if not _matches(status.id, STATUS_ID_PATTERN):
		return "invalid status id '%s'" % status.id
	if status.schema_version != StatusEffectDef.SCHEMA_VERSION:
		return "unsupported schema_version %d" % status.schema_version
	if status.name_key.is_empty() or status.description_key.is_empty():
		return "missing name_key or description_key"
	if status.duration_default_sec < 0.0:
		return "duration_default_sec must be >= 0"
	if not (status.stack_rule in STACK_RULES):
		return "invalid stack_rule '%s'" % status.stack_rule
	if status.tick_interval_sec < 0.0:
		return "tick_interval_sec must be >= 0"
	return ""


func validate_skill(def: Resource) -> String:
	if def == null or not (def is SkillDef):
		return "not a SkillDef"
	var skill := def as SkillDef
	if not _matches(skill.id, SKILL_ID_PATTERN):
		return "invalid skill id '%s'" % skill.id
	if skill.schema_version != SkillDef.SCHEMA_VERSION:
		return "unsupported schema_version %d" % skill.schema_version
	if skill.name_key.is_empty() or skill.description_key.is_empty():
		return "missing name_key or description_key"
	if not (skill.discipline in DISCIPLINES):
		return "invalid skill discipline '%s'" % skill.discipline
	if skill.tier < 1 or skill.tier > 3:
		return "skill tier must be 1..3"
	if skill.node_index < 0 or skill.node_index > 1:
		return "skill node_index must be 0..1"
	if skill.max_rank < 1 or skill.max_rank > 3:
		return "skill max_rank must be 1..3"
	if not (skill.kind in ["active", "passive"]):
		return "invalid skill kind '%s'" % skill.kind
	if skill.cooldown_sec < 0.0:
		return "skill cooldown_sec must be >= 0"
	if not (skill.resource in ["stamina", "mana", "none"]) or skill.resource_cost < 0:
		return "invalid skill resource or resource_cost"
	return ""


func validate_loot_table(def: Resource) -> String:
	if def == null or not (def is LootTableDef):
		return "not a LootTableDef"
	var table := def as LootTableDef
	if not _matches(table.id, LOOT_ID_PATTERN):
		return "invalid loot table id '%s'" % table.id
	if table.schema_version != LootTableDef.SCHEMA_VERSION:
		return "unsupported schema_version %d" % table.schema_version
	if table.rolls_min < 0 or table.rolls_max < table.rolls_min or table.rolls_max > 10:
		return "invalid rolls range"
	if table.empty_weight < 0 or table.empty_weight > 100:
		return "empty_weight must be 0..100"
	for raw: Variant in table.entries:
		if typeof(raw) != TYPE_DICTIONARY:
			return "loot entry must be a dictionary"
		var e: Dictionary = raw
		var iid := StringName(str(e.get("item_id", "")))
		if not _matches(iid, ITEM_ID_PATTERN):
			return "invalid loot entry item_id '%s'" % str(iid)
		if float(e.get("weight", 0.0)) <= 0.0:
			return "loot entry weight must be > 0"
		var min_c := int(e.get("min_count", 0))
		var max_c := int(e.get("max_count", 0))
		if min_c < 1 or max_c < min_c:
			return "invalid loot entry count range"
		var ch := float(e.get("chance", -1.0))
		if is_nan(ch) or is_inf(ch) or ch < 0.0 or ch > 1.0:
			return "loot entry chance must be 0..1"
	for raw: Variant in table.guaranteed:
		if typeof(raw) != TYPE_DICTIONARY:
			return "loot guaranteed entry must be a dictionary"
		var g: Dictionary = raw
		var iid := StringName(str(g.get("item_id", "")))
		if not _matches(iid, ITEM_ID_PATTERN):
			return "invalid loot guaranteed item_id '%s'" % str(iid)
		var min_c := int(g.get("min_count", 0))
		var max_c := int(g.get("max_count", 0))
		if min_c < 1 or max_c < min_c:
			return "invalid loot guaranteed count range"
	return ""


func validate_enemy(def: Resource) -> String:
	if def == null or not (def is EnemyDef):
		return "not an EnemyDef"
	var enemy := def as EnemyDef
	if not _matches(enemy.id, ENEMY_ID_PATTERN):
		return "invalid enemy id '%s'" % enemy.id
	if enemy.schema_version != EnemyDef.SCHEMA_VERSION:
		return "unsupported schema_version %d" % enemy.schema_version
	if enemy.name_key.is_empty():
		return "missing name_key"
	if enemy.threat_tier < 1 or enemy.threat_tier > 5:
		return "threat_tier must be 1..5"
	if enemy.max_hp <= 0 or enemy.defense < 0 or enemy.move_speed <= 0.0:
		return "invalid enemy stats"
	if enemy.hurtbox.x <= 0.0 or enemy.hurtbox.y <= 0.0:
		return "hurtbox must be positive"
	if not (enemy.behavior_id in BEHAVIOR_IDS) or enemy.spawn_weight <= 0.0 or enemy.max_alive < 1:
		return "invalid enemy spawn/behavior fields"
	for dtype: String in DAMAGE_TYPES:
		var r := float(enemy.resistances.get(dtype, 1.0))
		if is_nan(r) or is_inf(r) or r < 0.0 or r > 2.0:
			return "enemy resistance '%s' must be 0..2" % dtype
	if enemy.attacks.is_empty():
		return "enemy must define at least one attack"
	for raw: Variant in enemy.attacks:
		if typeof(raw) != TYPE_DICTIONARY:
			return "enemy attack must be a dictionary"
		var atk: Dictionary = raw
		if int(atk.get("damage", 0)) <= 0:
			return "enemy attack damage must be > 0"
		if not (str(atk.get("damage_type", "")) in DAMAGE_TYPES):
			return "invalid enemy attack damage_type"
		if not _matches(StringName(str(atk.get("telegraph_id", ""))), TELEGRAPH_ID_PATTERN):
			return "enemy attack missing/invalid telegraph_id"
		var pid_raw: Variant = atk.get("projectile_id")
		if pid_raw != null and not str(pid_raw).is_empty() \
				and not _matches(StringName(str(pid_raw)), PROJECTILE_ID_PATTERN):
			return "enemy attack invalid projectile_id '%s'" % str(pid_raw)
		var windup := float(atk.get("windup_sec", 0.0))
		var active := float(atk.get("active_sec", 0.0))
		var rec := float(atk.get("recovery_sec", -1.0))
		var cd := float(atk.get("cooldown_sec", -1.0))
		if windup <= 0.0 or active <= 0.0 or rec < 0.0 or cd < (windup + active + rec):
			return "invalid enemy attack timings"
		if float(atk.get("range", 0.0)) <= 0.0 or float(atk.get("knockback", -1.0)) < 0.0:
			return "invalid enemy attack range/knockback"
	return ""


func _validate_item_references(item: ItemDef) -> String:
	if not item.placeable_data.is_empty():
		var tid := StringName(str(item.placeable_data.get("tile_id", "")))
		if not tid.is_empty() and not tiles.has(tid):
			return "placeable_data references unknown tile '%s'" % tid
		var wid := StringName(str(item.placeable_data.get("wall_id", "")))
		if not wid.is_empty() and not walls.has(wid):
			return "placeable_data references unknown wall '%s'" % wid
	if not item.consumable_data.is_empty():
		var eid := StringName(str(item.consumable_data.get("effect_id", "")))
		if not eid.is_empty() and not statuses.has(eid):
			return "consumable_data references unknown status '%s'" % eid
	if not item.seed_data.is_empty():
		var cid := StringName(str(item.seed_data.get("crop_id", "")))
		var cdef := crops.get(cid) as CropDef
		if cdef == null:
			return "seed_data references unknown crop '%s'" % cid
		if cdef.seed_item_id != item.id:
			return "seed_data crop '%s' does not list this item as seed_item_id" % cid
	return ""


func _validate_recipe_references(recipe: RecipeDef) -> String:
	if recipe.station_id != CraftingService.STATION_HAND:
		var found_station := false
		for tile_id: StringName in tiles:
			var tile := tiles[tile_id] as TileDef
			if tile.kind == "station" and tile.station_id == recipe.station_id:
				found_station = true
				break
		if not found_station:
			return "recipe references unknown station '%s'" % recipe.station_id
	for entry: Dictionary in recipe.inputs:
		var item_id := StringName(str(entry["item_id"]))
		if not items.has(item_id):
			return "recipe input references unknown item '%s'" % item_id
		var idef := items[item_id] as ItemDef
		if int(entry["count"]) > idef.max_stack:
			return "recipe input count exceeds max_stack for '%s'" % item_id
	for entry: Dictionary in recipe.outputs:
		var item_id := StringName(str(entry["item_id"]))
		if not items.has(item_id):
			return "recipe output references unknown item '%s'" % item_id
		var idef := items[item_id] as ItemDef
		if int(entry["count"]) > idef.max_stack:
			return "recipe output count exceeds max_stack for '%s'" % item_id
	return ""


func _validate_skill_references(skill: SkillDef) -> String:
	for prereq: StringName in skill.prerequisites:
		if not skills.has(prereq):
			return "skill prerequisite '%s' not found" % prereq
		var pdef := skills[prereq] as SkillDef
		if pdef.tier >= skill.tier:
			return "skill prerequisite '%s' must be from a lower tier" % prereq
	return ""


func _validate_loot_references(table: LootTableDef) -> String:
	for e: Dictionary in table.entries:
		var item_id := StringName(str(e.get("item_id", "")))
		if not items.has(item_id):
			return "loot entry references unknown item '%s'" % item_id
		var idef := items[item_id] as ItemDef
		if int(e.get("max_count", 1)) > idef.max_stack:
			return "loot entry max_count exceeds max_stack for '%s'" % item_id
	for g: Dictionary in table.guaranteed:
		var item_id := StringName(str(g.get("item_id", "")))
		if not items.has(item_id):
			return "loot guaranteed references unknown item '%s'" % item_id
		var idef := items[item_id] as ItemDef
		if int(g.get("max_count", 1)) > idef.max_stack:
			return "loot guaranteed max_count exceeds max_stack for '%s'" % item_id
	return ""


func _validate_enemy_references(enemy: EnemyDef) -> String:
	if not enemy.loot_table_id.is_empty() and not loot_tables.has(enemy.loot_table_id):
		return "enemy references unknown loot_table_id '%s'" % enemy.loot_table_id
	for atk: Dictionary in enemy.attacks:
		var tid := StringName(str(atk.get("telegraph_id", "")))
		if not telegraphs.has(tid):
			return "enemy attack references unknown telegraph '%s'" % tid
		var sid := StringName(str(atk.get("status_effect_id", "")))
		if not sid.is_empty() and not statuses.has(sid):
			return "enemy attack references unknown status '%s'" % sid
	return ""


func validate_wall(def: Resource) -> String:
	if def == null or not (def is WallDef):
		return "not a WallDef"
	var wall := def as WallDef
	if not _matches(wall.id, WALL_ID_PATTERN):
		return "invalid wall id '%s'" % wall.id
	if wall.schema_version != WallDef.SCHEMA_VERSION:
		return "unsupported schema_version %d" % wall.schema_version
	if wall.name_key.is_empty():
		return "missing name_key"
	if wall.hardness <= 0.0 or is_nan(wall.hardness) or is_inf(wall.hardness):
		return "wall hardness must be > 0"
	if not (wall.required_tool in ["hammer", "none"]):
		return "wall required_tool must be 'hammer' or 'none'"
	if wall.required_tier < 0 or wall.required_tier > 4:
		return "wall required_tier must be 0..4"
	if wall.atlas_ref.is_empty():
		return "missing atlas_ref"
	for drop: Variant in wall.drops:
		var drop_error := _validate_drop(drop)
		if not drop_error.is_empty():
			return drop_error
	return ""


func validate_biome(def: Resource) -> String:
	if def == null or not (def is BiomeDef):
		return "not a BiomeDef"
	var biome := def as BiomeDef
	if not _matches(biome.id, BIOME_ID_PATTERN):
		return "invalid biome id '%s'" % biome.id
	if biome.schema_version != BiomeDef.SCHEMA_VERSION:
		return "unsupported schema_version %d" % biome.schema_version
	if biome.name_key.is_empty():
		return "missing name_key"
	if not (biome.layer in ["surface", "underground"]):
		return "invalid biome layer '%s'" % biome.layer
	if biome.id == &"biome.hollow_deep":
		if biome.layer != "underground":
			return "Hollow Deep must use layer 'underground'"
	elif biome.layer != "surface":
		return "surface biomes must use layer 'surface'"
	if biome.min_region_width < 128:
		return "biome min_region_width must be >= 128"
	if biome.surface_tile_id.is_empty() or biome.subsurface_tile_id.is_empty() or biome.stone_tile_id.is_empty():
		return "biome must specify surface, subsurface, and stone tile IDs"
	if biome.weather_ids.is_empty():
		return "biome must define at least one weather_id"
	if not (biome.music_id in MUSIC_IDS):
		return "invalid biome music_id '%s'" % biome.music_id
	var depth_ranks := ["sky", "surface", "shallow", "deep", "hollow"]
	for raw: Variant in biome.enemy_spawn_entries:
		if typeof(raw) != TYPE_DICTIONARY:
			return "biome enemy_spawn_entry must be a dictionary"
		var entry: Dictionary = raw
		var eid := StringName(str(entry.get("enemy_id", "")))
		if not _matches(eid, ENEMY_ID_PATTERN):
			return "invalid biome enemy_id '%s'" % str(eid)
		if float(entry.get("weight", 0.0)) <= 0.0:
			return "biome enemy_spawn_entry weight must be > 0"
		if not (str(entry.get("time", "")) in ["any", "day", "night"]):
			return "biome enemy_spawn_entry time must be any/day/night"
		var min_band := str(entry.get("min_depth_band", ""))
		var max_band := str(entry.get("max_depth_band", ""))
		if not (min_band in depth_ranks) or not (max_band in depth_ranks):
			return "biome enemy_spawn_entry has invalid depth band"
		if depth_ranks.find(min_band) > depth_ranks.find(max_band):
			return "biome enemy_spawn_entry min_depth_band exceeds max_depth_band"
		var band_min := depth_ranks.find(min_band)
		var band_max := depth_ranks.find(max_band)
		if biome.layer == "underground":
			if band_min < depth_ranks.find("hollow") or band_max > depth_ranks.find("hollow"):
				return "biome enemy_spawn_entry depth band outside underground biome range"
		elif band_min < depth_ranks.find("sky") or band_max > depth_ranks.find("deep"):
			return "biome enemy_spawn_entry depth band outside surface biome range"
	for tid: StringName in biome.decor_ids:
		if tid.is_empty():
			return "biome decor_ids contains empty tile id"
	for pid: StringName in biome.plant_ids:
		if pid.is_empty():
			return "biome plant_ids contains empty tile id"
	return ""


func validate_weather(def: Resource) -> String:
	if def == null or not (def is WeatherDef):
		return "not a WeatherDef"
	var w := def as WeatherDef
	if not _matches(w.id, WEATHER_ID_PATTERN):
		return "invalid weather id '%s'" % w.id
	if w.schema_version != WeatherDef.SCHEMA_VERSION:
		return "unsupported schema_version %d" % w.schema_version
	if w.name_key.is_empty():
		return "missing name_key"
	if w.biome_ids.is_empty():
		return "weather must specify at least one biome_id"
	if w.weight <= 0.0:
		return "weather weight must be > 0"
	if not is_finite(w.duration_min_sec) or not is_finite(w.duration_max_sec) \
			or w.duration_min_sec < 240.0 or w.duration_max_sec > 480.0 \
			or w.duration_max_sec < w.duration_min_sec:
		return "weather duration must be within 240-480 s"
	if w.visibility_modifier <= 0.0 or w.visibility_modifier > 2.0:
		return "invalid weather visibility_modifier"
	if w.applies_cold and not (w.id in [&"weather.snowfall", &"weather.blizzard"]):
		return "only snowfall/blizzard weather may applies_cold"
	if typeof(w.fishing_modifiers) != TYPE_DICTIONARY:
		return "weather fishing_modifiers must be a dictionary"
	for raw_key: Variant in w.fishing_modifiers:
		if str(raw_key) != "weight_multipliers":
			return "weather fishing_modifiers has unknown key '%s'" % str(raw_key)
	var raw_mods: Variant = w.fishing_modifiers.get("weight_multipliers", {})
	if typeof(raw_mods) != TYPE_DICTIONARY:
		return "weather fishing_modifiers.weight_multipliers must be a dictionary"
	for raw_item: Variant in (raw_mods as Dictionary):
		var iid := StringName(str(raw_item))
		if not _matches(iid, ITEM_ID_PATTERN):
			return "weather fishing modifier invalid item_id '%s'" % str(raw_item)
		var raw_mult: Variant = (raw_mods as Dictionary)[raw_item]
		if typeof(raw_mult) != TYPE_INT and typeof(raw_mult) != TYPE_FLOAT:
			return "weather fishing multiplier for '%s' must be numeric" % str(raw_item)
		var mult := float(raw_mult)
		if not is_finite(mult) or mult < 0.0 or mult > 10.0:
			return "weather fishing multiplier for '%s' must be 0..10" % str(raw_item)
	return ""


func validate_telegraph(def: Resource) -> String:
	if def == null or not (def is TelegraphDef):
		return "not a TelegraphDef"
	var t := def as TelegraphDef
	if not _matches(t.id, TELEGRAPH_ID_PATTERN):
		return "invalid telegraph id '%s'" % t.id
	if t.schema_version != TelegraphDef.SCHEMA_VERSION:
		return "unsupported schema_version %d" % t.schema_version
	if t.vfx_id.is_empty() or t.sfx_id.is_empty():
		return "telegraph missing vfx_id or sfx_id"
	if not (t.shape in TelegraphDef.SHAPES):
		return "invalid telegraph shape '%s'" % t.shape
	if t.length_px <= 0.0 or t.width_px <= 0.0:
		return "telegraph length_px/width_px must be > 0"
	return ""


func validate_boss(def: Resource) -> String:
	if def == null or not (def is BossDef):
		return "not a BossDef"
	var boss := def as BossDef
	if not _matches(boss.id, BOSS_ID_PATTERN):
		return "invalid boss id '%s'" % boss.id
	if boss.schema_version != BossDef.SCHEMA_VERSION:
		return "unsupported schema_version %d" % boss.schema_version
	if boss.name_key.is_empty() or boss.intro_key.is_empty():
		return "boss missing name_key or intro_key"
	if boss.biomes.is_empty():
		return "boss must specify at least one biome"
	if boss.threat_tier < 1 or boss.threat_tier > 5 or boss.difficulty < 1 or boss.difficulty > 5:
		return "invalid boss threat_tier or difficulty"
	if not (boss.behavior_id in BOSS_BEHAVIOR_IDS):
		return "invalid boss behavior_id '%s'" % boss.behavior_id
	if not (boss.music_id in MUSIC_IDS):
		return "invalid boss music_id '%s'" % boss.music_id
	if boss.xp_override < -1 or boss.xp_override == 0:
		return "boss xp_override must be -1 or > 0"
	if boss.max_hp <= 0 or boss.defense < 0 or boss.move_speed <= 0.0:
		return "invalid boss stats"
	if boss.hurtbox.x <= 0.0 or boss.hurtbox.y <= 0.0:
		return "boss hurtbox must be positive"
	if not (boss.arena_kind in ARENA_KINDS):
		return "invalid boss arena_kind '%s'" % boss.arena_kind
	if not _matches(boss.defeat_flag, "^flag\\.boss\\.[a-z][a-z0-9_]*$"):
		return "invalid boss defeat_flag '%s'" % boss.defeat_flag
	if boss.phases.size() < 2:
		return "boss must define at least 2 phases"
	var last_threshold := 1.0001
	for raw_phase: Variant in boss.phases:
		if typeof(raw_phase) != TYPE_DICTIONARY:
			return "boss phase must be a dictionary"
		var phase: Dictionary = raw_phase
		var threshold := float(phase.get("threshold", -1.0))
		if is_nan(threshold) or threshold <= 0.0 or threshold > 1.0:
			return "boss phase threshold must be in (0, 1]"
		if threshold >= last_threshold:
			return "boss phase thresholds must be strictly descending"
		last_threshold = threshold
		if str(phase.get("banner_key", "")).is_empty():
			return "boss phase missing banner_key"
		var pbehs: Variant = phase.get("behavior_ids", [])
		if typeof(pbehs) != TYPE_ARRAY or (pbehs as Array).is_empty():
			return "boss phase must define behavior_ids"
		for raw_beh: Variant in (pbehs as Array):
			if not (StringName(str(raw_beh)) in BOSS_BEHAVIOR_IDS):
				return "boss phase references invalid behavior_id '%s'" % str(raw_beh)
	if boss.attacks.is_empty():
		return "boss must define at least one attack"
	for raw_atk: Variant in boss.attacks:
		if typeof(raw_atk) != TYPE_DICTIONARY:
			return "boss attack must be a dictionary"
		var atk: Dictionary = raw_atk
		if int(atk.get("damage", 0)) <= 0:
			return "boss attack damage must be > 0"
		if not (str(atk.get("damage_type", "")) in DAMAGE_TYPES):
			return "invalid boss attack damage_type"
		if not _matches(StringName(str(atk.get("telegraph_id", ""))), TELEGRAPH_ID_PATTERN):
			return "boss attack missing/invalid telegraph_id"
		var boss_pid: Variant = atk.get("projectile_id")
		if boss_pid != null and not str(boss_pid).is_empty() \
				and not _matches(StringName(str(boss_pid)), PROJECTILE_ID_PATTERN):
			return "boss attack invalid projectile_id '%s'" % str(boss_pid)
		var windup := float(atk.get("windup_sec", 0.0))
		var active := float(atk.get("active_sec", 0.0))
		var rec := float(atk.get("recovery_sec", -1.0))
		var cd := float(atk.get("cooldown_sec", -1.0))
		if windup <= 0.0 or active <= 0.0 or rec < 0.0 or cd < (windup + active + rec):
			return "invalid boss attack timings"
		if float(atk.get("range", 0.0)) <= 0.0 or float(atk.get("knockback", -1.0)) < 0.0:
			return "invalid boss attack range/knockback"
	if boss.max_adds < 0 or boss.max_adds > 6:
		return "boss max_adds must be 0..6"
	if boss.rewards.is_empty():
		return "boss must define at least one reward"
	for raw_reward: Variant in boss.rewards:
		if typeof(raw_reward) != TYPE_DICTIONARY:
			return "boss reward must be a dictionary"
		var reward: Dictionary = raw_reward
		if not _matches(StringName(str(reward.get("item_id", ""))), ITEM_ID_PATTERN):
			return "invalid boss reward item_id '%s'" % str(reward.get("item_id", ""))
		if int(reward.get("count", 0)) < 1:
			return "boss reward count must be >= 1"
	for dtype: String in DAMAGE_TYPES:
		var r := float(boss.resistances.get(dtype, 1.0))
		if is_nan(r) or is_inf(r) or r < 0.0 or r > 2.0:
			return "boss resistance '%s' must be 0..2" % dtype
	return ""


func validate_npc(def: Resource) -> String:
	if def == null or not (def is NpcDef):
		return "not an NpcDef"
	var npc := def as NpcDef
	if not _matches(npc.id, NPC_ID_PATTERN):
		return "invalid npc id '%s'" % npc.id
	if npc.schema_version != NpcDef.SCHEMA_VERSION:
		return "unsupported schema_version %d" % npc.schema_version
	if npc.name_key.is_empty() or not (npc.role in NPC_ROLES):
		return "invalid npc name_key or role '%s'" % npc.role
	if not _matches(npc.cabin_id, "^cabin\\.[a-z][a-z0-9_]*$"):
		return "invalid npc cabin_id '%s'" % npc.cabin_id
	if npc.stock_refresh != "daily":
		return "npc stock_refresh must be 'daily'"
	if npc.cabin_biome_id.is_empty():
		return "npc must define cabin_biome_id"
	if npc.recruit_dialogue_keys.is_empty():
		return "npc must define recruit_dialogue_keys"
	if npc.side_quest_id.is_empty():
		return "npc must define side_quest_id"
	if npc.home_radius_tiles < 8 or npc.home_radius_tiles > 32:
		return "npc home_radius_tiles must be 8..32"
	for raw: Variant in npc.shop_entries:
		if typeof(raw) != TYPE_DICTIONARY:
			return "npc shop entry must be a dictionary"
		var entry: Dictionary = raw
		var iid := StringName(str(entry.get("item_id", "")))
		if not _matches(iid, ITEM_ID_PATTERN):
			return "invalid npc shop item_id '%s'" % str(iid)
		var stock := int(entry.get("stock", -1))
		if stock < 0 or stock > 200:
			return "npc shop stock must be 0..200"
		if int(entry.get("buy_price", 0)) <= 0:
			return "npc shop buy_price must be > 0"
		if entry.has("sell_price") and entry["sell_price"] != null and int(entry["sell_price"]) < 0:
			return "npc shop sell_price must be >= 0"
	return ""


func validate_quest(def: Resource) -> String:
	if def == null or not (def is QuestDef):
		return "not a QuestDef"
	var quest := def as QuestDef
	if not _matches(quest.id, QUEST_ID_PATTERN):
		return "invalid quest id '%s'" % quest.id
	if quest.schema_version != QuestDef.SCHEMA_VERSION:
		return "unsupported schema_version %d" % quest.schema_version
	if quest.title_key.is_empty() or quest.description_key.is_empty():
		return "quest missing title_key or description_key"
	if not (quest.kind in ["main", "side", "notice"]):
		return "invalid quest kind '%s'" % quest.kind
	if quest.kind == "main" and (quest.chapter < 1 or quest.chapter > 5):
		return "main quest chapter must be 1..5"
	if quest.kind != "main" and quest.chapter != 0:
		return "non-main quest chapter must be null/0"
	if quest.objectives.is_empty():
		return "quest must define at least one objective"
	if quest.rewards.is_empty():
		return "quest must define at least one reward"
	for raw: Variant in quest.objectives:
		if typeof(raw) != TYPE_DICTIONARY:
			return "quest objective must be a dictionary"
		var obj: Dictionary = raw
		if not (str(obj.get("type", "")) in ["kill", "gather", "craft", "fish", "talk", "reach", "interact"]):
			return "invalid quest objective type '%s'" % str(obj.get("type", ""))
		if int(obj.get("count", 0)) <= 0:
			return "quest objective count must be > 0"
		if str(obj.get("description_key", "")).is_empty():
			return "quest objective missing description_key"
	if not (quest.available_from in ["npc", "board", "auto"]):
		return "invalid quest available_from '%s'" % quest.available_from
	if quest.kind == "notice" and not quest.repeatable:
		return "notice quests must be repeatable"
	if quest.kind != "notice" and quest.repeatable:
		return "only notice quests may be repeatable"
	return ""


func validate_crop(def: Resource) -> String:
	if def == null or not (def is CropDef):
		return "not a CropDef"
	var crop := def as CropDef
	if not _matches(crop.id, CROP_ID_PATTERN):
		return "invalid crop id '%s'" % crop.id
	if crop.schema_version != CropDef.SCHEMA_VERSION:
		return "unsupported schema_version %d" % crop.schema_version
	if crop.name_key.is_empty():
		return "crop missing name_key"
	if crop.days_to_mature < 2 or crop.days_to_mature > 4 or crop.stages != 3:
		return "crop days_to_mature must be 2..4 and stages 3"
	if crop.plant_tile_id.is_empty():
		return "crop missing plant_tile_id"
	if crop.harvest_min < 1 or crop.harvest_max < crop.harvest_min:
		return "invalid crop harvest range"
	if crop.bonus_seed_chance < 0.0 or crop.bonus_seed_chance > 1.0:
		return "crop bonus_seed_chance must be 0..1"
	return ""


func validate_fish_table(def: Resource) -> String:
	if def == null or not (def is FishTableDef):
		return "not a FishTableDef"
	var table := def as FishTableDef
	if not _matches(table.id, FISH_TABLE_ID_PATTERN):
		return "invalid fish_table id '%s'" % table.id
	if table.schema_version != FishTableDef.SCHEMA_VERSION:
		return "unsupported schema_version %d" % table.schema_version
	if table.biome_id == &"biome.cinder_peaks":
		return "Cinder Peaks must not define a water fish table (DATA_SCHEMAS §2.10)"
	if table.min_water_tiles < 2:
		return "fish_table min_water_tiles must be >= 2"
	if table.entries.is_empty():
		return "fish_table must define at least one entry"
	for raw: Variant in table.entries:
		if typeof(raw) != TYPE_DICTIONARY:
			return "fish_table entry must be a dictionary"
		var entry: Dictionary = raw
		var iid := StringName(str(entry.get("item_id", "")))
		if not _matches(iid, ITEM_ID_PATTERN):
			return "invalid fish entry item_id '%s'" % str(iid)
		if float(entry.get("weight", 0.0)) <= 0.0:
			return "fish entry weight must be > 0"
		if not (str(entry.get("time", "any")) in ["any", "day", "night"]):
			return "invalid fish entry time"
		var raw_w: Variant = entry.get("weather_ids", [])
		if typeof(raw_w) != TYPE_ARRAY:
			return "fish entry weather_ids must be an array"
		for wid: Variant in (raw_w as Array):
			if typeof(wid) != TYPE_STRING and typeof(wid) != TYPE_STRING_NAME:
				return "fish entry weather_ids entries must be strings"
			if not (StringName(str(wid)) in table.enabled_weather_ids):
				return "fish entry weather '%s' is not enabled by the table" % str(wid)
	var bdef := biomes.get(table.biome_id) as BiomeDef
	if bdef != null:
		for ew: StringName in table.enabled_weather_ids:
			if not (ew in bdef.weather_ids):
				return "fish_table enabled weather '%s' does not belong to biome '%s'" % [ew, table.biome_id]
	return ""


func _run_cross_reference_checks() -> void:
	for id: StringName in tiles:
		var msg := _validate_tile_references(tiles[id] as TileDef)
		if not msg.is_empty():
			errors.append("%s: %s" % [(tiles[id] as Resource).resource_path, msg])
	for id: StringName in walls:
		var wall := walls[id] as WallDef
		for drop: Variant in wall.drops:
			var iid := StringName(str((drop as Dictionary).get("item_id", "")))
			if not items.has(iid):
				errors.append("%s: wall drop references unknown item '%s'" % [wall.resource_path, iid])
	for id: StringName in items:
		var msg := _validate_item_references(items[id] as ItemDef)
		if not msg.is_empty():
			errors.append("%s: %s" % [(items[id] as Resource).resource_path, msg])
	for id: StringName in recipes:
		var msg := _validate_recipe_references(recipes[id] as RecipeDef)
		if not msg.is_empty():
			errors.append("%s: %s" % [(recipes[id] as Resource).resource_path, msg])
	for id: StringName in skills:
		var msg := _validate_skill_references(skills[id] as SkillDef)
		if not msg.is_empty():
			errors.append("%s: %s" % [(skills[id] as Resource).resource_path, msg])
	for id: StringName in loot_tables:
		var msg := _validate_loot_references(loot_tables[id] as LootTableDef)
		if not msg.is_empty():
			errors.append("%s: %s" % [(loot_tables[id] as Resource).resource_path, msg])
	for id: StringName in enemies:
		var msg := _validate_enemy_references(enemies[id] as EnemyDef)
		if not msg.is_empty():
			errors.append("%s: %s" % [(enemies[id] as Resource).resource_path, msg])
	for id: StringName in biomes:
		var msg := _validate_biome_references(biomes[id] as BiomeDef)
		if not msg.is_empty():
			errors.append("%s: %s" % [(biomes[id] as Resource).resource_path, msg])
	for id: StringName in weather:
		var w := weather[id] as WeatherDef
		for bid: StringName in w.biome_ids:
			if not biomes.has(bid):
				errors.append("%s: weather references unknown biome '%s'" % [w.resource_path, bid])
				continue
			var bdef := biomes[bid] as BiomeDef
			if bdef != null and not (w.id in bdef.weather_ids):
				errors.append("%s: weather '%s' is not listed in biome '%s' weather_ids" % [w.resource_path, w.id, bid])
		var raw_mods: Variant = w.fishing_modifiers.get("weight_multipliers", {})
		if typeof(raw_mods) == TYPE_DICTIONARY:
			for raw_item: Variant in (raw_mods as Dictionary):
				var iid := StringName(str(raw_item))
				if not items.has(iid):
					errors.append("%s: weather fishing modifier references unknown item '%s'" % [w.resource_path, iid])
				elif (items[iid] as ItemDef).category != "fish":
					errors.append("%s: weather fishing modifier item '%s' is not category 'fish'" % [w.resource_path, iid])
	var default_errors: PackedStringArray = _validate_weather_defaults()
	for message: String in default_errors:
		errors.append(message)
	for id: StringName in bosses:
		var msg := _validate_boss_references(bosses[id] as BossDef)
		if not msg.is_empty():
			errors.append("%s: %s" % [(bosses[id] as Resource).resource_path, msg])
	for id: StringName in npcs:
		var msg := _validate_npc_references(npcs[id] as NpcDef)
		if not msg.is_empty():
			errors.append("%s: %s" % [(npcs[id] as Resource).resource_path, msg])
	for id: StringName in quests:
		var msg := _validate_quest_references(quests[id] as QuestDef)
		if not msg.is_empty():
			errors.append("%s: %s" % [(quests[id] as Resource).resource_path, msg])
	_check_quest_cycles()
	for id: StringName in crops:
		var msg := _validate_crop_references(crops[id] as CropDef)
		if not msg.is_empty():
			errors.append("%s: %s" % [(crops[id] as Resource).resource_path, msg])
	for id: StringName in fish_tables:
		var msg := _validate_fish_table_references(fish_tables[id] as FishTableDef)
		if not msg.is_empty():
			errors.append("%s: %s" % [(fish_tables[id] as Resource).resource_path, msg])


func _validate_weather_defaults() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for bid: StringName in biomes:
		var biome := biomes[bid] as BiomeDef
		if biome == null or biome.weather_ids.is_empty():
			continue
		var best: WeatherDef = null
		var best_weight := -1.0
		var has_clear := false
		var non_clear_max := -1.0
		for wid: StringName in biome.weather_ids:
			var w := weather.get(wid) as WeatherDef
			if w == null:
				continue
			if "clear" in w.tags:
				has_clear = true
			else:
				non_clear_max = maxf(non_clear_max, w.weight)
			if w.weight > best_weight:
				best_weight = w.weight
				best = w
		if not has_clear:
			out.append("%s: biome '%s' has no clear weather" % [biome.resource_path, bid])
		elif best == null or not ("clear" in best.tags):
			out.append("%s: biome '%s' highest-weight weather must be clear" % [biome.resource_path, bid])
		elif best.weight <= non_clear_max:
			out.append("%s: biome '%s' clear weather must strictly outweigh other weather" % [biome.resource_path, bid])
	return out


func _validate_biome_references(biome: BiomeDef) -> String:
	for tid: StringName in [biome.surface_tile_id, biome.subsurface_tile_id, biome.stone_tile_id]:
		if not tiles.has(tid):
			return "biome references unknown tile '%s'" % tid
	if not biome.tree_tile_id.is_empty() and not tiles.has(biome.tree_tile_id):
		return "biome references unknown tree_tile_id '%s'" % biome.tree_tile_id
	for tid: StringName in biome.decor_ids:
		if not tiles.has(tid):
			return "biome decor_ids references unknown tile '%s'" % tid
		if (tiles[tid] as TileDef).kind != "decor":
			return "biome decor_ids tile '%s' is not kind 'decor'" % tid
	for pid: StringName in biome.plant_ids:
		if not tiles.has(pid):
			return "biome plant_ids references unknown tile '%s'" % pid
		if (tiles[pid] as TileDef).kind != "plant":
			return "biome plant_ids tile '%s' is not kind 'plant'" % pid
	if not biome.water_fish_table_id.is_empty():
		if biome.id == &"biome.cinder_peaks":
			return "Cinder Peaks biome must leave water_fish_table_id empty"
		if not fish_tables.has(biome.water_fish_table_id):
			return "biome references unknown fish_table '%s'" % biome.water_fish_table_id
	for wid: StringName in biome.weather_ids:
		if not weather.has(wid):
			return "biome references unknown weather '%s'" % wid
		var wdef := weather[wid] as WeatherDef
		if wdef != null and not (biome.id in wdef.biome_ids):
			return "biome weather '%s' does not list biome '%s'" % [wid, biome.id]
	for entry: Dictionary in biome.enemy_spawn_entries:
		var eid := StringName(str(entry.get("enemy_id", "")))
		if not enemies.has(eid):
			return "biome references unknown enemy '%s'" % eid
	return ""


func _validate_boss_references(boss: BossDef) -> String:
	for bid: StringName in boss.biomes:
		if not biomes.has(bid):
			return "boss references unknown biome '%s'" % bid
	if not boss.loot_table_id.is_empty() and not loot_tables.has(boss.loot_table_id):
		return "boss references unknown loot_table_id '%s'" % boss.loot_table_id
	for atk: Dictionary in boss.attacks:
		var tid := StringName(str(atk.get("telegraph_id", "")))
		if not telegraphs.has(tid):
			return "boss attack references unknown telegraph '%s'" % tid
		var sid := StringName(str(atk.get("status_effect_id", "")))
		if not sid.is_empty() and not statuses.has(sid):
			return "boss attack references unknown status '%s'" % sid
	for rew: Dictionary in boss.rewards:
		var iid := StringName(str(rew.get("item_id", "")))
		if not iid.is_empty() and not items.has(iid):
			return "boss reward references unknown item '%s'" % iid
	return ""


func _validate_npc_references(npc: NpcDef) -> String:
	if not npc.cabin_biome_id.is_empty() and not biomes.has(npc.cabin_biome_id):
		return "npc references unknown cabin_biome_id '%s'" % npc.cabin_biome_id
	if not quests.has(npc.side_quest_id):
		return "npc references unknown side_quest_id '%s'" % npc.side_quest_id
	for entry: Dictionary in npc.shop_entries:
		var iid := StringName(str(entry.get("item_id", "")))
		if not items.has(iid):
			return "npc shop references unknown item '%s'" % iid
	return ""


func _validate_quest_references(quest: QuestDef) -> String:
	for pre: StringName in quest.prerequisites:
		if String(pre).begins_with("flag."):
			if not _matches(pre, "^flag\\.[a-z][a-z0-9_]*$"):
				return "quest prerequisite flag has invalid format '%s'" % pre
			continue
		if not quests.has(pre):
			return "quest prerequisite '%s' not found" % pre
	if not quest.turn_in_npc_id.is_empty() and not npcs.has(quest.turn_in_npc_id):
		return "quest turn_in_npc_id '%s' not found" % quest.turn_in_npc_id
	for obj: Dictionary in quest.objectives:
		var otype := str(obj.get("type", ""))
		var target := StringName(str(obj.get("target_id", "")))
		match otype:
			"gather", "fish":
				if not items.has(target):
					return "quest %s objective unknown item '%s'" % [otype, target]
			"kill":
				if not enemies.has(target) and not bosses.has(target):
					return "quest kill objective unknown enemy/boss '%s'" % target
			"craft":
				if not recipes.has(target) and not items.has(target):
					return "quest craft objective unknown recipe/item '%s'" % target
			"talk":
				if not npcs.has(target):
					return "quest talk objective unknown npc '%s'" % target
			"reach":
				if not biomes.has(target):
					return "quest reach objective unknown biome '%s'" % target
			"interact":
				if not tiles.has(target) and not items.has(target):
					return "quest interact objective unknown target '%s'" % target
	for rew: Dictionary in quest.rewards:
		var rtype := str(rew.get("type", ""))
		if not (rtype in ["item", "lumen", "xp"]):
			return "quest reward has invalid type '%s'" % rtype
		if rtype == "item":
			var iid := StringName(str(rew.get("item_id", "")))
			if not items.has(iid):
				return "quest reward references unknown item '%s'" % iid
			if int(rew.get("count", 0)) < 1:
				return "quest item reward count must be >= 1"
		elif int(rew.get("amount", 0)) < 1:
			return "quest %s reward amount must be >= 1" % rtype
	return ""


func _check_quest_cycles() -> void:
	var state: Dictionary = {}
	for qid: StringName in quests:
		if int(state.get(qid, 0)) == 0:
			_visit_quest_dfs(qid, state)


func _visit_quest_dfs(qid: StringName, state: Dictionary) -> void:
	state[qid] = 1
	var q := quests[qid] as QuestDef
	for pre: StringName in q.prerequisites:
		if String(pre).begins_with("flag.") or not quests.has(pre):
			continue
		var s := int(state.get(pre, 0))
		if s == 1:
			errors.append("%s: quest prerequisite cycle involving '%s'" % [q.resource_path, pre])
		elif s == 0:
			_visit_quest_dfs(pre, state)
	state[qid] = 2


func _validate_crop_references(crop: CropDef) -> String:
	var seed_item := items.get(crop.seed_item_id) as ItemDef
	if seed_item == null:
		return "crop seed_item_id '%s' not found" % crop.seed_item_id
	if seed_item.category != "seed" or StringName(str(seed_item.seed_data.get("crop_id", ""))) != crop.id:
		return "crop seed_item_id '%s' is not a seed for this crop" % crop.seed_item_id
	if not items.has(crop.produce_item_id):
		return "crop produce_item_id '%s' not found" % crop.produce_item_id
	var plant_tile := tiles.get(crop.plant_tile_id) as TileDef
	if plant_tile == null:
		return "crop plant_tile_id '%s' not found" % crop.plant_tile_id
	if not (plant_tile.tags.has("farmland") or plant_tile.tags.has("tillable")):
		return "crop plant_tile_id '%s' must be farmland or tillable" % crop.plant_tile_id
	return ""


func _validate_fish_table_references(table: FishTableDef) -> String:
	if not biomes.has(table.biome_id):
		return "fish_table references unknown biome '%s'" % table.biome_id
	var bdef := biomes[table.biome_id] as BiomeDef
	for wid: StringName in table.enabled_weather_ids:
		if not weather.has(wid):
			return "fish_table references unknown weather '%s'" % wid
		if not (wid in bdef.weather_ids):
			return "fish_table enabled weather '%s' does not belong to biome '%s'" % [wid, table.biome_id]
	for entry: Dictionary in table.entries:
		var iid := StringName(str(entry.get("item_id", "")))
		if not items.has(iid):
			return "fish_table references unknown item '%s'" % iid
		var idef := items[iid] as ItemDef
		if idef == null or idef.category != "fish":
			return "fish_table entry item '%s' must have category 'fish'" % iid
		var ews: Array = entry.get("weather_ids", [])
		for raw_w: Variant in ews:
			var ew := StringName(str(raw_w))
			if not weather.has(ew):
				return "fish_table entry references unknown weather '%s'" % ew
			if not (ew in table.enabled_weather_ids):
				return "fish_table entry weather '%s' is not enabled by the table" % ew
	# Every enabled weather (or the weather-independent case) must cover day and night.
	var check_weathers: Array[StringName] = table.enabled_weather_ids.duplicate()
	if check_weathers.is_empty():
		check_weathers.append(&"")
	for w: StringName in check_weathers:
		for time_cat: String in ["day", "night"]:
			var covered := false
			for entry: Dictionary in table.entries:
				var e_time := str(entry.get("time", "any"))
				if e_time != "any" and e_time != time_cat:
					continue
				var ews: Array = entry.get("weather_ids", [])
				if not ews.is_empty() and not (w in ews):
					continue
				covered = true
				break
			if not covered:
				return "fish_table does not cover %s/%s" % [str(w) if not w.is_empty() else "any", time_cat]
	return ""


func validate_1_0_minimums() -> PackedStringArray:
	var min_errors: PackedStringArray = PackedStringArray()
	if biomes.size() < 5:
		min_errors.append("Biomes: expected >= 5, got %d" % biomes.size())
	if enemies.size() < 20:
		min_errors.append("Enemies: expected >= 20, got %d" % enemies.size())
	if bosses.size() < 5:
		min_errors.append("Bosses: expected >= 5, got %d" % bosses.size())
	if npcs.size() < 6:
		min_errors.append("NPCs: expected >= 6, got %d" % npcs.size())
	if skills.size() < 18:
		min_errors.append("Skills: expected >= 18, got %d" % skills.size())
	if crops.size() < 4:
		min_errors.append("Crops: expected >= 4, got %d" % crops.size())
	if recipes.size() < 50:
		min_errors.append("Recipes: expected >= 50, got %d" % recipes.size())
	if fish_tables.size() < 4:
		min_errors.append("Fish tables: expected >= 4, got %d" % fish_tables.size())
	if walls.size() < 4:
		min_errors.append("Walls: expected >= 4, got %d" % walls.size())
	if statuses.size() < 15:
		min_errors.append("Statuses: expected >= 15, got %d" % statuses.size())
	if weather.size() < 10:
		min_errors.append("Weather: expected >= 10, got %d" % weather.size())
	if telegraphs.size() < 10:
		min_errors.append("Telegraphs: expected >= 10, got %d" % telegraphs.size())
	if loot_tables.size() < 25:
		min_errors.append("Loot tables: expected >= 25, got %d" % loot_tables.size())

	var tools := 0
	var weapons := 0
	var armor := 0
	var accessories := 0
	var fish_items := 0
	var meals := 0
	var potions := 0
	var placeables := 0
	var non_wall_placeables := 0
	for iid: StringName in items:
		var item := items[iid] as ItemDef
		match item.category:
			"tool":
				tools += 1
			"weapon":
				weapons += 1
			"armor":
				armor += 1
			"accessory":
				accessories += 1
			"fish":
				fish_items += 1
			"placeable":
				placeables += 1
				if not String(item.placeable_data.get("tile_id", "")).is_empty():
					non_wall_placeables += 1
			"consumable":
				if "meal" in item.tags:
					meals += 1
				elif "potion" in item.tags:
					potions += 1
	if tools < 19:
		min_errors.append("Tools: expected >= 19, got %d" % tools)
	if weapons < 21:
		min_errors.append("Weapons: expected >= 21, got %d" % weapons)
	if armor < 18:
		min_errors.append("Armor: expected >= 18, got %d" % armor)
	if accessories < 7:
		min_errors.append("Accessories: expected >= 7, got %d" % accessories)
	if fish_items < 6:
		min_errors.append("Fish items: expected >= 6, got %d" % fish_items)
	if meals < 8:
		min_errors.append("Meals: expected >= 8, got %d" % meals)
	if potions < 6:
		min_errors.append("Potions: expected >= 6, got %d" % potions)
	if placeables < 20:
		min_errors.append("Placeable items: expected >= 20, got %d" % placeables)
	if non_wall_placeables < 20:
		min_errors.append("Crafted non-wall placeables: expected >= 20, got %d" % non_wall_placeables)

	var placed_stations := 0
	for tid: StringName in tiles:
		if (tiles[tid] as TileDef).kind == "station":
			placed_stations += 1
	if placed_stations + 1 < 8:
		min_errors.append("Crafting stations (incl. station.hand): expected >= 8, got %d" % (placed_stations + 1))

	var main_q := 0
	var side_q := 0
	var notice_q := 0
	for qid: StringName in quests:
		var q := quests[qid] as QuestDef
		match q.kind:
			"main":
				main_q += 1
			"side":
				side_q += 1
			"notice":
				notice_q += 1
	if main_q < 5 or side_q < 6 or notice_q < 6:
		min_errors.append("Quests: expected >= 5 main / 6 side / 6 notice, got %d/%d/%d" % [main_q, side_q, notice_q])
	return min_errors


func _load_domain(dir_path: String, required: bool = true) -> Array:
	var result: Array = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		if required:
			errors.append("%s: cannot open directory" % dir_path)
		return result
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while not file_name.is_empty():
		if not dir.current_is_dir() and file_name.ends_with(".tres"):
			var resource: Resource = load(dir_path.path_join(file_name))
			if resource == null:
				errors.append("%s: failed to load" % dir_path.path_join(file_name))
			else:
				result.append(resource)
		file_name = dir.get_next()
	dir.list_dir_end()
	result.sort_custom(func(a: Resource, b: Resource) -> bool: return a.resource_path < b.resource_path)
	return result


func _matches(value: StringName, pattern: String) -> bool:
	var regex := RegEx.new()
	regex.compile(pattern)
	return regex.search(String(value)) != null

## Validates the Phase 6 asset manifest, referenced asset IDs, and EN/TH localization
## catalogs (docs/ART_PRODUCTION_PLAN.md §4, docs/UI_UX_SPEC.md §7, docs/TEST_PLAN.md §3.1).
func validate_assets_and_localization(asset_root: String = "res://assets") -> PackedStringArray:
	var errs: PackedStringArray = PackedStringArray()
	var manifest_path := asset_root.path_join("art_manifest.json")
	var manifest: Dictionary = {}
	var manifest_loaded := false
	if not FileAccess.file_exists(manifest_path):
		errs.append("asset manifest missing: %s" % manifest_path)
	else:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
		if typeof(parsed) != TYPE_DICTIONARY or typeof((parsed as Dictionary).get("assets")) != TYPE_DICTIONARY:
			errs.append("asset manifest is not a valid JSON object with 'assets'")
		else:
			manifest = (parsed as Dictionary)["assets"]
			manifest_loaded = true
			if manifest.is_empty():
				errs.append("asset manifest has no assets")
	if manifest_loaded:
		var manifest_files: Dictionary = {}
		for key: Variant in manifest:
			var asset_id := String(key)
			var entry: Variant = manifest[key]
			if typeof(entry) != TYPE_DICTIONARY:
				errs.append("manifest entry '%s' is not an object" % asset_id)
				continue
			var data: Dictionary = entry
			for field: String in ["asset_id", "path", "category", "status", "license", "author", "source_proof"]:
				if not data.has(field) or typeof(data[field]) != TYPE_STRING or String(data[field]).is_empty():
					errs.append("manifest entry '%s' missing required field '%s'" % [asset_id, field])
			if String(data.get("asset_id", "")) != asset_id:
				errs.append("manifest entry '%s' asset_id mismatch" % asset_id)
			var status_text := String(data.get("status", ""))
			if not (status_text in ["placeholder", "final"]):
				errs.append("manifest entry '%s' has invalid status '%s'" % [asset_id, str(data.get("status", ""))])
			elif status_text == "final" and String(data.get("category", "")) != "font":
				errs.append("manifest entry '%s' is final but category '%s' is not allowed final" % [asset_id, String(data.get("category", ""))])
			var path := String(data.get("path", ""))
			if path.is_empty() or not path.begins_with("res://"):
				errs.append("manifest entry '%s' has invalid path '%s'" % [asset_id, path])
			else:
				manifest_files[path] = true
				if not FileAccess.file_exists(path):
					errs.append("manifest entry '%s' file missing: %s" % [asset_id, path])
		# Every file under assets/ (except docs/licenses/catalogs) must be in the manifest.
		for file_path: String in _list_files_recursive(asset_root):
			var file_name := file_path.get_file()
			if file_path == manifest_path or file_name == "README.md":
				continue
			if file_path.get_base_dir() == asset_root and file_name == "README.md":
				continue
			if file_path.begins_with(asset_root.path_join("fonts/")) and file_name.ends_with("-OFL.txt"):
				continue
			if file_path.begins_with(asset_root.path_join("localization/")) and file_name.ends_with(".json"):
				continue
			if not manifest_files.has(file_path):
				errs.append("unmanifested asset file: %s" % file_path)

		for tile: TileDef in tiles.values():
			_require_manifest_asset(errs, manifest, String(tile.atlas_ref), ["tileset"], "tile '%s' atlas_ref" % tile.id)
		for wall: WallDef in walls.values():
			_require_manifest_asset(errs, manifest, String(wall.atlas_ref), ["tileset"], "wall '%s' atlas_ref" % wall.id)
		for item: ItemDef in items.values():
			_require_manifest_asset(errs, manifest, String(item.icon_ref), ["item_icon"], "item '%s' icon_ref" % item.id)
		for status: StatusEffectDef in statuses.values():
			_require_manifest_asset(errs, manifest, String(status.icon_ref), ["status_icon"], "status '%s' icon_ref" % status.id)
		for telegraph: TelegraphDef in telegraphs.values():
			_require_manifest_asset(errs, manifest, String(telegraph.vfx_id), ["vfx"], "telegraph '%s' vfx_id" % telegraph.id)
			_require_manifest_asset(errs, manifest, String(telegraph.sfx_id), ["sfx"], "telegraph '%s' sfx_id" % telegraph.id)
		for wdef: WeatherDef in weather.values():
			_require_manifest_asset(errs, manifest, String(wdef.vfx_id), ["vfx"], "weather '%s' vfx_id" % wdef.id)
			_require_manifest_asset(errs, manifest, String(wdef.sfx_id), ["sfx"], "weather '%s' sfx_id" % wdef.id)
		for biome: BiomeDef in biomes.values():
			_require_manifest_asset(errs, manifest, String(biome.music_id), ["music"], "biome '%s' music_id" % biome.id)
			_require_manifest_asset(errs, manifest, String(biome.ambience_id), ["ambience"], "biome '%s' ambience_id" % biome.id)
			_require_manifest_asset(errs, manifest, String(biome.parallax_ref), ["parallax"], "biome '%s' parallax_ref" % biome.id)
		for boss: BossDef in bosses.values():
			_require_manifest_asset(errs, manifest, String(boss.music_id), ["music"], "boss '%s' music_id" % boss.id)
		var sprites_by_owner: Dictionary = {}
		for entry: Variant in manifest.values():
			if typeof(entry) == TYPE_DICTIONARY and String((entry as Dictionary).get("category", "")) == "sprite":
				sprites_by_owner[String((entry as Dictionary).get("owner_id", ""))] = String((entry as Dictionary).get("asset_id", ""))
		if not sprites_by_owner.has("player"):
			errs.append("manifest missing player sprite sheet")
		for npc: NpcDef in npcs.values():
			if not sprites_by_owner.has(String(npc.id)):
				errs.append("manifest missing npc sprite sheet for '%s'" % npc.id)
		for enemy: EnemyDef in enemies.values():
			if not sprites_by_owner.has(String(enemy.id)):
				errs.append("manifest missing enemy sprite sheet for '%s'" % enemy.id)
		for boss: BossDef in bosses.values():
			if not sprites_by_owner.has(String(boss.id)):
				errs.append("manifest missing boss sprite sheet for '%s'" % boss.id)
		for font_id: String in ["font.silkscreen", "font.sarabun"]:
			if not manifest.has(font_id):
				errs.append("manifest missing required font '%s'" % font_id)
		var sarabun: Variant = manifest.get("font.sarabun")
		if typeof(sarabun) == TYPE_DICTIONARY:
			var coverage: Variant = (sarabun as Dictionary).get("glyph_coverage", [])
			if typeof(coverage) != TYPE_ARRAY or not ("latin" in coverage) or not ("thai" in coverage):
				errs.append("font.sarabun glyph_coverage must include latin and thai")
	# Localization is validated even when the manifest is missing or invalid.
	errs.append_array(_validate_localization(asset_root))
	return errs


func _require_manifest_asset(
	errs: PackedStringArray,
	manifest: Dictionary,
	asset_id: String,
	allowed_categories: Array,
	label: String
) -> void:
	if asset_id.is_empty() or not manifest.has(asset_id):
		errs.append("%s unresolved asset '%s'" % [label, asset_id])
		return
	var entry: Variant = manifest[asset_id]
	if typeof(entry) == TYPE_DICTIONARY \
		and not (String((entry as Dictionary).get("category", "")) in allowed_categories):
		errs.append("%s asset '%s' has category '%s'" % [label, asset_id, str((entry as Dictionary).get("category", ""))])


func _list_files_recursive(dir_path: String) -> PackedStringArray:
	var errs: PackedStringArray = PackedStringArray()
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return errs
	dir.list_dir_begin()
	var name := dir.get_next()
	while not name.is_empty():
		if name != "." and name != "..":
			var child := dir_path.path_join(name)
			if dir.current_is_dir():
				errs.append_array(_list_files_recursive(child))
			else:
				errs.append(child)
		name = dir.get_next()
	dir.list_dir_end()
	return errs


func _collect_localization_keys_from_text(text: String, errs: Dictionary) -> void:
	var key_re := RegEx.new()
	key_re.compile("(?m)^\\s*[a-z_]*_key\\s*=\\s*\"([^\"]+)\"")
	for m: RegExMatch in key_re.search_all(text):
		errs[m.get_string(1)] = true
	var content_re := RegEx.new()
	content_re.compile("\"((?:item|status|skill|tile|wall|recipe|biome|weather|enemy|boss|npc|quest|crop|loot|station|fish_table)\\.[a-z0-9_]+\\.[a-z0-9_.]+)\"")
	for m: RegExMatch in content_re.search_all(text):
		errs[m.get_string(1)] = true
	# Require two dots (`ui.section.key`) so style asset ids such as "ui.panel"
	# and "ui.button_normal" are not mistaken for localization keys.
	var ui_re := RegEx.new()
	ui_re.compile("\"((?:ui|caption)\\.[a-z0-9_]+\\.[a-z0-9_.]+)\"")
	for m: RegExMatch in ui_re.search_all(text):
		var key := m.get_string(1)
		if not key.ends_with(".") and not key.ends_with("_") and not key.contains("%"):
			errs[key] = true


func _validate_localization(asset_root: String) -> PackedStringArray:
	var errs: PackedStringArray = PackedStringArray()
	var catalogs: Dictionary = {}
	for locale: String in ["en", "th"]:
		var path := asset_root.path_join("localization").path_join("strings.%s.json" % locale)
		if not FileAccess.file_exists(path):
			errs.append("localization catalog missing: %s" % path)
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(parsed) != TYPE_DICTIONARY:
			errs.append("localization catalog invalid JSON: %s" % path)
			continue
		var catalog: Dictionary = {}
		for key: Variant in (parsed as Dictionary):
			var value: Variant = (parsed as Dictionary)[key]
			if typeof(value) != TYPE_STRING or String(value).is_empty():
				errs.append("localization %s key '%s' has empty/non-string value" % [locale, str(key)])
			catalog[String(key)] = value
		catalogs[locale] = catalog
	if not catalogs.has("en") or not catalogs.has("th"):
		return errs
	var en_cat: Dictionary = catalogs["en"]
	var th_cat: Dictionary = catalogs["th"]
	for key: Variant in en_cat:
		if not th_cat.has(key):
			errs.append("localization th missing key '%s'" % String(key))
	for key: Variant in th_cat:
		if not en_cat.has(key):
			errs.append("localization en missing key '%s'" % String(key))
		var en_tokens := _format_tokens(String(en_cat.get(key, "")))
		var th_tokens := _format_tokens(String(th_cat[key]))
		if en_tokens != th_tokens:
			errs.append("localization placeholders mismatch for '%s'" % String(key))

	var required: Dictionary = {}
	for file_path: String in _list_files_recursive("res://data"):
		if file_path.ends_with(".tres"):
			_collect_localization_keys_from_text(FileAccess.get_file_as_string(file_path), required)
	for file_path: String in _list_files_recursive("res://"):
		if not file_path.ends_with(".gd") or file_path.contains("/.godot/"):
			continue
		# Only shipped game code contributes referenced keys; tests/tools are excluded.
		if file_path.begins_with("res://tests/") or file_path.begins_with("res://tools/") \
			or file_path.contains("/tests/") or file_path.contains("/tools/"):
			continue
		_collect_localization_keys_from_text(FileAccess.get_file_as_string(file_path), required)
	for telegraph: TelegraphDef in telegraphs.values():
		required["caption.telegraph.%s" % String(telegraph.id).trim_prefix("telegraph.")] = true
	for wdef: WeatherDef in weather.values():
		required["caption.weather.%s" % String(wdef.id).trim_prefix("weather.")] = true
	var required_keys: Array = required.keys()
	required_keys.sort()
	for key: String in required_keys:
		if not en_cat.has(key):
			errs.append("localization en missing referenced key '%s'" % key)
		if not th_cat.has(key):
			errs.append("localization th missing referenced key '%s'" % key)
	return errs


func _format_tokens(text: String) -> PackedStringArray:
	var regex := RegEx.new()
	regex.compile("%(?:%|[-+ 0]*\\d*(?:\\.\\d+)?[sdifxXo])")
	var tokens: PackedStringArray = PackedStringArray()
	for m: RegExMatch in regex.search_all(text):
		tokens.append(m.get_string())
	return tokens
