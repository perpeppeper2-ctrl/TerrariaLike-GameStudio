extends Node
## App shell autoload (last of the five autoloads, ARCHITECTURE.md §5, UI_UX_SPEC.md §5).
## Applies persisted settings live, resolves quality tiers, and exposes accessibility
## policies. Headless tests exercise the policy/state layer only; real window/audio
## output changes are device checks for Phases 7–8.

signal setting_applied(key: String, value: Variant)
signal quality_tier_changed(tier: String)
signal effective_quality_changed(platform_class: String, tier: String, config: Dictionary)
signal locale_changed(locale: String)
signal background_paused_changed(paused: bool)
signal background_save_requested()
signal background_resumed()
signal back_requested()
signal close_requested()
signal input_device_changed(device: String)

const LocalizationServiceScript = preload("res://core/localization_service.gd")
const SettingsStoreScript = preload("res://core/settings_store.gd")

## Budgets from docs/AUDIO_VFX_PLAN.md §6. Android high/medium share particle/light/SFX
## caps and differ in weather density (0.75 / 0.5).
const QUALITY_CONFIGS: Dictionary = {
	"desktop": {
		"high": {"particles": 400, "lights": 48, "sfx_voices": 16, "weather_multiplier": 1.0, "parallax_layers": 3},
		"medium": {"particles": 250, "lights": 24, "sfx_voices": 12, "weather_multiplier": 0.75, "parallax_layers": 2},
		"low": {"particles": 80, "lights": 12, "sfx_voices": 8, "weather_multiplier": 0.25, "parallax_layers": 1},
	},
	"android": {
		"high": {"particles": 250, "lights": 24, "sfx_voices": 12, "weather_multiplier": 0.75, "parallax_layers": 2},
		"medium": {"particles": 250, "lights": 24, "sfx_voices": 12, "weather_multiplier": 0.5, "parallax_layers": 1},
		"low": {"particles": 80, "lights": 12, "sfx_voices": 8, "weather_multiplier": 0.25, "parallax_layers": 1},
	},
}
const QUALITY_TIERS: Array[String] = ["high", "medium", "low"]
const AUDIO_BUSES: Dictionary = {
	"Master": "audio/master_volume",
	"Music": "audio/music_volume",
	"Ambience": "audio/ambience_volume",
	"SFX": "audio/sfx_volume",
	"UI": "audio/ui_volume",
}
const SCREEN_SHAKE_SCALE: Dictionary = {
	"on": 1.0,
	"reduced": 0.5,
	"off": 0.0,
}
const INPUT_DEVICE_KEYBOARD := "keyboard_mouse"
const INPUT_DEVICE_CONTROLLER := "controller"
const INPUT_DEVICE_TOUCH := "touch"

var localization: Variant = null
var store: Node = null
var _background_paused: bool = false
var _in_background: bool = false
var _current_device: String = INPUT_DEVICE_KEYBOARD
var _applied: Dictionary = {}


func _ready() -> void:
	if localization == null:
		localization = LocalizationServiceScript.new()
	if store == null:
		store = get_node_or_null("/root/SettingsStore")
	if OS.has_feature("android") or OS.has_feature("mobile"):
		_current_device = INPUT_DEVICE_TOUCH
	if not localization.set_locale(String(_store_value("language/locale"))):
		localization.set_locale("en")
	_ensure_audio_buses()
	_apply_all()
	if store != null and not store.setting_changed.is_connected(_on_setting_changed):
		store.setting_changed.connect(_on_setting_changed)


