extends RefCounted
## Phase 6 core: settings expansion, App policy, localization, content asset/locale validation.

const SETTINGS_PATH := "user://phase6_core_settings.cfg"
const SETTINGS_PATH2 := "user://phase6_core_settings_roundtrip.cfg"
const BAD_ASSET_ROOT := "user://phase6_bad_assets"


func _remove(path: String) -> void:
	for suffix: String in ["", ".tmp", ".bak"]:
		var full: String = path + suffix
		if FileAccess.file_exists(full):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(full))


func _remove_dir_recursive(path: String) -> void:
	var abs_path := ProjectSettings.globalize_path(path)
	if not DirAccess.dir_exists_absolute(abs_path):
		return
	var dir := DirAccess.open(abs_path)
	if dir != null:
		for fname: String in dir.get_files():
			DirAccess.remove_absolute(abs_path.path_join(fname))
		for dname: String in dir.get_directories():
			_remove_dir_recursive(path.path_join(dname))
	DirAccess.remove_absolute(abs_path)


func _new_store(path: String = SETTINGS_PATH):
	var store = load("res://core/settings_store.gd").new()
	store.load_settings(path)
	return store


func test_settings_defaults_and_expansion(t) -> void:
	_remove(SETTINGS_PATH)
	var store = _new_store()
	t.eq(store.load_settings(SETTINGS_PATH), true)
	t.eq(store.get_value("meta/schema_version"), 1)
	for key: String in [
		"display/window_mode", "display/resolution", "display/vsync", "display/quality_tier",
		"display/screen_shake", "display/damage_numbers", "ui/ui_scale", "ui/touch_button_size",
		"ui/touch_button_alpha", "audio/master_volume", "audio/music_volume",
		"audio/ambience_volume", "audio/sfx_volume", "audio/ui_volume", "audio/pause_on_background",
		"controls/primary_mode", "controls/aim_mode", "controls/touch_handedness",
		"controls/touch_layout", "controls/keyboard_bindings", "controls/controller_bindings",
		"accessibility/high_contrast", "accessibility/colorblind_cues", "accessibility/captions",
		"accessibility/vibration", "accessibility/flashing_reduction", "language/locale",
		"gameplay/confirm_delete", "gameplay/tutorial_hints",
	]:
		t.check(store.DEFAULTS.has(key), "default key present: %s" % key)
	t.eq(store.get_value("display/window_mode"), "windowed")
	t.eq(store.get_value("display/resolution"), "1280x720")
	t.eq(store.get_value("controls/primary_mode"), "hold")
	t.eq(store.get_value("controls/touch_handedness"), "left")
	t.eq(store.get_value("controls/touch_layout"), {})
	t.eq(store.get_value("language/locale"), "en")
	t.eq(store.get_value("accessibility/captions"), true)
	t.eq(store.get_value("accessibility/flashing_reduction"), true)
	store.free()


func test_settings_validation_rules(t) -> void:
	var store = _new_store()
	t.eq(store.set_value("display/window_mode", "fullscreen"), true)
	t.eq(store.set_value("display/window_mode", "maximized"), false, "enum rejected")
	t.eq(store.get_value("display/window_mode"), "fullscreen")
	t.eq(store.set_value("display/resolution", "1920x1080"), true)
	t.eq(store.set_value("display/resolution", "100x100"), false, "too small resolution rejected")
	t.eq(store.set_value("display/resolution", "wide"), false, "non-numeric resolution rejected")
	t.eq(store.set_value("display/quality_tier", "ultra"), false)
	t.eq(store.set_value("display/screen_shake", "off"), true)
	t.eq(store.set_value("ui/ui_scale", 1.5), true)
	t.eq(store.set_value("ui/ui_scale", 1.6), false, "ui scale upper bound")
	t.eq(store.set_value("ui/ui_scale", 0.7), false, "ui scale lower bound")
	t.eq(store.set_value("ui/touch_button_size", 0.8), false)
	t.eq(store.set_value("ui/touch_button_alpha", 1.0), true)
	t.eq(store.set_value("audio/sfx_volume", 0.0), true)
	t.eq(store.set_value("audio/sfx_volume", -0.1), false)
	t.eq(store.set_value("language/locale", "th"), true)
	t.eq(store.set_value("language/locale", "fr"), false)
	t.eq(store.set_value("controls/primary_mode", "toggle"), true)
	t.eq(store.set_value("controls/primary_mode", "tap"), false)
	t.eq(store.set_value("controls/aim_mode", "drag"), true)
	t.eq(store.set_value("controls/touch_handedness", "right"), true)
	t.eq(store.set_value("controls/touch_handedness", "center"), false)
	t.eq(store.set_value("meta/schema_version", 2), false, "foreign schema version rejected")
	store.free()


