extends RefCounted


func test_progression_level_cap_skills_and_campfire_respec(t) -> void:
	var db: Node = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)

	var prog := PlayerProgression.new()
	t.eq(prog.level, 1)
	t.eq(prog.max_hp(), 100)
	t.eq(prog.max_stamina(), 100)
	t.eq(prog.max_mana(), 50)
	t.eq(PlayerProgression.xp_to_next(1), 100)
	t.eq(PlayerProgression.xp_to_next(2), 150)

	# Damage player first to verify level-up refills vitals.
	prog.current_hp = 20
	prog.current_stamina = 10.0
	prog.current_mana = 5.0
	var gained := prog.add_xp(250)  # 100 (lv1->2) + 150 (lv2->3)
	t.eq(gained, 2)
	t.eq(prog.level, 3)
	t.eq(prog.skill_points, 2)
	t.eq(prog.max_hp(), 110)
	t.eq(prog.current_hp, 110)
	t.almost(prog.current_stamina, 104.0, 0.001)
	t.almost(prog.current_mana, 54.0, 0.001)

	# Creative mode grants no XP.
	t.eq(prog.add_xp(1000, true), 0)
	t.eq(prog.level, 3)

	# Prerequisite check: cannot allocate tier 2 without tier 1.
	var no_prereq := prog.allocate_skill(&"skill.vanguard_shield_bash", db.skills)
	t.eq(no_prereq["ok"], false)
	t.eq(no_prereq["error"], "prerequisite_not_met")

	t.eq(prog.allocate_skill(&"skill.vanguard_iron_hide", db.skills)["ok"], true)
	t.eq(prog.allocate_skill(&"skill.vanguard_shield_bash", db.skills)["ok"], true)
	t.eq(prog.skill_points, 0)

	var bonuses := prog.aggregate_skill_bonuses(db.skills)
	t.eq(int(bonuses["defense_bonus"]), 2)
	t.eq(int(bonuses["max_hp_bonus"]), 10)
	t.almost(float(bonuses["melee_damage_pct"]), 0.08, 0.001)

	# Respec requires lit campfire within 4 tiles AND 100 Lumen, atomically.
	var world := WorldState.new(db.tile_solids(), Vector2i(32, 32))
	world.create_chunk(Vector2i(0, 0))
	prog.lumen = 150
	var no_fire := prog.respec(world, Vector2i(10, 10), db.tiles)
	t.eq(no_fire["ok"], false)
	t.eq(no_fire["error"], "missing_campfire")
	t.eq(prog.lumen, 150)

	world.set_tile(Vector2i(13, 10), &"tile.campfire")
	prog.lumen = 99
	var poor := prog.respec(world, Vector2i(10, 10), db.tiles)
	t.eq(poor["ok"], false)
	t.eq(poor["error"], "insufficient_lumen")
	t.eq(prog.lumen, 99)
	t.eq(prog.spent_skill_points(), 2)

	prog.lumen = 150
	var ok_respec := prog.respec(world, Vector2i(10, 10), db.tiles)
	t.eq(ok_respec["ok"], true)
	t.eq(int(ok_respec["refunded"]), 2)
	t.eq(prog.lumen, 50)
	t.eq(prog.skill_points, 2)
	t.eq(prog.spent_skill_points(), 0)

	# Max rank limit and 0-allocated-skills respec rejection.
	prog.skill_points = 5
	t.eq(prog.allocate_skill(&"skill.vanguard_iron_hide", db.skills)["ok"], true)
	t.eq(prog.allocate_skill(&"skill.vanguard_iron_hide", db.skills)["ok"], true)
	t.eq(prog.allocate_skill(&"skill.vanguard_iron_hide", db.skills)["ok"], true)
	var max_res := prog.allocate_skill(&"skill.vanguard_iron_hide", db.skills)
	t.eq(max_res["ok"], false)
	t.eq(max_res["error"], "max_rank_reached")

	# Level 30 totals match GDD §4.1 (245 HP, 158 stamina, 108 mana, 29 skill points).
	var max_prog := PlayerProgression.new()
	max_prog.lumen = 200
	var empty_respec := max_prog.respec(world, Vector2i(10, 10), db.tiles)
	t.eq(empty_respec["ok"], false)
	t.eq(empty_respec["error"], "no_allocated_skills")
	max_prog.add_xp(1000000)
	t.eq(max_prog.level, 30)
	t.eq(max_prog.max_hp(), 245)
	t.eq(max_prog.max_stamina(), 158)
	t.eq(max_prog.max_mana(), 108)
	t.eq(max_prog.spent_skill_points() + max_prog.skill_points, 29)
	db.free()


