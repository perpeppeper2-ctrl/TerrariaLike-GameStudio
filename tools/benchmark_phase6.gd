extends SceneTree
## Phase 6 headless CPU/state measurements (UI construction, layout, input mapping,
## audio/presentation state, settings). No rendering, GPU, audio output, physical
## touch/controller input, or Android thermal behavior is exercised. Values are
## actual timings on this device; they are not PC/Android parity claims.
## Run from repo root:
##   godot --headless --path game --script ../tools/benchmark_phase6.gd

const STORE_PATH := "user://phase6_bench_settings.cfg"
const SAVE_BASE := "user://phase6_bench_saves"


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


func _initialize() -> void:
	print("=== Phase 6 headless measurements (logic/state only; no rendering or audio output) ===")
	print("engine=%s os=%s arch=%s cores=%d" % [
		Engine.get_version_info().get("string", "unknown"),
		OS.get_name(), Engine.get_version_info().get("architecture", "unknown"), OS.get_processor_count(),
	])
	var mem0 := OS.get_static_memory_usage()
	print("memory_static_before_bytes=%d" % mem0)

	var db: Node = load("res://core/content_db.gd").new()
	var t0 := Time.get_ticks_usec()
	var load_errors: int = db.load_all("res://data").size()
	print("content_load: errors=%d tiles=%d items=%d recipes=%d ms=%.2f" % [
		load_errors, db.tiles.size(), db.items.size(), db.recipes.size(),
		float(Time.get_ticks_usec() - t0) / 1000.0,
	])

	var loc: Variant = load("res://core/localization_service.gd").new()
	t0 = Time.get_ticks_usec()
	var en_ok: bool = loc.ensure_loaded("en")
	var th_ok: bool = loc.ensure_loaded("th")
	print("localization_load: en_ok=%s th_ok=%s en_keys=%d th_keys=%d ms=%.2f" % [
		str(en_ok), str(th_ok), (loc.catalog("en") as Dictionary).size(),
		(loc.catalog("th") as Dictionary).size(), float(Time.get_ticks_usec() - t0) / 1000.0,
	])
	loc.set_locale("en")

	var audio := AudioDirector.new()
	t0 = Time.get_ticks_usec()
	var audio_manifest_ok := audio.load_manifest()
	var audio_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	audio.localization = loc
	audio.configure_voices(16)
	print("audio_manifest: ok=%s assets=%d ms=%.2f pool_size=%d" % [
		str(audio_manifest_ok), audio.assets.size(), audio_ms, audio.pool_size(),
	])
	t0 = Time.get_ticks_usec()
	var sfx_ok := 0
	for i in 5000:
		if bool(audio.play_sfx(&"sfx.ui_accept", {"ui": true}).get("ok", false)):
			sfx_ok += 1
	print("audio_play_sfx_headless: calls=5000 ok=%d pool_size=%d us_per_call=%.2f (no audio output in headless)" % [
		sfx_ok, audio.pool_size(), float(Time.get_ticks_usec() - t0) / 5000.0,
	])
	t0 = Time.get_ticks_usec()
	for i in 5000:
		audio.play_critical_cue(&"sfx.ui_accept", "caption.telegraph.aurelith_echo", [])
	print("audio_critical_caption: calls=5000 visible_captions=%d us_per_call=%.2f" % [
		audio.visible_captions().size(), float(Time.get_ticks_usec() - t0) / 5000.0,
	])

	var presentation := PresentationDirector.new()
	t0 = Time.get_ticks_usec()
	var pres_manifest_ok := presentation.load_manifest()
	var pres_manifest_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	var quality := {
		"particles": 400, "lights": 48, "sfx_voices": 16, "weather_multiplier": 1.0, "parallax_layers": 3,
	}
	presentation.configure(quality, {
		"high_contrast": false, "colorblind_cues": true, "captions": true,
		"vibration": true, "flashing_reduction": false, "screen_shake_scale": 1.0,
	})
	print("presentation_manifest: ok=%s assets=%d ms=%.2f particle_budget=%d light_budget=%d parallax_budget=%d" % [
		str(pres_manifest_ok), presentation.assets.size(), pres_manifest_ms,
		presentation.particle_budget, presentation.light_budget, presentation.parallax_budget,
	])
	t0 = Time.get_ticks_usec()
	var spawned := 0
	for i in 5000:
		if bool(presentation.spawn_vfx(&"vfx.grovetusk_slam", {"particles": 4, "duration": 0.2}).get("ok", false)):
			spawned += 1
		presentation.tick(1.0 / 60.0)
	for i in 5000:
		presentation.world_tint("surface", &"weather.clear_verdant")
	print("presentation_spawn_tick_tint: calls=5000 spawned_ok=%d active_vfx=%d active_particles=%d us_per_tick=%.2f (cap enforced)" % [
		spawned, presentation.active_vfx_count(), presentation.active_particles(),
		float(Time.get_ticks_usec() - t0) / 5000.0,
	])

	_bench_layout_and_input()
	_bench_ui(db, loc, audio, presentation)

	print("memory_static_after_bytes=%d delta_bytes=%d" % [
		OS.get_static_memory_usage(), OS.get_static_memory_usage() - mem0,
	])
	audio.dispose()
	_cleanup_temp()
	db.free()
	print("=== end Phase 6 measurements ===")
	quit(0)