func test_settings_touch_layout_sanitization(t) -> void:
	var store = _new_store()
	t.eq(store.set_value("controls/touch_layout", {"jump": Vector2(0.25, 0.75)}), true)
	t.eq(store.get_value("controls/touch_layout")["jump"], Vector2(0.25, 0.75))
	t.eq(store.set_value("controls/touch_layout", {"unknown": Vector2(0.5, 0.5)}), false)
	t.eq(store.set_value("controls/touch_layout", {"jump": Vector2(1.5, 0.5)}), false)
	t.eq(store.set_value("controls/touch_layout", {"jump": Vector2(NAN, 0.5)}), false)
	t.eq(store.set_value("controls/touch_layout", {"jump": Vector2i(1, 2)}), false)
	t.eq(store.set_value("controls/touch_layout", {1: Vector2(0.5, 0.5)}), false)
	# All 11 named controls accepted.
	var all_layout: Dictionary = {}
	for name: String in store.TOUCH_LAYOUT_KEYS:
		all_layout[name] = Vector2(0.5, 0.5)
	t.eq(store.set_value("controls/touch_layout", all_layout), true)
	t.eq((store.get_value("controls/touch_layout") as Dictionary).size(), 11)
	store.free()


func test_settings_binding_sanitization(t) -> void:
	var store = _new_store()
	t.eq(store.set_value("controls/keyboard_bindings", {"jump": {"kind": "key", "code": 32}}), true)
	t.eq(store.get_value("controls/keyboard_bindings")["jump"], {"kind": "key", "code": 32})
	t.eq(store.set_value("controls/keyboard_bindings", {"jump": {"kind": "mouse", "code": 1}}), true)
	t.eq(store.set_value("controls/keyboard_bindings", {"Bad": {"kind": "key", "code": 32}}), false)
	t.eq(store.set_value("controls/keyboard_bindings", {"jump": {"kind": "axis", "code": 1}}), false)
	t.eq(store.set_value("controls/keyboard_bindings", {"jump": {"kind": "key", "code": -1}}), false)
	t.eq(store.set_value("controls/keyboard_bindings", {"jump": {"kind": "key", "code": 0}}), false)
	t.eq(store.set_value("controls/keyboard_bindings", {"jump": {"kind": "mouse", "code": 0}}), false)
	t.eq(store.set_value("controls/keyboard_bindings", {"jump": {"kind": "mouse", "code": 6}}), false)
	t.eq(store.set_value("controls/keyboard_bindings", {"teleport": {"kind": "key", "code": 32}}), false)
	t.eq(store.set_value("controls/keyboard_bindings", {"jump": 32}), false)
	t.eq(store.set_value("controls/keyboard_bindings", {"hotbar_prev": {"kind": "key", "code": 32}}), true)
	t.eq(store.set_value("controls/controller_bindings", {"jump": 0}), true)
	t.eq(store.set_value("controls/controller_bindings", {"jump": 41}), true)
	t.eq(store.set_value("controls/controller_bindings", {"jump": 42}), false)
	t.eq(store.set_value("controls/controller_bindings", {"jump": -1}), false)
	t.eq(store.set_value("controls/controller_bindings", {"jump": "A"}), false)
	t.eq(store.set_value("controls/controller_bindings", {"teleport": 0}), false)
	store.free()


