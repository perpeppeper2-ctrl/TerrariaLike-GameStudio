class_name TimeWeather
extends RefCounted
## Day/night cycle (20-min = 1200 s: 12 day / 1 dusk / 6 night / 1 dawn, starting 08:00 day 1)
## and seeded per-biome weather transitions every 240..480 s with a 5 s warning cue
## (docs/WORLD_DESIGN.md §7, GDD §5, AC-17).

signal day_started(day: int)
signal weather_warning(biome_id: StringName, next_weather_id: StringName)
signal weather_changed(biome_id: StringName, weather_id: StringName)

const CYCLE_DURATION_SEC := 1200.0
# Clock: 0 s = 05:00 dawn, 60 s = 06:00 day, 780 s = 18:00 dusk, 840 s = 19:00 night.
const START_TIME_OF_DAY_SEC := 180.0  # 08:00 day 1
const DAWN_END_SEC := 60.0
const DAY_END_SEC := 780.0
const DUSK_END_SEC := 840.0
const WEATHER_MIN_SEC := 240.0
const WEATHER_MAX_SEC := 480.0
const WARNING_LEAD_SEC := 5.0

var day: int = 1
var time_of_day_sec: float = START_TIME_OF_DAY_SEC
var world_seed_int: int = 1
var biome_weather: Dictionary = {}  # biome_id -> {current, next, timer, duration, warned}
var _transition_counter: int = 0


func setup(seed_string: String, weather_defs: Dictionary, biome_defs: Dictionary) -> void:
	day = 1
	time_of_day_sec = START_TIME_OF_DAY_SEC
	world_seed_int = StableHash.derive_seed(seed_string, "weather", 1)
	biome_weather.clear()
	_transition_counter = 0
	var biome_ids: Array = biome_defs.keys()
	biome_ids.sort()
	for b_id: StringName in biome_ids:
		var bdef := biome_defs[b_id] as BiomeDef
		var default_weather := _default_weather_for(b_id, bdef, weather_defs)
		var duration := _next_duration(b_id, default_weather, weather_defs, 0)
		var next_w := _pick_next_weather(b_id, default_weather, bdef, weather_defs, 1)
		biome_weather[b_id] = {
			"current": default_weather,
			"next": next_w,
			"timer": 0.0,
			"duration": duration,
			"warned": false,
		}


## Maps 0..1200 s to a 24-hour clock (0 s = 05:00, 60 s = 06:00, 780 s = 18:00,
## 840 s = 19:00, 1200 s = 05:00). Shared by NPC schedules and tests.
static func clock_hour_for(time_of_day_sec: float) -> float:
	var t := fposmod(time_of_day_sec, CYCLE_DURATION_SEC)
	if t < DAWN_END_SEC:
		return 5.0 + (t / DAWN_END_SEC)
	if t < DAY_END_SEC:
		return 6.0 + ((t - DAWN_END_SEC) / (DAY_END_SEC - DAWN_END_SEC)) * 12.0
	if t < DUSK_END_SEC:
		return 18.0 + ((t - DAY_END_SEC) / (DUSK_END_SEC - DAY_END_SEC))
	var night_frac := (t - DUSK_END_SEC) / (CYCLE_DURATION_SEC - DUSK_END_SEC)
	return fmod(19.0 + night_frac * 10.0, 24.0)


func segment() -> String:
	if time_of_day_sec < DAWN_END_SEC:
		return "dawn"
	if time_of_day_sec < DAY_END_SEC:
		return "day"
	if time_of_day_sec < DUSK_END_SEC:
		return "dusk"
	return "night"


func is_night() -> bool:
	return segment() == "night"


func fish_time_category() -> String:
	return "night" if is_night() else "day"


func get_weather(biome_id: StringName) -> StringName:
	if not biome_weather.has(biome_id):
		return &"weather.clear"
	return StringName(biome_weather[biome_id]["current"])


func is_cold_active(biome_id: StringName, weather_defs: Dictionary) -> bool:
	if biome_id != &"biome.frostpeak_range":
		return false
	if is_night():
		return true
	var w_id := get_weather(biome_id)
	var wdef := weather_defs.get(w_id) as WeatherDef
	return wdef != null and wdef.applies_cold


func step(
	delta: float,
	weather_defs: Dictionary,
	biome_defs: Dictionary,
	paused: bool = false
) -> void:
	if paused or delta <= 0.0:
		return
	var remaining := delta
	while remaining > 0.0:
		var step_dt := minf(remaining, 1.0)
		remaining -= step_dt
		time_of_day_sec += step_dt
		if time_of_day_sec >= CYCLE_DURATION_SEC:
			time_of_day_sec -= CYCLE_DURATION_SEC
			day += 1
			day_started.emit(day)
		_step_weather(step_dt, weather_defs, biome_defs)


func _step_weather(dt: float, weather_defs: Dictionary, biome_defs: Dictionary) -> void:
	for b_id: StringName in biome_weather:
		var state: Dictionary = biome_weather[b_id]
		var dur := float(state["duration"])
		var next_t := float(state["timer"]) + dt
		if not bool(state["warned"]) and next_t >= maxf(0.0, dur - WARNING_LEAD_SEC):
			state["warned"] = true
			weather_warning.emit(b_id, StringName(state["next"]))
		if next_t >= dur:
			var new_weather := StringName(state["next"])
			state["current"] = new_weather
			state["timer"] = next_t - dur
			state["warned"] = false
			_transition_counter += 1
			state["duration"] = _next_duration(b_id, new_weather, weather_defs, _transition_counter)
			var bdef := biome_defs.get(b_id) as BiomeDef
			state["next"] = _pick_next_weather(b_id, new_weather, bdef, weather_defs, _transition_counter + 1)
			weather_changed.emit(b_id, new_weather)
		else:
			state["timer"] = next_t


