extends RefCounted


func _make_solids() -> Dictionary:
	return {
		&"air": false,
		&"tile.grass": true,
		&"tile.dirt": true,
		&"tile.stone": true,
		&"tile.sand": true,
		&"tile.ice": true,
		&"tile.ash": true,
		&"tile.basalt": true,
		&"tile.gloam_rock": true,
		&"tile.worldwall": true,
		&"tile.worldstone": true,
		&"tile.wood": true,
	}


func _drain(streamer: ChunkStreamer) -> int:
	var total := 0
	var guard := 0
	while streamer.has_pending_loads() and guard < 200:
		total += streamer.update(16)
		guard += 1
	return total


func test_hysteresis_priority_and_budget(t) -> void:
	t.eq(ChunkStreamer.LOAD_RADIUS, 3)
	t.eq(ChunkStreamer.UNLOAD_RADIUS, 5)

	var dims := TerrainGenerator.world_dimensions("standard")
	var world := WorldState.new(_make_solids(), dims)
	var streamer := ChunkStreamer.new()
	streamer.setup(world, "phase1-alpha", "standard", 1)

	var loaded_events: Array[Vector2i] = []
	var unloaded_events: Array[Vector2i] = []
	streamer.chunk_loaded.connect(func(coord: Vector2i, _chunk: ChunkData) -> void:
		loaded_events.append(coord)
	)
	streamer.chunk_unloaded.connect(func(coord: Vector2i) -> void:
		unloaded_events.append(coord)
	)

	streamer.center_on_chunk(Vector2i(10, 6))
	t.eq(streamer.has_pending_loads(), true)

	# Default max_loads_per_update == 2, nearest-first.
	t.eq(streamer.update(), 2)
	t.eq(streamer.loaded_count(), 2)
	t.eq(loaded_events[0], Vector2i(10, 6), "center chunk loads first")
	t.eq(loaded_events[1], Vector2i(10, 5), "dist^2=1 lowest y loads next")

	# Explicit per-call load_budget overrides max_loads_per_update.
	t.eq(streamer.update(3), 3)
	t.eq(streamer.loaded_count(), 5)
	t.eq(loaded_events[2], Vector2i(9, 6))
	t.eq(loaded_events[3], Vector2i(11, 6))
	t.eq(loaded_events[4], Vector2i(10, 7))

	_drain(streamer)
	t.eq(streamer.has_pending_loads(), false)
	t.eq(streamer.loaded_count(), 49, "7x7 square loaded for LOAD_RADIUS=3")

	# Shift center to (12, 6): x=7 is at Chebyshev distance 5 <= UNLOAD_RADIUS, stays loaded.
	streamer.center_on_chunk(Vector2i(12, 6))
	_drain(streamer)
	t.eq(unloaded_events.size(), 0, "distance 5 stays loaded due to hysteresis")
	t.check(world.has_chunk(Vector2i(7, 6)), "chunk at distance 5 still loaded")
	t.check(world.has_chunk(Vector2i(15, 6)), "new chunk at distance 3 loaded")
	t.eq(streamer.loaded_count(), 63, "9x7 chunks loaded before crossing unload threshold")

	# Shift center to (13, 6): x=7 is now at Chebyshev distance 6 > 5 -> unloaded.
	streamer.center_on_chunk(Vector2i(13, 6))
	streamer.update(0)
	t.eq(unloaded_events.size(), 7, "entire column x=7 unloaded")
	t.eq(world.has_chunk(Vector2i(7, 6)), false)
	t.check(world.has_chunk(Vector2i(8, 6)), "column x=8 at distance 5 remains loaded")

	# center_on_tile maps pixel/tile coordinates correctly.
	streamer.center_on_tile(Vector2i(320, 192))
	t.eq(streamer.center_chunk, Vector2i(10, 6))


func test_order_independence(t) -> void:
	var dims := TerrainGenerator.world_dimensions("standard")
	var world_a := WorldState.new(_make_solids(), dims)
	var world_b := WorldState.new(_make_solids(), dims)
	var streamer_a := ChunkStreamer.new()
	var streamer_b := ChunkStreamer.new()
	streamer_a.setup(world_a, "phase1-bravo", "standard", 1)
	streamer_b.setup(world_b, "phase1-bravo", "standard", 1)

	streamer_a.center_on_chunk(Vector2i(10, 5))
	_drain(streamer_a)
	streamer_a.center_on_chunk(Vector2i(11, 5))
	_drain(streamer_a)

	streamer_b.center_on_chunk(Vector2i(11, 5))
	_drain(streamer_b)
	streamer_b.center_on_chunk(Vector2i(10, 5))
	_drain(streamer_b)

	t.eq(world_a.chunks.size(), world_b.chunks.size())
	for coord: Vector2i in world_a.chunks:
		t.check(world_b.has_chunk(coord), "both worlds have chunk %s" % str(coord))
		var chunk_a: ChunkData = world_a.chunks[coord]
		var chunk_b: ChunkData = world_b.chunks[coord]
		t.check(chunk_a.equals_content(chunk_b), "chunk %s order-independent" % str(coord))


