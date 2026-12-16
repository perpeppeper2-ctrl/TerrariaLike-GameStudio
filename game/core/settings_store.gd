extends Node
## App-level settings store (ARCHITECTURE.md §5, UI_UX_SPEC.md §5).
## Phase 2 scope: defaults, validated load/save with safe fallback; no window application yet.

signal setting_changed(key: String, value: Variant)

const DEFAULT_PATH := "user://settings.cfg"
const SCHEMA_VERSION := 1

const DEFAULTS: Dictionary = {
	"meta/schema_version": SCHEMA_VERSION,
	"display/window_mode": "windowed",
	"display/vsync": true,
	"audio/master_volume": 0.8,
	"audio/music_volume": 0.7,
	"audio/sfx_volume": 0.9,
	"ui/ui_scale": 1.0,
}

const VALUE_RANGES: Dictionary = {
	"audio/master_volume": Vector2(0.0, 1.0),
	"audio/music_volume": Vector2(0.0, 1.0),
	"audio/sfx_volume": Vector2(0.0, 1.0),
	"ui/ui_scale": Vector2(0.8, 1.5),
}

var _values: Dictionary = {}


func _ready() -> void:
	_values = DEFAULTS.duplicate(true)
	load_settings()


func reset_to_defaults() -> void:
	_values = DEFAULTS.duplicate(true)


func get_value(key: String) -> Variant:
	if not _values.has(key):
		push_error("SettingsStore: unknown key '%s'" % key)
		return DEFAULTS.get(key)
	return _values[key]


func set_value(key: String, value: Variant) -> bool:
	if not DEFAULTS.has(key):
		push_error("SettingsStore: unknown key '%s'" % key)
		return false
	var sanitized: Variant = _sanitize(key, value)
	if typeof(sanitized) == TYPE_NIL:
		push_error("SettingsStore: invalid value for '%s'" % key)
		return false
	if _values.get(key) == sanitized:
		return true
	_values[key] = sanitized
	setting_changed.emit(key, sanitized)
	return true


## Loads from disk. Missing files use defaults and return true; unreadable/corrupt
## files fall back to defaults and return false. Invalid individual values fall back
## to their defaults without rejecting the rest of the file.
func load_settings(path: String = DEFAULT_PATH) -> bool:
	reset_to_defaults()
	var cfg := ConfigFile.new()
	var err := cfg.load(path)
	if err != OK:
		# A previous save may have been interrupted between moving the old file to .bak
		# and moving the new temp file into place.
		if FileAccess.file_exists(path + ".bak"):
			err = cfg.load(path + ".bak")
		if err != OK:
			return err == ERR_FILE_NOT_FOUND
	for key: String in DEFAULTS:
		var section: String = key.get_slice("/", 0)
		var name: String = key.get_slice("/", 1)
		if not cfg.has_section_key(section, name):
			continue
		var raw: Variant = cfg.get_value(section, name)
		var sanitized: Variant = _sanitize(key, raw)
		if typeof(sanitized) != TYPE_NIL:
			_values[key] = sanitized
	return true


## Writes a temp file and swaps it in, keeping the previous file as .bak until the
## new one is in place so a failed rename never leaves the user without settings.
func save_settings(path: String = DEFAULT_PATH) -> bool:
	var cfg := ConfigFile.new()
	for key: String in _values:
		cfg.set_value(key.get_slice("/", 0), key.get_slice("/", 1), _values[key])
	var tmp_path := path + ".tmp"
	var backup_path := path + ".bak"
	if cfg.save(tmp_path) != OK:
		return false
	var target_abs := ProjectSettings.globalize_path(path)
	var tmp_abs := ProjectSettings.globalize_path(tmp_path)
	var backup_abs := ProjectSettings.globalize_path(backup_path)
	var had_target := FileAccess.file_exists(path)
	if had_target:
		if FileAccess.file_exists(backup_path):
			DirAccess.remove_absolute(backup_abs)
		if DirAccess.rename_absolute(target_abs, backup_abs) != OK:
			DirAccess.remove_absolute(tmp_abs)
			return false
	if DirAccess.rename_absolute(tmp_abs, target_abs) != OK:
		if had_target:
			DirAccess.rename_absolute(backup_abs, target_abs)
		DirAccess.remove_absolute(tmp_abs)
		return false
	if had_target and FileAccess.file_exists(backup_path):
		DirAccess.remove_absolute(backup_abs)
	return true


func _sanitize(key: String, raw: Variant) -> Variant:
	var default_value: Variant = DEFAULTS[key]
	if typeof(default_value) == TYPE_FLOAT and typeof(raw) == TYPE_INT:
		raw = float(raw)
	if typeof(default_value) != typeof(raw):
		return null
	if typeof(raw) == TYPE_FLOAT and (is_nan(raw) or is_inf(raw)):
		return null
	if VALUE_RANGES.has(key):
		var range_pair: Vector2 = VALUE_RANGES[key]
		if raw < range_pair.x or raw > range_pair.y:
			return null
	if key == "display/window_mode" and not (raw in ["windowed", "fullscreen"]):
		return null
	if key == "meta/schema_version" and raw != SCHEMA_VERSION:
		return null
	return raw
