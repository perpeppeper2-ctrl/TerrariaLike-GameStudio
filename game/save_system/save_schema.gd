class_name SaveSchema
extends RefCounted
## Save format schema constants and structural validation/JSON helpers
## (docs/SAVE_FORMAT.md §3–§5, §10). No object deserialization is used anywhere.

const FORMAT := "ultimate_sandbox_save"
const SAVE_VERSION := 1
const MIN_SUPPORTED_VERSION := 0
const GAME_VERSION := "0.3.0"
const MAX_MANIFEST_BYTES := 8 * 1024 * 1024
const MAX_STATE_BYTES := 16 * 1024 * 1024
const MAX_CHUNK_BYTES := ChunkCodec.MAX_FILE_SIZE
const SLOT_MIN := 1
const SLOT_MAX := 4
const MODES: Array[String] = ["survival", "creative"]
const DISCIPLINES: Array[String] = ["vanguard", "wayfarer", "arcanist"]
const INVENTORY_SLOTS := 40
const EQUIPMENT_SLOTS := 5
const ITEM_ID_PATTERN := "^item\\.[a-z][a-z0-9_]*$"
const SHA256_PATTERN := "^[0-9a-f]{64}$"


static func is_valid_slot(slot: int) -> bool:
	return slot >= SLOT_MIN and slot <= SLOT_MAX


static func default_state() -> Dictionary:
	return {
		"player": {
			"position": {"x": 0.0, "y": 0.0},
			"velocity": {"x": 0.0, "y": 0.0},
			"hp": 100,
			"stamina": 100,
			"mana": 50,
			"level": 1,
			"xp": 0,
			"discipline": "wayfarer",
			"skill_points": 0,
			"allocated_skills": {},
			"lumen": 0,
			"inventory_slots": _empty_slots(INVENTORY_SLOTS),
			"equipment_slots": _empty_slots(EQUIPMENT_SLOTS),
			"active_statuses": [],
			"respawn_point": {},
			"progression_flags": {},
		},
		"world": {
			"day": 1,
			"time_of_day_sec": 0.0,
			"weather": {},
			"boss_defeated": {},
			"containers": {},
			"crops": [],
			"npc_states": {},
			"quests": {},
			"notice_board": {},
			"discovered_shrines": [],
		},
		"statistics": {},
	}


static func encode_json_bytes(data: Variant) -> PackedByteArray:
	return (JSON.stringify(data, "  ") + "\n").to_utf8_buffer()


static func validate_state(state: Variant, known_item_ids: Dictionary = {}) -> SaveError:
	if typeof(state) != TYPE_DICTIONARY:
		return _err("INVALID_STATE", "state must be a JSON object")
	var json_error := validate_json_value(state, "state")
	if json_error != null:
		return json_error
	var state_dict: Dictionary = state
	if typeof(state_dict.get("player")) != TYPE_DICTIONARY:
		return _err("INVALID_STATE", "state.player must be an object")
	if typeof(state_dict.get("world")) != TYPE_DICTIONARY:
		return _err("INVALID_STATE", "state.world must be an object")
	if state_dict.has("statistics") and typeof(state_dict["statistics"]) != TYPE_DICTIONARY:
		return _err("INVALID_STATE", "state.statistics must be an object")
	var player_error := _validate_player(state_dict["player"], known_item_ids)
	if player_error != null:
		return player_error
	return _validate_world(state_dict["world"])


