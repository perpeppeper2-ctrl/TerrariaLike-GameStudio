class_name FishingSystem
extends RefCounted
## Pure biome/time/weather fishing table selector (GDD §8, DATA_SCHEMAS §2.10, AC-13).
## Cinder Peaks has no fishing table and returns `no_fishing_in_biome`.


static func filter_entries(
	table: FishTableDef,
	time_cat: String,
	weather_id: StringName
) -> Array[Dictionary]:
	var matched: Array[Dictionary] = []
	if table == null:
		return matched
	if not table.enabled_weather_ids.is_empty() and not (weather_id in table.enabled_weather_ids):
		return matched
	for entry: Dictionary in table.entries:
		var e_time := str(entry.get("time", "any"))
		if e_time != "any" and e_time != time_cat:
			continue
		var e_weathers: Array = entry.get("weather_ids", [])
		if not e_weathers.is_empty() and not (weather_id in e_weathers):
			continue
		matched.append(entry)
	return matched


static func catch_fish(
	biome_id: StringName,
	water_tiles: int,
	time_cat: String,
	weather_id: StringName,
	fish_tables: Dictionary,
	rng_seed: int,
	cast_index: int = 0,
	weather_def: WeatherDef = null
) -> Dictionary:
	var table: FishTableDef = null
	for tid: StringName in fish_tables:
		var cand := fish_tables[tid] as FishTableDef
		if cand != null and cand.biome_id == biome_id:
			table = cand
			break
	if table == null:
		return {"ok": false, "error": "no_fishing_in_biome"}
	if water_tiles < table.min_water_tiles:
		return {"ok": false, "error": "insufficient_water"}
	var matched := filter_entries(table, time_cat, weather_id)
	if matched.is_empty():
		return {"ok": false, "error": "no_matching_fish"}
	var weights: Array[float] = []
	var total_w := 0.0
	for e: Dictionary in matched:
		var item_id := StringName(str(e["item_id"]))
		var weight := maxf(0.0, float(e.get("weight", 1.0))) \
			* _weather_weight_multiplier(weather_def, item_id)
		weights.append(weight)
		total_w += weight
	if total_w <= 0.0:
		return {"ok": false, "error": "no_matching_fish"}
	var pick := StableHash.unit(rng_seed, cast_index, matched.size(), 41) * total_w
	var cursor := 0.0
	var chosen := StringName(str(matched[matched.size() - 1]["item_id"]))
	for i in matched.size():
		cursor += weights[i]
		if pick <= cursor:
			chosen = StringName(str(matched[i]["item_id"]))
			break
	return {"ok": true, "item_id": chosen}


static func _weather_weight_multiplier(weather_def: WeatherDef, item_id: StringName) -> float:
	if weather_def == null or typeof(weather_def.fishing_modifiers) != TYPE_DICTIONARY:
		return 1.0
	var raw_mods: Variant = weather_def.fishing_modifiers.get("weight_multipliers", {})
	if typeof(raw_mods) != TYPE_DICTIONARY:
		return 1.0
	var mods: Dictionary = raw_mods
	if mods.has(item_id):
		return _modifier_value(mods[item_id])
	var key := String(item_id)
	if mods.has(key):
		return _modifier_value(mods[key])
	return 1.0


static func _modifier_value(raw: Variant) -> float:
	if typeof(raw) != TYPE_INT and typeof(raw) != TYPE_FLOAT:
		return 1.0
	var value := float(raw)
	if is_nan(value) or is_inf(value) or value < 0.0:
		return 1.0
	return value