func _store_value(key: String) -> Variant:
	var target: Node = store
	if target == null:
		var loop := Engine.get_main_loop()
		if loop is SceneTree and (loop as SceneTree).root != null:
			target = (loop as SceneTree).root.get_node_or_null("SettingsStore")
	if target != null:
		return target.get_value(key)
	return SettingsStoreScript.DEFAULTS.get(key)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_set_background_paused(true)
		if not _in_background:
			_in_background = true
			background_save_requested.emit()
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		var was_bg := _in_background
		_in_background = false
		_set_background_paused(false)
		if was_bg:
			background_resumed.emit()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back_requested.emit()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		close_requested.emit()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		set_current_device(INPUT_DEVICE_TOUCH)
	elif event is InputEventJoypadButton or event is InputEventJoypadMotion:
		set_current_device(INPUT_DEVICE_CONTROLLER)
	elif event is InputEventKey:
		set_current_device(INPUT_DEVICE_KEYBOARD)
	elif event is InputEventMouseButton or event is InputEventMouseMotion:
		# Touch devices synthesize mouse events (device -1); keep the touch device active.
		if event.device != InputEvent.DEVICE_ID_EMULATION:
			set_current_device(INPUT_DEVICE_KEYBOARD)


static func platform_class_from_features(android_feature: bool) -> String:
	return "android" if android_feature else "desktop"


func platform_class() -> String:
	return platform_class_from_features(OS.has_feature("android"))


func physical_memory_mb() -> int:
	var info: Dictionary = OS.get_memory_info()
	return int(int(info.get("physical", 0)) / (1024 * 1024))


## "auto" chooses high on desktop and a memory-based tier on Android.
static func resolve_quality_tier(requested: String, platform_name: String, memory_mb: int) -> String:
	if requested in QUALITY_TIERS:
		return requested
	if platform_name == "android":
		if memory_mb >= 6144:
			return "high"
		if memory_mb >= 3072:
			return "medium"
		return "low"
	return "high"


static func quality_config_for(tier: String, platform_name: String) -> Dictionary:
	var platform_configs: Dictionary = QUALITY_CONFIGS.get(platform_name, QUALITY_CONFIGS["desktop"])
	var key := tier if tier in QUALITY_TIERS else "high"
	return (platform_configs[key] as Dictionary).duplicate(true)


func effective_tier() -> String:
	return resolve_quality_tier(
		String(_store_value("display/quality_tier")),
		platform_class(),
		physical_memory_mb()
	)


func quality_config() -> Dictionary:
	var platform_name := platform_class()
	return quality_config_for(effective_tier(), platform_name)


func _apply_all() -> void:
	_apply_audio_buses()
	_apply_locale(String(_store_value("language/locale")))
	_apply_display()
	_applied["screen_shake"] = String(_store_value("display/screen_shake"))
	_applied["damage_numbers"] = bool(_store_value("display/damage_numbers"))
	_applied["ui_scale"] = float(_store_value("ui/ui_scale"))
	emit_signal("effective_quality_changed", platform_class(), effective_tier(), quality_config())


## Public entry for applying a setting changed on a non-autoload SettingsStore instance
## (headless tests and embedded sessions). The autoload path arrives via the store signal.
func apply_setting(key: String, value: Variant) -> void:
	_on_setting_changed(key, value)


func _on_setting_changed(key: String, value: Variant) -> void:
	match key:
		"audio/master_volume", "audio/music_volume", "audio/ambience_volume", "audio/sfx_volume", "audio/ui_volume":
			_apply_audio_buses()
		"language/locale":
			_apply_locale(String(value))
		"display/window_mode", "display/resolution", "display/vsync":
			_apply_display()
		"display/quality_tier":
			emit_signal("quality_tier_changed", effective_tier())
			emit_signal("effective_quality_changed", platform_class(), effective_tier(), quality_config())
		"display/screen_shake":
			_applied["screen_shake"] = String(value)
		"display/damage_numbers":
			_applied["damage_numbers"] = bool(value)
		"ui/ui_scale":
			_applied["ui_scale"] = float(value)
		"audio/pause_on_background":
			if not bool(value):
				_set_background_paused(false)
	setting_applied.emit(key, value)


