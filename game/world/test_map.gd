extends Node2D
## Phase 2 movement/collision demo map. Built from tiles in code; placeholder visuals only.

const WORLD_TILES := Vector2i(48, 27)
const TILE_PX := ChunkData.TILE_PX
const CHUNK_SIZE := ChunkData.CHUNK_SIZE
const FLOOR_ROW := 20
const ATLAS_PATH := "res://assets/tilesets/PLACEHOLDER_tileset.png"
const BASE_SKY_COLOR := Color(0.42, 0.68, 0.90)
const MOVEMENT_CONFIG_PATH := "res://data/movement/movement_config.tres"
const GameUIScript := preload("res://ui/game_ui.gd")
const WorldRuntimeScript := preload("res://world/world_runtime.gd")

var world: WorldState
var player: PlayerController
var camera: CameraFollow = null
var session: GameSession = null
var ui: CanvasLayer = null
var audio: AudioDirector = null
var presentation: PresentationDirector = null
var world_runtime: WorldRuntime = null
var atlas: Texture2D = null
var demo_renderers: Array[ChunkRenderer] = []
var sky_rect: ColorRect = null
var _world_pointer_active: bool = false
var _world_pointer_touch: int = -1
var _last_world_aim: Vector2 = Vector2.ZERO
var _has_world_aim: bool = false


func _ready() -> void:
	if not ContentDB.is_valid():
		push_error("TestMap: content validation failed: %s" % ", ".join(ContentDB.errors))
		return
	_add_sky_backdrop()
	world = _build_world()
	_add_chunk_renderers()
	world_runtime = WorldRuntimeScript.new()
	add_child(world_runtime)
	_add_player()
	_setup_ui_layer()
	if player != null and session != null:
		player.session = session


## Wires the Phase 6 session, UI overlay, audio and presentation directors.
## Autoloads are looked up by path so headless script tests can compile this file.
func _setup_ui_layer() -> void:
	var settings: Node = get_node_or_null("/root/SettingsStore")
	var events: Node = get_node_or_null("/root/GameEvents")
	var save_service: Node = get_node_or_null("/root/SaveService")
	var app: Node = get_node_or_null("/root/App")
	audio = AudioDirector.new(self)
	presentation = PresentationDirector.new()
	if presentation.load_manifest() and app != null and app.has_method("quality_config"):
		presentation.configure(app.quality_config(), app.accessibility())
	audio.apply_settings(settings)
	session = GameSession.new()
	session.setup(ContentDB, save_service, settings, events, app, audio, presentation)
	session.world_loaded.connect(_on_world_loaded)
	session.world_closed.connect(_on_world_closed)
	session.open_main_menu()
	ui = GameUIScript.new()
	add_child(ui)
	ui.setup(session, app)
	_sync_screen_metrics()
	var viewport := get_viewport()
	if viewport != null:
		viewport.size_changed.connect(_sync_screen_metrics)


func _sync_screen_metrics() -> void:
	if ui == null:
		return
	var viewport := get_viewport()
	if viewport == null:
		return
	# Physical window pixels (not the logical expanded viewport) are needed for safe-area math.
	var window := get_window()
	var size := Vector2(window.size) if window != null else Vector2(viewport.get_visible_rect().size)
	var safe := Rect2()
	if OS.has_feature("mobile") and DisplayServer.has_method("get_display_safe_area"):
		var raw: Variant = DisplayServer.call("get_display_safe_area")
		if typeof(raw) == TYPE_RECT2I:
			safe = Rect2(raw as Rect2i)
	ui.set_screen_metrics(size, safe)


func _add_sky_backdrop() -> void:
	var bg_layer := CanvasLayer.new()
	bg_layer.layer = -10
	add_child(bg_layer)
	sky_rect = ColorRect.new()
	sky_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_rect.color = BASE_SKY_COLOR
	bg_layer.add_child(sky_rect)


func _on_world_loaded() -> void:
	if session == null or world_runtime == null:
		return
	var ok := world_runtime.start_world(session, session.pending_loaded_chunks, atlas)
	if not ok:
		return
	session.pending_loaded_chunks.clear()
	for r: ChunkRenderer in demo_renderers:
		if is_instance_valid(r):
			r.visible = false
	if player != null and player.motor != null:
		player.world = world_runtime.world
		player.motor.position = session.player_position
		player.motor.velocity = Vector2.ZERO
		player.motor.on_floor = false
		player.position = session.player_position
	if camera != null:
		camera.limit_left = 0
		camera.limit_top = 0
		camera.limit_right = world_runtime.world.world_size.x * TILE_PX
		camera.limit_bottom = world_runtime.world.world_size.y * TILE_PX
		camera.snap_to_target()
	_has_world_aim = false
	_world_pointer_active = false
	_world_pointer_touch = -1


