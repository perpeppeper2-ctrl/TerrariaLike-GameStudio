extends RefCounted

const TEST_PATH := "user://settings_phase2_test.cfg"
const CORRUPT_PATH := "user://settings_phase2_corrupt.cfg"


func _remove(path: String) -> void:
	for suffix: String in ["", ".tmp", ".bak"]:
		var full: String = path + suffix
		if FileAccess.file_exists(full):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(full))


func _new_store():
	var store = load("res://core/settings_store.gd").new()
	return store


func test_defaults_when_file_missing(t) -> void:
	_remove(TEST_PATH)
	var store = _new_store()
	t.eq(store.load_settings(TEST_PATH), true, "missing file uses defaults")
	t.eq(store.get_value("display/window_mode"), "windowed")
	t.eq(store.get_value("display/vsync"), true)
	t.almost(store.get_value("audio/master_volume"), 0.8, 0.0001)
	t.almost(store.get_value("ui/ui_scale"), 1.0, 0.0001)
	store.free()


func test_set_value_validates_and_signals(t) -> void:
	var store = _new_store()
	store.load_settings(TEST_PATH)
	var events: Array = []
	store.setting_changed.connect(func(key: String, value: Variant) -> void:
		events.append([key, value])
	)
	t.eq(store.set_value("audio/master_volume", 0.5), true)
	t.almost(store.get_value("audio/master_volume"), 0.5, 0.0001)
	t.eq(events.size(), 1)
	t.eq(events[0][0], "audio/master_volume")
	t.almost(events[0][1], 0.5, 0.0001)
	# Same value is a no-op and emits nothing.
	t.eq(store.set_value("audio/master_volume", 0.5), true)
	t.eq(events.size(), 1)
	t.eq(store.set_value("ui/ui_scale", 2.0), false, "out of range rejected")
	t.almost(store.get_value("ui/ui_scale"), 1.0, 0.0001, "value unchanged after rejection")
	t.eq(store.set_value("audio/sfx_volume", "loud"), false, "wrong type rejected")
	t.eq(store.set_value("audio/master_volume", NAN), false, "NaN rejected")
	t.eq(store.set_value("audio/master_volume", INF), false, "INF rejected")
	t.eq(store.set_value("audio/master_volume", -INF), false, "-INF rejected")
	t.almost(store.get_value("audio/master_volume"), 0.5, 0.0001, "value unchanged after non-finite rejection")
	t.eq(store.set_value("unknown/key", 1), false, "unknown key rejected")
	t.eq(store.set_value("display/window_mode", "fullscreen"), true)
	t.eq(store.set_value("display/window_mode", "bogus"), false)
	t.eq(events.size(), 2)
	store.free()


func test_save_and_reload_roundtrip(t) -> void:
	_remove(TEST_PATH)
	var store = _new_store()
	store.load_settings(TEST_PATH)
	store.set_value("audio/music_volume", 0.35)
	store.set_value("ui/ui_scale", 1.25)
	store.set_value("display/vsync", false)
	t.eq(store.save_settings(TEST_PATH), true, "save succeeds")
	t.eq(FileAccess.file_exists(TEST_PATH), true)
	t.eq(FileAccess.file_exists(TEST_PATH + ".tmp"), false, "temp file renamed")
	t.eq(FileAccess.file_exists(TEST_PATH + ".bak"), false, "backup cleaned after success")
	var reloaded = _new_store()
	t.eq(reloaded.load_settings(TEST_PATH), true)
	t.almost(reloaded.get_value("audio/music_volume"), 0.35, 0.0001)
	t.almost(reloaded.get_value("ui/ui_scale"), 1.25, 0.0001)
	t.eq(reloaded.get_value("display/vsync"), false)
	# Overwriting an existing file keeps the new values and leaves no temp/backup.
	store.set_value("audio/music_volume", 0.55)
	t.eq(store.save_settings(TEST_PATH), true, "overwrite save succeeds")
	t.eq(FileAccess.file_exists(TEST_PATH + ".tmp"), false, "temp file removed after overwrite")
	t.eq(FileAccess.file_exists(TEST_PATH + ".bak"), false, "backup removed after overwrite")
	var reloaded_again = _new_store()
	t.eq(reloaded_again.load_settings(TEST_PATH), true)
	t.almost(reloaded_again.get_value("audio/music_volume"), 0.55, 0.0001)
	# A failed write to an invalid target leaves the existing file untouched.
	t.eq(store.save_settings("user://nonexistent_dir_phase2/settings.cfg"), false, "bad target fails")
	var intact = _new_store()
	t.eq(intact.load_settings(TEST_PATH), true, "old file still loads after failed save")
	t.almost(intact.get_value("audio/music_volume"), 0.55, 0.0001)
	store.free()
	reloaded.free()
	reloaded_again.free()
	intact.free()
	_remove(TEST_PATH)


func test_interrupted_swap_recovers_backup(t) -> void:
	_remove(TEST_PATH)
	var store = _new_store()
	store.load_settings(TEST_PATH)
	store.set_value("ui/ui_scale", 1.1)
	t.eq(store.save_settings(TEST_PATH), true)
	t.eq(DirAccess.rename_absolute(
		ProjectSettings.globalize_path(TEST_PATH),
		ProjectSettings.globalize_path(TEST_PATH + ".bak")
	), OK, "simulate interrupted swap")
	var recovered = _new_store()
	t.eq(recovered.load_settings(TEST_PATH), true, "backup used when primary missing")
	t.almost(recovered.get_value("ui/ui_scale"), 1.1, 0.0001)
	store.free()
	recovered.free()
	_remove(TEST_PATH)


func test_corrupt_file_falls_back_safely(t) -> void:
	_remove(CORRUPT_PATH)
	var file := FileAccess.open(CORRUPT_PATH, FileAccess.WRITE)
	file.store_string("[broken cfg ???")
	file.close()
	var store = _new_store()
	t.eq(store.load_settings(CORRUPT_PATH), false, "corrupt file reported")
	t.almost(store.get_value("audio/sfx_volume"), 0.9, 0.0001, "defaults restored")
	store.free()
	_remove(CORRUPT_PATH)


func test_invalid_individual_values_fall_back(t) -> void:
	_remove(TEST_PATH)
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master_volume", 1)
	cfg.set_value("audio", "music_volume", 7.0)
	cfg.set_value("audio", "sfx_volume", 0.4)
	cfg.set_value("ui", "ui_scale", 1)
	cfg.set_value("display", "window_mode", "cinema")
	cfg.set_value("display", "vsync", "yes")
	t.eq(cfg.save(TEST_PATH), OK)
	var store = _new_store()
	t.eq(store.load_settings(TEST_PATH), true, "parseable file accepted")
	t.almost(store.get_value("audio/master_volume"), 1.0, 0.0001, "int coerced to float")
	t.almost(store.get_value("audio/music_volume"), 0.7, 0.0001, "out-of-range falls back")
	t.almost(store.get_value("ui/ui_scale"), 1.0, 0.0001, "int ui_scale accepted")
	t.almost(store.get_value("audio/sfx_volume"), 0.4, 0.0001, "valid value kept")
	t.eq(store.get_value("display/window_mode"), "windowed", "bad enum falls back")
	t.eq(store.get_value("display/vsync"), true, "bad type falls back")
	store.free()
	_remove(TEST_PATH)
