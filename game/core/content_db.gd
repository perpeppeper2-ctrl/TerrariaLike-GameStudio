extends Node
## Content definition registry (ARCHITECTURE.md §5, docs/DATA_SCHEMAS.md §2.11).
## Loads and cross-validates tiles, items, recipes, statuses, skills, enemies, and loot tables.
## Definitions load from res://data/<domain>/<id with dots replaced by underscores>.tres.

const TILE_ID_PATTERN := "^tile\\.[a-z][a-z0-9_]*$"
const ITEM_ID_PATTERN := "^item\\.[a-z][a-z0-9_]*$"
const RECIPE_ID_PATTERN := "^recipe\\.[a-z][a-z0-9_]*$"
const STATUS_ID_PATTERN := "^status\\.[a-z][a-z0-9_]*$"
const SKILL_ID_PATTERN := "^skill\\.[a-z][a-z0-9_]*$"
const ENEMY_ID_PATTERN := "^enemy\\.[a-z][a-z0-9_]*$"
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

var tiles: Dictionary = {}
var items: Dictionary = {}
var recipes: Dictionary = {}
var statuses: Dictionary = {}
var skills: Dictionary = {}
var enemies: Dictionary = {}
var loot_tables: Dictionary = {}
var errors: PackedStringArray = PackedStringArray()


func _ready() -> void:
	var load_errors := load_all()
	for message: String in load_errors:
		push_error("ContentDB: " + message)


func is_valid() -> bool:
	return errors.is_empty()


func load_all(data_root: String = "res://data") -> PackedStringArray:
	tiles.clear()
	items.clear()
	recipes.clear()
	statuses.clear()
	skills.clear()
	enemies.clear()
	loot_tables.clear()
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
	for def: Resource in _load_domain(data_root.path_join("enemies"), false):
		var message := validate_enemy(def)
		if message.is_empty() and enemies.has(def.id):
			message = "duplicate enemy id '%s'" % def.id
		if message.is_empty():
			enemies[def.id] = def
		else:
			errors.append("%s: %s" % [def.resource_path, message])
	for id: StringName in tiles:
		var tile: TileDef = tiles[id]
		var reference_error := _validate_tile_references(tile)
		if not reference_error.is_empty():
			errors.append("%s: %s" % [tile.resource_path, reference_error])
	for id: StringName in items:
		var item: ItemDef = items[id]
		var item_ref_error := _validate_item_references(item)
		if not item_ref_error.is_empty():
			errors.append("%s: %s" % [item.resource_path, item_ref_error])
	for id: StringName in recipes:
		var recipe: RecipeDef = recipes[id]
		var rec_ref_error := _validate_recipe_references(recipe)
		if not rec_ref_error.is_empty():
			errors.append("%s: %s" % [recipe.resource_path, rec_ref_error])
	for id: StringName in skills:
		var skill: SkillDef = skills[id]
		var skill_ref_error := _validate_skill_references(skill)
		if not skill_ref_error.is_empty():
			errors.append("%s: %s" % [skill.resource_path, skill_ref_error])
	for id: StringName in loot_tables:
		var table: LootTableDef = loot_tables[id]
		var loot_ref_error := _validate_loot_references(table)
		if not loot_ref_error.is_empty():
			errors.append("%s: %s" % [table.resource_path, loot_ref_error])
	for id: StringName in enemies:
		var enemy: EnemyDef = enemies[id]
		var enemy_ref_error := _validate_enemy_references(enemy)
		if not enemy_ref_error.is_empty():
			errors.append("%s: %s" % [enemy.resource_path, enemy_ref_error])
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
	if item.category == "placeable" and not item.placeable_data.is_empty():
		var has_tile := not String(item.placeable_data.get("tile_id", "")).is_empty()
		var has_wall := not String(item.placeable_data.get("wall_id", "")).is_empty()
		if has_tile == has_wall:
			return "placeable_data must specify exactly one of tile_id or wall_id"
	elif item.category != "placeable" and not item.placeable_data.is_empty():
		return "non-placeable item must not define placeable_data"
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
	if not item.consumable_data.is_empty():
		var eid := StringName(str(item.consumable_data.get("effect_id", "")))
		if not eid.is_empty() and not statuses.has(eid):
			return "consumable_data references unknown status '%s'" % eid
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
		var sid := StringName(str(atk.get("status_effect_id", "")))
		if not sid.is_empty() and not statuses.has(sid):
			return "enemy attack references unknown status '%s'" % sid
	return ""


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
