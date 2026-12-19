class_name WorldRuntime
extends Node2D
## Live playable world runtime bridging TerrainGenerator, ChunkStreamer,
## WorldState, InteractionService, LiquidSimulator, ChunkRenderer, and GameSession.
## Uses one ChunkRenderer Node2D per loaded chunk (no per-tile nodes).

const TILE_PX := ChunkData.TILE_PX
const CHUNK_SIZE := ChunkData.CHUNK_SIZE
const USE_INTERVAL_SEC := 0.22

var world: WorldState = null
var streamer: ChunkStreamer = null
var interaction: InteractionService = null
var liquid: LiquidSimulator = null
var atlas: Texture2D = null
var renderers: Dictionary = {}  # Vector2i -> ChunkRenderer
var spawn_tile: Vector2i = Vector2i.ZERO
var spawn_position: Vector2 = Vector2.ZERO
var target_tile: Vector2i = Vector2i.ZERO
var has_target: bool = false
var target_in_reach: bool = false
var use_cooldown: float = 0.0
var active: bool = false

var _db: Variant = null
var _session: GameSession = null
var _highlight: Node2D = null
var _tile_by_item: Dictionary = {}  # item_id (StringName) -> tile_id (StringName)
var _last_center_chunk: Vector2i = Vector2i(-99999, -99999)


func _init() -> void:
	_highlight = Node2D.new()
	_highlight.name = "TargetHighlight"
	_highlight.z_index = 5
	add_child(_highlight)
	_highlight.draw.connect(_draw_target)


func start_world(session: GameSession, saved_chunks: Dictionary = {}, p_atlas: Texture2D = null) -> bool:
	clear_world()
	if session == null or session.db == null:
		return false
	_session = session
	_db = session.db
	atlas = p_atlas

	var dims := TerrainGenerator.world_dimensions(session.world_size)
	session.world_width = dims.x
	session.world_height = dims.y
	world = WorldState.new(_db.tile_solids(), dims)
	world.set_platform_tiles(_db.tile_platforms())

	var plan := WorldStructures.plan_world(session.world_seed, session.world_size, TerrainGenerator.GENERATOR_VERSION)
	spawn_tile = plan.get("spawn", Vector2i(dims.x / 2, 100)) as Vector2i

	streamer = ChunkStreamer.new()
	streamer.setup(world, session.world_seed, session.world_size, TerrainGenerator.GENERATOR_VERSION, saved_chunks)
	streamer.chunk_loaded.connect(_on_chunk_loaded)
	streamer.chunk_unloaded.connect(_on_chunk_unloaded)

	world.world_tile_changed.connect(_on_world_tile_changed)

	# Determine initial focus tile (saved position when loading, safe spawn clearing when new).
	var focus_tile := spawn_tile
	if session.loaded_from_save and session.player_position != Vector2.ZERO:
		focus_tile = Vector2i(
			clampi(int(floor(session.player_position.x / float(TILE_PX))), 2, dims.x - 3),
			clampi(int(floor(session.player_position.y / float(TILE_PX))), 2, dims.y - 3)
		)

	streamer.center_on_tile(focus_tile)
	_last_center_chunk = streamer.center_chunk
	var guard := 0
	while streamer.has_pending_loads() and guard < 64:
		streamer.update(4)
		guard += 1

	var has_saved_pos := session.loaded_from_save and session.player_position != Vector2.ZERO
	spawn_position = _find_safe_stand_position(spawn_tile)
	if not has_saved_pos:
		session.player_position = spawn_position
		session.player_tile = spawn_tile
		session.housing_anchor = focus_tile

	var seed_hash := StableHash.derive_seed(session.world_seed, "interaction", TerrainGenerator.GENERATOR_VERSION)
	interaction = InteractionService.new()
	interaction.setup(
		world, _db.tiles, seed_hash, session.inventory, _db.items, _db.walls, session.mode == "creative"
	)
	_tile_by_item.clear()
	for tid: Variant in _db.tiles:
		var tdef := _db.tiles[tid] as TileDef
		if tdef != null and not tdef.place_item_id.is_empty() and not _tile_by_item.has(tdef.place_item_id):
			_tile_by_item[tdef.place_item_id] = tdef.id
	liquid = LiquidSimulator.new()
	session.world = world
	session.world_runtime = self
	active = true
	if _highlight != null:
		_highlight.queue_redraw()
	return true


