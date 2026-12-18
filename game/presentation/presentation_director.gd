class_name PresentationDirector
extends RefCounted
## VFX/animation/lighting/weather budget tracker and accessibility policy
## (docs/AUDIO_VFX_PLAN.md §5–§7, docs/UI_UX_SPEC.md §6). Pure state; no display calls.

const MANIFEST_PATH := "res://assets/art_manifest.json"
const PRIORITY_CRITICAL := "critical"
const PRIORITY_DECOR := "decor"
const MAX_FLASHES_PER_SEC := 3
const FLASH_WINDOW_SEC := 1.0
const WEATHER_DENSITY: Dictionary = {
	"clear": 0.0, "rain": 0.35, "sandstorm": 0.5, "snowfall": 0.35,
	"blizzard": 0.75, "ashfall": 0.45,
}
const TIME_TINT: Dictionary = {
	"dawn": Color(0.92, 0.86, 0.82),
	"day": Color(1.0, 1.0, 1.0),
	"dusk": Color(0.92, 0.74, 0.62),
	"night": Color(0.52, 0.58, 0.78),
}
const WEATHER_TINT: Dictionary = {
	"clear": Color(1.0, 1.0, 1.0),
	"rain": Color(0.82, 0.88, 0.98),
	"sandstorm": Color(0.96, 0.86, 0.66),
	"snowfall": Color(0.92, 0.96, 1.0),
	"blizzard": Color(0.82, 0.9, 1.0),
	"ashfall": Color(0.82, 0.76, 0.72),
}

var assets: Dictionary = {}
var particle_budget: int = 400
var light_budget: int = 48
var weather_multiplier: float = 1.0
var parallax_budget: int = 3
var screen_shake_scale: float = 1.0
var damage_numbers_enabled: bool = true
var flashing_reduction: bool = true
var high_contrast: bool = false
var colorblind_cues: bool = true
var vibration_enabled: bool = true

var _events: Array = []
var _lights: Dictionary = {}
var _weather_particles: int = 0
var _clock: float = 0.0
var _flash_times: Array[float] = []
var _dropped_decor: int = 0
var _dropped_critical: int = 0
var _spawned_decor: int = 0
var _spawned_critical: int = 0
var _vibration_requests: int = 0


func _init(manifest_path: String = MANIFEST_PATH) -> void:
	load_manifest(manifest_path)


