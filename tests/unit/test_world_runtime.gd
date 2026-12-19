extends RefCounted
## Tests live WorldRuntime wired to GameSession:
## - Deterministic generated world startup and safe spawn grounding
## - Real tile mining (drops into inventory) and block placement (consumes inventory)
## - Chunk edit persistence across GameSession.save_game() / load_game()
## - Dirty chunk unload/reload overrides, wall placement/mining, aim reach parity
## - Clean teardown on clear_world() / open_main_menu()
## - Input device filtering (emulated mouse from touch ignored) and touch pointer index tracking
## - TestMap world_loaded/world_closed lifecycle wiring without a live scene tree

const SETTINGS_PATH := "user://world_runtime_test_settings.cfg"
const SAVE_BASE := "user://world_runtime_test_saves"


class _FakeHud:
	extends CanvasLayer
	var last_touch_layout: Dictionary = {}


func _cleanup() -> void:
	for suffix: String in ["", ".tmp", ".bak", ".cfg"]:
		var abs_s := ProjectSettings.globalize_path(SETTINGS_PATH + suffix)
		if FileAccess.file_exists(abs_s):
			DirAccess.remove_absolute(abs_s)
	_rmrf(SAVE_BASE)


func _rmrf(path: String) -> void:
	var abs_p := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_p):
		DirAccess.remove_absolute(abs_p)
		return
	if not DirAccess.dir_exists_absolute(abs_p):
		return
	var dir := DirAccess.open(abs_p)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while not entry.is_empty():
		if entry != "." and entry != "..":
			var child := path.path_join(entry)
			if dir.current_is_dir():
				_rmrf(child)
			else:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(child))
		entry = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(abs_p)


func _make_bundle() -> Dictionary:
	_cleanup()
	var db: Node = load("res://core/content_db.gd").new()
	db.load_all("res://data")
	var store: Node = load("res://core/settings_store.gd").new()
	store.load_settings(SETTINGS_PATH)
	var events: Node = load("res://core/game_events.gd").new()
	var svc: Node = load("res://save_system/save_service.gd").new(SAVE_BASE)
	svc.configure_known_ids(db.tiles, db.walls, db.items)
	var session: GameSession = load("res://ui/game_session.gd").new()
	session.persist_settings = false
	session.setup(db, svc, store, events)
	session.set_setting("gameplay/tutorial_hints", false, false)
	var runtime := WorldRuntime.new()
	return {"db": db, "store": store, "events": events, "svc": svc, "session": session, "runtime": runtime}


func _find_hotbar_slot(session: GameSession, item_id: StringName) -> int:
	for i in InventoryContainer.HOTBAR_SLOTS:
		var slot: Variant = session.inventory.get_slot(i)
		if typeof(slot) == TYPE_DICTIONARY and StringName((slot as Dictionary).get("id", "")) == item_id:
			return i
	return -1


func _tile_center(tile: Vector2i) -> Vector2:
	return Vector2((float(tile.x) + 0.5) * float(ChunkData.TILE_PX), (float(tile.y) + 0.5) * float(ChunkData.TILE_PX))


func _touch(index: int, pos: Vector2, pressed: bool) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = pos
	ev.pressed = pressed
	return ev


func _wait_use(rt: WorldRuntime, session: GameSession) -> void:
	rt.step(WorldRuntime.USE_INTERVAL_SEC, session.player_position, session)


func _free_bundle(b: Dictionary) -> void:
	var rt: WorldRuntime = b["runtime"]
	if rt != null:
		rt.clear_world()
		rt.free()
	for key: String in ["svc", "events", "store", "db"]:
		var n: Node = b[key]
		if n != null:
			n.free()
	_cleanup()


