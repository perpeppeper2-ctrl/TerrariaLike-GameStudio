extends RefCounted


func test_day_night_cycle_segments_and_save(t) -> void:
	var db: Node = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)
	var tw := TimeWeather.new()
	tw.setup("p5-cycle-seed", db.weather, db.biomes)
	t.eq(tw.day, 1)
	t.almost(tw.time_of_day_sec, 180.0, 0.001)
	t.almost(TimeWeather.clock_hour_for(tw.time_of_day_sec), 8.0, 0.001, "08:00 start maps to 8.0")
	t.almost(TimeWeather.clock_hour_for(0.0), 5.0, 0.001)
	t.almost(TimeWeather.clock_hour_for(59.999), 6.0, 0.001)
	t.almost(TimeWeather.clock_hour_for(60.0), 6.0, 0.001)
	t.almost(TimeWeather.clock_hour_for(420.0), 12.0, 0.001)
	t.almost(TimeWeather.clock_hour_for(780.0), 18.0, 0.001)
	t.almost(TimeWeather.clock_hour_for(840.0), 19.0, 0.001)
	t.almost(TimeWeather.clock_hour_for(1020.0), 0.0, 0.001, "midnight at 1020 s")
	t.almost(TimeWeather.clock_hour_for(1200.0), 5.0, 0.001, "wrap returns to 05:00")
	t.almost(TimeWeather.clock_hour_for(180.0), NpcRuntime.hour_from_time_of_day(180.0), 0.001, "NPC clock matches TimeWeather clock")
	t.eq(tw.segment(), "day")
	t.eq(tw.is_night(), false)
	t.eq(tw.fish_time_category(), "day")

	var days: Array = []
	tw.day_started.connect(func(day: int) -> void:
		days.append(day)
	)
	tw.step(1019.9, db.weather, db.biomes)
	t.eq(tw.day, 1, "not yet wrapped at 1199.9 s")
	t.almost(tw.time_of_day_sec, 1199.9, 0.01)
	t.eq(days, [])
	tw.step(0.1, db.weather, db.biomes)
	t.eq(tw.day, 2, "1200 s cycle advances one day at 05:00 dawn")
	t.almost(tw.time_of_day_sec, 0.0, 0.001)
	t.eq(days, [2])

	tw.time_of_day_sec = 59.9
	t.eq(tw.segment(), "dawn")
	tw.time_of_day_sec = 60.0
	t.eq(tw.segment(), "day")
	tw.time_of_day_sec = 779.9
	t.eq(tw.segment(), "day")
	tw.time_of_day_sec = 780.0
	t.eq(tw.segment(), "dusk")
	t.eq(tw.fish_time_category(), "day")
	tw.time_of_day_sec = 839.9
	t.eq(tw.segment(), "dusk")
	tw.time_of_day_sec = 840.0
	t.eq(tw.segment(), "night")
	t.eq(tw.is_night(), true)
	t.eq(tw.fish_time_category(), "night")
	tw.time_of_day_sec = 1199.9
	t.eq(tw.segment(), "night")
	tw.time_of_day_sec = 0.0
	t.eq(tw.segment(), "dawn")

	# Paused and zero/negative delta do not advance.
	tw.time_of_day_sec = 500.0
	var before := tw.to_save_data()
	tw.step(25.0, db.weather, db.biomes, true)
	tw.step(0.0, db.weather, db.biomes)
	tw.step(-3.0, db.weather, db.biomes)
	t.eq(tw.to_save_data(), before, "paused or non-positive step is a no-op")

	# Deterministic setup and save/load round-trip.
	var a := TimeWeather.new()
	var b := TimeWeather.new()
	a.setup("p5-determinism", db.weather, db.biomes)
	b.setup("p5-determinism", db.weather, db.biomes)
	t.eq(a.to_save_data(), b.to_save_data(), "same seed gives same initial time/weather state")
	a.step(321.5, db.weather, db.biomes)
	b.step(321.5, db.weather, db.biomes)
	t.eq(a.to_save_data(), b.to_save_data(), "same seed/ticks stay deterministic")

	var saved := a.to_save_data()
	var loaded := TimeWeather.new()
	loaded.setup("different-seed", db.weather, db.biomes)
	loaded.from_save_data(saved, db.weather, db.biomes)
	t.eq(loaded.day, a.day)
	t.almost(loaded.time_of_day_sec, a.time_of_day_sec, 0.001)
	for bid: StringName in a.biome_weather:
		t.eq(loaded.get_weather(bid), a.get_weather(bid), "weather restored for %s" % bid)
		t.eq(loaded.biome_weather[bid], a.biome_weather[bid], "weather state restored for %s" % bid)

	# Invalid save data is clamped/fallback-sanitized.
	var bad := TimeWeather.new()
	bad.setup("p5-bad-save", db.weather, db.biomes)
	var bad_data := {
		"day": 0,
		"time_of_day_sec": 99999.0,
		"weather": {
			"biome.verdant_woods": {
				"current": "weather.unknown", "next": "weather.also_unknown",
				"timer": -10.0, "duration": 9999.0, "warned": true,
			},
			"biome.unknown": {"current": "weather.rain", "next": "weather.rain", "timer": 0.0, "duration": 300.0},
		},
	}
	bad.from_save_data(bad_data, db.weather, db.biomes)
	t.eq(bad.day, 1)
	t.almost(bad.time_of_day_sec, fposmod(99999.0, TimeWeather.CYCLE_DURATION_SEC), 0.001, "saved time wraps into [0, cycle)")
	t.eq(bad.get_weather(&"biome.verdant_woods"), &"weather.clear_verdant", "invalid saved weather falls back to biome default")
	var vs: Dictionary = bad.biome_weather[&"biome.verdant_woods"]
	t.eq(vs["next"], &"weather.clear_verdant", "invalid saved next falls back to biome default")
	t.almost(float(vs["timer"]), 0.0, 0.001)
	t.almost(float(vs["duration"]), TimeWeather.WEATHER_MAX_SEC, 0.001)
	t.eq(bool(vs["warned"]), false, "warned flag reconciled from sanitized timer")
	t.eq(bad.biome_weather.has(&"biome.unknown"), false, "unknown biome entries ignored")
	t.eq(bad.biome_weather.size(), db.biomes.size(), "every biome is initialized after sanitize")
	for bid: StringName in db.biomes:
		var bdef: BiomeDef = db.biomes[bid]
		t.check(bad.biome_weather.has(bid), "missing saved biome initialized: %s" % bid)
		t.check(StringName(bad.biome_weather[bid]["current"]) in bdef.weather_ids, "sanitized current valid for %s" % bid)
		t.check(StringName(bad.biome_weather[bid]["next"]) in bdef.weather_ids, "sanitized next valid for %s" % bid)
	t.eq(bad.get_weather(&"biome.hollow_deep"), &"weather.clear", "missing Hollow Deep restored to default clear")
	t.eq(bad.get_weather(&"biome.sunscar_desert"), &"weather.clear_sunscar", "missing Sunscar restored to clear_sunscar")
	# Invalid saved next only also falls back while valid current is kept.
	var mixed := TimeWeather.new()
	mixed.setup("p5-bad-save", db.weather, db.biomes)
	mixed.from_save_data({"day": 2, "time_of_day_sec": 100.0, "weather": {
		"biome.verdant_woods": {"current": "weather.rain", "next": "weather.blizzard", "timer": 50.0, "duration": 400.0},
	}}, db.weather, db.biomes)
	t.eq(mixed.get_weather(&"biome.verdant_woods"), &"weather.rain", "valid saved current kept")
	t.eq(mixed.biome_weather[&"biome.verdant_woods"]["next"], &"weather.clear_verdant", "out-of-biome next sanitized")
	# Warned is reconciled from saved timer/duration: within 5 s of transition becomes true.
	var near := TimeWeather.new()
	near.setup("p5-bad-save", db.weather, db.biomes)
	near.from_save_data({"day": 1, "time_of_day_sec": 200.0, "weather": {
		"biome.verdant_woods": {"current": "weather.rain", "next": "weather.clear_verdant", "timer": 356.0, "duration": 360.0, "warned": false},
	}}, db.weather, db.biomes)
	t.eq(bool(near.biome_weather[&"biome.verdant_woods"]["warned"]), true, "warned reconciled true near transition")
	near.from_save_data({"day": 1, "time_of_day_sec": 200.0, "weather": {
		"biome.verdant_woods": {"current": "weather.rain", "next": "weather.clear_verdant", "timer": 100.0, "duration": 360.0, "warned": true},
	}}, db.weather, db.biomes)
	t.eq(bool(near.biome_weather[&"biome.verdant_woods"]["warned"]), false, "warned reconciled false early")

	# Post-load continuation equality: saved seed/counter/timers keep simulating identically.
	var live := TimeWeather.new()
	live.setup("p5-continuation", db.weather, db.biomes)
	live.step(517.3, db.weather, db.biomes)
	var snap := live.to_save_data()
	var resumed := TimeWeather.new()
	resumed.setup("different-seed", db.weather, db.biomes)
	resumed.from_save_data(snap, db.weather, db.biomes)
	live.step(413.7, db.weather, db.biomes)
	resumed.step(413.7, db.weather, db.biomes)
	t.eq(resumed.to_save_data(), live.to_save_data(), "post-load continuation matches uninterrupted simulation")
	db.free()


