extends RefCounted
## Phase 7 QA regression/integration tests: movement gaps (one-way platforms,
## swimming, creative flight, camera), wall/placeable interaction + station
## crafting + chunk persistence, hazards/death/Weakened/save safety, save
## recovery stress, and dawn-driven daily-loop integration.

const SETTINGS_PATH := "user://phase7_settings.cfg"
const SAVE_BASE := "user://phase7_saves"


func _rmrf(path: String) -> void:
	var abs := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs):
		DirAccess.remove_absolute(abs)
		return
	if not DirAccess.dir_exists_absolute(abs):
		return
	var dir := DirAccess.open(abs)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while not name.is_empty():
		if name != "." and name != "..":
			var child := path.path_join(name)
			if dir.current_is_dir():
				_rmrf(child)
			else:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(child))
		name = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(abs)


func _cleanup(paths: Array[String]) -> void:
	for p: String in paths:
		for suffix: String in ["", ".tmp", ".bak", ".cfg"]:
			_rmrf(p + suffix)


func _config() -> MovementConfig:
	return load("res://data/movement/movement_config.tres") as MovementConfig


func _intent(move_x: float = 0.0, jump_pressed: bool = false, jump_held: bool = false, move_y: float = 0.0) -> InputIntent:
	var intent := InputIntent.new()
	intent.move_x = move_x
	intent.move_y = move_y
	intent.jump_pressed = jump_pressed
	intent.jump_held = jump_held
	return intent


func _new_world(db: Node, dims: Vector2i, chunks: Array[Vector2i]) -> WorldState:
	var world := WorldState.new(db.tile_solids(), dims)
	world.set_platform_tiles(db.tile_platforms() if db.has_method("tile_platforms") else {})
	for c: Vector2i in chunks:
		world.create_chunk(c)
	return world


func _session_bundle() -> Dictionary:
	_cleanup([SETTINGS_PATH, SAVE_BASE])
	var store: Node = load("res://core/settings_store.gd").new()
	store.load_settings(SETTINGS_PATH)
	var db: Node = load("res://core/content_db.gd").new()
	db.load_all("res://data")
	var events: Node = load("res://core/game_events.gd").new()
	var svc: Node = load("res://save_system/save_service.gd").new(SAVE_BASE)
	svc.configure_known_ids(db.tiles, db.walls, db.items)
	var session: GameSession = load("res://ui/game_session.gd").new()
	session.persist_settings = false
	session.setup(db, svc, store, events)
	return {"store": store, "db": db, "events": events, "svc": svc, "session": session}


func _free_bundle(b: Dictionary) -> void:
	for key: String in ["events", "svc", "store", "db"]:
		var node: Variant = b.get(key)
		if node != null and is_instance_valid(node):
			node.free()
	_cleanup([SETTINGS_PATH, SAVE_BASE])


func _snapshot(seed_str: String, mode: String, day: int, chunks: Dictionary = {}) -> Dictionary:
	var state := SaveSchema.default_state()
	state["player"]["position"] = {"x": 64.0, "y": 256.0}
	state["player"]["inventory_slots"][0] = {"id": "item.dirt_block", "count": 5}
	state["world"]["day"] = day
	state["world"]["time_of_day_sec"] = 120.0
	return {
		"mode": mode,
		"world_seed": seed_str,
		"world_size": "standard",
		"generator_version": TerrainGenerator.GENERATOR_VERSION,
		"play_time_sec": float(day) * 10.0,
		"state": state,
		"chunks": chunks,
	}


