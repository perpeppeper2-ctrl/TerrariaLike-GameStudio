extends RefCounted


func test_crafting_station_proximity_and_atomicity(t) -> void:
	var db: Node = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)

	var world := WorldState.new(db.tile_solids(), Vector2i(32, 32))
	world.create_chunk(Vector2i(0, 0))
	world.set_tile(Vector2i(12, 10), &"tile.workbench")
	world.set_tile(Vector2i(20, 10), &"tile.campfire")

	var near_origin := CraftingService.nearby_stations(world, Vector2i(10, 10), db.tiles)
	t.check(&"station.hand" in near_origin, "hand always available")
	t.check(&"station.workbench" in near_origin, "workbench within 4 tiles")
	t.eq(&"station.campfire" in near_origin, false, "campfire 10 tiles away not available")

	var inv := InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
	var crafter := CraftingService.new()
	var crafted_events: Array = []
	crafter.item_crafted.connect(func(rid: StringName, cnt: int) -> void:
		crafted_events.append([rid, cnt])
	)

	# Missing ingredients fails atomically.
	inv.add_item(&"item.wood_block", 3, db.items)
	var chk := crafter.check(&"recipe.workbench", db.recipes, inv, [&"station.hand"], {}, db.items)
	t.eq(chk.ok, false)
	t.eq(chk.error, "missing_ingredients")
	t.eq(inv.count_item(&"item.wood_block"), 3)

	# Hand craft workbench succeeds.
	inv.add_item(&"item.wood_block", 1, db.items)
	var res := crafter.craft(&"recipe.workbench", db.recipes, inv, [&"station.hand"], {}, db.items)
	t.eq(res.ok, true)
	t.eq(inv.count_item(&"item.wood_block"), 0)
	t.eq(inv.count_item(&"item.workbench"), 1)
	t.eq(crafted_events.size(), 1)
	t.eq(crafted_events[0], [&"recipe.workbench", 1])

	# Missing station rejected without consuming ingredients.
	inv.add_item(&"item.wood_block", 4, db.items)
	inv.add_item(&"item.stone_block", 2, db.items)
	var no_bench := crafter.craft(&"recipe.barkbound_sword", db.recipes, inv, [&"station.hand"], {}, db.items)
	t.eq(no_bench.ok, false)
	t.eq(no_bench.error, "missing_station")
	t.eq(inv.count_item(&"item.wood_block"), 4)
	t.eq(inv.count_item(&"item.stone_block"), 2)

	# Output-full check: fill all slots so adding a 2nd distinct output has no room.
	var tiny := InventoryContainer.new(2)
	tiny.add_item(&"item.wood_block", 5, db.items)  # consumes 4 -> leaves 1 wood_block in slot 0!
	tiny.add_item(&"item.stone_block", 10, db.items)  # slot 1 occupied with 10 stone -> 8 left after craft!
	# Neither input slot clears, so output sword (max_stack 1) cannot fit -> atomic fail!
	var full_res := crafter.craft(&"recipe.barkbound_sword", db.recipes, tiny, [&"station.workbench"], {}, db.items)
	t.eq(full_res.ok, false)
	t.eq(full_res.error, "inventory_full")
	t.eq(tiny.count_item(&"item.wood_block"), 5, "inputs untouched when output cannot fit")
	t.eq(tiny.count_item(&"item.stone_block"), 10)

	# When inputs are exact (4 wood, 2 stone), slots clear and sword fits.
	var exact := InventoryContainer.new(2)
	exact.add_item(&"item.wood_block", 4, db.items)
	exact.add_item(&"item.stone_block", 2, db.items)
	var ok_sword := crafter.craft(&"recipe.barkbound_sword", db.recipes, exact, near_origin, {}, db.items)
	t.eq(ok_sword.ok, true)
	t.eq(exact.count_item(&"item.barkbound_sword"), 1)
	t.eq(exact.count_item(&"item.wood_block"), 0)

	# Progression flag gating.
	var gated := RecipeDef.new()
	gated.id = &"recipe.gated"
	gated.station_id = &"station.hand"
	gated.inputs = [{"item_id": &"item.wood_block", "count": 1}]
	gated.outputs = [{"item_id": &"item.stone_block", "count": 1}]
	gated.requires_flag = &"flag.boss.grovetusk_defeated"
	var custom_recipes := {&"recipe.gated": gated}
	var flag_fail := crafter.craft(&"recipe.gated", custom_recipes, exact, [&"station.hand"], {}, db.items)
	t.eq(flag_fail.ok, false)
	t.eq(flag_fail.error, "missing_flag")

	# Duplicate input IDs passed directly to CraftingService must sum atomically.
	var dup := RecipeDef.new()
	dup.id = &"recipe.dup"
	dup.station_id = &"station.hand"
	dup.inputs = [{"item_id": &"item.dirt_block", "count": 2}, {"item_id": &"item.dirt_block", "count": 2}]
	dup.outputs = [{"item_id": &"item.stone_block", "count": 1}]
	var dup_inv := InventoryContainer.new(4)
	dup_inv.add_item(&"item.dirt_block", 3, db.items)
	var dup_res := crafter.craft(&"recipe.dup", {&"recipe.dup": dup}, dup_inv, [&"station.hand"], {}, db.items)
	t.eq(dup_res.ok, false)
	t.eq(dup_res.error, "missing_ingredients")
	t.eq(dup_inv.count_item(&"item.dirt_block"), 3, "no partial consume on summed duplicate inputs")
	db.free()