func _cleanup_temp() -> void:
	for suffix: String in ["", ".tmp", ".bak", ".cfg"]:
		_rmrf(STORE_PATH + suffix)
	_rmrf(SAVE_BASE)


func _bench_layout_and_input() -> void:
	var t0 := Time.get_ticks_usec()
	var sample: Dictionary = {}
	for i in 5000:
		sample = UiLayout.hud_layout(Vector2(1920.0, 1080.0), Rect2(), 1.0, {})
	print("hud_layout_desktop_1080p: calls=5000 us_per_call=%.2f overlaps=%d" % [
		float(Time.get_ticks_usec() - t0) / 5000.0, UiLayout.overlaps(sample["rects"] as Dictionary).size(),
	])
	var touch_t0 := Time.get_ticks_usec()
	var touch_sample: Dictionary = {}
	for i in 5000:
		touch_sample = TouchLayout.compute_layout(
			Vector2(800.0, 360.0), Rect2(20.0, 0.0, 760.0, 360.0),
			{"handedness": "left", "button_size": 1.0, "button_alpha": 0.85, "custom_positions": {}}
		)
	print("touch_layout_1080p: calls=5000 us_per_call=%.2f targets_ok=%s overlaps=%d button_px=%d" % [
		float(Time.get_ticks_usec() - touch_t0) / 5000.0, str(TouchLayout.targets_ok(touch_sample)),
		TouchLayout.overlapping_pairs(touch_sample).size(), int(touch_sample["button_px"]),
	])
	var router := InputRouter.new()
	router.configure(null)
	var state := {
		"move_left": false, "move_right": true, "move_up": false, "move_down": false,
		"jump": true, "primary": true, "secondary": false, "interact": false,
		"dash": false, "skill_1": false, "skill_2": false, "inventory": false,
		"map": false, "pause": false, "aim_x": 0.5, "aim_y": -0.5,
	}
	t0 = Time.get_ticks_usec()
	for i in 5000:
		router.map_gameplay_state(state)
	print("input_map_gameplay: calls=5000 us_per_call=%.2f" % [
		float(Time.get_ticks_usec() - t0) / 5000.0,
	])
	t0 = Time.get_ticks_usec()
	var touches := {1: Vector2(60.0, 280.0)}
	for i in 5000:
		router.map_device_state(state, touch_sample, touches)
	print("input_map_device_touch: calls=5000 us_per_call=%.2f" % [
		float(Time.get_ticks_usec() - t0) / 5000.0,
	])