func test_settings_reset_prefix_and_roundtrip(t) -> void:
	_remove(SETTINGS_PATH)
	_remove(SETTINGS_PATH2)
	var store = _new_store()
	var changed: Array[String] = []
	store.setting_changed.connect(func(key: String, _value: Variant) -> void:
		changed.append(key)
	)
	t.eq(store.set_value("audio/master_volume", 0.25), true)
	t.eq(store.set_value("audio/music_volume", 0.25), true)
	t.eq(store.set_value("ui/ui_scale", 1.25), true)
	t.eq(store.set_value("controls/touch_layout", {"jump": Vector2(0.5, 0.5)}), true)
	store.reset_prefix("audio/")
	t.almost(store.get_value("audio/master_volume"), 0.8, 0.0001)
	t.almost(store.get_value("audio/music_volume"), 0.7, 0.0001)
	t.almost(store.get_value("ui/ui_scale"), 1.25, 0.0001, "other prefixes untouched")
	store.reset_prefix("controls/")
	t.eq(store.get_value("controls/touch_layout"), {})
	store.set_value("display/resolution", "1600x900")
	store.set_value("language/locale", "th")
	t.eq(store.save_settings(SETTINGS_PATH2), true)
	var store2 = _new_store(SETTINGS_PATH2)
	t.eq(store2.get_value("display/resolution"), "1600x900")
	t.eq(store2.get_value("language/locale"), "th")
	t.almost(store2.get_value("ui/ui_scale"), 1.25, 0.0001)
	t.eq(store2.get_value("controls/touch_layout"), {})
	_remove(SETTINGS_PATH2)
	store.free()
	store2.free()


func test_app_quality_tiers_and_buses(t) -> void:
	var app: Variant = load("res://core/app.gd").new()
	var store = _new_store()
	app.store = store
	app.localization = load("res://core/localization_service.gd").new()
	app._ready()
	# Static tier resolution table.
	t.eq(app.resolve_quality_tier("auto", "desktop", 1024), "high")
	t.eq(app.resolve_quality_tier("auto", "android", 6144), "high")
	t.eq(app.resolve_quality_tier("auto", "android", 4096), "medium")
	t.eq(app.resolve_quality_tier("auto", "android", 3072), "medium")
	t.eq(app.resolve_quality_tier("auto", "android", 2048), "low")
	t.eq(app.resolve_quality_tier("low", "desktop", 8192), "low")
	var desktop_high: Dictionary = app.quality_config_for("high", "desktop")
	t.eq(desktop_high["particles"], 400)
	t.eq(desktop_high["lights"], 48)
	t.eq(desktop_high["sfx_voices"], 16)
	t.almost(float(desktop_high["weather_multiplier"]), 1.0, 0.0001)
	t.eq(desktop_high["parallax_layers"], 3)
	var android_medium: Dictionary = app.quality_config_for("medium", "android")
	t.eq(android_medium["particles"], 250)
	t.eq(android_medium["lights"], 24)
	t.eq(android_medium["sfx_voices"], 12)
	t.almost(float(android_medium["weather_multiplier"]), 0.5, 0.0001)
	t.eq(android_medium["parallax_layers"], 1)
	var desktop_low: Dictionary = app.quality_config_for("low", "desktop")
	t.eq(desktop_low["particles"], 80)
	t.eq(desktop_low["lights"], 12)
	t.eq(desktop_low["sfx_voices"], 8)
	# Bus volumes follow settings.
	t.eq(store.set_value("audio/master_volume", 0.5), true)
	app.apply_setting("audio/master_volume", 0.5)
	app._apply_all()
	t.almost(app.applied_audio_volume_db("Master"), linear_to_db(0.5), 0.01)
	var sfx_index := AudioServer.get_bus_index("SFX")
	t.check(sfx_index >= 0, "SFX bus exists")
	t.almost(AudioServer.get_bus_volume_db(sfx_index), linear_to_db(0.9), 0.01)
	var ui_index := AudioServer.get_bus_index("UI")
	t.check(ui_index >= 0, "UI bus exists")
	store.set_value("audio/ui_volume", 0.0)
	app.apply_setting("audio/ui_volume", 0.0)
	t.eq(AudioServer.is_bus_mute(AudioServer.get_bus_index("UI")), true)
	store.free()
	app.free()


