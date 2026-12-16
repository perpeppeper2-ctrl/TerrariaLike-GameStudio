extends RefCounted


func _world() -> WorldState:
	var world := WorldState.new(
		{&"tile.stone": true, &"tile.grass": false},
		Vector2i(48, 27)
	)
	world.create_chunk(Vector2i(0, 0))
	world.create_chunk(Vector2i(1, 0))
	return world


func test_chunk_coordinates(t) -> void:
	var world := _world()
	t.eq(world.chunk_coord_of(Vector2i(0, 0)), Vector2i(0, 0))
	t.eq(world.chunk_coord_of(Vector2i(31, 31)), Vector2i(0, 0))
	t.eq(world.chunk_coord_of(Vector2i(32, 0)), Vector2i(1, 0))
	t.eq(world.chunk_coord_of(Vector2i(-1, -1)), Vector2i(-1, -1))
	t.eq(world.local_of(Vector2i(-1, -1), Vector2i(-1, -1)), Vector2i(31, 31))
	t.eq(world.is_loaded(Vector2i(5, 5)), true)
	t.eq(world.is_loaded(Vector2i(47, 5)), true)
	t.eq(world.is_loaded(Vector2i(48, 5)), false)
	t.eq(world.is_loaded(Vector2i(5, 27)), false)


func test_solidity_and_collision(t) -> void:
	var world := _world()
	t.eq(world.is_solid(Vector2i(5, 5)), false)
	var res := world.set_tile(Vector2i(2, 3), &"tile.stone")
	t.eq(res.ok, true)
	t.eq(world.get_tile(Vector2i(2, 3)), &"tile.stone")
	t.eq(world.is_solid(Vector2i(2, 3)), true)
	# Out-of-bounds and unloaded regions behave solid.
	t.eq(world.is_solid(Vector2i(-1, 0)), true)
	t.eq(world.is_solid(Vector2i(0, 27)), true)
	t.eq(world.is_solid(Vector2i(40, 27)), true)
	var far := WorldState.new({&"tile.stone": true}, Vector2i.ZERO)
	t.eq(far.is_solid(Vector2i(0, 0)), true)
	# Rect overlap uses exclusive edges.
	t.eq(world.rect_collides(Rect2(32, 48, 16, 16)), true)
	t.eq(world.rect_collides(Rect2(20, 52, 12, 4)), false)
	t.eq(world.rect_collides(Rect2(20, 52, 12.5, 4)), true)
	# Grass is non-solid.
	t.eq(world.set_tile(Vector2i(3, 3), &"tile.grass").ok, true)
	t.eq(world.is_solid(Vector2i(3, 3)), false)


func test_edit_validation_and_dirty(t) -> void:
	var world := _world()
	var chunk: ChunkData = world.chunks[Vector2i(0, 0)]
	t.eq(chunk.is_dirty(), false)
	world.set_tile(Vector2i(4, 4), &"tile.stone")
	t.eq(chunk.is_dirty(), true)
	chunk.clear_dirty()
	# Same tile again is a no-op.
	var same := world.set_tile(Vector2i(4, 4), &"tile.stone")
	t.eq(same.ok, true)
	t.eq(chunk.is_dirty(), false)
	t.eq(world.set_tile(Vector2i(4, 4), &"tile.unknown").error, "unknown_tile_id")
	t.eq(world.set_tile(Vector2i(5, 5), &"tile.unknown").ok, false)
	t.eq(world.set_tile(Vector2i(48, 0), &"tile.stone").error, "out_of_bounds")
	t.eq(world.set_wall(Vector2i(4, 4), &"wall.stone").ok, true)
	t.eq(world.get_wall(Vector2i(4, 4)), &"wall.stone")
	t.eq(world.set_wall(Vector2i(4, 4), &"wall.stone").ok, true)
	t.eq(world.set_liquid(Vector2i(4, 4), &"liquid.water").ok, true)
	t.eq(world.get_liquid(Vector2i(4, 4)), &"liquid.water")
	var unloaded := WorldState.new({&"tile.stone": true}, Vector2i(48, 27))
	t.eq(unloaded.set_tile(Vector2i(2, 2), &"tile.stone").error, "chunk_not_loaded")


func test_tile_change_signal(t) -> void:
	var world := _world()
	var events: Array = []
	world.world_tile_changed.connect(func(pos: Vector2i, tile_id: StringName) -> void:
		events.append([pos, tile_id])
	)
	world.set_tile(Vector2i(6, 7), &"tile.stone")
	t.eq(events.size(), 1)
	t.eq(events[0][0], Vector2i(6, 7))
	t.eq(events[0][1], &"tile.stone")
	world.set_tile(Vector2i(6, 7), &"tile.stone")
	t.eq(events.size(), 1)
	world.set_tile(Vector2i(6, 7), &"air")
	t.eq(events.size(), 2)
	t.eq(world.get_tile(Vector2i(6, 7)), &"air")
