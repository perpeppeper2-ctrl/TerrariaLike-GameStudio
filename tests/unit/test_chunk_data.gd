extends RefCounted


func test_defaults_and_bounds(t) -> void:
	var chunk := ChunkData.new(2, -1)
	t.eq(chunk.tile_x, 2)
	t.eq(chunk.tile_y, -1)
	t.eq(chunk.get_tile(0, 0), &"air")
	t.eq(chunk.get_wall(1, 1), &"none")
	t.eq(chunk.get_liquid(5, 5), &"none")
	t.eq(chunk.get_tile(-1, 0), &"air")
	t.eq(chunk.set_tile(-1, 0, &"tile.stone"), false)
	t.eq(chunk.set_tile(32, 0, &"tile.stone"), false)
	t.eq(chunk.set_tile(31, 31, &"tile.stone"), true)
	t.eq(chunk.get_tile(31, 31), &"tile.stone")
	t.eq(ChunkData.index_of(3, 4), 3 + 4 * 32)
	t.eq(ChunkData.CHUNK_CELLS, 1024)


func test_storage_and_dirty_flag(t) -> void:
	var chunk := ChunkData.new()
	t.eq(chunk.is_dirty(), false)
	t.eq(chunk.set_tile(4, 5, &"tile.grass"), true)
	chunk.mark_dirty()
	t.eq(chunk.is_dirty(), true)
	t.eq(chunk.get_tile(4, 5), &"tile.grass")
	chunk.clear_dirty()
	t.eq(chunk.is_dirty(), false)
	t.eq(chunk.set_wall(0, 0, &"wall.stone"), true)
	t.eq(chunk.get_wall(0, 0), &"wall.stone")
	t.eq(chunk.set_wall(32, 0, &"wall.stone"), false)
	t.eq(chunk.set_liquid(7, 8, &"liquid.water"), true)
	t.eq(chunk.get_liquid(7, 8), &"liquid.water")
	t.eq(chunk.set_liquid(0, 32, &"liquid.water"), false)
