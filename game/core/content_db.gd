extends Node
## Content definition registry (ARCHITECTURE.md §5, docs/DATA_SCHEMAS.md §2.11).
## Phase 2 scope: tiles and items only, with the initial schema checks.
## Definitions load from res://data/<domain>/<id with dots replaced by underscores>.tres.

const TILE_ID_PATTERN := "^tile\\.[a-z][a-z0-9_]*$"
const ITEM_ID_PATTERN := "^item\\.[a-z][a-z0-9_]*$"
const TILE_KINDS: Array[String] = [
	"block", "platform", "furniture", "station", "plant", "door", "decor"
]
const REQUIRED_TOOLS: Array[String] = ["pickaxe", "axe", "hammer", "none"]
const ITEM_CATEGORIES: Array[String] = [
	"material", "tool", "weapon", "armor", "accessory", "consumable",
	"seed", "placeable", "fish", "quest"
]

var tiles: Dictionary = {}
var items: Dictionary = {}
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
	errors.clear()
	var tile_defs: Array = _load_domain(data_root.path_join("tiles"))
	for def: Resource in tile_defs:
		var message := validate_tile(def)
		if message.is_empty() and tiles.has(def.id):
			message = "duplicate tile id '%s'" % def.id
		if message.is_empty():
			tiles[def.id] = def
		else:
			errors.append("%s: %s" % [def.resource_path, message])
	var item_defs: Array = _load_domain(data_root.path_join("items"))
	for def: Resource in item_defs:
		var message := validate_item(def)
		if message.is_empty() and items.has(def.id):
			message = "duplicate item id '%s'" % def.id
		if message.is_empty():
			items[def.id] = def
		else:
			errors.append("%s: %s" % [def.resource_path, message])
	for id: StringName in tiles:
		var tile: TileDef = tiles[id]
		var reference_error := _validate_tile_references(tile)
		if not reference_error.is_empty():
			errors.append("%s: %s" % [tile.resource_path, reference_error])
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
	return ""


func _load_domain(dir_path: String) -> Array:
	var result: Array = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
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
