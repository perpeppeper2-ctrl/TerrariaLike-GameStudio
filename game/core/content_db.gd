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
	return ""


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