func test_start_mine_place_and_save_reload_chunks(t: Variant) -> void:
	var b := _make_bundle()
	var session: GameSession = b["session"]
	var rt: WorldRuntime = b["runtime"]

	var started := session.new_world("survival", "standard", "PlayableSeed1", 1)
	t.check(bool(started.get("ok", false)), "new_world ok")
	t.eq(rt.start_world(session, session.pending_loaded_chunks, null), true, "runtime starts")
	t.check(rt.active, "runtime active")
	t.check(rt.renderers.size() > 0, "chunk renderers created")
	t.check(session.world != null, "session.world assigned")

	var stand_tile := rt.world_px_to_tile(session.player_position + Vector2(0.0, -4.0))
	var floor_tile := rt.world_px_to_tile(session.player_position + Vector2(0.0, 4.0))
	t.eq(rt.world.is_loaded(stand_tile), true, "spawn stand tile loaded")
	t.eq(rt.world.is_solid(stand_tile), false, "player not spawned inside solid block")
	t.eq(rt.world.is_solid(floor_tile), true, "player stands on solid ground")

	# Place a wood block beside the player using hotbar slot containing item.wood_block.
	var wood_slot := -1
	for i in InventoryContainer.HOTBAR_SLOTS:
		var slot: Dictionary = session.inventory.get_slot(i)
		if String(slot.get("id", "")) == "item.wood_block":
			wood_slot = i
			break
	t.check(wood_slot >= 0, "starter kit has wood_block in hotbar")
	session.select_hotbar(wood_slot)
	var wood_before := session.inventory.count_item(&"item.wood_block")
	var build_tile := stand_tile + Vector2i(1, 0)
	rt.world.set_tile(build_tile, ChunkData.AIR)
	var placed := rt.interact_at_tile(build_tile, session, session.player_position)
	t.eq(placed.ok, true, "place wood block ok")
	t.eq(rt.world.get_tile(build_tile), &"tile.wood", "wood tile written to world")
	t.eq(session.inventory.count_item(&"item.wood_block"), wood_before - 1, "wood_block consumed")
	var blocked := rt.interact_at_tile(build_tile, session, session.player_position)
	t.eq(blocked.ok, false, "immediate reuse rejected by cooldown")
	t.eq(blocked.error, "cooldown", "cooldown error reported")
	_wait_use(rt, session)

	# Mine the placed wood block with the driftwood axe.
	var axe_slot := -1
	for i in InventoryContainer.HOTBAR_SLOTS:
		var slot: Dictionary = session.inventory.get_slot(i)
		if String(slot.get("id", "")) == "item.driftwood_axe":
			axe_slot = i
			break
	t.check(axe_slot >= 0, "starter kit has driftwood_axe in hotbar")
	session.select_hotbar(axe_slot)
	var mined := rt.interact_at_tile(build_tile, session, session.player_position)
	t.eq(mined.ok, true, "mine wood block ok")
	t.eq(rt.world.get_tile(build_tile), ChunkData.AIR, "mined tile becomes air")
	t.eq(session.inventory.count_item(&"item.wood_block"), wood_before, "drop returned to inventory")
	_wait_use(rt, session)

	# Place a distinctive marker block, save, reload, and verify chunk edit persists.
	session.select_hotbar(wood_slot)
	var marker_tile := stand_tile + Vector2i(2, 0)
	rt.world.set_tile(marker_tile, ChunkData.AIR)
	var mark_res := rt.interact_at_tile(marker_tile, session, session.player_position)
	t.eq(mark_res.ok, true, "marker placed")
	session.tick(2.0)
	var saved_position := session.player_position
	session.play_time_sec = 0.0  # loaded flag must not depend on play_time > 0
	var snap_check := session.build_snapshot()
	t.check((snap_check["chunks"] as Dictionary).size() > 0, "snapshot carries dirty chunks")
	var saved := session.save_game()
	t.eq(bool(saved.get("ok", false)), true, "save_game ok")
	var marker_chunk: ChunkData = rt.world.chunks[rt.world.chunk_coord_of(marker_tile)] as ChunkData
	t.eq(marker_chunk.is_dirty(), false, "save clears dirty flag on persisted chunk")

	# Tear down and reload into a fresh WorldRuntime.
	rt.clear_world()
	t.eq(rt.active, false, "clear_world deactivates runtime")
	t.eq(rt.renderers.size(), 0, "clear_world drops renderer map")
	t.eq(rt.get_child_count(), 1, "clear_world frees chunk renderers leaving only highlight")
	t.eq(session.world, null, "clear_world clears session.world")
	t.eq(session.world_runtime, null, "clear_world clears session.world_runtime")
	session.open_main_menu()
	t.eq(session.in_world, false, "open_main_menu leaves world")
	var loaded := session.load_game(1)
	t.eq(bool(loaded.get("ok", false)), true, "load_game ok")
	t.eq(session.loaded_from_save, true, "loaded_from_save set by load_game")
	t.eq(session.player_tile, GameSession.tile_for_player_position(session.player_position), "loaded player tile matches runtime body tile")
	t.check(session.pending_loaded_chunks.size() > 0, "pending_loaded_chunks populated")
	t.eq(rt.start_world(session, session.pending_loaded_chunks, null), true, "runtime restarts on load")
	t.almost(session.player_position.x, saved_position.x, 0.01, "saved x kept when play_time is 0")
	t.almost(session.player_position.y, saved_position.y, 0.01, "saved y kept when play_time is 0")
	t.eq(rt.world.get_tile(marker_tile), &"tile.wood", "marker block persisted across reload")
	rt.clear_world()
	_free_bundle(b)