func _apply_locale(locale: String) -> void:
	if localization == null:
		return
	if not localization.set_locale(locale):
		push_warning("App: locale '%s' unavailable, falling back to 'en'" % locale)
		localization.set_locale("en")
	var effective: String = localization.get_locale()
	_applied["locale"] = effective
	locale_changed.emit(effective)


func _ensure_audio_buses() -> void:
	for bus_name: String in AUDIO_BUSES:
		if bus_name == "Master" or AudioServer.get_bus_index(bus_name) >= 0:
			continue
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, "Master")


func _apply_audio_buses() -> void:
	_ensure_audio_buses()
	for bus_name: String in AUDIO_BUSES:
		var index := AudioServer.get_bus_index(bus_name)
		if index < 0:
			continue
		var key: String = AUDIO_BUSES[bus_name]
		var linear := clampf(float(_store_value(key)), 0.0, 1.0)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(linear, 0.0001)) if linear > 0.0 else -80.0)
		AudioServer.set_bus_mute(index, linear <= 0.0)
	_applied["audio"] = true


func _apply_display() -> void:
	var mode := String(_store_value("display/window_mode"))
	var resolution := String(_store_value("display/resolution"))
	var vsync := bool(_store_value("display/vsync"))
	_applied["window_mode"] = mode
	_applied["resolution"] = resolution
	_applied["vsync"] = vsync
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	)
	match mode:
		"fullscreen":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		"borderless":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var parts := resolution.split("x")
			if parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int():
				DisplayServer.window_set_size(Vector2i(int(parts[0]), int(parts[1])))


func applied_display() -> Dictionary:
	return {
		"window_mode": String(_applied.get("window_mode", "windowed")),
		"resolution": String(_applied.get("resolution", "1280x720")),
		"vsync": bool(_applied.get("vsync", true)),
	}


func applied_audio_volume_db(bus_name: String) -> float:
	var index := AudioServer.get_bus_index(bus_name)
	return AudioServer.get_bus_volume_db(index) if index >= 0 else 0.0


func _set_background_paused(paused: bool) -> void:
	var next := paused and bool(_store_value("audio/pause_on_background"))
	if next == _background_paused:
		return
	_background_paused = next
	background_paused_changed.emit(_background_paused)


func is_background_paused() -> bool:
	return _background_paused


func is_in_background() -> bool:
	return _in_background


func screen_shake_scale() -> float:
	return float(SCREEN_SHAKE_SCALE.get(String(_store_value("display/screen_shake")), 1.0))


func damage_numbers_enabled() -> bool:
	return bool(_store_value("display/damage_numbers"))


func ui_scale() -> float:
	return clampf(float(_store_value("ui/ui_scale")), 0.8, 1.5)


func touch_constraints() -> Dictionary:
	return {
		"handedness": String(_store_value("controls/touch_handedness")),
		"button_size": float(_store_value("ui/touch_button_size")),
		"button_alpha": float(_store_value("ui/touch_button_alpha")),
		"custom_positions": (_store_value("controls/touch_layout") as Dictionary).duplicate(true),
	}


func accessibility() -> Dictionary:
	return {
		"high_contrast": bool(_store_value("accessibility/high_contrast")),
		"colorblind_cues": bool(_store_value("accessibility/colorblind_cues")),
		"captions": bool(_store_value("accessibility/captions")),
		"vibration": bool(_store_value("accessibility/vibration")),
		"flashing_reduction": bool(_store_value("accessibility/flashing_reduction")),
		"screen_shake_scale": screen_shake_scale(),
		"damage_numbers": damage_numbers_enabled(),
		"ui_scale": ui_scale(),
	}


func current_device() -> String:
	return _current_device


func set_current_device(device: String) -> void:
	if not (device in [INPUT_DEVICE_KEYBOARD, INPUT_DEVICE_CONTROLLER, INPUT_DEVICE_TOUCH]):
		return
	if device == _current_device:
		return
	_current_device = device
	input_device_changed.emit(_current_device)


func t(key: String, args: Variant = []) -> String:
	if localization == null:
		return key
	return localization.t(key, args)