func load_manifest(path: String = MANIFEST_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY or typeof((parsed as Dictionary).get("assets")) != TYPE_DICTIONARY:
		return false
	assets = (parsed as Dictionary)["assets"]
	return true


func configure(quality_config: Dictionary, accessibility: Dictionary = {}) -> void:
	particle_budget = maxi(1, int(quality_config.get("particles", 400)))
	light_budget = maxi(1, int(quality_config.get("lights", 48)))
	weather_multiplier = clampf(float(quality_config.get("weather_multiplier", 1.0)), 0.0, 1.0)
	parallax_budget = maxi(1, int(quality_config.get("parallax_layers", 3)))
	apply_accessibility(accessibility)
	_weather_particles = mini(_weather_particles, int(floor(float(particle_budget) * weather_multiplier)))
	# Trim non-critical events if budgets shrank below current usage.
	while _lights.size() > light_budget:
		_lights.erase(_lights.keys()[_lights.size() - 1])
	_trim_to_budget(true)


func apply_accessibility(accessibility: Dictionary) -> void:
	if accessibility.has("screen_shake_scale"):
		screen_shake_scale = clampf(float(accessibility["screen_shake_scale"]), 0.0, 1.0)
	if accessibility.has("damage_numbers"):
		damage_numbers_enabled = bool(accessibility["damage_numbers"])
	if accessibility.has("flashing_reduction"):
		flashing_reduction = bool(accessibility["flashing_reduction"])
	if accessibility.has("high_contrast"):
		high_contrast = bool(accessibility["high_contrast"])
	if accessibility.has("colorblind_cues"):
		colorblind_cues = bool(accessibility["colorblind_cues"])
	if accessibility.has("vibration"):
		vibration_enabled = bool(accessibility["vibration"])


func spawn_vfx(vfx_id: Variant, opts: Dictionary = {}) -> Dictionary:
	var vid := String(vfx_id)
	var entry: Variant = assets.get(vid)
	if typeof(entry) != TYPE_DICTIONARY or String((entry as Dictionary).get("category", "")) != "vfx":
		return {"ok": false, "error": "unknown_vfx"}
	var critical := String(opts.get("priority", PRIORITY_DECOR)) == PRIORITY_CRITICAL
	var cost := maxi(1, int(opts.get("particles", 8)))
	var lifetime := maxf(0.01, float(opts.get("duration", 0.4)))
	if cost > particle_budget - _weather_particles:
		if critical:
			_dropped_critical += 1
		else:
			_dropped_decor += 1
		return {"ok": false, "dropped": true, "reason": "particle_budget"}
	if critical:
		_evict_decor_for(cost)
		while _over_budget(cost):
			if not _evict_oldest_critical():
				_dropped_critical += 1
				return {"ok": false, "dropped": true, "reason": "particle_budget"}
			_dropped_critical += 1
		_spawned_critical += 1
	else:
		_trim_to_budget(false)
		if _over_budget(cost):
			_dropped_decor += 1
			return {"ok": false, "dropped": true, "reason": "particle_budget"}
		_spawned_decor += 1
	_events.append({
		"vfx_id": vid, "critical": critical, "cost": cost,
		"remaining": lifetime, "duration": lifetime,
	})
	return {"ok": true, "active": _events.size(), "particles": active_particles()}


func _over_budget(extra_cost: int = 0) -> bool:
	return active_particles() + _weather_particles + extra_cost > particle_budget


func _evict_oldest_critical() -> bool:
	for i in _events.size():
		if bool((_events[i] as Dictionary)["critical"]):
			_events.remove_at(i)
			return true
	return false


func _evict_decor_for(cost: int) -> void:
	var idx := 0
	while _over_budget(cost) and idx < _events.size():
		if not bool((_events[idx] as Dictionary)["critical"]):
			_events.remove_at(idx)
			_dropped_decor += 1
		else:
			idx += 1


func _trim_to_budget(include_weather: bool) -> void:
	var load := active_particles() + (weather_particles() if include_weather else 0)
	while load > particle_budget and not _events.is_empty():
		var idx := 0
		while idx < _events.size() and bool((_events[idx] as Dictionary)["critical"]):
			idx += 1
		if idx >= _events.size():
			idx = 0
			_dropped_critical += 1
		else:
			_dropped_decor += 1
		_events.remove_at(idx)
		load = active_particles() + (weather_particles() if include_weather else 0)


## Legacy/current cap on total decorative particles used by weather overlays.
func _weather_cap() -> int:
	return int(floor(float(particle_budget) * weather_multiplier))


func spawn_weather_ambient(weather_id: Variant) -> int:
	var suffix := String(weather_id).trim_prefix("weather.")
	var density := float(WEATHER_DENSITY.get(suffix, 0.0))
	var cap := _weather_cap()
	var wanted := mini(cap, int(floor(float(particle_budget) * density * weather_multiplier)))
	# Weather ambient shares the hard active-particle cap with active VFX.
	_weather_particles = mini(wanted, maxi(0, particle_budget - active_particles()))
	return _weather_particles


func weather_particles() -> int:
	return _weather_particles


func active_particles() -> int:
	var total := 0
	for event: Dictionary in _events:
		total += int(event["cost"])
	return total


func active_vfx_count() -> int:
	return _events.size()


func active_vfx_ids() -> Array[String]:
	var out: Array[String] = []
	for event: Dictionary in _events:
		out.append(String(event["vfx_id"]))
	return out


func tick(delta: float) -> void:
	if delta <= 0.0:
		return
	_clock += delta
	for i in range(_events.size() - 1, -1, -1):
		var event: Dictionary = _events[i]
		event["remaining"] = float(event["remaining"]) - delta
		if float(event["remaining"]) <= 0.0:
			_events.remove_at(i)
	while not _flash_times.is_empty() and _clock - _flash_times[0] >= FLASH_WINDOW_SEC:
		_flash_times.remove_at(0)


func spawned_decor_count() -> int:
	return _spawned_decor


func dropped_decor_count() -> int:
	return _dropped_decor


func dropped_critical_count() -> int:
	return _dropped_critical


func spawned_critical_count() -> int:
	return _spawned_critical


func request_light(light_id: String) -> bool:
	if light_id.is_empty():
		return false
	if _lights.has(light_id):
		return true
	if _lights.size() >= light_budget:
		return false
	_lights[light_id] = true
	return true


func release_light(light_id: String) -> void:
	_lights.erase(light_id)


func active_lights() -> int:
	return _lights.size()


func parallax_layers_for(ref_id: Variant) -> int:
	var entry: Variant = assets.get(String(ref_id))
	var authored := 1
	if typeof(entry) == TYPE_DICTIONARY:
		authored = maxi(1, int((entry as Dictionary).get("layers", 1)))
	return mini(authored, parallax_budget)


func animation_clip(sprite_asset_id: Variant, anim_name: String) -> Dictionary:
	var entry: Variant = assets.get(String(sprite_asset_id))
	if typeof(entry) != TYPE_DICTIONARY or String((entry as Dictionary).get("category", "")) != "sprite":
		return {"ok": false, "error": "unknown_sprite"}
	var anims: Dictionary = (entry as Dictionary).get("animations", {})
	var chosen := anim_name
	if not anims.has(chosen):
		chosen = "idle" if anims.has("idle") else (String(anims.keys()[0]) if not anims.is_empty() else "")
	if chosen.is_empty():
		return {"ok": false, "error": "no_animations"}
	var clip: Dictionary = anims[chosen]
	return {
		"ok": true,
		"asset_id": String(sprite_asset_id),
		"path": String((entry as Dictionary).get("path", "")),
		"frame_size": (entry as Dictionary).get("frame_size", [16, 16]),
		"animation": chosen,
		"row": int(clip.get("row", 0)),
		"frames": maxi(1, int(clip.get("frames", 1))),
		"fps": maxf(0.1, float(clip.get("fps", 8.0))),
		"loop": bool(clip.get("loop", true)),
		"fallback": chosen != anim_name,
	}


func animation_frame(clip: Dictionary, elapsed: float) -> int:
	if not bool(clip.get("ok", false)):
		return 0
	var frames := maxi(1, int(clip.get("frames", 1)))
	var raw := int(floor(maxf(0.0, elapsed) * maxf(0.1, float(clip.get("fps", 8.0)))))
	if bool(clip.get("loop", true)):
		return raw % frames
	return clampi(raw, 0, frames - 1)


func screen_shake_offset(base_strength: float, phase: float, seed_value: int = 0) -> Vector2:
	var magnitude := base_strength * screen_shake_scale
	if magnitude <= 0.0:
		return Vector2.ZERO
	var p := phase + float(seed_value % 97) * 0.13
	return Vector2(sin(p * 37.0), cos(p * 29.0)) * magnitude


## Returns the applied flash strength, or 0 when reduced-flashing blocks it.
func request_flash(strength: float = 1.0) -> float:
	if strength <= 0.0:
		return 0.0
	while not _flash_times.is_empty() and _clock - _flash_times[0] >= FLASH_WINDOW_SEC:
		_flash_times.remove_at(0)
	if flashing_reduction and _flash_times.size() >= MAX_FLASHES_PER_SEC:
		return 0.0
	_flash_times.append(_clock)
	return strength


func flashes_in_window() -> int:
	return _flash_times.size()


func can_show_damage_number() -> bool:
	return damage_numbers_enabled


func vibrate(duration_ms: int = 40) -> bool:
	if not vibration_enabled or duration_ms <= 0:
		return false
	_vibration_requests += 1
	return true


func vibration_requests() -> int:
	return _vibration_requests


func world_tint(segment: String, weather_id: Variant) -> Color:
	var time_color: Color = TIME_TINT.get(segment, Color.WHITE)
	var suffix := String(weather_id).trim_prefix("weather.")
	if suffix.begins_with("clear"):
		suffix = "clear"
	var weather_color: Color = WEATHER_TINT.get(suffix, Color.WHITE)
	return Color(
		time_color.r * weather_color.r,
		time_color.g * weather_color.g,
		time_color.b * weather_color.b,
		1.0
	)