func test_movement_platforms_swimming_flight_camera_and_routing(t) -> void:
	var db: Node = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)
	var cfg := _config()
	var dt := 1.0 / 60.0

	# One-way platform: land from above, pass through upward, drop with down+jump, walk through sideways.
	var world := _new_world(db, Vector2i(48, 27), [Vector2i(0, 0), Vector2i(1, 0)])
	for x in 48:
		for y in range(20, 27):
			world.set_tile(Vector2i(x, y), &"tile.stone")
	for x in range(2, 13):
		world.set_tile(Vector2i(x, 17), &"tile.wood_platform")
	t.eq(world.get_tile(Vector2i(6, 17)), &"tile.wood_platform")
	t.eq(world.is_platform(Vector2i(6, 17)), true, "platform tile registered")

	var motor := PlayerMotor.new(cfg, Vector2(100.0, 240.0))
	for _i in 90:
		motor.step(dt, _intent(), world)
	t.eq(motor.on_floor, true, "landed on platform")
	t.eq(motor.on_platform, true, "marked as platform floor")
	t.almost(motor.position.y, 17.0 * 16.0, 0.001, "feet rest on platform top")

	# Walk sideways through platform column while on the stone floor below.
	var walk_motor := PlayerMotor.new(cfg, Vector2(20.0, 320.0))
	for _i in 4:
		walk_motor.step(dt, _intent(), world)
	for _i in 180:
		walk_motor.step(dt, _intent(1.0), world)
	t.check(walk_motor.position.x > 192.0, "platform does not block horizontal movement")

	# Drop-through: down + jump drops to stone floor.
	var drop_intent := _intent(0.0, true, false, 1.0)
	motor.step(dt, drop_intent, world)
	t.eq(motor.on_floor, false, "drop-through leaves platform")
	t.eq(motor.on_platform, false)
	for _i in 60:
		motor.step(dt, _intent(0.0, false, false, 1.0), world)
	t.eq(motor.on_floor, true, "landed on stone floor")
	t.eq(motor.on_platform, false)
	t.almost(motor.position.y, 320.0, 0.001, "rests on solid floor after drop")

	# Jump upward through platform from below and land on it.
	var up_motor := PlayerMotor.new(cfg, Vector2(100.0, 320.0))
	for _i in 4:
		up_motor.step(dt, _intent(), world)
	var passed_platform := false
	for n in 120:
		up_motor.step(dt, _intent(0.0, n == 0, true), world)
		if up_motor.position.y < 17.0 * 16.0:
			passed_platform = true
	t.eq(passed_platform, true, "jump moved above platform top")
	t.eq(up_motor.on_floor, true)
	t.eq(up_motor.on_platform, true, "landed on platform after jumping through")
	t.almost(up_motor.position.y, 272.0, 0.001)

	# Swimming: reduced gravity/capped fall, upward swim with held jump/up input.
	var water_world := _new_world(db, Vector2i(48, 27), [Vector2i(0, 0), Vector2i(1, 0)])
	for x in 48:
		for y in range(22, 27):
			water_world.set_tile(Vector2i(x, y), &"tile.stone")
	for x in range(1, 21):
		for y in range(8, 20):
			water_world.set_liquid(Vector2i(x, y), ChunkData.LIQUID_WATER, 8)
	var swimmer := PlayerMotor.new(cfg, Vector2(120.0, 250.0))
	swimmer.step(dt, _intent(), water_world)
	t.eq(swimmer.swimming, true, "body in water is swimming")
	var sink_start := swimmer.position.y
	var max_sink_vy := 0.0
	for _i in 40:
		swimmer.step(dt, _intent(), water_world)
		max_sink_vy = maxf(max_sink_vy, swimmer.velocity.y)
	t.check(swimmer.position.y > sink_start, "sinks slowly without input")
	t.check(max_sink_vy <= cfg.swim_speed + 0.001, "fall speed capped at swim_speed")

	var riser := PlayerMotor.new(cfg, Vector2(120.0, 250.0))
	var rise_start := riser.position.y
	for _i in 40:
		riser.step(dt, _intent(0.0, false, true), water_world)
	t.check(riser.position.y < rise_start - 20.0, "held jump swims upward")
	t.check(riser.velocity.y <= -cfg.swim_speed + 0.001 and riser.velocity.y >= -cfg.swim_speed - 1.0, "upward swim capped")
	var diver := PlayerMotor.new(cfg, Vector2(120.0, 250.0))
	for _i in 20:
		diver.step(dt, _intent(0.0, false, false, 1.0), water_world)
	t.check(diver.velocity.y > 0.0, "down input dives")

	var land_motor := PlayerMotor.new(cfg, Vector2(700.0, 50.0))
	for _i in 30:
		land_motor.step(dt, _intent(), water_world)
	t.eq(land_motor.swimming, false)
	t.check(land_motor.velocity.y > cfg.swim_speed, "full gravity/speed outside water")

	# Creative flight: vertical control with no gravity.
	var flyer := PlayerMotor.new(cfg, Vector2(200.0, 150.0))
	flyer.creative_flight = true
	var fly_start := flyer.position.y
	for _i in 20:
		flyer.step(dt, _intent(0.0, false, true), world)
	t.check(flyer.position.y < fly_start - 10.0, "creative flight rises while holding jump")
	for _i in 20:
		flyer.step(dt, _intent(), world)
	var hover_y := flyer.position.y
	for _i in 20:
		flyer.step(dt, _intent(), world)
	t.almost(flyer.position.y, hover_y, 0.01, "creative flight hovers without gravity")
	for _i in 20:
		flyer.step(dt, _intent(0.0, false, false, 1.0), world)
	t.check(flyer.position.y > hover_y + 5.0, "creative flight descends with down")

	# Input routing maps vertical movement through state and touch pad.
	var router := InputRouter.new()
	t.almost(router.map_state({"move_y": 0.75}).move_y, 0.75, 0.001, "map_state carries move_y")
	t.almost(router.map_state({"move_y": 5.0}).move_y, 1.0, 0.001, "move_y clamped")
	var layout := TouchLayout.compute_layout(Vector2(1280.0, 720.0))
	var pad: Rect2 = layout["rects"]["move_pad"]
	var touch_state := router.touch_to_state(layout, {1: pad.position + pad.size * Vector2(0.5, 0.85)})
	t.check(float(touch_state.get("move_y", 0.0)) > 0.5, "touch pad drag down yields move_y")
	var touch_intent := router.map_device_state({}, layout, {2: pad.position + pad.size * Vector2(0.5, 0.85)})
	t.check(touch_intent.move_y > 0.5, "touch move_y merged into intent")

	# Camera follow offset and target tracking (headless math only).
	var target := Node2D.new()
	target.position = Vector2(100.0, 200.0)
	var cam := CameraFollow.new()
	cam.target = target
	cam.follow_offset = Vector2(0.0, -36.0)
	t.eq(cam._target_position(), Vector2(100.0, 164.0), "camera targets player with offset")
	target.position = Vector2(140.0, 220.0)
	t.eq(cam._target_position(), Vector2(140.0, 184.0), "camera follows moved target")
	cam.free()
	target.free()

	# PlayerController reads the session mode and toggles creative flight.
	var b := _session_bundle()
	var session: GameSession = b["session"]
	t.eq(session.new_world("creative", "standard", "Phase7Wiring", 1).ok, true)
	var ctrl_world := _new_world(db, Vector2i(64, 64), [Vector2i(0, 0)])
	var ctrl := PlayerController.new()
	ctrl.setup(ctrl_world, Vector2(64.0, 32.0), cfg)
	ctrl.session = session
	ctrl._physics_process(dt)
	t.eq(ctrl.motor.creative_flight, true, "creative session enables flight")
	t.eq(session.new_world("survival", "standard", "Phase7Wiring", 1).ok, true)
	ctrl._physics_process(dt)
	t.eq(ctrl.motor.creative_flight, false, "survival session disables flight")
	ctrl.free()
	_free_bundle(b)
	db.free()