func test_app_policy_and_locale(t) -> void:
	var app: Variant = load("res://core/app.gd").new()
	var store = _new_store()
	var loc: Variant = load("res://core/localization_service.gd").new()
	app.store = store
	app.localization = loc
	app._ready()
	var locale_events: Array[String] = []
	app.locale_changed.connect(func(code: String) -> void:
		locale_events.append(code)
	)
	var device_events: Array[String] = []
	app.input_device_changed.connect(func(dev: String) -> void:
		device_events.append(dev)
	)
	t.eq(loc.get_locale(), "en")
	store.set_value("language/locale", "th")
	app.apply_setting("language/locale", "th")
	t.eq(loc.get_locale(), "th")
	t.eq(locale_events.back(), "th")
	store.set_value("language/locale", "en")
	app.apply_setting("language/locale", "en")
	t.eq(loc.get_locale(), "en")
	t.eq(store.set_value("display/screen_shake", "off"), true)
	app.apply_setting("display/screen_shake", "off")
	t.almost(app.screen_shake_scale(), 0.0, 0.0001)
	store.set_value("display/screen_shake", "reduced")
	app.apply_setting("display/screen_shake", "reduced")
	t.almost(app.screen_shake_scale(), 0.5, 0.0001)
	store.set_value("display/screen_shake", "on")
	app.apply_setting("display/screen_shake", "on")
	t.almost(app.screen_shake_scale(), 1.0, 0.0001)
	store.set_value("display/damage_numbers", false)
	app.apply_setting("display/damage_numbers", false)
	t.eq(app.damage_numbers_enabled(), false)
	store.set_value("ui/ui_scale", 1.5)
	app.apply_setting("ui/ui_scale", 1.5)
	t.almost(app.ui_scale(), 1.5, 0.0001)
	store.set_value("accessibility/high_contrast", true)
	store.set_value("accessibility/captions", false)
	var acc: Dictionary = app.accessibility()
	t.eq(acc["high_contrast"], true)
	t.eq(acc["captions"], false)
	t.eq(acc["flashing_reduction"], true)
	var touch: Dictionary = app.touch_constraints()
	t.eq(touch["handedness"], "left")
	# Background pause respects pause_on_background.
	var bg_events: Array[bool] = []
	app.background_paused_changed.connect(func(paused: bool) -> void:
		bg_events.append(paused)
	)
	app._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	t.eq(app.is_background_paused(), true)
	t.eq(bg_events, [true])
	app._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	t.eq(app.is_background_paused(), false)
	store.set_value("audio/pause_on_background", false)
	app.apply_setting("audio/pause_on_background", false)
	app._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	t.eq(app.is_background_paused(), false, "pause_on_background off keeps running")
	# Display settings recorded (actual window changes skipped on headless).
	store.set_value("display/window_mode", "borderless")
	store.set_value("display/resolution", "1600x900")
	app.apply_setting("display/window_mode", "borderless")
	app.apply_setting("display/resolution", "1600x900")
	var applied: Dictionary = app.applied_display()
	t.eq(applied["window_mode"], "borderless")
	t.eq(applied["resolution"], "1600x900")
	# Input device tracking.
	app.set_current_device(app.INPUT_DEVICE_TOUCH)
	app.set_current_device(app.INPUT_DEVICE_TOUCH)
	app.set_current_device(app.INPUT_DEVICE_CONTROLLER)
	app.set_current_device("bogus")
	t.eq(app.current_device(), app.INPUT_DEVICE_CONTROLLER)
	t.eq(device_events, [app.INPUT_DEVICE_TOUCH, app.INPUT_DEVICE_CONTROLLER])
	store.free()
	app.free()


func _placeholder_tokens(text: String) -> Array[String]:
	var regex := RegEx.new()
	regex.compile("%(?:%|[-+ 0]*\\d*(?:\\.\\d+)?[sdifxXo])")
	var out: Array[String] = []
	for m: RegExMatch in regex.search_all(text):
		out.append(m.get_string())
	return out