static func validate_manifest(
	manifest: Variant,
	expected_generator_version: int = TerrainGenerator.GENERATOR_VERSION
) -> SaveError:
	if typeof(manifest) != TYPE_DICTIONARY:
		return _err("INVALID_MANIFEST", "manifest must be a JSON object")
	var json_error := validate_json_value(manifest, "manifest")
	if json_error != null:
		return _err("INVALID_MANIFEST", json_error.message)
	var data: Dictionary = manifest
	if data.get("format") != FORMAT:
		return _err("INVALID_MANIFEST", "manifest format must be '%s'" % FORMAT)
	var version_value: Variant = data.get("save_version")
	if not is_int(version_value):
		return _err("INVALID_MANIFEST", "manifest save_version must be an integer")
	var version := int(version_value)
	if version > SAVE_VERSION:
		return _err(
			"NEWER_VERSION",
			"save_version %d is newer than supported version %d" % [version, SAVE_VERSION]
		)
	if version < SAVE_VERSION:
		return _err(
			"OLDER_VERSION",
			"save_version %d is older than current version %d" % [version, SAVE_VERSION]
		)
	var game_version: Variant = data.get("game_version")
	if typeof(game_version) != TYPE_STRING or String(game_version).is_empty() \
		or String(game_version).length() > 64:
		return _err("INVALID_MANIFEST", "invalid game_version")
	var gen_value: Variant = data.get("generator_version")
	if not is_int(gen_value) or int(gen_value) < 0 or int(gen_value) > 65535:
		return _err("INVALID_MANIFEST", "invalid generator_version")
	if expected_generator_version >= 0 and int(gen_value) != expected_generator_version:
		return _err(
			"GENERATOR_VERSION_MISMATCH",
			"save generator_version %d does not match current generator_version %d" % [
				int(gen_value), expected_generator_version,
			]
		)
	var seed_value: Variant = data.get("world_seed")
	if typeof(seed_value) != TYPE_STRING or String(seed_value).is_empty() \
		or String(seed_value).length() > 128:
		return _err("INVALID_MANIFEST", "invalid world_seed")
	var size_key_value: Variant = data.get("world_size")
	if typeof(size_key_value) != TYPE_STRING:
		return _err("INVALID_MANIFEST", "invalid world_size")
	var dims := TerrainGenerator.world_dimensions(String(size_key_value))
	if dims == Vector2i.ZERO:
		return _err("INVALID_MANIFEST", "unknown world_size '%s'" % String(size_key_value))
	var width_value: Variant = data.get("world_width")
	var height_value: Variant = data.get("world_height")
	if not is_int(width_value) or not is_int(height_value) \
		or int(width_value) != dims.x or int(height_value) != dims.y:
		return _err("INVALID_MANIFEST", "world_width/world_height do not match world_size")
	var mode_value: Variant = data.get("mode")
	if typeof(mode_value) != TYPE_STRING or not (String(mode_value) in MODES):
		return _err("INVALID_MANIFEST", "invalid mode")
	if not _is_non_negative_int(data.get("created_at_unix")):
		return _err("INVALID_MANIFEST", "invalid created_at_unix")
	if not _is_non_negative_int(data.get("updated_at_unix")):
		return _err("INVALID_MANIFEST", "invalid updated_at_unix")
	if not is_finite_number(data.get("play_time_sec")) or float(data["play_time_sec"]) < 0.0:
		return _err("INVALID_MANIFEST", "invalid play_time_sec")
	var state_entry: Variant = data.get("state")
	if typeof(state_entry) != TYPE_DICTIONARY:
		return _err("INVALID_MANIFEST", "manifest state entry must be an object")
	var state_dict: Dictionary = state_entry
	if state_dict.get("file") != "state.json":
		return _err("INVALID_MANIFEST", "state.file must be 'state.json'")
	if not is_sha256(state_dict.get("sha256")):
		return _err("INVALID_MANIFEST", "state.sha256 must be 64 lowercase hex characters")
	if not is_int(state_dict.get("size")) \
		or int(state_dict["size"]) < 1 or int(state_dict["size"]) > MAX_STATE_BYTES:
		return _err("INVALID_MANIFEST", "state.size out of 1..%d" % MAX_STATE_BYTES)
	var chunks_value: Variant = data.get("dirty_chunks")
	if typeof(chunks_value) != TYPE_ARRAY:
		return _err("INVALID_MANIFEST", "dirty_chunks must be an array")
	var chunk_counts := Vector2i(
		ceili(float(dims.x) / ChunkData.CHUNK_SIZE),
		ceili(float(dims.y) / ChunkData.CHUNK_SIZE)
	)
	var seen_coords: Dictionary = {}
	var seen_files: Dictionary = {}
	for entry: Variant in chunks_value:
		if typeof(entry) != TYPE_DICTIONARY:
			return _err("INVALID_MANIFEST", "dirty_chunks entry must be an object")
		var chunk: Dictionary = entry
		if not is_int(chunk.get("cx")) or not is_int(chunk.get("cy")):
			return _err("INVALID_MANIFEST", "dirty chunk coordinates must be integers")
		var cx := int(chunk["cx"])
		var cy := int(chunk["cy"])
		if cx < 0 or cy < 0 or cx >= chunk_counts.x or cy >= chunk_counts.y:
			return _err("INVALID_COORDINATES", "dirty chunk (%d,%d) outside world bounds" % [cx, cy])
		var coord := Vector2i(cx, cy)
		if seen_coords.has(coord):
			return _err("DUPLICATE_CHUNK", "duplicate dirty chunk (%d,%d)" % [cx, cy])
		seen_coords[coord] = true
		var expected_file := "chunks/c_%d_%d.bin" % [cx, cy]
		if chunk.get("file") != expected_file:
			return _err("INVALID_MANIFEST", "dirty chunk file must be '%s'" % expected_file)
		if seen_files.has(expected_file):
			return _err("DUPLICATE_CHUNK", "duplicate dirty chunk file '%s'" % expected_file)
		seen_files[expected_file] = true
		if not is_sha256(chunk.get("sha256")):
			return _err("INVALID_MANIFEST", "dirty chunk sha256 invalid for %s" % expected_file)
		if not is_int(chunk.get("size")) \
			or int(chunk["size"]) < 1 or int(chunk["size"]) > MAX_CHUNK_BYTES:
			return _err("INVALID_MANIFEST", "dirty chunk size invalid for %s" % expected_file)
	return null