func test_end_to_end_gather_craft_equip_fight_loot_save(t) -> void:
	var db: Node = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)

	var world := WorldState.new(db.tile_solids(), Vector2i(64, 64))
	world.create_chunk(Vector2i(0, 0))
	for x in range(4, 8):
		world.set_tile(Vector2i(x, 10), &"tile.wood")
	for x in range(8, 10):
		world.set_tile(Vector2i(x, 10), &"tile.stone")

	var inv := InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
	var equip := EquipmentState.new()
	var prog := PlayerProgression.new()
	var player_hp := HealthComponent.new(prog.max_hp(), HealthComponent.PLAYER_IFRAME_SEC)
	var interact := InteractionService.new()
	interact.setup(world, db.tiles, 55, inv, db.items)

	# 1. Gather wood & stone into InventoryContainer.
	for x in range(4, 8):
		t.eq(interact.mine_tile(Vector2i(x, 10), "axe", 0).ok, true)
	for x in range(8, 10):
		t.eq(interact.mine_tile(Vector2i(x, 10), "pickaxe", 0).ok, true)
	t.eq(inv.count_item(&"item.wood_block"), 4)
	t.eq(inv.count_item(&"item.stone_block"), 2)

	# 2. Craft Workbench at hand, place it, mine more wood, craft Barkbound Sword & Helm.
	var crafter := CraftingService.new()
	t.eq(crafter.craft(&"recipe.workbench", db.recipes, inv, [&"station.hand"], prog.progression_flags, db.items).ok, true)
	t.eq(interact.place_tile(Vector2i(5, 10), &"tile.workbench").ok, true)

	for x in range(12, 29):
		world.set_tile(Vector2i(x, 10), &"tile.wood")
		t.eq(interact.mine_tile(Vector2i(x, 10), "axe", 0).ok, true)
	for x in range(29, 31):
		world.set_tile(Vector2i(x, 10), &"tile.stone")
		t.eq(interact.mine_tile(Vector2i(x, 10), "pickaxe", 0).ok, true)

	var stations := CraftingService.nearby_stations(world, Vector2i(6, 10), db.tiles)
	t.eq(crafter.craft(&"recipe.barkbound_sword", db.recipes, inv, stations, prog.progression_flags, db.items).ok, true)
	t.eq(crafter.craft(&"recipe.barkbound_helm", db.recipes, inv, stations, prog.progression_flags, db.items).ok, true)
	t.eq(crafter.craft(&"recipe.barkbound_chest", db.recipes, inv, stations, prog.progression_flags, db.items).ok, true)

	# 3. Equip Barkbound Helm (4) + Barkbound Chest (8) -> total defense 12.
	var helm_slot := -1
	var chest_slot := -1
	for i in inv.slot_count:
		var st: Variant = inv.get_slot(i)
		if typeof(st) == TYPE_DICTIONARY:
			var sid := StringName((st as Dictionary)["id"])
			if sid == &"item.barkbound_helm":
				helm_slot = i
			elif sid == &"item.barkbound_chest":
				chest_slot = i
	t.check(helm_slot >= 0, "barkbound helm in inventory")
	t.check(chest_slot >= 0, "barkbound chest in inventory")
	t.eq(equip.equip_from_inventory(inv, helm_slot, "head", db.items), true)
	t.eq(equip.equip_from_inventory(inv, chest_slot, "body", db.items), true)
	player_hp.defense = int(equip.aggregate_stats(db.items)["defense"])
	t.eq(player_hp.defense, 12)

	# 4. Fight Mossling: enemy winds up and hits player (defense reduces 8 -> 7), player hits back twice with sword (14 dmg).
	var enemy_def: EnemyDef = db.enemies[&"enemy.mossling"]
	var enemy := EnemyRuntime.new(enemy_def, Vector2(10.0, 0.0), 909)
	var loot_received: Array[Dictionary] = []
	var xp_gained := [0]
	enemy.died.connect(func(_eid: StringName, xp: int, drops: Array[Dictionary]) -> void:
		xp_gained[0] = xp
		loot_received.append_array(drops)
	)

	var hit_from_enemy: DamageRequest = null
	for _tick in 40:
		var req := enemy.step(1.0 / 60.0, Vector2.ZERO, true)
		if req != null:
			hit_from_enemy = req
			break
	t.check(hit_from_enemy != null, "enemy completed windup and attacked")
	var player_hit := player_hp.apply_damage(hit_from_enemy, db.statuses)
	t.eq(player_hit.applied, true)
	t.check(player_hit.final_damage < hit_from_enemy.base_damage, "equipped armor reduced enemy damage")

	var sword_def: ItemDef = db.get_item(&"item.barkbound_sword")
	var sword_dmg := int(sword_def.weapon_data["damage"])
	var swing := DamageRequest.new(&"player", enemy_def.id, sword_dmg, "physical", 120.0)
	var prev_x := enemy.position.x
	t.eq(enemy.take_hit(swing, db.loot_tables, db.statuses, 0.0).applied, true)
	# Enemy 0.2 s hit cooldown blocks immediate follow-up hit.
	t.eq(enemy.take_hit(swing, db.loot_tables, db.statuses, 0.0).applied, false, "enemy 0.2s hit cooldown blocks rapid hit")
	# Wait 0.25 s past enemy 0.2 s hit cooldown (knockback pushes enemy away from attacker at x=0 -> +x), then finish it.
	enemy.step(0.25, Vector2.ZERO, true)
	t.check(enemy.position.x > prev_x, "knockback pushes enemy away from attacker")
	var kill_hit := enemy.take_hit(swing, db.loot_tables, db.statuses, 0.0)
	t.eq(kill_hit.killed, true)
	t.eq(enemy.is_dead(), true)
	t.eq(xp_gained[0], 14, "tier 1 enemy xp = 8 + 6*1")
	t.check(loot_received.size() >= 1, "mossling dropped loot")

	# Enemy killed by DoT still emits died with XP and loot.
	var dot_enemy := EnemyRuntime.new(enemy_def, Vector2(40.0, 0.0), 77)
	dot_enemy.health.current_hp = 2
	var dot_xp := [0]
	var dot_loot: Array[Dictionary] = []
	dot_enemy.died.connect(func(_eid: StringName, xp: int, drops: Array[Dictionary]) -> void:
		dot_xp[0] = xp
		dot_loot.append_array(drops)
	)
	dot_enemy.health.apply_status(db.statuses[&"status.chilled"])
	dot_enemy.step(1.0, Vector2(100.0, 0.0), true, db.loot_tables)
	t.eq(dot_enemy.is_dead(), true)
	t.eq(dot_xp[0], 14, "DoT kill grants enemy XP")
	t.check(dot_loot.size() >= 1, "DoT kill drops loot")

	# LootTableDef determinism & bounds check.
	var lt: LootTableDef = db.loot_tables[&"loot.mossling"]
	t.eq(lt.roll_loot(999), lt.roll_loot(999), "loot table rolls deterministically")

	# 5. Collect loot & XP, verify SaveSchema validation on final state.
	for drop: Dictionary in loot_received:
		t.eq(inv.add_item(StringName(drop["item_id"]), int(drop["count"]), db.items), 0)
	t.check(inv.count_item(&"item.moss_fiber") >= 1, "loot stored in inventory")
	prog.add_xp(xp_gained[0] + 100)
	t.eq(prog.level, 2)
	t.eq(prog.skill_points, 1)
	t.eq(prog.allocate_skill(&"skill.vanguard_iron_hide", db.skills)["ok"], true)

	var state := SaveSchema.default_state()
	var pdata := prog.to_save_data()
	for k: String in pdata:
		state["player"][k] = pdata[k]
	state["player"]["inventory_slots"] = inv.to_save_data()
	state["player"]["equipment_slots"] = equip.to_save_data()
	t.eq(SaveSchema.validate_state(state, db.items), null)
	db.free()
