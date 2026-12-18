class_name InteractionService
extends RefCounted
## Mining, block placement and drop collection with tool-tier gating
## (docs/DATA_SCHEMAS.md §2.1, Phase 3 scope). Inventory integration is Phase 4;
## collected drops are held in `collected_items` until then.

const REACH_TILES := 4

var world: WorldState
var tile_defs: Dictionary = {}
var wall_defs: Dictionary = {}
var item_defs: Dictionary = {}
var inventory: InventoryContainer = null
var collected_items: Dictionary = {}
var creative: bool = false
var rng_seed: int = 0
var _wall_place_items: Dictionary = {}


func setup(
	p_world: WorldState,
	p_tile_defs: Dictionary,
	p_rng_seed: int = 0,
	p_inventory: InventoryContainer = null,
	p_item_defs: Dictionary = {},
	p_wall_defs: Dictionary = {},
	p_creative: bool = false
) -> void:
	world = p_world
	tile_defs = p_tile_defs
	rng_seed = p_rng_seed
	inventory = p_inventory
	item_defs = p_item_defs
	wall_defs = p_wall_defs
	creative = p_creative
	collected_items.clear()
	_wall_place_items.clear()
	for iid: Variant in item_defs:
		var idef := item_defs[iid] as ItemDef
		if idef == null:
			continue
		var wid := StringName(str(idef.placeable_data.get("wall_id", "")))
		if not wid.is_empty() and not _wall_place_items.has(wid):
			_wall_place_items[wid] = StringName(iid)


func get_collected_count(item_id: StringName) -> int:
	if inventory != null:
		return inventory.count_item(item_id)
	return int(collected_items.get(item_id, 0))


func mine_tile(
	pos: Vector2i,
	tool_kind: String,
	tool_tier: int,
	origin_pos: Vector2i = Vector2i(-99999, -99999)
) -> InteractionResult:
	if world == null:
		return InteractionResult.new(false, "not_configured")
	if not world.in_world_bounds(pos):
		return InteractionResult.new(false, "out_of_bounds")
	if origin_pos != Vector2i(-99999, -99999) and not _within_reach(origin_pos, pos):
		return InteractionResult.new(false, "out_of_reach")
	if not world.is_loaded(pos):
		return InteractionResult.new(false, "chunk_not_loaded")
	var tile_id := world.get_tile(pos)
	if tile_id == ChunkData.AIR:
		return InteractionResult.new(false, "empty")
	var def: TileDef = tile_defs.get(tile_id) as TileDef
	if def == null:
		return InteractionResult.new(false, "unknown_tile_id")
	if def.tags.has("unbreakable"):
		return InteractionResult.new(false, "unbreakable")
	if not creative:
		if def.required_tool != "none" and def.required_tool != tool_kind:
			return InteractionResult.new(false, "wrong_tool")
		if tool_tier < def.required_tier:
			return InteractionResult.new(false, "insufficient_tier")
	var result := InteractionResult.new(true)
	result.tile_id = tile_id
	# Validate and apply the edit before crediting drops.
	var edit := world.set_tile(pos, ChunkData.AIR)
	if not edit.ok:
		return InteractionResult.new(false, edit.error)
	_roll_drops(pos, def.drops, result)
	return result


## Mines a background wall with the same reach/tool-tier gating as tiles.
func mine_wall(
	pos: Vector2i,
	tool_kind: String,
	tool_tier: int,
	origin_pos: Vector2i = Vector2i(-99999, -99999)
) -> InteractionResult:
	if world == null:
		return InteractionResult.new(false, "not_configured")
	if not world.in_world_bounds(pos):
		return InteractionResult.new(false, "out_of_bounds")
	if origin_pos != Vector2i(-99999, -99999) and not _within_reach(origin_pos, pos):
		return InteractionResult.new(false, "out_of_reach")
	if not world.is_loaded(pos):
		return InteractionResult.new(false, "chunk_not_loaded")
	var wall_id := world.get_wall(pos)
	if wall_id == ChunkData.NO_WALL or wall_id.is_empty():
		return InteractionResult.new(false, "empty")
	var def: WallDef = wall_defs.get(wall_id) as WallDef
	if def == null:
		return InteractionResult.new(false, "unknown_wall_id")
	if def.tags.has("unbreakable"):
		return InteractionResult.new(false, "unbreakable")
	if not creative:
		if def.required_tool != "none" and def.required_tool != tool_kind:
			return InteractionResult.new(false, "wrong_tool")
		if tool_tier < def.required_tier:
			return InteractionResult.new(false, "insufficient_tier")
	var edit := world.set_wall(pos, ChunkData.NO_WALL)
	if not edit.ok:
		return InteractionResult.new(false, edit.error)
	var result := InteractionResult.new(true)
	result.wall_id = wall_id
	_roll_drops(pos, def.drops, result)
	return result