func test_default_weather_uses_clear_tag_not_id_substring(t) -> void:
	var sunny := WeatherDef.new()
	sunny.id = &"weather.sunny"
	sunny.tags = ["clear"]
	sunny.weight = 30.0
	var rain := WeatherDef.new()
	rain.id = &"weather.rain"
	rain.tags = ["rain"]
	rain.weight = 10.0
	var biome := BiomeDef.new()
	biome.id = &"biome.test"
	biome.weather_ids = [&"weather.rain", &"weather.sunny"]
	var defs := {&"weather.sunny": sunny, &"weather.rain": rain}
	t.eq(TimeWeather._default_weather_for(&"biome.test", biome, defs), &"weather.sunny",
		"clear tagged weather with non-'clear' id is the default")
	# A non-clear id merely containing 'clear' must not win over the tagged clear weather.
	var haze := WeatherDef.new()
	haze.id = &"weather.clear_haze"
	haze.tags = ["haze"]
	haze.weight = 20.0
	biome.weather_ids = [&"weather.clear_haze", &"weather.sunny", &"weather.rain"]
	defs[&"weather.clear_haze"] = haze
	t.eq(TimeWeather._default_weather_for(&"biome.test", biome, defs), &"weather.sunny",
		"tagged clear weather wins over a non-clear id containing 'clear'")