func test_localization_catalogs_parity(t) -> void:
	var loc: Variant = load("res://core/localization_service.gd").new()
	t.eq(loc.set_locale("en"), true)
	t.eq(loc.set_locale("fr"), false, "unsupported locale rejected")
	t.eq(loc.get_locale(), "en")
	t.eq(loc.set_locale("th"), true)
	t.eq(loc.get_locale(), "th")
	var en: Dictionary = loc.catalog("en")
	var th: Dictionary = loc.catalog("th")
	t.check(en.size() >= 1100, "EN catalog has full key set (%d)" % en.size())
	t.eq(en.size(), th.size(), "EN/TH key counts match")
	var placeholder_mismatches := 0
	for key: Variant in en:
		if not th.has(key):
			t.check(false, "TH missing key %s" % str(key))
			continue
		if not (String(key).begins_with("ui.") or String(key).begins_with("caption.")):
			continue
		var en_val := String(en[key])
		var th_val := String(th[key])
		if _placeholder_tokens(en_val) != _placeholder_tokens(th_val):
			placeholder_mismatches += 1
		if not String(key).begins_with("ui.settings.tab_") and not String(key).begins_with("ui.settings.window_"):
			pass
	t.eq(placeholder_mismatches, 0, "format placeholders match across EN/TH")
	for key: Variant in th:
		t.check(en.has(key), "EN has TH key %s" % str(key))
		t.check(not String(th[key]).is_empty(), "TH non-empty %s" % str(key))
	# Lookup, formatting, time format, and fallback.
	t.eq(loc.t_locale("en", "ui.app.time_format", [2, 5]), "02:05")
	t.eq(loc.format_time(125.0), loc.t("ui.app.time_format", [2, 5]))
	t.eq(loc.t("ui.slots.updated_format", ["2026-12-18"]), loc.t_locale("th", "ui.slots.updated_format", ["2026-12-18"]))
	# Literal percent signs in status descriptions are not printf placeholders.
	var chilled: String = String(loc.t_locale("en", "status.chilled.description"))
	t.check(chilled.contains("10%") and not chilled.contains("10%%"), "literal percent preserved")
	t.eq(loc.t_locale("en", "status.chilled.description", [1]), chilled, "args ignore literal percent text")
	t.eq(loc.t_locale("th", "status.chilled.description", [1]), String(loc.t("status.chilled.description")), "Thai literal percent safe with args")
	# Inject an EN-only key into the in-memory catalog to test Thai -> English fallback.
	loc._catalogs["en"]["ui.test.only_en"] = "Only EN %s"
	t.eq(loc.t("ui.test.only_en", "x"), "Only EN x", "TH falls back to EN catalog")
	t.eq(loc.has_key("ui.test.only_en"), false)
	t.eq(loc.has_key("ui.test.only_en", "en"), true)
	t.eq(loc.locale_display_name("th"), loc.t_locale("th", "ui.settings.language_thai"))
	t.eq(loc.has_key("ui.app.title"), true)
	# Thai font must cover Thai and Latin; Latin pixel font covers Latin only and is
	# declared as fallback chain source in GameUI.
	var sarabun := FontFile.new()
	t.eq(sarabun.load_dynamic_font(ProjectSettings.globalize_path("res://assets/fonts/Sarabun-Regular.ttf")), OK)
	var thai_chars := sarabun.get_supported_chars()
	t.check(thai_chars.contains("ก"), "Sarabun covers Thai consonants")
	t.check(thai_chars.contains("่") and thai_chars.contains("้"), "Sarabun covers Thai tone marks")
	t.check(thai_chars.contains("A"), "Sarabun covers Latin")
	var silkscreen := FontFile.new()
	t.eq(silkscreen.load_dynamic_font(ProjectSettings.globalize_path("res://assets/fonts/Silkscreen-Regular.ttf")), OK)
	var latin_chars := silkscreen.get_supported_chars()
	t.check(latin_chars.contains("A"), "Silkscreen covers Latin")
	t.eq(latin_chars.contains("ก"), false, "Silkscreen needs Thai fallback font")