func test_wall_aim_reach_and_unload_reload_override(t: Variant) -> void:
	var b := _make_bundle()
	var db: Node = b["db"]
	var session: GameSession = b["session"]
	var rt: WorldRuntime = b["runtime"]
	t.eq(bool(session.new_world("survival", "standard", "PlayableSeed2", 1).get("ok", false)), true, "new_world ok")
	t.eq(rt.start_world(session, session.pending_loaded_chunks, null), true, "runtime starts")

	var stand_tile := rt.world_px_to_tile(session.player_position)
	var origin_px := session.player_position
	var origin_tile := rt.world_px_to_tile(origin_px + Vector2(0.0, -float(ChunkData.TILE_PX) * 0.5))

	# Aim reach uses the same Chebyshev rule as InteractionService.
	var diag_in := origin_tile + Vector2i(4, 4)
	rt.set_aim_world_pos(_tile_center(diag_in), origin_px)
	t.eq(rt.target_tile, diag_in, "diagonal aim tile resolved")
	t.eq(rt.target_in_reach, true, "diagonal at Chebyshev 4 is in reach")
	t.eq(rt.target_in_reach, InteractionService._within_reach(origin_tile, diag_in), "aim reach matches interaction reach")
	var far_aim := origin_tile + Vector2i(5, 0)
	rt.set_aim_world_pos(_tile_center(far_aim), origin_px)
	t.eq(rt.target_in_reach, false, "Chebyshev 5 is out of reach")

	# Wall item placement and hammer mining through runtime.
	t.eq(session.inventory.add_item(&"item.wood_wall", 2, db.items), 0, "wall item added")
	t.eq(session.inventory.add_item(&"item.driftwood_hammer", 1, db.items), 0, "hammer added")
	var wall_tile := stand_tile + Vector2i(1, 0)
	rt.world.set_tile(wall_tile, ChunkData.AIR)
	rt.world.set_wall(wall_tile, ChunkData.NO_WALL)
	var wall_slot := _find_hotbar_slot(session, &"item.wood_wall")
	var hammer_slot := _find_hotbar_slot(session, &"item.driftwood_hammer")
	t.check(wall_slot >= 0 and hammer_slot >= 0, "wall and hammer in hotbar")
	session.select_hotbar(wall_slot)
	var walls_before := session.inventory.count_item(&"item.wood_wall")
	var wall_placed := rt.interact_at_tile(wall_tile, session, session.player_position)
	t.eq(wall_placed.ok, true, "place wall ok")
	t.eq(rt.world.get_wall(wall_tile), &"wall.wood", "wall written to world")
	t.eq(session.inventory.count_item(&"item.wood_wall"), walls_before - 1, "wall item consumed")
	_wait_use(rt, session)
	session.select_hotbar(hammer_slot)
	var wall_mined := rt.interact_at_tile(wall_tile, session, session.player_position)
	t.eq(wall_mined.ok, true, "mine wall ok")
	t.eq(rt.world.get_wall(wall_tile), ChunkData.NO_WALL, "mined wall cleared")
	t.eq(session.inventory.count_item(&"item.wood_wall"), walls_before, "mined wall drop returned")
	_wait_use(rt, session)

	# Edit a chunk, move far enough to unload it, verify persisted override survives.
	var wood_slot := _find_hotbar_slot(session, &"item.wood_block")
	session.select_hotbar(wood_slot)
	var marker_tile := stand_tile + Vector2i(-1, 0)
	rt.world.set_tile(marker_tile, ChunkData.AIR)
	t.eq(rt.interact_at_tile(marker_tile, session, session.player_position).ok, true, "marker placed")
	var c0 := rt.world.chunk_coord_of(marker_tile)
	var home_px := session.player_position
	var far_px := Vector2((float(marker_tile.x) + 0.5 + float(ChunkData.CHUNK_SIZE) * 8.0) * float(ChunkData.TILE_PX), home_px.y)
	for i in 45:
		rt.step(1.0 / 60.0, far_px, session)
	t.eq(rt.world.has_chunk(c0), false, "far travel unloads edited chunk")
	t.eq(rt.renderers.has(c0), false, "unloaded chunk renderer removed")
	t.eq(rt.collect_persisted_chunks().has(c0), true, "unloaded dirty chunk stays persisted")
	t.eq(session.player_position, far_px, "step updates session player position")
	for i in 45:
		rt.step(1.0 / 60.0, home_px, session)
	t.eq(rt.world.has_chunk(c0), true, "returning reloads edited chunk")
	t.eq(rt.world.get_tile(marker_tile), &"tile.wood", "unloaded dirty edit restored on reload")
	t.eq(rt.renderers.has(c0), true, "reloaded chunk gets renderer")
	t.eq(rt.renderers.size(), rt.world.chunks.size(), "renderers mirror loaded chunks")
	rt.clear_world()
	t.eq(session.world, null, "teardown clears session.world")
	_free_bundle(b)