func test_world_boundaries_and_unloaded_solidity(t) -> void:
	var dims := TerrainGenerator.world_dimensions("standard")
	var world := WorldState.new(_make_solids(), dims)
	var streamer := ChunkStreamer.new()
	streamer.setup(world, "phase1-alpha", "standard", 1)

	# Top-left corner: negative chunk coords must not load.
	streamer.center_on_chunk(Vector2i(0, 0))
	_drain(streamer)
	t.eq(streamer.loaded_count(), 16, "4x4 chunks at top-left corner")
	for coord: Vector2i in world.chunks:
		t.check(coord.x >= 0 and coord.y >= 0, "no negative chunk coords")

	# Unloaded in-bounds and out-of-bounds positions behave solid.
	var far_pos := Vector2i(1000, 300)
	t.eq(world.is_loaded(far_pos), false)
	t.eq(world.is_solid(far_pos), true, "unloaded region behaves solid")
	t.eq(world.is_solid(Vector2i(-1, 100)), true, "left OOB solid")
	t.eq(world.is_solid(Vector2i(dims.x, 100)), true, "right OOB solid")
	t.eq(world.is_solid(Vector2i(100, dims.y)), true, "bottom OOB solid")

	# Bottom-right corner: coords >= chunk_counts must not load.
	streamer.center_on_chunk(Vector2i(63, 15))
	_drain(streamer)
	t.eq(world.has_chunk(Vector2i(64, 15)), false)
	t.eq(world.has_chunk(Vector2i(63, 16)), false)
	t.check(world.has_chunk(Vector2i(63, 15)), "bottom-right chunk loaded")


func test_dirty_pending_revert_and_notify_saved(t) -> void:
	var dims := TerrainGenerator.world_dimensions("standard")
	var world := WorldState.new(_make_solids(), dims)
	var streamer := ChunkStreamer.new()
	streamer.setup(world, "phase1-alpha", "standard", 1)

	streamer.center_on_chunk(Vector2i(10, 5))
	_drain(streamer)
	t.eq(streamer.collect_persisted_chunks().size(), 0, "pristine world has no persisted chunks")

	var edit_pos := Vector2i(10 * 32 + 5, 5 * 32 + 5)
	var liq_pos := Vector2i(10 * 32 + 6, 5 * 32 + 5)
	var orig_tile := world.get_tile(edit_pos)
	var orig_wall := world.get_wall(edit_pos)
	var orig_liq := world.get_liquid(liq_pos)
	var orig_lvl := world.get_liquid_level(liq_pos)
	var new_tile := &"tile.wood" if orig_tile != &"tile.wood" else &"tile.basalt"

	t.eq(world.set_tile(edit_pos, new_tile).ok, true)
	t.eq(world.set_wall(edit_pos, &"wall.stone").ok, true)
	t.eq(world.set_liquid(liq_pos, &"liquid.water", 5).ok, true)
	t.eq((world.chunks[Vector2i(10, 5)] as ChunkData).is_dirty(), true)

	# Unload dirty chunk (10, 5) by moving far away.
	streamer.center_on_chunk(Vector2i(30, 5))
	_drain(streamer)
	t.eq(world.has_chunk(Vector2i(10, 5)), false, "dirty chunk unloaded from WorldState")

	# Pending dirty chunk stays in memory and is returned by collect_persisted_chunks().
	var pending := streamer.collect_persisted_chunks()
	t.eq(pending.size(), 1)
	t.check(pending.has(Vector2i(10, 5)), "pending contains unloaded dirty chunk")
	var pending_chunk: ChunkData = pending[Vector2i(10, 5)]
	t.eq(pending_chunk.get_tile(5, 5), new_tile)
	t.eq(pending_chunk.get_wall(5, 5), &"wall.stone")
	t.eq(pending_chunk.get_liquid(6, 5), &"liquid.water")
	t.eq(pending_chunk.get_liquid_level(6, 5), 5)

	# Reloading (10, 5) restores edits and keeps dirty flag.
	streamer.center_on_chunk(Vector2i(10, 5))
	_drain(streamer)
	t.eq(world.get_tile(edit_pos), new_tile)
	t.eq(world.get_wall(edit_pos), &"wall.stone")
	t.eq(world.get_liquid(liq_pos), &"liquid.water")
	t.eq(world.get_liquid_level(liq_pos), 5)
	t.eq((world.chunks[Vector2i(10, 5)] as ChunkData).is_dirty(), true)

	# Edit a second chunk (11, 5), capture snapshot, then mutate (11, 5) again before notify_saved.
	var pos_b := Vector2i(11 * 32 + 2, 5 * 32 + 2)
	var orig_b := world.get_tile(pos_b)
	var b1 := &"tile.wood" if orig_b != &"tile.wood" else &"tile.basalt"
	var b2 := &"tile.gloam_rock"
	world.set_tile(pos_b, b1)

	var saved_snapshot := streamer.collect_persisted_chunks()
	t.eq(saved_snapshot.size(), 2)

	# Mutate (11, 5) after snapshot capture.
	world.set_tile(pos_b, b2)
	streamer.notify_saved(saved_snapshot)

	t.eq((world.chunks[Vector2i(10, 5)] as ChunkData).is_dirty(), false, "matching saved chunk cleared")
	t.eq((world.chunks[Vector2i(11, 5)] as ChunkData).is_dirty(), true, "re-edited chunk remains dirty")

	# Reverting (10, 5) back to pristine removes it from collect_persisted_chunks().
	world.set_tile(edit_pos, orig_tile)
	world.set_wall(edit_pos, orig_wall)
	world.set_liquid(liq_pos, orig_liq, orig_lvl)
	var after_revert := streamer.collect_persisted_chunks()
	t.eq(after_revert.has(Vector2i(10, 5)), false, "reverted chunk omitted from persisted chunks")
	t.eq(after_revert.has(Vector2i(11, 5)), true)
	streamer.notify_saved(after_revert)
	t.eq((world.chunks[Vector2i(10, 5)] as ChunkData).is_dirty(), false, "pristine-reverted chunk cleared")
	t.eq((world.chunks[Vector2i(11, 5)] as ChunkData).is_dirty(), false)


