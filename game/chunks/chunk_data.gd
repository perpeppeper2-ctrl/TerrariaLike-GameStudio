class_name ChunkData
extends RefCounted
## Chunk tile/wall/liquid storage (ARCHITECTURE.md §6, TECHNICAL_SPEC.md §3).
## Row-major, 1024 entries; runtime persistence is Phase 3.

const TILE_PX := 16
const CHUNK_SIZE := 32
const CHUNK_CELLS := CHUNK_SIZE * CHUNK_SIZE
const AIR := &"air"
const NO_WALL := &"none"
const NO_LIQUID := &"none"

var tile_x: int = 0
var tile_y: int = 0
var generator_version: int = 0

var _tiles: Array[StringName] = []
var _walls: Array[StringName] = []
var _liquids: Array[StringName] = []
var _dirty: bool = false


func _init(p_tile_x: int = 0, p_tile_y: int = 0) -> void:
	tile_x = p_tile_x
	tile_y = p_tile_y
	_tiles.resize(CHUNK_CELLS)
	_walls.resize(CHUNK_CELLS)
	_liquids.resize(CHUNK_CELLS)
	_tiles.fill(AIR)
	_walls.fill(NO_WALL)
	_liquids.fill(NO_LIQUID)


func in_bounds(local_x: int, local_y: int) -> bool:
	return local_x >= 0 and local_x < CHUNK_SIZE and local_y >= 0 and local_y < CHUNK_SIZE


static func index_of(local_x: int, local_y: int) -> int:
	return local_x + local_y * CHUNK_SIZE


func get_tile(local_x: int, local_y: int) -> StringName:
	if not in_bounds(local_x, local_y):
		return AIR
	return _tiles[index_of(local_x, local_y)]


func set_tile(local_x: int, local_y: int, tile_id: StringName) -> bool:
	if not in_bounds(local_x, local_y):
		return false
	_tiles[index_of(local_x, local_y)] = tile_id
	return true


func get_wall(local_x: int, local_y: int) -> StringName:
	if not in_bounds(local_x, local_y):
		return NO_WALL
	return _walls[index_of(local_x, local_y)]


func set_wall(local_x: int, local_y: int, wall_id: StringName) -> bool:
	if not in_bounds(local_x, local_y):
		return false
	_walls[index_of(local_x, local_y)] = wall_id
	return true


func get_liquid(local_x: int, local_y: int) -> StringName:
	if not in_bounds(local_x, local_y):
		return NO_LIQUID
	return _liquids[index_of(local_x, local_y)]


func set_liquid(local_x: int, local_y: int, liquid_id: StringName) -> bool:
	if not in_bounds(local_x, local_y):
		return false
	_liquids[index_of(local_x, local_y)] = liquid_id
	return true


func mark_dirty() -> void:
	_dirty = true


func is_dirty() -> bool:
	return _dirty


func clear_dirty() -> void:
	_dirty = false
