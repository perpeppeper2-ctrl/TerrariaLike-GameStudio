extends SceneTree
## Headless baseline measurement for Phase 2 (P2-08). Micro-timings of pure logic
## only; no display/GPU rendering, input, or audio is exercised in this environment.
## Run from the repo root:
##   godot --headless --path game --script <abs>/tools/benchmark_baseline.gd

const TILE_PX := 16
const WORLD_TILES := Vector2i(48, 27)
const CHUNK_SIZE := 32
const FLOOR_ROW := 20
const MOTOR_TICKS := 3600
const COLLISION_QUERIES := 100000

var _filled_tiles: int = 0


func _initialize() -> void:
	print("=== Phase 2 headless baseline (logic only; no rendering/display) ===")
	print("engine=%s os=%s cores=%d" % [
		Engine.get_version_info().get("string", "unknown"),
		OS.get_name(),
		OS.get_processor_count(),
	])
	print("memory_static_before_bytes=%d" % OS.get_static_memory_usage())

	var solids := {
		&"air": false, &"tile.grass": true, &"tile.dirt": true,
		&"tile.stone": true, &"tile.wood": true,
	}
	var t0 := Time.get_ticks_usec()
	var world := _build_world(solids)
	var build_us := Time.get_ticks_usec() - t0
	print("world_build: chunks=%d tiles_filled=%d time_ms=%.3f" % [
		world.chunks.size(), _filled_tiles, build_us / 1000.0,
	])

	var player_rect := Rect2(100.0, FLOOR_ROW * TILE_PX - 28.0, 12.0, 28.0)
	t0 = Time.get_ticks_usec()
	var collisions := 0
	for i in COLLISION_QUERIES:
		player_rect.position.x = 16.0 + float(i % 600)
		if world.rect_collides(player_rect):
			collisions += 1
	var query_us := Time.get_ticks_usec() - t0
	print("collision_query: calls=%d hits=%d total_ms=%.3f us_per_call=%.2f" % [
		COLLISION_QUERIES, collisions, query_us / 1000.0, float(query_us) / COLLISION_QUERIES,
	])

	var config: MovementConfig = load("res://data/movement/movement_config.tres")
	var intent := InputIntent.new()
	t0 = Time.get_ticks_usec()
	var motor := PlayerMotor.new(config, Vector2(64.0, FLOOR_ROW * TILE_PX))
	var landed_ticks := 0
	for tick in MOTOR_TICKS:
		intent.move_x = 1.0 if int(tick / 240) % 2 == 0 else -1.0
		intent.jump_pressed = tick % 90 == 0
		intent.jump_held = tick % 90 < 12
		motor.step(1.0 / 60.0, intent, world)
		if motor.on_floor:
			landed_ticks += 1
	var motor_us := Time.get_ticks_usec() - t0
	print("player_motor: ticks=%d landed_ticks=%d total_ms=%.3f us_per_tick=%.2f" % [
		MOTOR_TICKS, landed_ticks, motor_us / 1000.0, float(motor_us) / MOTOR_TICKS,
	])
	print("player_final_position=(%.2f, %.2f) velocity=(%.2f, %.2f)" % [
		motor.position.x, motor.position.y, motor.velocity.x, motor.velocity.y,
	])

	t0 = Time.get_ticks_usec()
	var atlas := _placeholder_atlas()
	var renderers := 0
	for coord: Vector2i in world.chunks:
		var renderer := ChunkRenderer.new()
		renderer.setup(world.chunks[coord], atlas, Vector2(
			coord.x * CHUNK_SIZE * TILE_PX, coord.y * CHUNK_SIZE * TILE_PX
		))
		renderers += 1
		renderer.free()
	var renderer_us := Time.get_ticks_usec() - t0
	print("chunk_renderers_setup: chunks=%d total_us=%d (draw not exercised headless)" % [
		renderers, renderer_us,
	])
	print("memory_static_after_bytes=%d" % OS.get_static_memory_usage())
	print("=== end baseline ===")
	quit(0)


## shortcut: mirrors TestMap terrain construction; replace with shared builder when chunk generation lands in Phase 3.
func _build_world(solids: Dictionary) -> WorldState:
	var world := WorldState.new(solids, WORLD_TILES)
	var chunks_x := ceili(float(WORLD_TILES.x) / CHUNK_SIZE)
	var chunks_y := ceili(float(WORLD_TILES.y) / CHUNK_SIZE)
	for cy in chunks_y:
		for cx in chunks_x:
			world.create_chunk(Vector2i(cx, cy))
	_filled_tiles = 0
	_fill_rect(world, 0, FLOOR_ROW, WORLD_TILES.x, FLOOR_ROW + 1, &"tile.grass")
	_fill_rect(world, 0, FLOOR_ROW + 1, WORLD_TILES.x, FLOOR_ROW + 4, &"tile.dirt")
	_fill_rect(world, 0, FLOOR_ROW + 4, WORLD_TILES.x, WORLD_TILES.y, &"tile.stone")
	_fill_rect(world, 10, FLOOR_ROW - 3, 15, FLOOR_ROW - 2, &"tile.stone")
	_fill_rect(world, 30, FLOOR_ROW - 3, 31, FLOOR_ROW, &"tile.stone")
	_fill_rect(world, 36, FLOOR_ROW - 2, 39, FLOOR_ROW, &"tile.wood")
	return world


func _fill_rect(world: WorldState, x0: int, y0: int, x1: int, y1: int, tile_id: StringName) -> void:
	for y in range(y0, y1):
		for x in range(x0, x1):
			world.set_tile(Vector2i(x, y), tile_id)
			_filled_tiles += 1


func _placeholder_atlas() -> Texture2D:
	var image := Image.load_from_file(ProjectSettings.globalize_path(
		"res://assets/tilesets/PLACEHOLDER_tileset.png"
	))
	return ImageTexture.create_from_image(image)
