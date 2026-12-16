extends RefCounted


func _setup_context() -> Dictionary:
	var db: Node = load("res://core/content_db.gd").new()
	var errors: PackedStringArray = db.load_all("res://data")
	var world := WorldState.new(db.tile_solids(), Vector2i(64, 64))
	world.create_chunk(Vector2i(0, 0))
	var service := InteractionService.new()
	service.setup(world, db.tiles, 12345)
	return {"db": db, "world": world, "service": service, "errors": errors}


func test_reach_and_bounds_checks(t) -> void:
	var ctx := _setup_context()
	var db: Node = ctx["db"]
	var world: WorldState = ctx["world"]
	var service: InteractionService = ctx["service"]
	t.eq((ctx["errors"] as PackedStringArray).size(), 0)

	world.set_tile(Vector2i(10, 10), &"tile.dirt")
	world.set_tile(Vector2i(14, 10), &"tile.dirt")
	world.set_tile(Vector2i(15, 10), &"tile.dirt")

	var origin := Vector2i(10, 10)
	var far_mine := service.mine_tile(Vector2i(15, 10), "pickaxe", 0, origin)
	t.eq(far_mine.ok, false)
	t.eq(far_mine.error, "out_of_reach")
	t.eq(world.get_tile(Vector2i(15, 10)), &"tile.dirt", "out-of-reach leaves tile intact")

	var edge_mine := service.mine_tile(Vector2i(14, 10), "pickaxe", 0, origin)
	t.eq(edge_mine.ok, true)
	t.eq(world.get_tile(Vector2i(14, 10)), ChunkData.AIR)

	var oob_mine := service.mine_tile(Vector2i(-1, 10), "pickaxe", 0)
	t.eq(oob_mine.ok, false)
	t.eq(oob_mine.error, "out_of_bounds")

	var unloaded_mine := service.mine_tile(Vector2i(40, 10), "pickaxe", 0)
	t.eq(unloaded_mine.ok, false)
	t.eq(unloaded_mine.error, "chunk_not_loaded")

	var empty_mine := service.mine_tile(Vector2i(14, 10), "pickaxe", 0)
	t.eq(empty_mine.ok, false)
	t.eq(empty_mine.error, "empty")

	var far_place := service.place_tile(Vector2i(16, 10), &"tile.dirt", origin)
	t.eq(far_place.ok, false)
	t.eq(far_place.error, "out_of_reach")
	t.eq(service.get_collected_count(&"item.dirt_block"), 1, "item not consumed on reach failure")
	db.free()


func test_tool_tier_gating_and_unbreakable(t) -> void:
	var ctx := _setup_context()
	var db: Node = ctx["db"]
	var world: WorldState = ctx["world"]
	var service: InteractionService = ctx["service"]

	world.set_tile(Vector2i(4, 4), &"tile.wood")
	world.set_tile(Vector2i(5, 4), &"tile.basalt")
	world.set_tile(Vector2i(6, 4), &"tile.gloam_rock")
	world.set_tile(Vector2i(7, 4), &"tile.worldwall")
	world.set_tile(Vector2i(8, 4), &"tile.worldstone")

	# Wrong tool on wood (requires axe, pickaxe given).
	var wrong := service.mine_tile(Vector2i(4, 4), "pickaxe", 4)
	t.eq(wrong.ok, false)
	t.eq(wrong.error, "wrong_tool")
	t.eq(world.get_tile(Vector2i(4, 4)), &"tile.wood")
	t.eq(service.get_collected_count(&"item.wood_block"), 0)

	# Correct tool on wood succeeds.
	var chop := service.mine_tile(Vector2i(4, 4), "axe", 0)
	t.eq(chop.ok, true)
	t.eq(chop.tile_id, &"tile.wood")
	t.eq(int(chop.drops.get(&"item.wood_block", 0)), 1)
	t.eq(service.get_collected_count(&"item.wood_block"), 1)

	# Insufficient tier on basalt (tier 1) and gloam_rock (tier 2).
	var low_basalt := service.mine_tile(Vector2i(5, 4), "pickaxe", 0)
	t.eq(low_basalt.ok, false)
	t.eq(low_basalt.error, "insufficient_tier")
	t.eq(world.get_tile(Vector2i(5, 4)), &"tile.basalt")

	var ok_basalt := service.mine_tile(Vector2i(5, 4), "pickaxe", 1)
	t.eq(ok_basalt.ok, true)
	t.eq(service.get_collected_count(&"item.basalt_block"), 1)

	var low_gloam := service.mine_tile(Vector2i(6, 4), "pickaxe", 1)
	t.eq(low_gloam.ok, false)
	t.eq(low_gloam.error, "insufficient_tier")

	var ok_gloam := service.mine_tile(Vector2i(6, 4), "pickaxe", 2)
	t.eq(ok_gloam.ok, true)
	t.eq(service.get_collected_count(&"item.gloam_rock"), 1)

	# Unbreakable boundary tiles cannot be broken even at tier 4.
	var wall_res := service.mine_tile(Vector2i(7, 4), "pickaxe", 4)
	t.eq(wall_res.ok, false)
	t.eq(wall_res.error, "unbreakable")
	t.eq(world.get_tile(Vector2i(7, 4)), &"tile.worldwall")

	var stone_res := service.mine_tile(Vector2i(8, 4), "none", 4)
	t.eq(stone_res.ok, false)
	t.eq(stone_res.error, "unbreakable")
	t.eq(world.get_tile(Vector2i(8, 4)), &"tile.worldstone")
	db.free()


