extends RefCounted
## Phase 8 headless platform-support tests:
## - Android/desktop pause, focus-out, resume, and close lifecycle save integrity
## - Android back-request (NOTIFICATION_WM_GO_BACK_REQUEST) screen navigation
## - Platform class & quality-tier auto-resolution matrix
## - Multi-aspect & notch/cutout safe-area adaptation (UiLayout + TouchLayout)
## - Export/signing secret hygiene (.gitignore + template checks)
## Does NOT replace real exported PC/Android device installs or thermal checks.

const SETTINGS_PATH := "user://phase8_platform_settings.cfg"
const SAVE_BASE := "user://phase8_platform_saves"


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
	var loc: Variant = load("res://core/localization_service.gd").new()
	loc.set_locale("en")
	var app: Node = load("res://core/app.gd").new()
	app.store = store
	app.localization = loc
	app._ready()
	var events: Node = load("res://core/game_events.gd").new()
	var svc: Node = load("res://save_system/save_service.gd").new(SAVE_BASE)
	svc.configure_known_ids(db.tiles, db.walls, db.items)
	var audio := AudioDirector.new()
	var pres := PresentationDirector.new()
	pres.configure(app.quality_config(), app.accessibility())
	var session: GameSession = load("res://ui/game_session.gd").new()
	session.persist_settings = false
	session.setup(db, svc, store, events, app, audio, pres)
	return {
		"db": db, "store": store, "loc": loc, "app": app,
		"events": events, "svc": svc, "audio": audio, "pres": pres,
		"session": session,
	}


func _free_bundle(b: Dictionary) -> void:
	(b["audio"] as AudioDirector).dispose()
	for key: String in ["svc", "events", "app", "store", "db"]:
		var n: Node = b[key]
		if n != null:
			n.free()
	_cleanup()


func test_lifecycle_background_save_and_resume(t: Variant) -> void:
	var b := _make_bundle()
	var app: Node = b["app"]
	var session: GameSession = b["session"]
	var store: Node = b["store"]
	var svc: Node = b["svc"]

	# Backgrounding while on main menu must NOT write a save.
	session.open_main_menu()
	app._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	t.eq(app.is_in_background(), true, "app enters background")
	t.eq(session.background_save_count, 0, "menu background does not save")
	app._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	t.eq(app.is_in_background(), false, "app resumes")

	# Start a Survival world and advance progress.
	session.set_setting("gameplay/tutorial_hints", false, false)
	var started := session.new_world("survival", "standard", "Phase8Life", 1)
	t.check(bool(started.get("ok", false)), "new world starts")
	session.tick(12.0)
	var saved_play_time := session.play_time_sec

	# Focus-out followed immediately by APPLICATION_PAUSED saves ONCE (no duplicate write).
	app._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	app._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	t.eq(session.is_background_paused(), true, "sim paused on background")
	t.eq(session.background_save_count, 1, "single save on pause transition")
	t.eq(session.last_background_save_ok, true, "background save ok")

	# While backgrounded, tick() must not advance play time.
	session.tick(10.0)
	t.almost(session.play_time_sec, saved_play_time, 0.001, "tick frozen in background")

	# Resume restores sim cleanly without extra save.
	app._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	t.eq(session.is_background_paused(), false, "sim resumes")
	t.eq(session.background_save_count, 1, "resume does not double-save")

	# Disabling audio/pause_on_background keeps audio/sim running (Phase 6 contract),
	# yet OS pause still triggers a protective save once per background cycle.
	store.set_value("audio/pause_on_background", false)
	app.apply_setting("audio/pause_on_background", false)
	session.tick(5.0)
	var second_play_time := session.play_time_sec
	app._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	t.eq(app.is_background_paused(), false, "pause_on_background=false keeps audio/sim flag off")
	t.eq(session.background_save_count, 2, "protective save still fires when pause_on_background=false")
	app._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	app._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	t.eq(session.background_save_count, 3, "second background cycle after resume resets dedupe flag")

	# Close request right after background save is deduplicated cleanly.
	app._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	t.eq(session.background_save_count, 3, "close request deduplicates after background save")

	# Verify persisted save loads cleanly with progress intact.
	var loaded: LoadResult = svc.load_slot(1, "survival")
	t.eq(loaded.ok, true, "background save loads cleanly")
	t.check(float(loaded.snapshot.get("play_time_sec", 0.0)) >= second_play_time - 0.01, "play_time persisted")
	_free_bundle(b)


func test_android_back_request_navigation(t: Variant) -> void:
	var b := _make_bundle()
	var app: Node = b["app"]
	var session: GameSession = b["session"]

	session.set_setting("gameplay/tutorial_hints", false, false)
	session.new_world("survival", "standard", "Phase8Back", 2)
	t.eq(session.current_screen, "hud")

	# Back on HUD opens pause.
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	t.eq(session.current_screen, "pause", "back on hud opens pause")

	# Back while Save & Quit confirmation is open cancels the prompt first.
	session.request_save_quit()
	t.eq(session.pending_save_quit, true, "save_quit pending")
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	t.eq(session.pending_save_quit, false, "back cancels save_quit prompt")
	t.eq(session.current_screen, "pause", "back stays on pause after cancelling prompt")

	# Back on pause returns to HUD.
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	t.eq(session.current_screen, "hud", "back on pause resumes hud")

	# Back on inventory closes back to HUD.
	session.open_screen("inventory")
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	t.eq(session.current_screen, "hud", "back on inventory returns to hud")

	# Back during death countdown does NOT dismiss death overlay.
	session.die()
	t.eq(session.current_screen, "death")
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	t.eq(session.current_screen, "death", "back ignored on death screen")
	_free_bundle(b)