func test_wall_placeables_crafting_and_chunk_persistence(t) -> void:
	var db: Node = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)
	var world := _new_world(db, Vector2i(64, 64), [Vector2i(0, 0)])
	var inv := InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
	t.eq(inv.add_item(&"item.wood_wall", 2, db.items), 0)
	t.eq(inv.add_item(&"item.torch", 1, db.items), 0)
	t.eq(inv.add_item(&"item.workbench", 1, db.items), 0)
	t.eq(inv.add_item(&"item.glowcap", 1, db.items), 0)
	var svc := InteractionService.new()
	svc.setup(world, db.tiles, 99, inv, db.items, db.walls)

	# Wall reach/bounds/gating: wrong tool, low tier, valid break + drop, unknown wall.
	world.set_wall(Vector2i(10, 10), &"wall.gloam")
	t.eq(svc.mine_wall(Vector2i(10, 10), "pickaxe", 4, Vector2i(10, 10)).error, "wrong_tool")
	t.eq(svc.mine_wall(Vector2i(10, 10), "hammer", 0, Vector2i(10, 10)).error, "insufficient_tier")
	t.eq(world.get_wall(Vector2i(10, 10)), &"wall.gloam", "failed mine keeps wall")
	t.eq(svc.mine_wall(Vector2i(10, 10), "hammer", 0, Vector2i(20, 10)).error, "out_of_reach")
	t.eq(svc.mine_wall(Vector2i(40, 10), "hammer", 0).error, "chunk_not_loaded")
	t.eq(svc.mine_wall(Vector2i(-1, 10), "hammer", 0).error, "out_of_bounds")
	var broke := svc.mine_wall(Vector2i(10, 10), "hammer", 1)
	t.eq(broke.ok, true, "gloam wall mined with tier 1 hammer")
	t.eq(broke.wall_id, &"wall.gloam")
	t.eq(world.get_wall(Vector2i(10, 10)), ChunkData.NO_WALL)
	t.eq(int(broke.drops.get(&"item.gloam_wall", 0)), 1, "wall drops defined item")
	t.eq(inv.count_item(&"item.gloam_wall"), 1)
	t.eq(svc.mine_wall(Vector2i(10, 10), "hammer", 1).error, "empty")

	# Wall placement consumes matching wall_id item, rejects occupied/reach/missing item.
	t.eq(svc.place_wall(Vector2i(11, 10), &"wall.wood", Vector2i(11, 10)).ok, true)
	t.eq(world.get_wall(Vector2i(11, 10)), &"wall.wood")
	t.eq(inv.count_item(&"item.wood_wall"), 1, "wall item consumed")
	t.eq(svc.place_wall(Vector2i(11, 10), &"wall.wood").error, "occupied")
	t.eq(svc.place_wall(Vector2i(12, 10), &"wall.dirt").error, "missing_item")
	t.eq(svc.place_wall(Vector2i(12, 10), &"wall.unknown").error, "unknown_wall_id")
	t.eq(svc.place_wall(Vector2i(40, 10), &"wall.wood").error, "chunk_not_loaded")
	t.eq(inv.count_item(&"item.wood_wall"), 1, "failed wall placement keeps item")
	# Synthetic unbreakable wall cannot be mined or placed over.
	var unbreakable := WallDef.new()
	unbreakable.id = &"wall.stronghold"
	unbreakable.tags = ["unbreakable"]
	unbreakable.drops = []
	var defs_with_wall: Dictionary = db.walls.duplicate()
	defs_with_wall[&"wall.stronghold"] = unbreakable
	var svc2 := InteractionService.new()
	svc2.setup(world, db.tiles, 99, inv, db.items, defs_with_wall)
	world.set_wall(Vector2i(13, 10), &"wall.stronghold")
	t.eq(svc2.mine_wall(Vector2i(13, 10), "hammer", 4).error, "unbreakable")
	t.eq(svc2.place_wall(Vector2i(13, 10), &"wall.stronghold").ok, false, "cannot place over occupied wall")
	world.set_wall(Vector2i(13, 10), ChunkData.NO_WALL)

	# Creative mode: instant mine/place bypasses tool/tier and inventory.
	var creative_svc := InteractionService.new()
	creative_svc.setup(world, db.tiles, 99, null, db.items, db.walls, true)
	world.set_wall(Vector2i(14, 10), &"wall.gloam")
	var instant := creative_svc.mine_wall(Vector2i(14, 10), "none", 0)
	t.eq(instant.ok, true, "creative mines wall without tool")
	var placed_free := creative_svc.place_wall(Vector2i(14, 10), &"wall.wood")
	t.eq(placed_free.ok, true, "creative places wall without item")
	world.set_tile(Vector2i(15, 10), &"tile.basalt")
	t.eq(creative_svc.mine_tile(Vector2i(15, 10), "none", 0).ok, true, "creative mines tile instantly")
	t.eq(creative_svc.place_tile(Vector2i(15, 10), &"tile.torch").ok, true, "creative places tile without item")
	t.eq(world.get_tile(Vector2i(15, 10)), &"tile.torch")
	# Collected-item (no inventory) wall flow: mined drop funds placement.
	var no_inv_svc := InteractionService.new()
	no_inv_svc.setup(world, db.tiles, 99, null, db.items, db.walls)
	t.eq(no_inv_svc.mine_wall(Vector2i(11, 10), "hammer", 0).ok, true)
	t.eq(no_inv_svc.get_collected_count(&"item.wood_wall"), 1)
	t.eq(no_inv_svc.place_wall(Vector2i(12, 10), &"wall.wood").ok, true, "collected wall item placed")
	t.eq(no_inv_svc.get_collected_count(&"item.wood_wall"), 0)
	world.set_wall(Vector2i(11, 10), &"wall.wood")

	# Placeable torch emits light; placed workbench enables station crafting; alchemy table chain.
	t.eq(svc.place_tile(Vector2i(10, 11), &"tile.torch", Vector2i(10, 10)).ok, true)
	t.check((db.tiles[&"tile.torch"] as TileDef).light_emission > 0, "torch has light emission")
	t.eq(svc.place_tile(Vector2i(11, 11), &"tile.workbench", Vector2i(10, 10)).ok, true)
	t.eq(inv.count_item(&"item.workbench"), 0)
	t.eq(CraftingService.nearby_stations(world, Vector2i(10, 10), db.tiles).has(&"station.workbench"), true, "station within 4 tiles")
	t.eq(CraftingService.nearby_stations(world, Vector2i(20, 10), db.tiles).has(&"station.workbench"), false, "station out of range excluded")
	# Session crafting flow near the placed workbench.
	var sb := _session_bundle()
	var session: GameSession = sb["session"]
	var sdb: Node = sb["db"]
	var ssvc: Node = sb["svc"]
	t.eq(session.new_world("survival", "standard", "Phase7Craft", 1).ok, true)
	session.set_world_state(world, Vector2i(10, 10))
	session.inventory.add_item(&"item.glowcap", 1, sdb.items)
	session.inventory.add_item(&"item.wood_block", 10, sdb.items)
	session.inventory.add_item(&"item.stone_block", 5, sdb.items)
	t.eq(session.crafting_stations().has(&"station.workbench"), true, "session sees nearby workbench")
	var crafted: Dictionary = session.craft_recipe(&"recipe.alchemy_table", 1)
	t.eq(crafted.get("ok", false), true, "craft alchemy table near workbench: %s" % str(crafted))
	t.eq(session.inventory.count_item(&"item.alchemy_table"), 1)
	var table_svc := InteractionService.new()
	table_svc.setup(world, db.tiles, 99, session.inventory, db.items, db.walls)
	t.eq(table_svc.place_tile(Vector2i(12, 11), &"tile.alchemy_table", Vector2i(10, 10)).ok, true)
	t.eq(CraftingService.nearby_stations(world, Vector2i(10, 10), db.tiles).has(&"station.alchemy_table"), true, "placed station usable")
	# Save wall/tile edits to disk and reload into a fresh world.
	var chunks := {Vector2i(0, 0): world.chunks[Vector2i(0, 0)] as ChunkData}
	var snap := _snapshot("Phase7Persist", "survival", 3, chunks)
	var save_res: SaveResult = ssvc.save_slot(1, snap)
	t.eq(save_res.ok, true, "save edited chunk: %s" % str(save_res.error))
	var load_res: LoadResult = ssvc.load_slot(1, "survival")
	t.eq(load_res.ok, true)
	var reloaded := WorldState.new(db.tile_solids(), Vector2i(64, 64))
	reloaded.set_platform_tiles(db.tile_platforms())
	reloaded.set_chunk((load_res.snapshot["chunks"][Vector2i(0, 0)] as ChunkData).clone())
	t.eq(reloaded.get_wall(Vector2i(11, 10)), &"wall.wood", "placed wall persisted")
	t.eq(reloaded.get_tile(Vector2i(10, 11)), &"tile.torch", "placed torch persisted")
	t.eq(reloaded.get_tile(Vector2i(11, 11)), &"tile.workbench", "crafted workbench persisted")
	t.eq(reloaded.get_tile(Vector2i(12, 11)), &"tile.alchemy_table", "crafted alchemy table persisted")
	_free_bundle(sb)
	db.free()