func test_weather_transitions_warning_and_cold(t) -> void:
	var db: Node = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)
	var tw := TimeWeather.new()
	tw.setup("p5-weather-seed", db.weather, db.biomes)
	t.eq(tw.biome_weather.size(), 5)
	for bid: StringName in db.biomes:
		var bdef: BiomeDef = db.biomes[bid]
		var st: Dictionary = tw.biome_weather[bid]
		t.check(StringName(st["current"]) in bdef.weather_ids, "default weather valid for %s" % bid)
		t.check(StringName(st["next"]) in bdef.weather_ids, "next weather valid for %s" % bid)
		t.check(String(st["current"]).contains("clear"), "default weather is clear for %s" % bid)
		t.check(float(st["duration"]) >= 240.0 and float(st["duration"]) <= 480.0, "duration 240..480 for %s" % bid)
		var wd := db.weather[StringName(st["current"])] as WeatherDef
		t.check(float(st["duration"]) >= wd.duration_min_sec and float(st["duration"]) <= wd.duration_max_sec,
			"duration respects WeatherDef bounds for %s" % bid)
		t.almost(float(st["timer"]), 0.0, 0.001)

	# Force a short weather turn on one biome to observe the 5 s warning + change.
	var target := &"biome.verdant_woods"
	tw.biome_weather[target]["duration"] = 10.0
	var warnings: Array = []
	var changes: Array = []
	tw.weather_warning.connect(func(biome_id: StringName, next_id: StringName) -> void:
		warnings.append([biome_id, next_id])
	)
	tw.weather_changed.connect(func(biome_id: StringName, weather_id: StringName) -> void:
		changes.append([biome_id, weather_id])
	)
	var expected_next := StringName(tw.biome_weather[target]["next"])
	tw.step(4.9, db.weather, db.biomes)
	t.eq(warnings.size(), 0, "no warning before 5 s lead")
	t.eq(changes.size(), 0)
	tw.step(0.1, db.weather, db.biomes)
	t.eq(warnings.size(), 1, "warning emitted exactly 5 s before transition")
	t.eq(warnings[0][0], target)
	t.eq(warnings[0][1], expected_next)
	tw.step(4.9, db.weather, db.biomes)
	t.eq(warnings.size(), 1, "warning not repeated while active")
	t.eq(changes.size(), 0)
	tw.step(0.1, db.weather, db.biomes)
	t.eq(changes.size(), 1, "weather changes at duration boundary")
	t.eq(changes[0][0], target)
	t.eq(changes[0][1], expected_next)
	t.eq(tw.get_weather(target), expected_next)
	var after: Dictionary = tw.biome_weather[target]
	t.eq(bool(after["warned"]), false)
	t.check(float(after["duration"]) >= 240.0 and float(after["duration"]) <= 480.0, "next duration within 240..480")
	var next_wd := db.weather[StringName(after["current"])] as WeatherDef
	t.check(float(after["duration"]) >= next_wd.duration_min_sec and float(after["duration"]) <= next_wd.duration_max_sec,
		"next duration respects WeatherDef bounds")
	var bdef: BiomeDef = db.biomes[target]
	t.check(StringName(after["next"]) in bdef.weather_ids, "replacement next weather valid")
	t.check(float(after["timer"]) < 1.0, "timer carries remainder")

	# Frostpeak cold: night always, day only during snowfall/blizzard.
	var frost := &"biome.frostpeak_range"
	tw.time_of_day_sec = 100.0
	tw.biome_weather[frost]["current"] = &"weather.clear_frostpeak"
	t.eq(tw.is_cold_active(frost, db.weather), false)
	t.eq(tw.is_cold_active(&"biome.verdant_woods", db.weather), false)
	tw.biome_weather[frost]["current"] = &"weather.snowfall"
	t.eq(tw.is_cold_active(frost, db.weather), true, "snowfall applies cold by day")
	tw.biome_weather[frost]["current"] = &"weather.blizzard"
	t.eq(tw.is_cold_active(frost, db.weather), true, "blizzard applies cold by day")
	tw.biome_weather[frost]["current"] = &"weather.clear_frostpeak"
	tw.time_of_day_sec = 900.0
	t.eq(tw.is_cold_active(frost, db.weather), true, "Frostpeak night is cold")
	db.free()