func test_input_emulation_filter_and_active_menu_cleanup(t: Variant) -> void:
	# App: emulated mouse events synthesized from touch must not flip the input device.
	var app: Variant = load("res://core/app.gd").new()
	var device_events: Array[String] = []
	app.input_device_changed.connect(func(dev: String) -> void:
		device_events.append(dev)
	)
	var em_mouse := InputEventMouseButton.new()
	em_mouse.device = InputEvent.DEVICE_ID_EMULATION
	em_mouse.button_index = MOUSE_BUTTON_LEFT
	em_mouse.pressed = true
	em_mouse.position = Vector2(100.0, 100.0)
	var em_motion := InputEventMouseMotion.new()
	em_motion.device = InputEvent.DEVICE_ID_EMULATION
	app._input(_touch(0, Vector2(100.0, 100.0), true))
	t.eq(app.current_device(), app.INPUT_DEVICE_TOUCH, "touch selects touch device")
	app._input(em_mouse)
	app._input(em_motion)
	t.eq(app.current_device(), app.INPUT_DEVICE_TOUCH, "emulated mouse keeps touch device")
	t.eq(device_events, [app.INPUT_DEVICE_TOUCH], "emulated mouse emits no device switch")
	app._input(_touch(0, Vector2(100.0, 100.0), false))
	t.eq(device_events.size(), 1, "touch release keeps touch device")
	var real_mouse := InputEventMouseButton.new()
	real_mouse.device = 0
	real_mouse.button_index = MOUSE_BUTTON_LEFT
	real_mouse.pressed = true
	app._input(real_mouse)
	t.eq(app.current_device(), app.INPUT_DEVICE_KEYBOARD, "physical mouse selects keyboard/mouse")
	app._input(_touch(1, Vector2(120.0, 120.0), true))
	t.eq(app.current_device(), app.INPUT_DEVICE_TOUCH, "touch after mouse selects touch")
	t.eq(device_events, [app.INPUT_DEVICE_TOUCH, app.INPUT_DEVICE_KEYBOARD, app.INPUT_DEVICE_TOUCH], "only real sources switch device")
	app.free()

	# TestMap: touch aims respect TouchLayout and track the originating finger index.
	var b := _make_bundle()
	var session: GameSession = b["session"]
	var rt: WorldRuntime = b["runtime"]
	t.eq(bool(session.new_world("survival", "standard", "InputSeed1", 1).get("ok", false)), true, "new_world ok")
	t.eq(rt.start_world(session, session.pending_loaded_chunks, null), true, "runtime starts")
	var map: Variant = load("res://world/test_map.gd").new()
	var player := PlayerController.new()
	player.setup(rt.world, session.player_position, load("res://data/movement/movement_config.tres") as MovementConfig)
	map.session = session
	map.world_runtime = rt
	map.player = player
	var hud := _FakeHud.new()
	var layout := TouchLayout.compute_layout(Vector2(1280.0, 720.0))
	hud.last_touch_layout = layout
	map.ui = hud
	var jump_center: Vector2 = (layout["rects"]["jump"] as Rect2).get_center()
	var free_point := Vector2(640.0, 360.0)
	var drag_point := Vector2(480.0, 300.0)
	t.eq(TouchLayout.hit_test(layout, jump_center), "jump", "jump button hit rect")
	t.eq(TouchLayout.hit_test(layout, free_point), "", "world point free of touch controls")

	map._unhandled_input(_touch(0, jump_center, true))
	t.eq(map._world_pointer_active, false, "HUD touch does not start world aim")
	t.eq(map._has_world_aim, false, "HUD touch does not set aim")
	map._unhandled_input(em_mouse)
	map._unhandled_input(em_motion)
	t.eq(map._world_pointer_active, false, "emulated mouse press ignored by TestMap")
	t.eq(map._has_world_aim, false, "emulated mouse motion ignored by TestMap")

	map._unhandled_input(_touch(1, free_point, true))
	t.eq(map._world_pointer_active, true, "world touch starts aim")
	t.eq(map._world_pointer_touch, 1, "world touch finger index tracked")
	t.eq(map._last_world_aim, free_point, "screen touch converts to world aim")
	t.check(rt.has_target, "runtime target set from touch")

	map._unhandled_input(_touch(2, jump_center, true))
	t.eq(map._world_pointer_active, true, "second finger on HUD leaves world aim active")
	t.eq(map._world_pointer_touch, 1, "HUD finger does not replace world pointer index")
	map._unhandled_input(_touch(2, jump_center, false))
	t.eq(map._world_pointer_active, true, "HUD finger release leaves world aim active")
	var drag_hud := InputEventScreenDrag.new()
	drag_hud.index = 2
	drag_hud.position = Vector2(600.0, 320.0)
	map._unhandled_input(drag_hud)
	t.eq(map._last_world_aim, free_point, "non-world finger drag ignored")
	var drag_world := InputEventScreenDrag.new()
	drag_world.index = 1
	drag_world.position = drag_point
	map._unhandled_input(drag_world)
	t.eq(map._last_world_aim, drag_point, "world finger drag updates aim")
	t.eq(rt.target_tile, rt.world_px_to_tile(drag_point), "drag updates runtime target tile")
	map._unhandled_input(_touch(1, drag_point, false))
	t.eq(map._world_pointer_active, false, "world finger release clears aim")
	t.eq(map._world_pointer_touch, -1, "world pointer index reset")
	map.free()
	player.free()
	hud.free()

	# open_main_menu must clear an active runtime even with no TestMap listener attached.
	t.eq(rt.active, true, "runtime still active before menu")
	session.open_main_menu()
	t.eq(rt.active, false, "open_main_menu clears active runtime")
	t.eq(rt.renderers.size(), 0, "open_main_menu frees runtime renderers")
	t.eq(session.world, null, "open_main_menu clears session.world")
	t.eq(session.world_runtime, null, "open_main_menu clears session.world_runtime")
	t.eq(session.loaded_from_save, false, "open_main_menu clears loaded flag")
	_free_bundle(b)