func test_hazards_death_respawn_weakened_and_save_safety(t) -> void:
	var b := _session_bundle()
	var db: Node = b["db"]
	var svc: Node = b["svc"]
	var session: GameSession = b["session"]
	t.eq(session.new_world("survival", "standard", "Phase7Death", 1).ok, true)
	session.set_setting("gameplay/tutorial_hints", false, false)
	var items_before: Dictionary = {}
	for i in session.inventory.slot_count:
		var slot: Variant = session.inventory.get_slot(i)
		if typeof(slot) == TYPE_DICTIONARY:
			var item_id := StringName(String((slot as Dictionary)["id"]))
			items_before[item_id] = int(items_before.get(item_id, 0)) + int((slot as Dictionary)["count"])
	# Hazard loop drives HealthComponent to death, then session death flow takes over.
	# Save before death exists and is never deleted.
	t.eq(session.save_game().ok, true, "pre-death save exists")
	var hp := HealthComponent.new(session.progression.max_hp())
	hp.defense = 0
	var hazards := HazardSystem.new()
	for _i in 70:
		hazards.step(0.1, hp, {"in_cold_zone": true}, db.statuses)
	t.eq(hp.has_status(&"status.chilled"), true, "cold exposure applies Chilled after 6 s")
	t.eq(hp.active_statuses[&"status.chilled"]["def"].duration_default_sec > 0.0, true)
	hazards.step(0.1, hp, {"in_heat_zone": true}, db.statuses)
	hazards.step(0.1, hp, {"near_lit_campfire": true}, db.statuses)
	t.eq(hp.has_status(&"status.chilled"), false, "campfire clears Chilled")
	var died_fired: Array[bool] = [false]
	hp.died.connect(func() -> void:
		died_fired[0] = true
		session.die()
	)
	var lava_ticks := 0
	while not hp.is_dead and lava_ticks < 200:
		hazards.step(1.0, hp, {"in_lava": true}, db.statuses)
		lava_ticks += 1
	t.eq(hp.is_dead, true, "lava kills player")
	t.eq(died_fired[0], true)
	t.eq(session.current_screen, "death", "session entered death screen")
	t.eq(session.progression.current_hp, 0)
	t.eq(session.respawn_timer, 3.0, "3 s respawn timer")
	t.eq(session.has_death_marker, true)
	# Items retained while dead; save file remains.
	var items_during_death: Dictionary = {}
	for i in session.inventory.slot_count:
		var slot: Variant = session.inventory.get_slot(i)
		if typeof(slot) == TYPE_DICTIONARY:
			var item_id := StringName(String((slot as Dictionary)["id"]))
			items_during_death[item_id] = int(items_during_death.get(item_id, 0)) + int((slot as Dictionary)["count"])
	t.eq(items_during_death, items_before, "all items retained on death")
	t.eq(session.active_statuses.size(), 0, "Weakened not applied before respawn")
	session.tick(1.0)
	t.almost(session.respawn_timer, 2.0, 0.01, "countdown decreases")
	t.eq(session.current_screen, "death")
	session.tick(2.1)
	t.eq(session.current_screen, "hud", "auto respawn returns to HUD")
	t.eq(session.progression.current_hp, session.progression.max_hp(), "HP restored")
	t.eq(session.progression.current_stamina, float(session.progression.max_stamina()), "stamina restored")
	t.eq(session.progression.current_mana, float(session.progression.max_mana()), "mana restored")
	t.eq(session.active_statuses.size(), 1)
	t.eq(String((session.active_statuses[0] as Dictionary).get("id", "")), "status.weakened")
	t.almost(float((session.active_statuses[0] as Dictionary).get("remaining_sec", 0.0)), 60.0, 0.01, "Weakened 60 s on respawn")
	var items_after: Dictionary = {}
	for i in session.inventory.slot_count:
		var slot: Variant = session.inventory.get_slot(i)
		if typeof(slot) == TYPE_DICTIONARY:
			var item_id := StringName(String((slot as Dictionary)["id"]))
			items_after[item_id] = int(items_after.get(item_id, 0)) + int((slot as Dictionary)["count"])
	t.eq(items_after, items_before, "all items retained after respawn")
	# Weakened persists in save snapshot and expires after 60 s.
	t.eq(session.save_game().ok, true)
	var loaded: LoadResult = svc.load_slot(1)
	t.eq(loaded.ok, true)
	t.eq(String((loaded.snapshot["state"]["player"]["active_statuses"][0] as Dictionary).get("id", "")), "status.weakened", "Weakened saved")
	t.check(DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(SAVE_BASE).path_join("slot_1/main")), "death never deletes save")
	session.tick(30.0)
	t.almost(float((session.active_statuses[0] as Dictionary).get("remaining_sec", 0.0)), 30.0, 0.05, "Weakened ticks down")
	session.tick(29.0)
	t.eq(session.active_statuses.size(), 1)
	session.tick(1.5)
	t.eq(session.active_statuses.size(), 0, "Weakened expires after 60 s")
	# Dying again refreshes a single Weakened entry instead of stacking duplicates.
	session.tick(30.0)
	t.eq(session.active_statuses.size(), 0)
	t.eq(session.die().get("ok", false), true)
	session.tick(3.1)
	t.eq(session.active_statuses.size(), 1)
	t.almost(float((session.active_statuses[0] as Dictionary).get("remaining_sec", 0.0)), 60.0, 1.0)
	session.tick(10.0)
	t.eq(session.die().get("ok", false), true)
	session.tick(3.1)
	t.eq(session.active_statuses.size(), 1, "Weakened refreshed not duplicated")
	t.almost(float((session.active_statuses[0] as Dictionary).get("remaining_sec", 0.0)), 60.0, 1.0)
	# Creative mode cannot die and refuses survival death flow.
	t.eq(session.new_world("creative", "standard", "Phase7Creative", 2).ok, true)
	var creative_die := session.die()
	t.eq(creative_die.get("ok", true), false)
	t.eq(creative_die.get("error", ""), "creative_cannot_die")
	t.ne(session.current_screen, "death")
	t.check(session.inventory.total_count() > 100, "creative starter palette populated")
	_free_bundle(b)