static func validate_json_value(value: Variant, path: String, depth: int = 0) -> SaveError:
	if depth > 32:
		return _err("INVALID_STATE", "JSON nesting too deep at %s" % path)
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT:
			return null
		TYPE_FLOAT:
			if not is_finite(value):
				return _err("INVALID_STATE", "non-finite number at %s" % path)
			return null
		TYPE_STRING, TYPE_STRING_NAME:
			return null
		TYPE_ARRAY:
			var array: Array = value
			for i in array.size():
				var child_error := validate_json_value(array[i], "%s[%d]" % [path, i], depth + 1)
				if child_error != null:
					return child_error
			return null
		TYPE_DICTIONARY:
			var dictionary: Dictionary = value
			for key: Variant in dictionary:
				if typeof(key) != TYPE_STRING and typeof(key) != TYPE_STRING_NAME:
					return _err("INVALID_STATE", "non-string object key at %s" % path)
				var child_error := validate_json_value(
					dictionary[key], "%s.%s" % [path, str(key)], depth + 1
				)
				if child_error != null:
					return child_error
			return null
		_:
			return _err(
				"INVALID_STATE",
				"unsupported value type %d at %s" % [typeof(value), path]
			)


static func is_int(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	if typeof(value) == TYPE_FLOAT:
		var number := float(value)
		return is_finite(number) and floor(number) == number and absf(number) <= 9007199254740992.0
	return false


static func is_finite_number(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	if typeof(value) == TYPE_FLOAT:
		return is_finite(float(value))
	return false


static func is_sha256(value: Variant) -> bool:
	if typeof(value) != TYPE_STRING:
		return false
	var text := String(value)
	if text.length() != 64:
		return false
	for i in text.length():
		var code := text.unicode_at(i)
		var is_digit := code >= 48 and code <= 57
		var is_lower_hex := code >= 97 and code <= 102
		if not is_digit and not is_lower_hex:
			return false
	return true


static func _validate_player(player: Dictionary, known_item_ids: Dictionary) -> SaveError:
	var position: Variant = player.get("position")
	if not _is_xy_object(position):
		return _err("INVALID_STATE", "state.player.position must be {x,y} numbers")
	var velocity: Variant = player.get("velocity")
	if not _is_xy_object(velocity):
		return _err("INVALID_STATE", "state.player.velocity must be {x,y} numbers")
	for key: String in ["hp", "stamina", "mana"]:
		var value: Variant = player.get(key)
		if not is_finite_number(value) or float(value) < 0.0:
			return _err("INVALID_STATE", "state.player.%s must be a non-negative number" % key)
	if not _is_int_in_range(player.get("level"), 1, 30):
		return _err("INVALID_STATE", "state.player.level must be 1..30")
	if not _is_non_negative_int(player.get("xp")):
		return _err("INVALID_STATE", "state.player.xp must be a non-negative integer")
	var discipline: Variant = player.get("discipline")
	if typeof(discipline) != TYPE_STRING or not (String(discipline) in DISCIPLINES):
		return _err("INVALID_STATE", "state.player.discipline is invalid")
	if not _is_non_negative_int(player.get("skill_points")):
		return _err("INVALID_STATE", "state.player.skill_points must be non-negative")
	if not _is_non_negative_int(player.get("lumen")):
		return _err("INVALID_STATE", "state.player.lumen must be non-negative")
	for key: String in ["respawn_point", "progression_flags"]:
		if typeof(player.get(key)) != TYPE_DICTIONARY:
			return _err("INVALID_STATE", "state.player.%s must be an object" % key)
	var alloc_raw: Variant = player.get("allocated_skills")
	if typeof(alloc_raw) != TYPE_DICTIONARY:
		return _err("INVALID_STATE", "state.player.allocated_skills must be an object")
	for skill_key: Variant in (alloc_raw as Dictionary):
		if not _is_int_in_range((alloc_raw as Dictionary)[skill_key], 0, 3):
			return _err("INVALID_STATE", "allocated_skills rank must be 0..3")
	for key: String in ["active_statuses"]:
		if typeof(player.get(key)) != TYPE_ARRAY:
			return _err("INVALID_STATE", "state.player.%s must be an array" % key)
	var inventory: Variant = player.get("inventory_slots")
	if typeof(inventory) != TYPE_ARRAY or (inventory as Array).size() != INVENTORY_SLOTS:
		return _err("INVALID_STATE", "state.player.inventory_slots must have %d entries" % INVENTORY_SLOTS)
	for i in INVENTORY_SLOTS:
		var slot: Variant = (inventory as Array)[i]
		if typeof(slot) == TYPE_NIL:
			continue
		if typeof(slot) != TYPE_DICTIONARY:
			return _err("INVALID_STATE", "inventory slot %d must be null or {id,count}" % i)
		var stack: Dictionary = slot
		var item_id: Variant = stack.get("id")
		if typeof(item_id) != TYPE_STRING or not _matches(String(item_id), ITEM_ID_PATTERN):
			return _err("INVALID_STATE", "inventory slot %d has invalid item id" % i)
		var item_sn := StringName(String(item_id))
		var max_stack := 200
		if not known_item_ids.is_empty():
			if not known_item_ids.has(item_sn):
				return _err("UNKNOWN_ID", "inventory slot %d references unknown item '%s'" % [i, item_id])
			var known_def: Variant = known_item_ids[item_sn]
			if known_def is ItemDef:
				max_stack = (known_def as ItemDef).max_stack
		if not _is_int_in_range(stack.get("count"), 1, max_stack):
			return _err("INVALID_STATE", "inventory slot %d count out of 1..%d" % [i, max_stack])
	var equipment: Variant = player.get("equipment_slots")
	if typeof(equipment) != TYPE_ARRAY or (equipment as Array).size() != EQUIPMENT_SLOTS:
		return _err("INVALID_STATE", "state.player.equipment_slots must have %d entries" % EQUIPMENT_SLOTS)
	for i in EQUIPMENT_SLOTS:
		var item: Variant = (equipment as Array)[i]
		if typeof(item) == TYPE_NIL:
			continue
		if typeof(item) != TYPE_STRING or not _matches(String(item), ITEM_ID_PATTERN):
			return _err("INVALID_STATE", "equipment slot %d has invalid item id" % i)
		if not known_item_ids.is_empty() and not known_item_ids.has(StringName(String(item))):
			return _err("UNKNOWN_ID", "equipment slot %d references unknown item '%s'" % [i, item])
	return null


static func _validate_world(world: Dictionary) -> SaveError:
	if not _is_int_in_range(world.get("day"), 1, 2147483647):
		return _err("INVALID_STATE", "state.world.day must be a positive integer")
	var tod: Variant = world.get("time_of_day_sec")
	if not is_finite_number(tod) or float(tod) < 0.0 or float(tod) > 1200.0:
		return _err("INVALID_STATE", "state.world.time_of_day_sec must be 0..1200")
	for key: String in [
		"weather", "boss_defeated", "containers", "npc_states",
		"quests", "notice_board",
	]:
		if typeof(world.get(key)) != TYPE_DICTIONARY:
			return _err("INVALID_STATE", "state.world.%s must be an object" % key)
	for key: String in ["crops", "discovered_shrines"]:
		if typeof(world.get(key)) != TYPE_ARRAY:
			return _err("INVALID_STATE", "state.world.%s must be an array" % key)
	return null


static func _is_xy_object(value: Variant) -> bool:
	if typeof(value) != TYPE_DICTIONARY:
		return false
	var obj: Dictionary = value
	return is_finite_number(obj.get("x")) and is_finite_number(obj.get("y"))


static func _is_int_in_range(value: Variant, minimum: int, maximum: int) -> bool:
	if not is_int(value):
		return false
	var number := int(value)
	return number >= minimum and number <= maximum


static func _is_non_negative_int(value: Variant) -> bool:
	return _is_int_in_range(value, 0, 9007199254740992)


static func _matches(text: String, pattern: String) -> bool:
	var regex := RegEx.new()
	regex.compile(pattern)
	return regex.search(text) != null


static func _empty_slots(count: int) -> Array:
	var slots: Array = []
	slots.resize(count)
	slots.fill(null)
	return slots


static func _err(code: String, message: String) -> SaveError:
	return SaveError.new(code, message)