func test_saved_overrides_loaded_on_setup(t) -> void:
	var dims := TerrainGenerator.world_dimensions("standard")
	var override_chunk := TerrainGenerator.generate_chunk("phase1-charlie", "standard", 1, Vector2i(5, 4))
	override_chunk.set_tile(3, 4, &"tile.wood")

	var world := WorldState.new(_make_solids(), dims)
	var streamer := ChunkStreamer.new()
	streamer.setup(world, "phase1-charlie", "standard", 1, {Vector2i(5, 4): override_chunk})
	streamer.center_on_chunk(Vector2i(5, 4))
	_drain(streamer)

	t.eq(world.get_tile(Vector2i(5 * 32 + 3, 4 * 32 + 4)), &"tile.wood")
	t.eq((world.chunks[Vector2i(5, 4)] as ChunkData).is_dirty(), false)
	var persisted := streamer.collect_persisted_chunks()
	t.eq(persisted.size(), 1)
	t.check(persisted.has(Vector2i(5, 4)), "persisted contains saved override chunk")


func test_chunk_boundary_edits_isolated(t) -> void:
	var dims := TerrainGenerator.world_dimensions("standard")
	var world := WorldState.new(_make_solids(), dims)
	var streamer := ChunkStreamer.new()
	streamer.setup(world, "phase1-alpha", "standard", 1)
	streamer.center_on_chunk(Vector2i(1, 1))
	_drain(streamer)

	var pristine_00 := TerrainGenerator.generate_chunk("phase1-alpha", "standard", 1, Vector2i(0, 0))
	var pristine_10 := TerrainGenerator.generate_chunk("phase1-alpha", "standard", 1, Vector2i(1, 0))
	var pristine_01 := TerrainGenerator.generate_chunk("phase1-alpha", "standard", 1, Vector2i(0, 1))
	var pristine_11 := TerrainGenerator.generate_chunk("phase1-alpha", "standard", 1, Vector2i(1, 1))

	# Edit only (31, 31) in chunk (0, 0).
	world.set_tile(Vector2i(31, 31), &"tile.wood")
	t.eq(world.get_tile(Vector2i(31, 31)), &"tile.wood")
	t.check((world.chunks[Vector2i(1, 0)] as ChunkData).equals_content(pristine_10), "neighbor (1,0) unaffected")
	t.check((world.chunks[Vector2i(0, 1)] as ChunkData).equals_content(pristine_01), "neighbor (0,1) unaffected")
	t.check((world.chunks[Vector2i(1, 1)] as ChunkData).equals_content(pristine_11), "neighbor (1,1) unaffected")

	# Edit the remaining 3 corners across boundaries.
	world.set_tile(Vector2i(32, 31), &"tile.basalt")
	world.set_tile(Vector2i(31, 32), &"tile.gloam_rock")
	world.set_tile(Vector2i(32, 32), &"tile.sand")

	t.eq((world.chunks[Vector2i(0, 0)] as ChunkData).get_tile(31, 31), &"tile.wood")
	t.eq((world.chunks[Vector2i(1, 0)] as ChunkData).get_tile(0, 31), &"tile.basalt")
	t.eq((world.chunks[Vector2i(0, 1)] as ChunkData).get_tile(31, 0), &"tile.gloam_rock")
	t.eq((world.chunks[Vector2i(1, 1)] as ChunkData).get_tile(0, 0), &"tile.sand")

	# Adjacent cells inside each chunk remain untouched.
	t.eq((world.chunks[Vector2i(0, 0)] as ChunkData).get_tile(30, 31), pristine_00.get_tile(30, 31))
	t.eq((world.chunks[Vector2i(1, 0)] as ChunkData).get_tile(1, 31), pristine_10.get_tile(1, 31))
	t.eq((world.chunks[Vector2i(0, 1)] as ChunkData).get_tile(31, 1), pristine_01.get_tile(31, 1))
	t.eq((world.chunks[Vector2i(1, 1)] as ChunkData).get_tile(1, 1), pristine_11.get_tile(1, 1))
