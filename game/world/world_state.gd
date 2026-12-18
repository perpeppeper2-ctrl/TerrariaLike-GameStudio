class_name WorldState
extends RefCounted
## Pure tile/world state (ARCHITECTURE.md §6). No scene-tree or autoload access.

signal world_tile_changed(pos: Vector2i, tile_id: StringName)

const TILE_PX := 16
const CHUNK_SIZE := 32
const EPS := 0.0001

var chunks: Dictionary = {}
## Simulated world size in tiles; Vector2i.ZERO means unbounded.
var world_size: Vector2i = Vector2i.ZERO
## Solid tile ids; air is always non-solid.
var _tile_solids: Dictionary = {&"air": false}
## One-way platform tile ids (landed on from above, never block sideways/upward).
var _platform_tiles: Dictionary = {}


func _init(tile_solids: Dictionary = {}, p_world_size: Vector2i = Vector2i.ZERO) -> void:
	world_size = p_world_size
	set_tile_solids(tile_solids)


func set_tile_solids(tile_solids: Dictionary) -> void:
	_tile_solids = {&"air": false}
	for id: Variant in tile_solids:
		_tile_solids[StringName(id)] = bool(tile_solids[id])


func set_platform_tiles(platform_tiles: Dictionary) -> void:
	_platform_tiles.clear()
	for id: Variant in platform_tiles:
		_platform_tiles[StringName(id)] = bool(platform_tiles[id])


func is_platform(pos: Vector2i) -> bool:
	if not in_world_bounds(pos):
		return false
	var coord := chunk_coord_of(pos)
	var chunk: ChunkData = chunks.get(coord)
	if chunk == null:
		return false
	var local := local_of(pos, coord)
	return bool(_platform_tiles.get(chunk.get_tile(local.x, local.y), false))


func create_chunk(chunk_coord: Vector2i) -> ChunkData:
	var chunk := ChunkData.new(chunk_coord.x, chunk_coord.y)
	chunks[chunk_coord] = chunk
	return chunk


func set_chunk(chunk: ChunkData) -> bool:
	if chunk == null:
		return false
	var coord := Vector2i(chunk.tile_x, chunk.tile_y)
	if not chunk_in_world(coord):
		return false
	chunks[coord] = chunk
	return true


func remove_chunk(chunk_coord: Vector2i) -> ChunkData:
	var chunk: ChunkData = chunks.get(chunk_coord)
	chunks.erase(chunk_coord)
	return chunk


func has_chunk(chunk_coord: Vector2i) -> bool:
	return chunks.has(chunk_coord)


func chunk_in_world(chunk_coord: Vector2i) -> bool:
	if world_size == Vector2i.ZERO:
		return true
	if chunk_coord.x < 0 or chunk_coord.y < 0:
		return false
	var chunks_x := ceili(float(world_size.x) / CHUNK_SIZE)
	var chunks_y := ceili(float(world_size.y) / CHUNK_SIZE)
	return chunk_coord.x < chunks_x and chunk_coord.y < chunks_y


func chunk_coord_of(pos: Vector2i) -> Vector2i:
	return Vector2i(
		floori(float(pos.x) / CHUNK_SIZE),
		floori(float(pos.y) / CHUNK_SIZE)
	)


func local_of(pos: Vector2i, chunk_coord: Vector2i) -> Vector2i:
	return pos - chunk_coord * CHUNK_SIZE


func in_world_bounds(pos: Vector2i) -> bool:
	if world_size == Vector2i.ZERO:
		return true
	return pos.x >= 0 and pos.y >= 0 and pos.x < world_size.x and pos.y < world_size.y


func is_loaded(pos: Vector2i) -> bool:
	return in_world_bounds(pos) and chunks.has(chunk_coord_of(pos))


func is_solid(pos: Vector2i) -> bool:
	if not in_world_bounds(pos):
		return true  # world boundary is solid and unbreakable
	var coord := chunk_coord_of(pos)
	var chunk: ChunkData = chunks.get(coord)
	if chunk == null:
		return true  # unloaded region behaves solid to prevent falling through
	var local := local_of(pos, coord)
	return bool(_tile_solids.get(chunk.get_tile(local.x, local.y), false))


func get_tile(pos: Vector2i) -> StringName:
	var coord := chunk_coord_of(pos)
	var chunk: ChunkData = chunks.get(coord)
	if chunk == null:
		return ChunkData.AIR
	var local := local_of(pos, coord)
	return chunk.get_tile(local.x, local.y)


