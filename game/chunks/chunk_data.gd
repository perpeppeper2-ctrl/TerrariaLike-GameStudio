class_name ChunkData
extends RefCounted
## Chunk tile/wall/liquid storage (ARCHITECTURE.md §6, TECHNICAL_SPEC.md §3).
## Row-major, 1024 entries; save encoding/decoding lives in save_system/ChunkCodec.

const TILE_PX := 16
const CHUNK_SIZE := 32
const CHUNK_CELLS := CHUNK_SIZE * CHUNK_SIZE
const AIR := &"air"
const NO_WALL := &"none"
const NO_LIQUID := &"none"
const LIQUID_WATER := &"liquid.water"
const LIQUID_LAVA := &"liquid.lava"
const MAX_LIQUID_LEVEL := 8

var tile_x: int = 0
var tile_y: int = 0
var generator_version: int = 0

var _tiles: Array[StringName] = []
var _walls: Array[StringName] = []
var _liquids: Array[StringName] = []
var _liquid_levels: PackedByteArray = PackedByteArray()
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
	_liquid_levels.resize(CHUNK_CELLS)
	_liquid_levels.fill(0)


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


func get_liquid_level(local_x: int, local_y: int) -> int:
	if not in_bounds(local_x, local_y):
		return 0
	return _liquid_levels[index_of(local_x, local_y)]


## Stores a liquid id and level. `none` always stores level 0; other liquids
## require a level in 1..8.
func set_liquid(local_x: int, local_y: int, liquid_id: StringName, level: int = MAX_LIQUID_LEVEL) -> bool:
	if not in_bounds(local_x, local_y):
		return false
	var resolved_level := 0
	if liquid_id != NO_LIQUID:
		if level < 1 or level > MAX_LIQUID_LEVEL:
			return false
		resolved_level = level
	var index := index_of(local_x, local_y)
	_liquids[index] = liquid_id
	_liquid_levels[index] = resolved_level
	return true


func mark_dirty() -> void:
	_dirty = true


func is_dirty() -> bool:
	return _dirty


func clear_dirty() -> void:
	_dirty = false


func clone() -> ChunkData:
	var copy := ChunkData.new(tile_x, tile_y)
	copy.generator_version = generator_version
	copy._tiles = _tiles.duplicate()
	copy._walls = _walls.duplicate()
	copy._liquids = _liquids.duplicate()
	copy._liquid_levels = _liquid_levels.duplicate()
	copy._dirty = _dirty
	return copy


func equals_content(other: ChunkData) -> bool:
	if other == null or tile_x != other.tile_x or tile_y != other.tile_y:
		return false
	return generator_version == other.generator_version \
		and _tiles == other._tiles \
		and _walls == other._walls \
		and _liquids == other._liquids \
		and _liquid_levels == other._liquid_levels