func test_testmap_world_lifecycle_wiring(t: Variant) -> void:
	var b := _make_bundle()
	var session: GameSession = b["session"]
	var rt: WorldRuntime = b["runtime"]
	t.eq(bool(session.new_world("survival", "standard", "LifecycleSeed1", 1).get("ok", false)), true, "new_world ok")
	var map: Variant = load("res://world/test_map.gd").new()
	var player := PlayerController.new()
	player.motor = PlayerMotor.new(load("res://data/movement/movement_config.tres") as MovementConfig, Vector2.ZERO)
	map.session = session
	map.world_runtime = rt
	map.player = player
	map.sky_rect = ColorRect.new()
	map.sky_rect.color = Color(0.08, 0.11, 0.22)
	map._on_world_loaded()
	t.eq(rt.active, true, "TestMap world_loaded activates runtime")
	t.eq(player.world, rt.world, "TestMap binds player to runtime world")
	t.eq(player.motor.position, session.player_position, "TestMap places player at session position")
	t.eq(player.world, session.world, "TestMap player sees session world")
	t.eq(session.pending_loaded_chunks.size(), 0, "TestMap clears pending chunks after start")
	map._world_pointer_active = true
	map._world_pointer_touch = 3
	map._on_world_closed()
	t.eq(rt.active, false, "TestMap world_closed deactivates runtime")
	t.eq(rt.renderers.size(), 0, "TestMap world_closed frees chunk renderers")
	t.eq(session.world, null, "TestMap world_closed clears session world")
	t.eq(player.world, map.world, "TestMap restores player demo world")
	t.eq(map.sky_rect.color, map.BASE_SKY_COLOR, "TestMap world_closed resets sky color")
	t.eq(map._world_pointer_active, false, "TestMap world_closed clears pointer")
	t.eq(map._world_pointer_touch, -1, "TestMap world_closed clears pointer index")
	map.sky_rect.free()
	map.free()
	player.free()
	_free_bundle(b)