func test_fishing_tables_time_weather_and_biome_rules(t) -> void:
	var db: Node = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)

	# Every table covers all enabled weathers and day/night with fish items.
	var tables_checked := 0
	for tid: StringName in db.fish_tables:
		var table: FishTableDef = db.fish_tables[tid]
		tables_checked += 1
		var weathers: Array[StringName] = table.enabled_weather_ids.duplicate()
		if weathers.is_empty():
			weathers.append(&"weather.clear")
		for wid: StringName in weathers:
			for time_cat: String in ["day", "night"]:
				var res := FishingSystem.catch_fish(
					table.biome_id, table.min_water_tiles, time_cat, wid,
					db.fish_tables, 4242, 0
				)
				t.eq(res.get("ok", false), true, "catch ok for %s/%s/%s: %s" % [
					table.biome_id, wid, time_cat, str(res)
				])
				var fish_id := StringName(res.get("item_id", &""))
				var idef := db.items.get(fish_id) as ItemDef
				t.check(idef != null and idef.category == "fish", "result is fish item %s" % fish_id)
	t.eq(tables_checked, 4)

	# Cinder Peaks has no fishing table.
	var cinder := FishingSystem.catch_fish(
		&"biome.cinder_peaks", 20, "day", &"weather.clear_cinder", db.fish_tables, 7, 0
	)
	t.eq(cinder.get("ok"), false)
	t.eq(cinder.get("error"), "no_fishing_in_biome")

	var verdant := FishTableDef.new()
	for tid: StringName in db.fish_tables:
		if (db.fish_tables[tid] as FishTableDef).biome_id == &"biome.verdant_woods":
			verdant = db.fish_tables[tid]
	t.check(verdant != null, "verdant fish table exists")
	var too_shallow := FishingSystem.catch_fish(
		&"biome.verdant_woods", 1, "day", &"weather.clear_verdant", db.fish_tables, 7, 0
	)
	t.eq(too_shallow.get("ok"), false)
	t.eq(too_shallow.get("error"), "insufficient_water")
	var wrong_weather := FishingSystem.catch_fish(
		&"biome.verdant_woods", 5, "day", &"weather.ashfall", db.fish_tables, 7, 0
	)
	t.eq(wrong_weather.get("ok"), false)
	t.eq(wrong_weather.get("error"), "no_matching_fish")

	var day_clear := FishingSystem.filter_entries(verdant, "day", &"weather.clear_verdant")
	t.check(day_clear.size() >= 1, "clear day has entries")
	for entry: Dictionary in day_clear:
		t.check(str(entry.get("time", "any")) in ["any", "day"], "day filter excludes night-only")
	var rain_day := FishingSystem.filter_entries(verdant, "day", &"weather.rain")
	var has_stormgill := false
	for entry: Dictionary in rain_day:
		if StringName(str(entry["item_id"])) == &"item.stormgill":
			has_stormgill = true
	t.check(has_stormgill, "stormgill available in rain")
	var rain_night := FishingSystem.filter_entries(verdant, "night", &"weather.rain")
	var has_moonfin := false
	for entry: Dictionary in rain_night:
		if StringName(str(entry["item_id"])) == &"item.moonfin":
			has_moonfin = true
		t.check(str(entry.get("time", "any")) in ["any", "night"], "night filter excludes day-only")
	t.check(has_moonfin, "moonfin available at night")

	var catch_a := FishingSystem.catch_fish(&"biome.verdant_woods", 5, "day", &"weather.rain", db.fish_tables, 123, 4)
	var catch_b := FishingSystem.catch_fish(&"biome.verdant_woods", 5, "day", &"weather.rain", db.fish_tables, 123, 4)
	t.eq(catch_a, catch_b, "fishing roll deterministic for seed/cast")
	var seen_ids: Dictionary = {}
	for cast_i in 12:
		var caught := FishingSystem.catch_fish(&"biome.verdant_woods", 5, "day", &"weather.rain", db.fish_tables, 123, cast_i)
		seen_ids[caught.get("item_id")] = true
	t.check(seen_ids.size() >= 1, "casts produce fish ids")

	# Weather fishing_modifiers are consumed by catch_fish weight selection.
	var rain_def := db.weather[&"weather.rain"] as WeatherDef
	var shipped_mods: Dictionary = rain_def.fishing_modifiers.get("weight_multipliers", {})
	t.almost(float(shipped_mods.get(&"item.stormgill", 0.0)), 2.0, 0.001, "shipped rain modifier present")
	var mod_def := WeatherDef.new()
	mod_def.id = &"weather.rain"
	mod_def.fishing_modifiers = {"weight_multipliers": {"item.pond_skipper": 0.0}}
	var saw_skipper_unmodified := false
	for cast_i in 30:
		var base_catch := FishingSystem.catch_fish(
			&"biome.verdant_woods", 5, "day", &"weather.rain", db.fish_tables, 55, cast_i
		)
		if base_catch.get("item_id") == &"item.pond_skipper":
			saw_skipper_unmodified = true
		var modified_catch := FishingSystem.catch_fish(
			&"biome.verdant_woods", 5, "day", &"weather.rain", db.fish_tables, 55, cast_i, mod_def
		)
		t.eq(modified_catch.get("ok"), true)
		t.eq(modified_catch.get("item_id"), &"item.stormgill", "zero multiplier excludes pond_skipper from weighted pick")
	t.check(saw_skipper_unmodified, "unmodified rain casts can pick pond_skipper")
	# Shipped weather def affects outcomes for at least one deterministic cast.
	var found_diff := false
	for cast_i in 60:
		var plain := FishingSystem.catch_fish(
			&"biome.verdant_woods", 5, "day", &"weather.rain", db.fish_tables, 987, cast_i
		)
		var boosted := FishingSystem.catch_fish(
			&"biome.verdant_woods", 5, "day", &"weather.rain", db.fish_tables, 987, cast_i, rain_def
		)
		if plain.get("item_id") != boosted.get("item_id"):
			found_diff = true
			break
	t.check(found_diff, "shipped rain fishing_modifiers change at least one deterministic pick")
	db.free()