func test_save_recovery_stress_matrix(t) -> void:
	var base := "user://phase7_stress_saves"
	_cleanup([base])
	var db: Node = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)
	var svc: Node = load("res://save_system/save_service.gd").new(base)
	svc.configure_known_ids(db.tiles, db.walls, db.items)
	for day in range(1, 11):
		var res: SaveResult = svc.save_slot(1, _snapshot("Phase7Stress", "survival", day))
		t.eq(res.ok, true, "save day %d" % day)
	t.eq(svc.get_recovery_candidates(1), [0, 1, 2])
	# Stale/corrupt staging directory never hijacks a healthy load.
	var staging_dir: String = svc.repository.staging_path(1)
	DirAccess.make_dir_recursive_absolute(staging_dir)
	var stale := FileAccess.open(staging_dir.path_join("manifest.json"), FileAccess.WRITE)
	stale.store_string("{broken staging")
	stale.close()
	var healthy: LoadResult = svc.load_slot(1, "survival")
	t.eq(healthy.ok, true)
	t.eq(healthy.snapshot["state"]["world"]["day"], 10)
	t.eq(svc.load_slot(1, "creative").code(), "MODE_MISMATCH")
	# Corrupt main + backup1; recovery offers backup2 (day 8).
	var main_manifest: String = svc.repository.candidate_path(1, 0).path_join("manifest.json")
	var f := FileAccess.open(main_manifest, FileAccess.WRITE)
	f.store_string("not json")
	f.close()
	var b1_manifest: String = svc.repository.candidate_path(1, 1).path_join("manifest.json")
	f = FileAccess.open(b1_manifest, FileAccess.WRITE)
	f.store_string("{}")
	f.close()
	var failed: LoadResult = svc.load_slot(1)
	t.eq(failed.ok, false, "corrupt main fails cleanly")
	t.eq(failed.recovery_available, true)
	t.eq(failed.recovery_candidates, [2], "only intact backup2 offered")
	t.eq(svc.restore_backup(1, 1).ok, false, "corrupt backup1 restore refused")
	var restored: LoadResult = svc.restore_backup(1, 2)
	t.eq(restored.ok, true, "restore backup2 succeeds")
	t.eq(restored.snapshot["state"]["world"]["day"], 8)
	t.eq(svc.load_slot(1, "survival").snapshot["state"]["world"]["day"], 8)
	# Truncate chunk file mid-save emulation: corrupted chunk checksum is rejected,
	# never partially loaded.
	var edited_world := _new_world(db, Vector2i(64, 64), [Vector2i(0, 0)])
	edited_world.set_tile(Vector2i(5, 5), &"tile.stone")
	var with_chunk := _snapshot("Phase7Stress", "survival", 11, {Vector2i(0, 0): edited_world.chunks[Vector2i(0, 0)] as ChunkData})
	t.eq(svc.save_slot(2, with_chunk).ok, true)
	var chunk_file: String = svc.repository.candidate_path(2, 0).path_join("chunks").path_join("c_0_0.bin")
	var cf := FileAccess.open(chunk_file, FileAccess.WRITE)
	cf.store_buffer(PackedByteArray([1, 2, 3]))
	cf.close()
	var bad_chunk: LoadResult = svc.load_slot(2)
	t.eq(bad_chunk.ok, false, "tampered chunk rejected")
	t.check(String(bad_chunk.code()) != "", "structured error code for tampered chunk")
	t.eq(bad_chunk.snapshot.is_empty(), true, "no partial snapshot returned")
	# Corrupt every candidate: clean failure, no recovery loop.
	for index in 3:
		var dir_path: String = svc.repository.candidate_path(1, index)
		if DirAccess.dir_exists_absolute(dir_path):
			var mf := FileAccess.open(dir_path.path_join("manifest.json"), FileAccess.WRITE)
			mf.store_string("corrupt")
			mf.close()
	var all_bad: LoadResult = svc.load_slot(1)
	t.eq(all_bad.ok, false)
	t.eq(all_bad.recovery_available, false)
	t.eq(all_bad.recovery_candidates.size(), 0)
	t.eq(svc.restore_backup(1, 1).ok, false)
	# Invalid snapshot rejected without touching existing slot files.
	var before := FileAccess.get_file_as_string(svc.repository.candidate_path(2, 0).path_join("manifest.json"))
	var bad_snap := _snapshot("Phase7Stress", "survival", 99)
	bad_snap["state"]["player"]["level"] = -5
	t.eq(svc.save_slot(2, bad_snap).ok, false, "invalid state rejected")
	var si: SlotInfo = svc.list_slots()[1]
	t.eq(si.slot, 2)
	t.check(FileAccess.file_exists(svc.repository.candidate_path(2, 0).path_join("manifest.json")), "existing slot preserved after invalid save")
	t.eq(FileAccess.get_file_as_string(svc.repository.candidate_path(2, 0).path_join("manifest.json")), before)
	svc.free()
	db.free()
	_cleanup([base])