func test_platform_quality_tier_matrix(t: Variant) -> void:
	var app_script := load("res://core/app.gd")
	t.eq(app_script.platform_class_from_features(false), "desktop")
	t.eq(app_script.platform_class_from_features(true), "android")
	t.eq(app_script.resolve_quality_tier("auto", "desktop", 16384), "high")
	t.eq(app_script.resolve_quality_tier("auto", "android", 8192), "high")
	t.eq(app_script.resolve_quality_tier("auto", "android", 4096), "medium")
	t.eq(app_script.resolve_quality_tier("auto", "android", 2048), "low")
	t.eq(app_script.resolve_quality_tier("low", "desktop", 16384), "low")
	t.eq(app_script.resolve_quality_tier("medium", "android", 2048), "medium")
	var d_hi: Dictionary = app_script.quality_config_for("high", "desktop")
	var a_lo: Dictionary = app_script.quality_config_for("low", "android")
	t.eq(int(d_hi["particles"]), 400)
	t.eq(int(d_hi["sfx_voices"]), 16)
	t.eq(int(a_lo["particles"]), 80)
	t.eq(int(a_lo["lights"]), 12)
	t.eq(int(a_lo["sfx_voices"]), 8)


func test_multi_aspect_and_safe_area_layouts(t: Variant) -> void:
	# Common PC, tablet, compact Android, and notched/cutout phone configurations.
	var profiles: Array[Dictionary] = [
		{"name": "desktop_720p", "size": Vector2(1280, 720), "safe": Rect2(0, 0, 1280, 720), "touch": false},
		{"name": "desktop_1080p", "size": Vector2(1920, 1080), "safe": Rect2(0, 0, 1920, 1080), "touch": false},
		{"name": "ultrawide_21x9", "size": Vector2(2560, 1080), "safe": Rect2(0, 0, 2560, 1080), "touch": false},
		{"name": "tablet_4x3", "size": Vector2(1024, 768), "safe": Rect2(0, 0, 1024, 768), "touch": true},
		{"name": "android_small", "size": Vector2(800, 360), "safe": Rect2(32, 0, 744, 344), "touch": true},
		{"name": "android_20x9_notch", "size": Vector2(2400, 1080), "safe": Rect2(120, 0, 2220, 1032), "touch": true},
		{"name": "android_cutout_high_dpi", "size": Vector2(2796, 1290), "safe": Rect2(160, 0, 2476, 1220), "touch": true},
	]
	for p: Dictionary in profiles:
		var phys: Vector2 = p["size"]
		var phys_i := Vector2i(int(phys.x), int(phys.y))
		var raw_safe: Rect2 = p["safe"]
		var safe_i := Rect2i(int(raw_safe.position.x), int(raw_safe.position.y), int(raw_safe.size.x), int(raw_safe.size.y))
		var logical := UiLayout.logical_viewport(phys)
		var safe_log := UiLayout.safe_rect_logical(phys, phys_i, safe_i)
		t.check(safe_log.size.x > 0.0 and safe_log.size.y > 0.0, "%s safe logical positive" % p["name"])
		var touch: Dictionary = {}
		if bool(p["touch"]):
			touch = TouchLayout.compute_layout(logical, safe_log, {"handedness": "right", "button_size": 1.0, "button_alpha": 0.7})
			t.eq(TouchLayout.targets_ok(touch), true, "%s touch >= 48px" % p["name"])
			t.eq(TouchLayout.overlapping_pairs(touch).size(), 0, "%s touch no overlap" % p["name"])
			t.check(UiLayout.inside_safe_area(touch["rects"], safe_log, 1.0), "%s touch inside safe area" % p["name"])
		var hud := UiLayout.hud_layout(logical, safe_log, 1.0, touch)
		t.eq(UiLayout.overlaps(hud["rects"], ["stats", "statuses", "hotbar", "boss_bar", "quest_tracker"]).size(), 0, "%s hud no overlap" % p["name"])
		if bool(p["touch"]):
			t.eq(UiLayout.touch_hud_overlaps(hud, touch).size(), 0, "%s touch vs hud no overlap" % p["name"])
		t.check(UiLayout.inside_safe_area(hud["rects"], safe_log, 1.0), "%s hud inside safe area" % p["name"])


func test_export_security_hygiene(t: Variant) -> void:
	var gi_path := ProjectSettings.globalize_path("res://../.gitignore")
	t.check(FileAccess.file_exists(gi_path), ".gitignore exists")
	var gi := FileAccess.get_file_as_string(gi_path)
	for pattern: String in ["export_presets.cfg", "*.keystore", "*.jks", "*.apk", "*.aab", "*.exe", "*.pck", "keystore.properties"]:
		t.check(gi.contains(pattern), ".gitignore excludes %s" % pattern)

	var tpl_path := ProjectSettings.globalize_path("res://../docs/export_presets.template.cfg")
	t.check(FileAccess.file_exists(tpl_path), "export preset template exists")
	var tpl := FileAccess.get_file_as_string(tpl_path)
	t.check(tpl.contains('keystore/release=""'), "template release keystore path empty")
	t.check(tpl.contains('keystore/release_password=""'), "template release password empty")
	t.check(tpl.contains('permissions/internet=false'), "Android offline build requests no internet permission")
	t.check(tpl.contains("architectures/arm64-v8a=true"), "Android targets arm64-v8a")
	t.check(tpl.contains('gradle_build/min_sdk="26"'), "Android min_sdk targets API 26+")
	t.check(tpl.contains('name="Android arm64-v8a APK"'), "APK preset defined")
	t.check(tpl.contains('name="Android arm64-v8a AAB"'), "AAB preset defined")
	t.check(tpl.contains("gradle_build/export_format=1"), "AAB preset uses export_format=1")