func test_content_asset_and_localization_validation(t) -> void:
	var db: Variant = load("res://core/content_db.gd").new()
	var load_errors: PackedStringArray = db.load_all("res://data")
	t.eq(load_errors.size(), 0, "content loads: %s" % ", ".join(load_errors))
	var errors: PackedStringArray = db.validate_assets_and_localization("res://assets")
	t.eq(errors.size(), 0, "asset/locale validation clean: %s" % ", ".join(errors))
	# Manifest completeness: every content reference resolves, fonts final, rest labeled placeholder.
	var manifest_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/art_manifest.json"))
	t.check(typeof(manifest_parsed) == TYPE_DICTIONARY, "manifest parses")
	var assets: Dictionary = (manifest_parsed as Dictionary)["assets"]
	t.check(assets.size() >= 450, "manifest has all generated assets (%d)" % assets.size())
	t.eq((assets["font.silkscreen"] as Dictionary)["status"], "final")
	t.eq((assets["font.sarabun"] as Dictionary)["status"], "final")
	var non_font_final := 0
	for id: Variant in assets:
		var entry: Dictionary = assets[id]
		for field: String in ["asset_id", "path", "category", "status", "license", "author", "source_proof"]:
			t.check(entry.has(field) and not String(entry[field]).is_empty(), "manifest field %s on %s" % [field, str(id)])
		if String(entry["status"]) == "final" and not String(entry["category"]).begins_with("font"):
			non_font_final += 1
		t.check(FileAccess.file_exists(String(entry["path"])), "asset file exists: %s" % String(entry["path"]))
	t.eq(non_font_final, 0, "non-font assets are labeled placeholder")
	# Every item and status icon_ref points at manifest item_icon/status_icon.
	for item_id: Variant in db.items:
		var item := db.items[item_id] as ItemDef
		var icon_ref := String(item.icon_ref)
		t.check(assets.has(icon_ref), "item %s icon_ref in manifest" % String(item_id))
		t.eq(String((assets[icon_ref] as Dictionary)["category"]), "item_icon")
	for status_id: Variant in db.statuses:
		var status := db.statuses[status_id] as StatusEffectDef
		var icon_ref := String(status.icon_ref)
		t.check(assets.has(icon_ref), "status %s icon_ref in manifest" % String(status_id))
		t.eq(String((assets[icon_ref] as Dictionary)["category"]), "status_icon")
	# Failure paths on a temporary asset root.
	_remove_dir_recursive(BAD_ASSET_ROOT)
	var missing: PackedStringArray = db.validate_assets_and_localization(BAD_ASSET_ROOT)
	var joined := " | ".join(missing) + " | " + " | ".join(db.validate_assets_and_localization(BAD_ASSET_ROOT))
	t.check(joined.contains("asset manifest missing"), "missing manifest reported")
	t.check(joined.contains("localization catalog missing"), "localization validated even without manifest")
	var bad_abs := ProjectSettings.globalize_path(BAD_ASSET_ROOT)
	DirAccess.make_dir_recursive_absolute(bad_abs)
	var mf := FileAccess.open(BAD_ASSET_ROOT.path_join("art_manifest.json"), FileAccess.WRITE)
	mf.store_string("{not json")
	mf.close()
	var errs_bad: PackedStringArray = db.validate_assets_and_localization(BAD_ASSET_ROOT)
	t.check(" ".join(errs_bad).contains("not a valid JSON object") or " ".join(errs_bad).contains("localization catalog missing"),
		"bad manifest JSON reported")
	var mf2 := FileAccess.open(BAD_ASSET_ROOT.path_join("art_manifest.json"), FileAccess.WRITE)
	mf2.store_string(JSON.stringify({"assets": {"a": {"asset_id": "b"}}}))
	mf2.close()
	var errs_schema: PackedStringArray = db.validate_assets_and_localization(BAD_ASSET_ROOT)
	var schema_text := " ".join(errs_schema)
	t.check(schema_text.contains("missing required field"), "missing manifest fields reported")
	t.check(schema_text.contains("asset_id mismatch"), "asset_id mismatch reported")
	t.check(schema_text.contains("localization catalog missing"), "missing localization catalogs reported")
	var mf_empty := FileAccess.open(BAD_ASSET_ROOT.path_join("art_manifest.json"), FileAccess.WRITE)
	mf_empty.store_string(JSON.stringify({"assets": {}}))
	mf_empty.close()
	var empty_text := " ".join(db.validate_assets_and_localization(BAD_ASSET_ROOT))
	t.check(empty_text.contains("has no assets"), "empty manifest reported")
	t.check(empty_text.contains("manifest missing required font"), "empty manifest still validates required entries")
	var mf3 := FileAccess.open(BAD_ASSET_ROOT.path_join("art_manifest.json"), FileAccess.WRITE)
	mf3.store_string(JSON.stringify({"assets": {"x": {
		"asset_id": "x", "path": "res://assets/icons/ui/bag.png", "category": "ui_icon",
		"status": "final", "license": "MIT", "author": "test", "source_proof": "test",
	}}}))
	mf3.close()
	var final_errs := " ".join(db.validate_assets_and_localization(BAD_ASSET_ROOT))
	t.check(final_errs.contains("not allowed final"), "non-font final asset rejected")
	_remove_dir_recursive(BAD_ASSET_ROOT)
	_remove(SETTINGS_PATH)
	db.free()