func set_tile(pos: Vector2i, tile_id: StringName) -> EditResult:
	if not in_world_bounds(pos):
		return EditResult.new(false, "out_of_bounds")
	var coord := chunk_coord_of(pos)
	var chunk: ChunkData = chunks.get(coord)
	if chunk == null:
		return EditResult.new(false, "chunk_not_loaded")
	if not _tile_solids.has(tile_id):
		return EditResult.new(false, "unknown_tile_id")
	var local := local_of(pos, coord)
	if chunk.get_tile(local.x, local.y) == tile_id:
		return EditResult.new(true)
	chunk.set_tile(local.x, local.y, tile_id)
	chunk.mark_dirty()
	world_tile_changed.emit(pos, tile_id)
	return EditResult.new(true)


func get_wall(pos: Vector2i) -> StringName:
	var coord := chunk_coord_of(pos)
	var chunk: ChunkData = chunks.get(coord)
	if chunk == null:
		return ChunkData.NO_WALL
	var local := local_of(pos, coord)
	return chunk.get_wall(local.x, local.y)


func set_wall(pos: Vector2i, wall_id: StringName) -> EditResult:
	if not in_world_bounds(pos):
		return EditResult.new(false, "out_of_bounds")
	var coord := chunk_coord_of(pos)
	var chunk: ChunkData = chunks.get(coord)
	if chunk == null:
		return EditResult.new(false, "chunk_not_loaded")
	var local := local_of(pos, coord)
	if chunk.get_wall(local.x, local.y) == wall_id:
		return EditResult.new(true)
	chunk.set_wall(local.x, local.y, wall_id)
	chunk.mark_dirty()
	return EditResult.new(true)


func get_liquid(pos: Vector2i) -> StringName:
	var coord := chunk_coord_of(pos)
	var chunk: ChunkData = chunks.get(coord)
	if chunk == null:
		return ChunkData.NO_LIQUID
	var local := local_of(pos, coord)
	return chunk.get_liquid(local.x, local.y)


func get_liquid_level(pos: Vector2i) -> int:
	var coord := chunk_coord_of(pos)
	var chunk: ChunkData = chunks.get(coord)
	if chunk == null:
		return 0
	var local := local_of(pos, coord)
	return chunk.get_liquid_level(local.x, local.y)


func set_liquid(pos: Vector2i, liquid_id: StringName, level: int = ChunkData.MAX_LIQUID_LEVEL) -> EditResult:
	if not in_world_bounds(pos):
		return EditResult.new(false, "out_of_bounds")
	var coord := chunk_coord_of(pos)
	var chunk: ChunkData = chunks.get(coord)
	if chunk == null:
		return EditResult.new(false, "chunk_not_loaded")
	var resolved_level := 0
	if liquid_id != ChunkData.NO_LIQUID:
		if level < 1 or level > ChunkData.MAX_LIQUID_LEVEL:
			return EditResult.new(false, "invalid_liquid_level")
		resolved_level = level
	var local := local_of(pos, coord)
	if chunk.get_liquid(local.x, local.y) == liquid_id \
		and chunk.get_liquid_level(local.x, local.y) == resolved_level:
		return EditResult.new(true)
	if not chunk.set_liquid(local.x, local.y, liquid_id, level):
		return EditResult.new(false, "invalid_liquid_level")
	chunk.mark_dirty()
	return EditResult.new(true)


## True if any tile overlapping the pixel rect is solid. Rect edges are exclusive.
func rect_collides(rect: Rect2) -> bool:
	var min_tx := floori(rect.position.x / TILE_PX)
	var max_tx := floori((rect.end.x - EPS) / TILE_PX)
	var min_ty := floori(rect.position.y / TILE_PX)
	var max_ty := floori((rect.end.y - EPS) / TILE_PX)
	for ty in range(min_ty, max_ty + 1):
		for tx in range(min_tx, max_tx + 1):
			if is_solid(Vector2i(tx, ty)):
				return true
	return false


## True if any tile overlapping the pixel rect holds the given liquid. Rect edges are exclusive.
func rect_has_liquid(rect: Rect2, liquid_id: StringName) -> bool:
	var min_tx := floori(rect.position.x / TILE_PX)
	var max_tx := floori((rect.end.x - EPS) / TILE_PX)
	var min_ty := floori(rect.position.y / TILE_PX)
	var max_ty := floori((rect.end.y - EPS) / TILE_PX)
	for ty in range(min_ty, max_ty + 1):
		for tx in range(min_tx, max_tx + 1):
			var pos := Vector2i(tx, ty)
			if get_liquid(pos) == liquid_id and get_liquid_level(pos) > 0:
				return true
	return false