func _on_world_closed() -> void:
	if world_runtime != null:
		world_runtime.clear_world()
	for r: ChunkRenderer in demo_renderers:
		if is_instance_valid(r):
			r.visible = true
	if player != null and player.motor != null:
		player.world = world
		player.motor.position = Vector2(64.0, FLOOR_ROW * TILE_PX)
		player.motor.velocity = Vector2.ZERO
		player.position = player.motor.position
	if camera != null:
		camera.limit_right = WORLD_TILES.x * TILE_PX
		camera.limit_bottom = WORLD_TILES.y * TILE_PX
		camera.snap_to_target()
	if sky_rect != null:
		sky_rect.color = BASE_SKY_COLOR
	_has_world_aim = false
	_world_pointer_active = false
	_world_pointer_touch = -1


func _update_sky_tint() -> void:
	if sky_rect == null or session == null or not session.in_world or session.time_weather == null:
		return
	var base := BASE_SKY_COLOR
	match session.time_weather.segment():
		"dawn":
			base = Color(0.68, 0.56, 0.62)
		"dusk":
			base = Color(0.66, 0.42, 0.36)
		"night":
			base = Color(0.08, 0.11, 0.22)
	if presentation != null:
		var biome_id := TerrainGenerator.biome_at(
			session.world_seed, session.world_size, TerrainGenerator.GENERATOR_VERSION, session.player_tile.x
		)
		var wid: Variant = session.time_weather.get_weather(biome_id)
		var tint := presentation.world_tint(session.time_weather.segment(), wid)
		base = base.lerp(base * tint, 0.45)
	sky_rect.color = base


func _process(delta: float) -> void:
	if session != null:
		session.tick(delta)
	if session == null or not session.in_world or session.simulation_paused():
		return
	_update_sky_tint()
	if world_runtime != null and world_runtime.active and player != null and player.motor != null:
		world_runtime.step(delta, player.motor.position, session)
		var origin := player.motor.position
		var intent := session.input_intent
		if _world_pointer_active:
			world_runtime.set_aim_world_pos(_last_world_aim, origin)
			if world_runtime.use_cooldown <= 0.0:
				var ptile := world_runtime.world_px_to_tile(_last_world_aim)
				world_runtime.interact_at_tile(ptile, session, origin)
		elif intent != null and (intent.primary_pressed or intent.primary_held):
			var aim_px := _resolve_button_aim(origin)
			world_runtime.set_aim_world_pos(aim_px, origin)
			if world_runtime.use_cooldown <= 0.0:
				world_runtime.interact_at_tile(world_runtime.world_px_to_tile(aim_px), session, origin)


func _resolve_button_aim(origin: Vector2) -> Vector2:
	if _has_world_aim:
		return _last_world_aim
	var dir_x := 1.0
	if session != null and session.input_intent != null and absf(session.input_intent.move_x) > 0.1:
		dir_x = signf(session.input_intent.move_x)
	return origin + Vector2(dir_x * float(TILE_PX) * 1.5, -float(TILE_PX) * 0.5)


func _unhandled_input(event: InputEvent) -> void:
	if session == null or not session.in_world or session.current_screen != "hud":
		_world_pointer_active = false
		_world_pointer_touch = -1
		return
	if world_runtime == null or not world_runtime.active or player == null or player.motor == null:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if touch.index == _world_pointer_touch:
				_world_pointer_active = false
				_world_pointer_touch = -1
			# Ignore touches that land inside any on-screen touch button rect.
			if ui != null and not ui.last_touch_layout.is_empty():
				var hit := TouchLayout.hit_test(ui.last_touch_layout, touch.position)
				if not hit.is_empty():
					return
			_last_world_aim = _screen_to_world(touch.position)
			_has_world_aim = true
			_world_pointer_active = true
			_world_pointer_touch = touch.index
			world_runtime.set_aim_world_pos(_last_world_aim, player.motor.position)
		elif touch.index == _world_pointer_touch:
			_world_pointer_active = false
			_world_pointer_touch = -1
	elif event is InputEventScreenDrag and _world_pointer_active:
		var drag := event as InputEventScreenDrag
		if drag.index != _world_pointer_touch:
			return
		_last_world_aim = _screen_to_world(drag.position)
		_has_world_aim = true
		world_runtime.set_aim_world_pos(_last_world_aim, player.motor.position)
	elif event is InputEventMouseButton or event is InputEventMouseMotion:
		# Touch synthesizes mouse events (device -1) before the touch event; let touch handle aim.
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_last_world_aim = get_global_mouse_position()
					_has_world_aim = true
					_world_pointer_active = true
					_world_pointer_touch = -1
					world_runtime.set_aim_world_pos(_last_world_aim, player.motor.position)
				else:
					_world_pointer_active = false
					_world_pointer_touch = -1
		else:
			_last_world_aim = get_global_mouse_position()
			_has_world_aim = true
			world_runtime.set_aim_world_pos(_last_world_aim, player.motor.position)