func to_save_data() -> Dictionary:
	var weather_out: Dictionary = {}
	for b_id: StringName in biome_weather:
		var st: Dictionary = biome_weather[b_id]
		weather_out[String(b_id)] = {
			"current": String(st["current"]),
			"next": String(st["next"]),
			"timer": float(st["timer"]),
			"duration": float(st["duration"]),
			"warned": bool(st["warned"]),
		}
	return {
		"day": day,
		"time_of_day_sec": time_of_day_sec,
		"world_seed_int": world_seed_int,
		"transition_counter": _transition_counter,
		"weather": weather_out,
	}


func from_save_data(data: Dictionary, weather_defs: Dictionary, biome_defs: Dictionary) -> void:
	day = maxi(1, int(data.get("day", 1)))
	time_of_day_sec = fposmod(float(data.get("time_of_day_sec", START_TIME_OF_DAY_SEC)), CYCLE_DURATION_SEC)
	world_seed_int = int(data.get("world_seed_int", world_seed_int))
	_transition_counter = maxi(0, int(data.get("transition_counter", _transition_counter)))
	var saved_weather: Variant = data.get("weather", {})
	var saved: Dictionary = saved_weather if typeof(saved_weather) == TYPE_DICTIONARY else {}
	biome_weather.clear()
	for b_id: StringName in biome_defs:
		var bdef := biome_defs[b_id] as BiomeDef
		var default_w := _default_weather_for(b_id, bdef, weather_defs)
		var cur := default_w
		var nxt := default_w
		var timer := 0.0
		var duration := _next_duration(b_id, cur, weather_defs, 0)
		var entry: Variant = saved.get(String(b_id))
		if typeof(entry) == TYPE_DICTIONARY:
			var d: Dictionary = entry
			var saved_cur := StringName(str(d.get("current", String(default_w))))
			if _is_biome_weather(bdef, saved_cur, weather_defs):
				cur = saved_cur
			var saved_next := StringName(str(d.get("next", String(cur))))
			if _is_biome_weather(bdef, saved_next, weather_defs):
				nxt = saved_next
			var bounds := _duration_bounds(cur, weather_defs)
			duration = clampf(float(d.get("duration", bounds.x)), bounds.x, bounds.y)
			var raw_timer := float(d.get("timer", 0.0))
			if is_nan(raw_timer) or raw_timer <= 0.0:
				timer = 0.0
			else:
				timer = fposmod(raw_timer, duration)
		var warned := timer >= maxf(0.0, duration - WARNING_LEAD_SEC)
		biome_weather[b_id] = {
			"current": cur,
			"next": nxt,
			"timer": timer,
			"duration": duration,
			"warned": warned,
		}


static func _is_biome_weather(bdef: BiomeDef, weather_id: StringName, weather_defs: Dictionary) -> bool:
	if bdef == null or not weather_defs.has(weather_id):
		return false
	return weather_id in bdef.weather_ids


func _duration_bounds(weather_id: StringName, weather_defs: Dictionary) -> Vector2:
	var wdef := weather_defs.get(weather_id) as WeatherDef
	if wdef == null:
		return Vector2(WEATHER_MIN_SEC, WEATHER_MAX_SEC)
	var lo := clampf(wdef.duration_min_sec, WEATHER_MIN_SEC, WEATHER_MAX_SEC)
	var hi := clampf(wdef.duration_max_sec, lo, WEATHER_MAX_SEC)
	return Vector2(lo, hi)


func _next_duration(
	biome_id: StringName,
	weather_id: StringName,
	weather_defs: Dictionary,
	step_idx: int
) -> float:
	var id_seed := StableHash.derive_seed(str(world_seed_int), String(biome_id), 7)
	var u := StableHash.unit(id_seed, StableHash.text_seed(String(weather_id)), step_idx, 17)
	var bounds := _duration_bounds(weather_id, weather_defs)
	return lerpf(bounds.x, bounds.y, u)


static func _default_weather_for(
	biome_id: StringName,
	bdef: BiomeDef,
	weather_defs: Dictionary
) -> StringName:
	if bdef != null:
		var best_clear: StringName = &""
		var best_weight := -1.0
		var first_valid: StringName = &""
		for wid: StringName in bdef.weather_ids:
			var wdef := weather_defs.get(wid) as WeatherDef
			if wdef == null:
				continue
			if first_valid.is_empty():
				first_valid = wid
			if "clear" in wdef.tags and wdef.weight > best_weight:
				best_weight = wdef.weight
				best_clear = wid
		if not best_clear.is_empty():
			return best_clear
		if not first_valid.is_empty():
			return first_valid
	return &"weather.clear"


func _pick_next_weather(
	biome_id: StringName,
	_current: StringName,
	bdef: BiomeDef,
	weather_defs: Dictionary,
	step_idx: int
) -> StringName:
	if bdef == null or bdef.weather_ids.is_empty():
		return &"weather.clear"
	var candidates: Array[WeatherDef] = []
	var total_w := 0.0
	for wid: StringName in bdef.weather_ids:
		var wdef := weather_defs.get(wid) as WeatherDef
		if wdef != null and wdef.weight > 0.0:
			candidates.append(wdef)
			total_w += wdef.weight
	if candidates.is_empty() or total_w <= 0.0:
		return bdef.weather_ids[0]
	var id_seed := StableHash.derive_seed(str(world_seed_int), String(biome_id), 11)
	var pick := StableHash.unit(id_seed, step_idx, 99) * total_w
	var cursor := 0.0
	for wdef: WeatherDef in candidates:
		cursor += wdef.weight
		if pick <= cursor:
			return wdef.id
	return candidates[candidates.size() - 1].id
