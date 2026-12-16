extends RefCounted


func test_project_settings(t) -> void:
	t.eq(ProjectSettings.get_setting("display/window/size/viewport_width"), 640)
	t.eq(ProjectSettings.get_setting("display/window/size/viewport_height"), 360)
	t.eq(ProjectSettings.get_setting("display/window/stretch/mode"), "canvas_items")
	t.eq(ProjectSettings.get_setting("display/window/stretch/aspect"), "expand")
	t.eq(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter"), 0)
	t.eq(ProjectSettings.get_setting("physics/common/physics_ticks_per_second"), 60)
	t.check(ResourceLoader.exists("res://world/test_map.tscn"), "main scene exists")
	t.check(ProjectSettings.has_setting("autoload/SettingsStore"), "SettingsStore autoload configured")
	t.check(ProjectSettings.has_setting("autoload/ContentDB"), "ContentDB autoload configured")
	t.check(ProjectSettings.has_setting("autoload/GameEvents"), "GameEvents autoload configured")
	t.check(ProjectSettings.has_setting("autoload/SaveService"), "SaveService autoload configured")
	t.eq(ProjectSettings.get_setting("application/config/version"), "0.3.0")


func test_placeholder_image_and_chunk_renderer(t) -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path("res://assets/tilesets/PLACEHOLDER_tileset.png"))
	t.check(image != null and not image.is_empty(), "placeholder tileset image loads")
	t.eq(image.get_width(), 80)
	t.eq(image.get_height(), 16)
	var texture := ImageTexture.create_from_image(image)
	var chunk := ChunkData.new()
	chunk.set_tile(0, 0, &"tile.grass")
	chunk.set_tile(1, 0, &"tile.stone")
	var renderer := ChunkRenderer.new()
	renderer.setup(chunk, texture, Vector2(64, 96))
	t.eq(renderer.get_child_count(), 0, "no per-tile child nodes")
	t.eq(renderer.position, Vector2(64, 96))
	t.eq(renderer.chunk, chunk)
	t.check(renderer.atlas == texture, "atlas assigned")
	renderer.free()


func test_camera_follow_offset(t) -> void:
	var target := Node2D.new()
	target.position = Vector2(100, 200)
	var camera := CameraFollow.new()
	camera.target = target
	camera.follow_offset = Vector2(0, -30)
	camera.follow_target()
	t.eq(camera.global_position, Vector2(100, 170))
	camera.free()
	target.free()
