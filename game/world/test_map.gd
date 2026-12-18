extends Node2D
## Phase 2 movement/collision demo map. Built from tiles in code; placeholder visuals only.

const WORLD_TILES := Vector2i(48, 27)
const TILE_PX := ChunkData.TILE_PX
const CHUNK_SIZE := ChunkData.CHUNK_SIZE
const FLOOR_ROW := 20
const ATLAS_PATH := "res://assets/tilesets/PLACEHOLDER_tileset.png"
const MOVEMENT_CONFIG_PATH := "res://data/movement/movement_config.tres"
const GameUIScript := preload("res://ui/game_ui.gd")

var world: WorldState
var player: PlayerController
var session: GameSession = null
var ui: CanvasLayer = null
var audio: AudioDirector = null
var presentation: PresentationDirector = null


func _ready() -> void:
	if not ContentDB.is_valid():
		push_error("TestMap: content validation failed: %s" % ", ".join(ContentDB.errors))
		return
	world = _build_world()
	_add_chunk_renderers()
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


func _process(delta: float) -> void:
	if session != null:
		session.tick(delta)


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
	var atlas := _load_placeholder_atlas()
	if atlas == null:
		push_error("TestMap: missing placeholder tileset %s" % ATLAS_PATH)
		return
	for coord: Vector2i in world.chunks:
		var renderer := ChunkRenderer.new()
		renderer.setup(
			world.chunks[coord],
			atlas,
			Vector2(coord.x * CHUNK_SIZE * TILE_PX, coord.y * CHUNK_SIZE * TILE_PX)
		)
		add_child(renderer)


## Runtime raw-image fallback is used until the editor import cache exists
## (editor import crashes in this aarch64 Android/proot environment; see Phase 2 report).
func _load_placeholder_atlas() -> Texture2D:
	if FileAccess.file_exists(ATLAS_PATH + ".import"):
		var imported: Texture2D = load(ATLAS_PATH) as Texture2D
		if imported != null:
			return imported
	var image := Image.load_from_file(ProjectSettings.globalize_path(ATLAS_PATH))
	if image == null or image.is_empty():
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
	var camera := CameraFollow.new()
	camera.target = player
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = WORLD_TILES.x * TILE_PX
	camera.limit_bottom = WORLD_TILES.y * TILE_PX
	player.add_child(camera)