func _screen_to_world(canvas_pos: Vector2) -> Vector2:
	if not is_inside_tree():
		return canvas_pos
	return get_canvas_transform().affine_inverse() * canvas_pos


func _build_world() -> WorldState:
	var state := WorldState.new(ContentDB.tile_solids(), WORLD_TILES)
	state.set_platform_tiles(ContentDB.tile_platforms())
	var chunks_x := ceili(float(WORLD_TILES.x) / CHUNK_SIZE)
	var chunks_y := ceili(float(WORLD_TILES.y) / CHUNK_SIZE)
	for cy in chunks_y:
		for cx in chunks_x:
			state.create_chunk(Vector2i(cx, cy))
	_fill_rect(state, 0, FLOOR_ROW, WORLD_TILES.x, FLOOR_ROW + 1, &"tile.grass")
	_fill_rect(state, 0, FLOOR_ROW + 1, WORLD_TILES.x, FLOOR_ROW + 4, &"tile.dirt")
	_fill_rect(state, 0, FLOOR_ROW + 4, WORLD_TILES.x, WORLD_TILES.y, &"tile.stone")
	# 3-tile-high platform (apex 49.6 px -> ~1.6 px clearance at current jump tuning) and a wall obstacle.
	_fill_rect(state, 10, FLOOR_ROW - 3, 15, FLOOR_ROW - 2, &"tile.stone")
	_fill_rect(state, 30, FLOOR_ROW - 3, 31, FLOOR_ROW, &"tile.stone")
	_fill_rect(state, 36, FLOOR_ROW - 2, 39, FLOOR_ROW, &"tile.wood")
	return state


func _fill_rect(state: WorldState, x0: int, y0: int, x1: int, y1: int, tile_id: StringName) -> void:
	for y in range(y0, y1):
		for x in range(x0, x1):
			state.set_tile(Vector2i(x, y), tile_id)


func _add_chunk_renderers() -> void:
	atlas = _load_placeholder_atlas()
	if atlas == null:
		push_error("TestMap: missing placeholder tileset %s" % ATLAS_PATH)
		return
	demo_renderers.clear()
	for coord: Vector2i in world.chunks:
		var renderer := ChunkRenderer.new()
		renderer.setup(
			world.chunks[coord],
			atlas,
			Vector2(coord.x * CHUNK_SIZE * TILE_PX, coord.y * CHUNK_SIZE * TILE_PX)
		)
		add_child(renderer)
		demo_renderers.append(renderer)


## Runtime raw-image fallback is used until the editor import cache exists
## (editor import crashes in this aarch64 Android/proot environment; see Phase 2 report).
func _load_placeholder_atlas() -> Texture2D:
	if FileAccess.file_exists(ATLAS_PATH + ".import"):
		var imported: Texture2D = load(ATLAS_PATH) as Texture2D
		if imported != null:
			return imported
	var bytes := FileAccess.get_file_as_bytes(ATLAS_PATH)
	var image := Image.new()
	if bytes.is_empty() or image.load_png_from_buffer(bytes) != OK or image.is_empty():
		return null
	return ImageTexture.create_from_image(image)


func _add_player() -> void:
	var config: MovementConfig = load(MOVEMENT_CONFIG_PATH) as MovementConfig
	if config == null or not config.validate().is_empty():
		push_error("TestMap: invalid movement config %s" % MOVEMENT_CONFIG_PATH)
		return
	player = PlayerController.new()
	player.setup(world, Vector2(64.0, FLOOR_ROW * TILE_PX), config)
	add_child(player)
	camera = CameraFollow.new()
	camera.target = player
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = WORLD_TILES.x * TILE_PX
	camera.limit_bottom = WORLD_TILES.y * TILE_PX
	player.add_child(camera)