## Places a background wall from the matching placeable item (`placeable_data.wall_id`).
func place_wall(
	pos: Vector2i,
	wall_id: StringName,
	origin_pos: Vector2i = Vector2i(-99999, -99999)
) -> InteractionResult:
	if world == null:
		return InteractionResult.new(false, "not_configured")
	if not world.in_world_bounds(pos):
		return InteractionResult.new(false, "out_of_bounds")
	if origin_pos != Vector2i(-99999, -99999) and not _within_reach(origin_pos, pos):
		return InteractionResult.new(false, "out_of_reach")
	if not world.is_loaded(pos):
		return InteractionResult.new(false, "chunk_not_loaded")
	var def: WallDef = wall_defs.get(wall_id) as WallDef
	if def == null:
		return InteractionResult.new(false, "unknown_wall_id")
	if def.tags.has("unbreakable"):
		return InteractionResult.new(false, "unbreakable")
	if world.get_wall(pos) != ChunkData.NO_WALL:
		return InteractionResult.new(false, "occupied")
	var item_id := _place_item_for_wall(wall_id)
	if not creative:
		if item_id.is_empty():
			return InteractionResult.new(false, "no_place_item")
		if get_collected_count(item_id) < 1:
			return InteractionResult.new(false, "missing_item")
	var edit := world.set_wall(pos, wall_id)
	if not edit.ok:
		return InteractionResult.new(false, edit.error)
	if not creative:
		if inventory != null:
			inventory.remove_item(item_id, 1)
		else:
			collected_items[item_id] = get_collected_count(item_id) - 1
			if int(collected_items[item_id]) <= 0:
				collected_items.erase(item_id)
	var result := InteractionResult.new(true)
	result.wall_id = wall_id
	return result


func _place_item_for_wall(wall_id: StringName) -> StringName:
	return StringName(_wall_place_items.get(wall_id, &""))


func _roll_drops(pos: Vector2i, drops: Array[Dictionary], result: InteractionResult) -> void:
	for index in drops.size():
		var drop: Dictionary = drops[index]
		var chance := float(drop.get("chance", 1.0))
		if chance <= 0.0:
			continue
		if chance < 1.0 and _drop_roll(pos, index) >= chance:
			continue
		var item_id := StringName(str(drop.get("item_id", "")))
		if item_id.is_empty():
			continue
		var min_count := maxi(1, int(drop.get("min_count", 1)))
		var max_count := maxi(min_count, int(drop.get("max_count", min_count)))
		var count := min_count
		if max_count > min_count:
			var unit := _drop_roll(pos, index + 1009)
			count = mini(max_count, min_count + int(floor(unit * float(max_count - min_count + 1))))
		result.drops[item_id] = int(result.drops.get(item_id, 0)) + count
		if inventory != null:
			var rem := inventory.add_item(item_id, count, item_defs)
			if rem > 0:
				collected_items[item_id] = int(collected_items.get(item_id, 0)) + rem
		else:
			collected_items[item_id] = int(collected_items.get(item_id, 0)) + count



func place_tile(
	pos: Vector2i,
	tile_id: StringName,
	origin_pos: Vector2i = Vector2i(-99999, -99999)
) -> InteractionResult:
	if world == null:
		return InteractionResult.new(false, "not_configured")
	if not world.in_world_bounds(pos):
		return InteractionResult.new(false, "out_of_bounds")
	if origin_pos != Vector2i(-99999, -99999) and not _within_reach(origin_pos, pos):
		return InteractionResult.new(false, "out_of_reach")
	if not world.is_loaded(pos):
		return InteractionResult.new(false, "chunk_not_loaded")
	var def: TileDef = tile_defs.get(tile_id) as TileDef
	if def == null:
		return InteractionResult.new(false, "unknown_tile_id")
	if def.tags.has("unbreakable"):
		return InteractionResult.new(false, "unbreakable")
	var existing_def: TileDef = tile_defs.get(world.get_tile(pos)) as TileDef
	if existing_def != null and existing_def.tags.has("unbreakable"):
		return InteractionResult.new(false, "unbreakable_target")
	if world.get_tile(pos) != ChunkData.AIR:
		return InteractionResult.new(false, "occupied")
	if world.get_liquid(pos) != ChunkData.NO_LIQUID:
		return InteractionResult.new(false, "occupied")
	if def.place_item_id.is_empty():
		return InteractionResult.new(false, "no_place_item")
	var item_id := def.place_item_id
	if not creative:
		if get_collected_count(item_id) < 1:
			return InteractionResult.new(false, "missing_item")
	var edit := world.set_tile(pos, tile_id)
	if not edit.ok:
		return InteractionResult.new(false, edit.error)
	if not creative:
		if inventory != null:
			inventory.remove_item(item_id, 1)
		else:
			collected_items[item_id] = get_collected_count(item_id) - 1
			if int(collected_items[item_id]) <= 0:
				collected_items.erase(item_id)
	var result := InteractionResult.new(true)
	result.tile_id = tile_id
	return result


static func _within_reach(a: Vector2i, b: Vector2i) -> bool:
	return maxi(absi(a.x - b.x), absi(a.y - b.y)) <= REACH_TILES


func _drop_roll(pos: Vector2i, index: int) -> float:
	var seed_value := StableHash.mix(rng_seed, pos.x, pos.y, index)
	return float(seed_value & StableHash.MASK_31) / float(StableHash.MASK_31)
