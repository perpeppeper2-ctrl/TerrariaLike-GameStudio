extends Node
## App-level settings store (ARCHITECTURE.md §5, UI_UX_SPEC.md §5).
## Versioned key/value store with defaults, validated load/save, and atomic disk swaps.
## Missing or invalid values fall back to defaults without rejecting the rest of the file.

signal setting_changed(key: String, value: Variant)

const DEFAULT_PATH := "user://settings.cfg"
const SCHEMA_VERSION := 1

const DEFAULTS: Dictionary = {
	"meta/schema_version": SCHEMA_VERSION,
	"display/window_mode": "windowed",
	"display/resolution": "1280x720",
	"display/vsync": true,
	"display/quality_tier": "auto",
	"display/screen_shake": "on",
	"display/damage_numbers": true,
	"ui/ui_scale": 1.0,
	"ui/touch_button_size": 1.0,
	"ui/touch_button_alpha": 0.75,
	"audio/master_volume": 0.8,
	"audio/music_volume": 0.7,
	"audio/ambience_volume": 0.8,
	"audio/sfx_volume": 0.9,
	"audio/ui_volume": 0.8,
	"audio/pause_on_background": true,
	"controls/primary_mode": "hold",
	"controls/aim_mode": "cursor",
	"controls/touch_handedness": "left",
	"controls/touch_layout": {},
	"controls/keyboard_bindings": {},
	"controls/controller_bindings": {},
	"accessibility/high_contrast": false,
	"accessibility/colorblind_cues": true,
	"accessibility/captions": true,
	"accessibility/vibration": true,
	"accessibility/flashing_reduction": true,
	"language/locale": "en",
	"gameplay/confirm_delete": true,
	"gameplay/tutorial_hints": true,
}

const VALUE_RANGES: Dictionary = {
	"audio/master_volume": Vector2(0.0, 1.0),
	"audio/music_volume": Vector2(0.0, 1.0),
	"audio/ambience_volume": Vector2(0.0, 1.0),
	"audio/sfx_volume": Vector2(0.0, 1.0),
	"audio/ui_volume": Vector2(0.0, 1.0),
	"ui/ui_scale": Vector2(0.8, 1.5),
	"ui/touch_button_size": Vector2(0.9, 1.5),
	"ui/touch_button_alpha": Vector2(0.2, 1.0),
}

const ENUM_VALUES: Dictionary = {
	"display/window_mode": ["windowed", "borderless", "fullscreen"],
	"display/quality_tier": ["auto", "high", "medium", "low"],
	"display/screen_shake": ["on", "reduced", "off"],
	"controls/primary_mode": ["hold", "toggle"],
	"controls/aim_mode": ["cursor", "stick", "drag"],
	"controls/touch_handedness": ["left", "right"],
	"language/locale": ["en", "th"],
}

const TOUCH_LAYOUT_KEYS: Array[String] = [
	"move_pad", "jump", "primary", "secondary", "interact", "dash",
	"skill_1", "skill_2", "bag", "map", "pause",
]

var _values: Dictionary = {}


func _ready() -> void:
	_values = DEFAULTS.duplicate(true)
	load_settings()


func reset_to_defaults() -> void:
	_values = DEFAULTS.duplicate(true)


## Resets every key under `prefix` (e.g. "controls/") to its default and emits changes.
func reset_prefix(prefix: String) -> void:
	for key: String in DEFAULTS:
		if key.begins_with(prefix):
			set_value(key, DEFAULTS[key])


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
		# Vector2 components are 32-bit; allow tiny epsilon so exact float bounds like 0.8 pass.
		if raw < float(range_pair.x) - 0.0001 or raw > float(range_pair.y) + 0.0001:
			return null
	if ENUM_VALUES.has(key) and not (String(raw) in (ENUM_VALUES[key] as Array)):
		return null
	if key == "meta/schema_version" and int(raw) != SCHEMA_VERSION:
		return null
	if key == "display/resolution" and not _valid_resolution(String(raw)):
		return null
	if key == "controls/touch_layout":
		return _sanitize_touch_layout(raw)
	if key == "controls/keyboard_bindings" or key == "controls/controller_bindings":
		return _sanitize_bindings(raw, key.ends_with("keyboard_bindings"))
	return raw


func _valid_resolution(value: String) -> bool:
	var parts := value.split("x")
	if parts.size() != 2:
		return false
	if not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return false
	var w := int(parts[0])
	var h := int(parts[1])
	return w >= 640 and w <= 7680 and h >= 360 and h <= 4320


func _sanitize_touch_layout(raw: Dictionary) -> Variant:
	var out: Dictionary = {}
	for k: Variant in raw:
		if typeof(k) != TYPE_STRING and typeof(k) != TYPE_STRING_NAME:
			return null
		var name := String(k)
		if not (name in TOUCH_LAYOUT_KEYS):
			return null
		var pos: Variant = raw[k]
		if typeof(pos) != TYPE_VECTOR2:
			return null
		var v: Vector2 = pos
		if is_nan(v.x) or is_nan(v.y) or is_inf(v.x) or is_inf(v.y):
			return null
		if v.x < 0.0 or v.x > 1.0 or v.y < 0.0 or v.y > 1.0:
			return null
		out[name] = v
	return out


func _sanitize_bindings(raw: Dictionary, is_keyboard: bool) -> Variant:
	var out: Dictionary = {}
	for k: Variant in raw:
		if typeof(k) != TYPE_STRING:
			return null
		var action := String(k)
		var v: Variant = raw[k]
		if is_keyboard:
			if not InputBindings.is_valid_keyboard_binding(action, v):
				return null
			var d: Dictionary = v
			out[action] = {"kind": String(d["kind"]), "code": int(d["code"])}
		else:
			if not InputBindings.is_valid_controller_binding(action, v):
				return null
			out[action] = int(v)
	return out