func clear_world() -> void:
	active = false
	has_target = false
	target_in_reach = false
	use_cooldown = 0.0
	_last_center_chunk = Vector2i(-99999, -99999)
	if _session != null:
		if _session.world == world:
			_session.world = null
		if _session.world_runtime == self:
			_session.world_runtime = null
		_session = null
	if streamer != null:
		if streamer.chunk_loaded.is_connected(_on_chunk_loaded):
			streamer.chunk_loaded.disconnect(_on_chunk_loaded)
		if streamer.chunk_unloaded.is_connected(_on_chunk_unloaded):
			streamer.chunk_unloaded.disconnect(_on_chunk_unloaded)
	if world != null:
		if world.world_tile_changed.is_connected(_on_world_tile_changed):
			world.world_tile_changed.disconnect(_on_world_tile_changed)
	for coord: Variant in renderers:
		var r: ChunkRenderer = renderers[coord] as ChunkRenderer
		if r != null and is_instance_valid(r):
			if r.get_parent() == self:
				remove_child(r)
			r.queue_free()
	renderers.clear()
	world = null
	streamer = null
	interaction = null
	liquid = null
	if _highlight != null:
		_highlight.queue_redraw()


func _find_safe_stand_position(base_tile: Vector2i) -> Vector2:
	var x := clampi(base_tile.x, 2, world.world_size.x - 3)
	var y := clampi(base_tile.y, 4, world.world_size.y - 4)
	# Scan upward if buried, then downward to rest on top of the nearest solid tile.
	var guard := 0
	while world.is_solid(Vector2i(x, y - 1)) and y > 4 and guard < 40:
		y -= 1
		guard += 1
	guard = 0
	while not world.is_solid(Vector2i(x, y)) and y < world.world_size.y - 4 and guard < 40:
		y += 1
		guard += 1
	return Vector2((float(x) + 0.5) * float(TILE_PX), float(y) * float(TILE_PX))


func step(delta: float, player_pos_px: Vector2, session: GameSession) -> void:
	if not active or world == null or streamer == null:
		return
	use_cooldown = maxf(0.0, use_cooldown - delta)
	var ptile := GameSession.tile_for_player_position(player_pos_px)
	var pchunk := world.chunk_coord_of(ptile)
	if pchunk != _last_center_chunk:
		streamer.center_on_chunk(pchunk)
		_last_center_chunk = pchunk
	streamer.update(2)
	var liq_moved := 0
	if liquid != null:
		liq_moved = liquid.step(delta, world)
	if liq_moved > 0:
		for coord: Variant in renderers:
			var r: ChunkRenderer = renderers[coord] as ChunkRenderer
			if r != null and is_instance_valid(r) and r.chunk != null and r.chunk.is_dirty():
				r.queue_redraw()
	if session != null:
		session.player_position = player_pos_px
		session.player_tile = ptile
	if interaction != null and session != null:
		interaction.creative = session.mode == "creative"
		interaction.inventory = session.inventory


func set_aim_world_pos(world_px: Vector2, origin_px: Vector2) -> void:
	if world == null:
		has_target = false
		return
	var next_tile := world_px_to_tile(world_px)
	var origin_tile := GameSession.tile_for_player_position(origin_px)
	var in_reach := maxi(absi(origin_tile.x - next_tile.x), absi(origin_tile.y - next_tile.y)) <= InteractionService.REACH_TILES
	if not has_target or next_tile != target_tile or in_reach != target_in_reach:
		has_target = true
		target_tile = next_tile
		target_in_reach = in_reach
		if _highlight != null:
			_highlight.queue_redraw()


func world_px_to_tile(world_px: Vector2) -> Vector2i:
	return Vector2i(int(floor(world_px.x / float(TILE_PX))), int(floor(world_px.y / float(TILE_PX))))


