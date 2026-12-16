extends Node2D
## Phase 2 movement/collision demo map. Built from tiles in code; placeholder visuals only.

const WORLD_TILES := Vector2i(48, 27)
const TILE_PX := ChunkData.TILE_PX
const CHUNK_SIZE := ChunkData.CHUNK_SIZE
const FLOOR_ROW := 20
const ATLAS_PATH := "res://assets/tilesets/PLACEHOLDER_tileset.png"
const MOVEMENT_CONFIG_PATH := "res://data/movement/movement_config.tres"

var world: WorldState
var player: PlayerController


func _ready() -> void:
	if not ContentDB.is_valid():
		push_error("TestMap: content validation failed: %s" % ", ".join(ContentDB.errors))
		return
	world = _build_world()
	_add_chunk_renderers()
	_add_player()


func _build_world() -> WorldState:
	var state := WorldState.new(ContentDB.tile_solids(), WORLD_TILES)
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
