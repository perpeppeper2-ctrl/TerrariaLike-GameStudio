extends RefCounted


func test_inventory_stacks_and_count_conservation(t) -> void:
	var db: Node = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)
	var inv := InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
	t.eq(inv.slot_count, 40)

	# Stack limit 200 for materials, partial remainder when full.
	var rem := inv.add_item(&"item.dirt_block", 250, db.items)
	t.eq(rem, 0)
	t.eq(inv.get_slot(0)["count"], 200)
	t.eq(inv.get_slot(1)["count"], 50)
	t.eq(inv.count_item(&"item.dirt_block"), 250)

	# Stack limit 1 for tools/weapons.
	var tool_rem := inv.add_item(&"item.driftwood_pickaxe", 2, db.items)
	t.eq(tool_rem, 0)
	t.eq(inv.get_slot(2)["count"], 1)
	t.eq(inv.get_slot(3)["count"], 1)

	# Split, merge, swap, quick-move, drop preserve total counts.
	t.eq(inv.split_stack(0, 40, 10), true, "split into backpack slot 10")
	t.eq(inv.get_slot(0)["count"], 160)
	t.eq(inv.get_slot(10)["count"], 40)
	t.eq(inv.count_item(&"item.dirt_block"), 250)

	# Merge slot 1 (50) into slot 0 (160) -> caps at 200, leaves 10 in slot 1.
	t.eq(inv.move_slot(1, 0, db.items), true)
	t.eq(inv.get_slot(0)["count"], 200)
	t.eq(inv.get_slot(1)["count"], 10)
	t.eq(inv.count_item(&"item.dirt_block"), 250)

	# Quick-move from hotbar slot 1 (10) -> backpack merges into slot 10 (40 -> 50).
	t.eq(inv.quick_move(1, null, db.items), true)
	t.eq(inv.get_slot(1), null)
	t.eq(inv.get_slot(10)["count"], 50)
	t.eq(inv.count_item(&"item.dirt_block"), 250)

	# Atomic remove fails cleanly without changing counts.
	t.eq(inv.remove_item(&"item.dirt_block", 251), false)
	t.eq(inv.count_item(&"item.dirt_block"), 250)
	t.eq(inv.remove_item(&"item.dirt_block", 50), true)
	t.eq(inv.count_item(&"item.dirt_block"), 200)

	# Drop partial stack.
	var dropped := inv.drop_slot(0, 25)
	t.eq(dropped["id"], &"item.dirt_block")
	t.eq(dropped["count"], 25)
	t.eq(inv.count_item(&"item.dirt_block"), 175)

	# Full inventory returns remainder without losing existing items.
	var small := InventoryContainer.new(2)
	t.eq(small.can_add(&"item.dirt_block", 500, db.items), 100)
	t.eq(small.add_item(&"item.dirt_block", 500, db.items), 100)
	t.eq(small.total_count(), 400)
	db.free()


func test_chest_transfer_and_equipment_stats(t) -> void:
	var db: Node = load("res://core/content_db.gd").new()
	db.load_all("res://data")
	var player_inv := InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
	var chest := InventoryContainer.new(InventoryContainer.CHEST_SLOTS)

	player_inv.add_item(&"item.barkbound_helm", 1, db.items)
	player_inv.add_item(&"item.barkbound_chest", 1, db.items)
	player_inv.add_item(&"item.sunbask_mantle", 1, db.items)
	player_inv.add_item(&"item.stone_block", 30, db.items)

	# Transfer stone_block into chest and back.
	t.eq(player_inv.quick_move(3, chest, db.items), true)
	t.eq(player_inv.count_item(&"item.stone_block"), 0)
	t.eq(chest.count_item(&"item.stone_block"), 30)
	t.eq(chest.quick_move(0, player_inv, db.items), true)
	t.eq(player_inv.count_item(&"item.stone_block"), 30)
	t.eq(chest.count_item(&"item.stone_block"), 0)

	# Chest quick_move with target=null must NOT shuffle 0..9 <-> 10..19 inside a 20-slot chest.
	chest.add_item(&"item.dirt_block", 5, db.items)
	t.eq(chest.quick_move(0, null, db.items), false, "chest quick_move without target is rejected")

	var equip := EquipmentState.new()
	# Wrong slot rejected.
	t.eq(equip.equip_from_inventory(player_inv, 0, "body", db.items), false)
	t.eq(equip.equip_from_inventory(player_inv, 0, "head", db.items), true)
	t.eq(equip.equip_from_inventory(player_inv, 1, "body", db.items), true)
	t.eq(equip.equip_from_inventory(player_inv, 2, "accessory_1", db.items), true)

	var stats := equip.aggregate_stats(db.items)
	t.eq(int(stats["defense"]), 12, "4 + 8 armor defense")
	t.eq(bool(stats["cold_immune"]), true, "Sunbask Mantle cold immunity")
	t.eq(bool(stats["heat_immune"]), false)
	t.almost(float(stats["knockback_resist_pct"]), 0.1, 0.001)
	t.almost(float(stats["health_regen_per_sec"]), 0.5, 0.001)
	t.almost(float(stats["move_speed_pct"]), 0.05, 0.001)

	# Unequip back to inventory and verify save schema round-trip.
	t.eq(equip.unequip_to_inventory("head", player_inv, db.items), true)
	t.eq(player_inv.count_item(&"item.barkbound_helm"), 1)
	t.eq(equip.get_equipped("head"), &"")

	var state := SaveSchema.default_state()
	state["player"]["inventory_slots"] = player_inv.to_save_data()
	state["player"]["equipment_slots"] = equip.to_save_data()
	t.eq(SaveSchema.validate_state(state, db.items), null)

	var inv2 := InventoryContainer.new()
	var equip2 := EquipmentState.new()
	t.eq(inv2.from_save_data(state["player"]["inventory_slots"], db.items), true)
	t.eq(equip2.from_save_data(state["player"]["equipment_slots"], db.items), true)
	t.eq(inv2.count_item(&"item.barkbound_helm"), 1)
	t.eq(equip2.get_equipped("body"), &"item.barkbound_chest")
	t.eq(equip2.get_equipped("accessory_1"), &"item.sunbask_mantle")

	# Invalid equipment save data rejected.
	t.eq(equip2.from_save_data(["item.barkbound_helm"], db.items), false, "wrong slot array length rejected")
	t.eq(equip2.from_save_data(["item.barkbound_chest", null, null, null, null], db.items), false, "wrong armor slot rejected")
	db.free()