func interact_at_tile(tile_pos: Vector2i, session: GameSession, origin_px: Vector2) -> InteractionResult:
	if not active or interaction == null or session == null or session.inventory == null:
		return InteractionResult.new(false, "not_ready")
	if use_cooldown > 0.0:
		return InteractionResult.new(false, "cooldown")
	var origin_tile := GameSession.tile_for_player_position(origin_px)
	var slot_raw: Variant = session.inventory.get_slot(session.selected_hotbar)
	var item_id := StringName(String((slot_raw as Dictionary).get("id", ""))) if typeof(slot_raw) == TYPE_DICTIONARY else &""
	var idef: ItemDef = (_db.items.get(item_id) as ItemDef) if (_db != null and not item_id.is_empty()) else null
	var res: InteractionResult
	if idef != null and not idef.placeable_data.is_empty():
		var place_tile_id := StringName(str(idef.placeable_data.get("tile_id", "")))
		var place_wall_id := StringName(str(idef.placeable_data.get("wall_id", "")))
		if not place_wall_id.is_empty():
			res = interaction.place_wall(tile_pos, place_wall_id, origin_tile)
		elif not place_tile_id.is_empty():
			res = interaction.place_tile(tile_pos, place_tile_id, origin_tile)
		else:
			res = InteractionResult.new(false, "not_placeable")
	elif not item_id.is_empty() and _tile_by_item.has(item_id):
		res = interaction.place_tile(tile_pos, _tile_by_item[item_id], origin_tile)
	elif idef != null and idef.category == "tool":
		var tool_kind := String(idef.tool_data.get("tool_kind", "pickaxe"))
		var tool_tier := int(idef.tool_data.get("tier", 0))
		if tool_kind == "hammer":
			res = interaction.mine_wall(tile_pos, tool_kind, tool_tier, origin_tile)
		else:
			res = interaction.mine_tile(tile_pos, tool_kind, tool_tier, origin_tile)
	else:
		res = interaction.mine_tile(tile_pos, "none", 0, origin_tile)

	if res.ok:
		_redraw_chunk_at(tile_pos)
		if liquid != null:
			liquid.enqueue_area(tile_pos, 2)
		use_cooldown = USE_INTERVAL_SEC
		session.state_changed.emit()
	return res


func collect_persisted_chunks() -> Dictionary:
	if streamer == null:
		return {}
	return streamer.collect_persisted_chunks()


func notify_saved(saved_chunks: Dictionary) -> void:
	if streamer != null:
		streamer.notify_saved(saved_chunks)


func _on_chunk_loaded(coord: Vector2i, chunk: ChunkData) -> void:
	if renderers.has(coord):
		var existing: ChunkRenderer = renderers[coord] as ChunkRenderer
		if existing != null and is_instance_valid(existing):
			existing.setup(chunk, atlas, Vector2(coord.x * CHUNK_SIZE * TILE_PX, coord.y * CHUNK_SIZE * TILE_PX), true)
			return
	var renderer := ChunkRenderer.new()
	renderer.setup(chunk, atlas, Vector2(coord.x * CHUNK_SIZE * TILE_PX, coord.y * CHUNK_SIZE * TILE_PX), true)
	add_child(renderer)
	renderers[coord] = renderer


func _on_chunk_unloaded(coord: Vector2i) -> void:
	if not renderers.has(coord):
		return
	var r: ChunkRenderer = renderers[coord] as ChunkRenderer
	renderers.erase(coord)
	if r != null and is_instance_valid(r):
		if r.get_parent() == self:
			remove_child(r)
		r.queue_free()


func _on_world_tile_changed(pos: Vector2i, _tile_id: StringName) -> void:
	_redraw_chunk_at(pos)


func _redraw_chunk_at(pos: Vector2i) -> void:
	if world == null:
		return
	var coord := world.chunk_coord_of(pos)
	var r: ChunkRenderer = renderers.get(coord) as ChunkRenderer
	if r != null and is_instance_valid(r):
		r.queue_redraw()


func _draw_target() -> void:
	if _highlight == null or not active or not has_target:
		return
	var rect := Rect2(target_tile.x * TILE_PX, target_tile.y * TILE_PX, TILE_PX, TILE_PX)
	var col := Color(1.0, 0.92, 0.35, 0.90) if target_in_reach else Color(0.65, 0.70, 0.75, 0.45)
	_highlight.draw_rect(rect, col, false, 1.5)
