class_name ChunkStreamer
extends RefCounted
## Chunk lifecycle and streaming (ARCHITECTURE.md §6, docs/PHASE_3_REPORT.md).
## Loads within LOAD_RADIUS, unloads beyond UNLOAD_RADIUS (hysteresis),
## generates pristine chunks deterministically, and keeps dirty chunks as
## pending in-memory data only. It never writes to disk.

signal chunk_loaded(coord: Vector2i, chunk: ChunkData)
signal chunk_unloaded(coord: Vector2i)

const LOAD_RADIUS := 3
const UNLOAD_RADIUS := 5

var world: WorldState
var seed_string: String = ""
var size_key: String = "standard"
var generator_version: int = TerrainGenerator.GENERATOR_VERSION
var center_chunk: Vector2i = Vector2i.ZERO
var max_loads_per_update: int = 2

var _saved_overrides: Dictionary = {}
var _unloaded_dirty: Dictionary = {}
var _queue: Array[Vector2i] = []


func setup(
	p_world: WorldState,
	p_seed_string: String,
	p_size_key: String,
	p_generator_version: int = TerrainGenerator.GENERATOR_VERSION,
	saved_chunks: Dictionary = {}
) -> void:
	world = p_world
	seed_string = p_seed_string
	size_key = p_size_key
	generator_version = p_generator_version
	_saved_overrides.clear()
	_unloaded_dirty.clear()
	for coord: Variant in saved_chunks:
		if typeof(coord) == TYPE_VECTOR2I and saved_chunks[coord] is ChunkData:
			_saved_overrides[coord] = (saved_chunks[coord] as ChunkData).clone()
	center_chunk = Vector2i.ZERO
	_queue.clear()


func center_on_chunk(coord: Vector2i) -> void:
	center_chunk = coord
	_rebuild_queue()


func center_on_tile(pos: Vector2i) -> void:
	if world == null:
		return
	center_on_chunk(world.chunk_coord_of(pos))


func update(load_budget: int = -1) -> int:
	if world == null:
		return 0
	_unload_far_chunks()
	if _queue.is_empty():
		_rebuild_queue()
	var budget := max_loads_per_update if load_budget < 0 else load_budget
	var loaded := 0
	while loaded < budget and not _queue.is_empty():
		var coord: Vector2i = _queue.pop_front()
		if world.has_chunk(coord) or not _in_load_radius(coord):
			continue
		if not _chunk_in_bounds(coord):
			continue
		var chunk := _load_chunk(coord)
		if chunk == null:
			continue
		loaded += 1
		chunk_loaded.emit(coord, chunk)
	return loaded


func has_pending_loads() -> bool:
	return not _queue.is_empty()


func loaded_count() -> int:
	return 0 if world == null else world.chunks.size()


## Returns every chunk that currently differs from pristine generation.
## The result is detached (clones) and is what the next staged save persists.
func collect_persisted_chunks() -> Dictionary:
	var candidates: Dictionary = {}
	for coord: Vector2i in _saved_overrides:
		candidates[coord] = (_saved_overrides[coord] as ChunkData).clone()
	for coord: Vector2i in _unloaded_dirty:
		candidates[coord] = (_unloaded_dirty[coord] as ChunkData).clone()
	if world != null:
		for coord: Vector2i in world.chunks:
			var chunk: ChunkData = world.chunks[coord]
			if chunk.is_dirty():
				candidates[coord] = chunk.clone()
	var result: Dictionary = {}
	for coord: Variant in candidates:
		var chunk: ChunkData = candidates[coord]
		var pristine := TerrainGenerator.generate_chunk(
			seed_string, size_key, generator_version, coord
		)
		if not chunk.equals_content(pristine):
			result[coord] = chunk
	return result


## Call after SaveService successfully commits the given chunks (from
## collect_persisted_chunks). Clears only chunks still equal to what was saved.
func notify_saved(saved_chunks: Dictionary) -> void:
	_saved_overrides.clear()
	for coord: Variant in saved_chunks:
		if typeof(coord) == TYPE_VECTOR2I and saved_chunks[coord] is ChunkData:
			_saved_overrides[coord] = (saved_chunks[coord] as ChunkData).clone()
	for coord: Variant in _unloaded_dirty.keys():
		var pending: ChunkData = _unloaded_dirty[coord]
		if saved_chunks.has(coord) and pending.equals_content(saved_chunks[coord]):
			_unloaded_dirty.erase(coord)
			continue
		if pending.equals_content(TerrainGenerator.generate_chunk(
			seed_string, size_key, generator_version, coord
		)):
			_unloaded_dirty.erase(coord)
	if world == null:
		return
	for coord: Vector2i in world.chunks:
		var chunk: ChunkData = world.chunks[coord]
		if not chunk.is_dirty():
			continue
		if _saved_overrides.has(coord) \
			and chunk.equals_content(_saved_overrides[coord] as ChunkData):
			chunk.clear_dirty()
			continue
		if chunk.equals_content(TerrainGenerator.generate_chunk(
			seed_string, size_key, generator_version, coord
		)):
			chunk.clear_dirty()


func _unload_far_chunks() -> void:
	var to_unload: Array[Vector2i] = []
	for coord: Vector2i in world.chunks:
		if _chebyshev_distance(coord, center_chunk) > UNLOAD_RADIUS:
			to_unload.append(coord)
	to_unload.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if a.y != b.y:
			return a.y < b.y
		return a.x < b.x
	)
	for coord: Vector2i in to_unload:
		var chunk: ChunkData = world.remove_chunk(coord)
		if chunk == null:
			continue
		if chunk.is_dirty():
			_unloaded_dirty[coord] = chunk.clone()
		chunk_unloaded.emit(coord)


func _rebuild_queue() -> void:
	_queue.clear()
	if world == null:
		return
	for dy in range(-LOAD_RADIUS, LOAD_RADIUS + 1):
		for dx in range(-LOAD_RADIUS, LOAD_RADIUS + 1):
			var coord := center_chunk + Vector2i(dx, dy)
			if _chunk_in_bounds(coord) and not world.has_chunk(coord):
				_queue.append(coord)
	_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da := _distance_squared(a, center_chunk)
		var db := _distance_squared(b, center_chunk)
		if da != db:
			return da < db
		if a.y != b.y:
			return a.y < b.y
		return a.x < b.x
	)


func _load_chunk(coord: Vector2i) -> ChunkData:
	var chunk: ChunkData
	if _unloaded_dirty.has(coord):
		chunk = _unloaded_dirty[coord] as ChunkData
		_unloaded_dirty.erase(coord)
		chunk.mark_dirty()
	elif _saved_overrides.has(coord):
		chunk = (_saved_overrides[coord] as ChunkData).clone()
	else:
		chunk = TerrainGenerator.generate_chunk(
			seed_string, size_key, generator_version, coord
		)
	if not world.set_chunk(chunk):
		return null
	return chunk


func _in_load_radius(coord: Vector2i) -> bool:
	return _chebyshev_distance(coord, center_chunk) <= LOAD_RADIUS


func _chunk_in_bounds(coord: Vector2i) -> bool:
	if coord.x < 0 or coord.y < 0:
		return false
	if world != null and world.world_size != Vector2i.ZERO:
		return world.chunk_in_world(coord)
	var counts := TerrainGenerator.chunk_counts(size_key)
	if counts == Vector2i.ZERO:
		return true
	return coord.x < counts.x and coord.y < counts.y


static func _chebyshev_distance(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


static func _distance_squared(a: Vector2i, b: Vector2i) -> int:
	var dx := a.x - b.x
	var dy := a.y - b.y
	return dx * dx + dy * dy