func _bench_ui(db: Node, loc: Variant, audio: AudioDirector, presentation: PresentationDirector) -> void:
	for suffix: String in ["", ".tmp", ".bak", ".cfg"]:
		_rmrf(STORE_PATH + suffix)
	_rmrf(SAVE_BASE)
	var store: Node = load("res://core/settings_store.gd").new()
	store.load_settings(STORE_PATH)
	var t0 := Time.get_ticks_usec()
	for i in 1000:
		store.set_value("ui/ui_scale", 1.0 + float(i % 2) * 0.1)
	print("settings_set_value: calls=1000 us_per_call=%.2f" % [
		float(Time.get_ticks_usec() - t0) / 1000.0,
	])
	var app: Node = load("res://core/app.gd").new()
	app.store = store
	app.localization = loc
	app._ready()
	var events: Node = load("res://core/game_events.gd").new()
	var svc: Node = load("res://save_system/save_service.gd").new(SAVE_BASE)
	svc.configure_known_ids(db.tiles, db.walls, db.items)
	var session: GameSession = load("res://ui/game_session.gd").new()
	session.persist_settings = false
	session.setup(db, svc, store, events, app, audio, presentation)
	t0 = Time.get_ticks_usec()
	var ui: Variant = load("res://ui/game_ui.gd").new()
	ui.setup(session, app)
	ui.set_screen_metrics(Vector2(1920.0, 1080.0))
	print("ui_setup_and_main_menu: total_ms=%.2f nodes=%d" % [
		float(Time.get_ticks_usec() - t0) / 1000.0, _count_nodes(ui),
	])
	t0 = Time.get_ticks_usec()
	for i in 30:
		ui.refresh()
	print("ui_refresh_main_menu: calls=30 avg_ms=%.3f" % [
		float(Time.get_ticks_usec() - t0) / 30000.0,
	])
	t0 = Time.get_ticks_usec()
	for i in 30:
		session.open_screen("world_setup")
	print("ui_world_setup: calls=30 avg_ms=%.3f" % [
		float(Time.get_ticks_usec() - t0) / 30000.0,
	])
	t0 = Time.get_ticks_usec()
	for i in 30:
		session.open_screen("slots")
	print("ui_slots: calls=30 avg_ms=%.3f" % [
		float(Time.get_ticks_usec() - t0) / 30000.0,
	])
	t0 = Time.get_ticks_usec()
	for i in 30:
		session.open_screen("settings")
	print("ui_settings: calls=30 avg_ms=%.3f" % [
		float(Time.get_ticks_usec() - t0) / 30000.0,
	])
	session.set_setting("gameplay/tutorial_hints", false, false)
	session.new_world("survival", "standard", "BenchWorld", 1)
	t0 = Time.get_ticks_usec()
	for i in 30:
		ui.refresh()
	print("ui_hud_refresh: calls=30 avg_ms=%.3f" % [
		float(Time.get_ticks_usec() - t0) / 30000.0,
	])
	t0 = Time.get_ticks_usec()
	for i in 30:
		session.open_screen("inventory")
	print("ui_inventory: calls=30 avg_ms=%.3f" % [
		float(Time.get_ticks_usec() - t0) / 30000.0,
	])
	t0 = Time.get_ticks_usec()
	for i in 30:
		session.open_screen("quest_map")
	print("ui_quest_map: calls=30 avg_ms=%.3f" % [
		float(Time.get_ticks_usec() - t0) / 30000.0,
	])
	# Touch HUD layout pass over 30 frames on Android logical metrics.
	app.set_current_device("touch")
	ui.set_screen_metrics(Vector2(2400.0, 1080.0), Rect2(60.0, 0.0, 2280.0, 1080.0))
	session.open_screen("hud")
	t0 = Time.get_ticks_usec()
	for i in 30:
		ui._compute_touch_layout()
	print("touch_layout_via_ui: calls=30 avg_ms=%.3f targets_ok=%s" % [
		float(Time.get_ticks_usec() - t0) / 30000.0, str(TouchLayout.targets_ok(ui.last_touch_layout)),
	])
	ui.free()
	app.free()
	events.free()
	svc.free()
	store.free()
	for suffix: String in ["", ".tmp", ".bak", ".cfg"]:
		_rmrf(STORE_PATH + suffix)
	_rmrf(SAVE_BASE)


func _count_nodes(node: Node) -> int:
	var total := 1
	for child: Node in node.get_children():
		total += _count_nodes(child)
	return total