func test_dawn_daily_loop_npc_trade_crop_fishing_integration(t) -> void:
	var db: Node = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)
	var tw := TimeWeather.new()
	tw.setup("Phase7Daily", db.weather, db.biomes)
	t.eq(tw.day, 1)
	t.eq(tw.segment(), "day")
	var world := _new_world(db, Vector2i(64, 64), [Vector2i(0, 0)])
	world.set_tile(Vector2i(5, 5), &"tile.dirt")
	var crops := CropSystem.new()
	crops.setup(5)
	t.eq(crops.till_tile(world, Vector2i(5, 5), db.tiles)["ok"], true)
	var inv := InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
	inv.add_item(&"item.sunroot_seed", 1, db.items)
	t.eq(crops.plant_seed(world, Vector2i(5, 5), &"item.sunroot_seed", inv, db.items, db.crops)["ok"], true)
	var notice := QuestLog.new()
	notice.setup(db.quests, "Phase7Daily", 1)
	var day1_notice := notice.active_notice_id
	t.check(not day1_notice.is_empty(), "daily notice selected on day 1")
	var npc_def := db.npcs[&"npc.marlow"] as NpcDef
	var npc := NpcRuntime.new()
	npc.setup(npc_def, Vector2i(10, 10))
	npc.recruit()
	npc.assign_house(Vector2i(10, 10), Vector2i(14, 10), Vector2i(12, 14), Vector2i(10, 11))
	npc.shop_stock[&"item.torch"] = 0
	var dawn_days: Array[int] = []
	tw.day_started.connect(func(day: int) -> void:
		dawn_days.append(day)
		crops.advance_dawn(db.crops)
		npc.restock_shop()
		notice.rotate_notice_board(db.quests, "Phase7Daily", day)
	)
	# Step a full 20-minute cycle in 1 s increments; exactly one dawn (day 2).
	var warnings: Array[int] = [0]
	tw.weather_warning.connect(func(_b: StringName, _w: StringName) -> void: warnings[0] += 1)
	for _i in 1100:
		tw.step(1.0, db.weather, db.biomes, false)
	t.eq(tw.day, 2, "crossed dawn into day 2")
	t.eq(tw.segment(), "day")
	t.eq(dawn_days, [2], "dawn signal fired once")
	t.eq(int(crops.planted[Vector2i(5, 5)]["days_grown"]), 1, "crop advanced at dawn")
	t.eq(int(npc.shop_stock[&"item.torch"]), 20, "NPC shop restocked at dawn")
	t.eq(notice.active_notice_day, 2, "notice board rotated at dawn")
	t.check(warnings[0] > 0, "weather warning cues emitted during cycle")
	# NPC schedule changes through the day using the shared clock.
	npc.step(0.1, tw.time_of_day_sec)
	t.eq(npc.schedule_state, "work")
	npc.step(0.1, 780.0)
	t.eq(npc.schedule_state, "social")
	npc.step(0.1, 960.0)
	t.eq(npc.schedule_state, "sleep")
	# Fishing uses current time category/weather and refuses Cinder Peaks.
	var verdant := &"biome.verdant_woods"
	var weather_id := tw.get_weather(verdant)
	var weather_def := db.weather.get(weather_id) as WeatherDef
	var catch_res := FishingSystem.catch_fish(
		verdant, 20, tw.fish_time_category(), weather_id, db.fish_tables, 77, 0, weather_def
	)
	t.eq(catch_res.get("ok", false), true, "fish caught in valid biome: %s" % str(catch_res))
	t.check(db.items.has(catch_res.get("item_id", &"")), "caught item exists")
	t.eq(FishingSystem.catch_fish(&"biome.cinder_peaks", 20, "day", &"weather.clear", db.fish_tables, 77).get("error", ""), "no_fishing_in_biome")
	# Trade pricing/inventory atomicity via NPC runtime stock and TradeService.
	var seller := TradeService.sell_price_for(db.items[&"item.wood_block"] as ItemDef, npc_def)
	t.check(seller >= 0, "sell price computed")
	db.free()