func test_placement_occupancy_signals_and_drops(t) -> void:
	var ctx := _setup_context()
	var db: Node = ctx["db"]
	var world: WorldState = ctx["world"]
	var service: InteractionService = ctx["service"]

	var events: Array = []
	world.world_tile_changed.connect(func(pos: Vector2i, tile_id: StringName) -> void:
		events.append([pos, tile_id])
	)

	# Missing item fails without emitting world_tile_changed.
	var no_item := service.place_tile(Vector2i(10, 10), &"tile.dirt")
	t.eq(no_item.ok, false)
	t.eq(no_item.error, "missing_item")
	t.eq(events.size(), 0)

	# Mine grass -> drops dirt_block.
	world.set_tile(Vector2i(10, 10), &"tile.grass")
	events.clear()
	var mined := service.mine_tile(Vector2i(10, 10), "pickaxe", 0)
	t.eq(mined.ok, true)
	t.eq(service.get_collected_count(&"item.dirt_block"), 1)
	t.eq(events.size(), 1)
	t.eq(events[0][0], Vector2i(10, 10))
	t.eq(events[0][1], ChunkData.AIR)

	# Cannot place unbreakable tile or over an unbreakable tile.
	var place_unbreakable := service.place_tile(Vector2i(10, 10), &"tile.worldwall")
	t.eq(place_unbreakable.ok, false)
	t.eq(place_unbreakable.error, "unbreakable")

	world.set_tile(Vector2i(11, 10), &"tile.worldwall")
	var over_unbreakable := service.place_tile(Vector2i(11, 10), &"tile.dirt")
	t.eq(over_unbreakable.ok, false)
	t.eq(over_unbreakable.error, "unbreakable_target")

	# Cannot place over solid tile or liquid cell.
	world.set_tile(Vector2i(12, 10), &"tile.stone")
	var over_solid := service.place_tile(Vector2i(12, 10), &"tile.dirt")
	t.eq(over_solid.ok, false)
	t.eq(over_solid.error, "occupied")

	world.set_liquid(Vector2i(13, 10), ChunkData.LIQUID_WATER, 4)
	var over_liquid := service.place_tile(Vector2i(13, 10), &"tile.dirt")
	t.eq(over_liquid.ok, false)
	t.eq(over_liquid.error, "occupied")
	t.eq(service.get_collected_count(&"item.dirt_block"), 1, "failed placements do not consume item")

	# Valid placement succeeds, consumes 1 item, and emits once.
	events.clear()
	var placed := service.place_tile(Vector2i(10, 10), &"tile.dirt")
	t.eq(placed.ok, true)
	t.eq(placed.tile_id, &"tile.dirt")
	t.eq(world.get_tile(Vector2i(10, 10)), &"tile.dirt")
	t.eq(service.get_collected_count(&"item.dirt_block"), 0)
	t.eq(events.size(), 1)
	t.eq(events[0][1], &"tile.dirt")

	# Placing again fails with missing_item.
	var depleted := service.place_tile(Vector2i(14, 10), &"tile.dirt")
	t.eq(depleted.ok, false)
	t.eq(depleted.error, "missing_item")

	# Unknown tile id in loaded chunk (bypassing WorldState).
	(world.chunks[Vector2i(0, 0)] as ChunkData).set_tile(20, 10, &"tile.mystery")
	var unknown_mine := service.mine_tile(Vector2i(20, 10), "pickaxe", 4)
	t.eq(unknown_mine.ok, false)
	t.eq(unknown_mine.error, "unknown_tile_id")
	var unknown_place := service.place_tile(Vector2i(14, 10), &"tile.mystery")
	t.eq(unknown_place.ok, false)
	t.eq(unknown_place.error, "unknown_tile_id")
	db.free()


func test_deterministic_probabilistic_drops(t) -> void:
	var db: Node = load("res://core/content_db.gd").new()
	db.load_all("res://data")
	var custom_def := TileDef.new()
	custom_def.id = &"tile.test_ore"
	custom_def.schema_version = 1
	custom_def.name_key = "tile.test_ore.name"
	custom_def.kind = "block"
	custom_def.solid = true
	custom_def.hardness = 1.0
	custom_def.required_tool = "pickaxe"
	custom_def.required_tier = 0
	custom_def.atlas_ref = &"tileset.placeholder"
	custom_def.drops = [{
		"item_id": &"item.stone_block",
		"min_count": 2,
		"max_count": 5,
		"chance": 0.5,
	}]

	var solids: Dictionary = db.tile_solids()
	solids[&"tile.test_ore"] = true
	var defs: Dictionary = db.tiles.duplicate()
	defs[&"tile.test_ore"] = custom_def

	var counts_a: Array[int] = []
	var counts_b: Array[int] = []
	for run_idx in 2:
		var world := WorldState.new(solids, Vector2i(32, 32))
		world.create_chunk(Vector2i(0, 0))
		var service := InteractionService.new()
		service.setup(world, defs, 777)
		for x in 16:
			world.set_tile(Vector2i(x, 5), &"tile.test_ore")
			var res := service.mine_tile(Vector2i(x, 5), "pickaxe", 0)
			t.eq(res.ok, true)
			var dropped := int(res.drops.get(&"item.stone_block", 0))
			t.check(dropped == 0 or (dropped >= 2 and dropped <= 5), "drop within bounds")
			if run_idx == 0:
				counts_a.append(dropped)
			else:
				counts_b.append(dropped)
	t.eq(counts_a, counts_b, "probabilistic drops are deterministic for fixed seed")
	db.free()
