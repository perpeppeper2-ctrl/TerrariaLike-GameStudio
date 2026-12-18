extends RefCounted
## Phase 6 audio & presentation: SFX pool, captions, music/ambience, settings;
## VFX/light budgets, weather density, parallax, animation, shake/flash, tint.

const STORE_PATH := "user://phase6_audio_settings.cfg"


func _cleanup(path: String) -> void:
	for suffix: String in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func _new_store():
	_cleanup(STORE_PATH)
	var store = load("res://core/settings_store.gd").new()
	store.load_settings(STORE_PATH)
	return store


func _new_loc() -> Variant:
	var loc: Variant = load("res://core/localization_service.gd").new()
	loc.set_locale("en")
	return loc


func test_audio_sfx_pool_round_robin_and_pause(t) -> void:
	var audio := AudioDirector.new()
	t.check(audio.assets.size() >= 450, "manifest assets loaded")
	t.eq(audio.pool_size(), 0, "pool created lazily")
	t.eq(audio.play_sfx(&"sfx.does_not_exist")["error"], "unknown_sfx")
	t.eq(audio.pool_size(), AudioDirector.MAX_VOICES, "invalid sfx still ensures default pool")
	audio.configure_voices(4)
	t.eq(audio.pool_size(), 4)
	t.eq(audio.voice_uses(), [0, 0, 0, 0])
	var first: Dictionary = audio.play_sfx(&"sfx.ui_accept")
	t.eq(first["ok"], true)
	t.eq(first["voice"], 0)
	t.eq(first["bus"], "SFX")
	t.almost(float(first["duration"]), 0.09, 0.0001)
	var seen: Array[int] = []
	for i in 3:
		seen.append(int(audio.play_sfx(&"sfx.ui_accept")["voice"]))
	t.eq(seen, [1, 2, 3], "round-robin fills pooled voices in order")
	t.eq(audio.active_voice_count(), 4)
	t.eq(audio.total_sfx_plays(), 4)
	# All voices busy: steal next round-robin index without allocating.
	var stolen: Dictionary = audio.play_sfx(&"sfx.ui_accept")
	t.eq(stolen["ok"], true)
	t.eq(stolen["voice"], 0, "pool steals oldest round-robin voice")
	t.eq(audio.pool_size(), 4, "pool size stays bounded")
	t.eq(audio.voice_uses(), [2, 1, 1, 1])
	audio.tick(1.0)
	t.eq(audio.active_voice_count(), 0, "voices free after durations elapse")
	t.eq(audio.play_sfx(&"sfx.ui_accept")["ok"], true)
	t.eq(audio.play_sfx(&"sfx.ui_accept")["ok"], true)
	# Pause blocks gameplay SFX, UI SFX still allowed on UI bus.
	audio.set_paused(true)
	var blocked: Dictionary = audio.play_sfx(&"sfx.ui_accept")
	t.eq(blocked["ok"], false)
	t.eq(blocked["error"], "paused")
	var ui_ok: Dictionary = audio.play_sfx(&"sfx.ui_accept", {"ui": true})
	t.eq(ui_ok["ok"], true)
	t.eq(ui_ok["bus"], "UI")
	var ui_helper: Dictionary = audio.play_ui_sfx(&"sfx.ui_tab")
	t.eq(ui_helper["ok"], true)
	audio.set_paused(false)
	# Background pause blocks everything, including UI.
	audio.set_background_paused(true)
	t.eq(audio.play_sfx(&"sfx.ui_accept", {"ui": true})["error"], "background_paused")
	audio.set_background_paused(false)
	# Voice limit clamping.
	audio.configure_voices(99)
	t.eq(audio.pool_size(), AudioDirector.MAX_VOICES)
	audio.configure_voices(0)
	t.eq(audio.pool_size(), 1)
	audio.dispose()
	t.eq(audio.pool_size(), 0)


func test_audio_captions_and_weather_warning(t) -> void:
	var audio := AudioDirector.new()
	var loc: Variant = _new_loc()
	audio.localization = loc
	var added: Array[String] = []
	var keys: Array[String] = []
	audio.caption_added.connect(func(text: String, key: String) -> void:
		added.append(text)
		keys.append(key)
	)
	t.eq(audio.push_caption("caption.weather.rain"), "Warning: Rain approaching")
	t.eq(audio.push_caption("caption.weather.rain"), "Warning: Rain approaching", "repeat refreshes existing caption")
	t.eq(audio.visible_captions(), ["Warning: Rain approaching"], "no duplicate caption entries")
	t.eq(added, ["Warning: Rain approaching"], "dedupe does not emit caption_added again")
	t.eq(keys, ["caption.weather.rain"])
	# Repeating a caption refreshes its TTL instead of stacking.
	audio.tick(3.0)
	t.eq(audio.visible_captions().size(), 1, "caption still visible before TTL")
	audio.push_caption("caption.weather.rain")
	audio.tick(2.0)
	t.eq(audio.visible_captions().size(), 1, "repeat refreshed TTL")
	audio.tick(2.1)
	t.eq(audio.visible_captions().size(), 0, "refreshed caption expires after TTL")
	audio.push_caption("caption.weather.rain")
	# Limit of three visible captions; oldest evicted.
	audio.push_caption("caption.weather.blizzard")
	audio.push_caption("caption.weather.ashfall")
	audio.push_caption("caption.weather.sandstorm")
	t.eq(audio.visible_captions().size(), AudioDirector.MAX_CAPTIONS)
	t.check("Warning: Rain approaching" not in audio.visible_captions(), "oldest caption dropped")
	t.eq(audio.visible_captions().back(), String(loc.t("caption.weather.sandstorm")))
	# Captions expire on tick.
	audio.tick(2.0)
	t.eq(audio.visible_captions().size(), 3, "captions persist before TTL")
	audio.tick(2.1)
	t.eq(audio.visible_captions().size(), 0, "captions expire after TTL")
	# Disabling captions clears and suppresses new captions.
	audio.push_caption("caption.weather.rain")
	audio.set_captions_enabled(false)
	t.eq(audio.visible_captions().size(), 0)
	t.eq(audio.push_caption("caption.weather.rain"), "")
	audio.set_captions_enabled(true)
	# Weather warning plays critical cue with localized caption.
	var res: Dictionary = audio.play_weather_warning(&"weather.blizzard")
	t.eq(res["ok"], true)
	t.eq(audio.visible_captions().back(), String(loc.t("caption.weather.blizzard")))
	# Explicit critical cue.
	var cue: Dictionary = audio.play_critical_cue(&"sfx.weather_warning", "caption.weather.rain")
	t.eq(cue["ok"], true)
	t.eq(audio.visible_captions().size(), 2)
	audio.dispose()


func test_audio_music_crossfade_and_ambience(t) -> void:
	var audio := AudioDirector.new()
	audio.configure_voices(2)
	t.eq(audio.play_music(&"music.nope")["error"], "unknown_music")
	var music_events: Array[String] = []
	audio.music_changed.connect(func(mid: StringName) -> void:
		music_events.append(String(mid))
	)
	var r1: Dictionary = audio.play_music(&"music.menu", 1.0)
	t.eq(r1["ok"], true)
	t.eq(r1["unchanged"], false)
	t.eq(audio.current_music(), &"music.menu")
	t.eq(audio.music_fade_progress(), 0.0)
	audio.tick(0.5)
	t.almost(audio.music_fade_progress(), 0.5, 0.001)
	var same: Dictionary = audio.play_music(&"music.menu", 1.0)
	t.eq(same["unchanged"], true, "same track does not restart")
	t.eq(audio.previous_music(), &"")
	# Crossfade to another track.
	var r2: Dictionary = audio.play_music(&"music.biome.verdant", 2.0)
	t.eq(r2["unchanged"], false)
	t.eq(audio.previous_music(), &"music.menu")
	t.eq(audio.current_music(), &"music.biome.verdant")
	audio.tick(1.0)
	t.almost(audio.music_fade_progress(), 0.5, 0.001)
	audio.tick(1.0)
	t.almost(audio.music_fade_progress(), 1.0, 0.001)
	t.eq(audio.previous_music(), &"", "previous cleared when crossfade completes")
	t.eq(music_events, ["music.menu", "music.biome.verdant"])
	# Zero-second fade completes immediately; stop emits empty track.
	audio.play_music(&"music.biome.cinder", 0.0)
	t.eq(audio.previous_music(), &"")
	audio.stop_music(0.0)
	t.eq(audio.current_music(), &"")
	t.eq(audio.previous_music(), &"")
	t.eq(music_events.back(), "")
	# Ambience layers: biome + weather, bounded; unknown/clear omitted.
	var amb_events: Array = []
	audio.ambience_changed.connect(func(layers: Array) -> void:
		amb_events.append(layers)
	)
	var layers: Array[StringName] = audio.set_ambience(&"ambience.verdant_woods", &"weather.rain")
	t.eq(Array(layers), [&"ambience.verdant_woods", &"ambience.weather.rain"])
	t.eq(Array(audio.ambience_layers()), [&"ambience.verdant_woods", &"ambience.weather.rain"])
	var clear_layers: Array[StringName] = audio.set_ambience(&"ambience.verdant_woods", &"weather.clear")
	t.eq(Array(clear_layers), [&"ambience.verdant_woods"], "clear weather has no ambience layer")
	var bogus_layers: Array[StringName] = audio.set_ambience(&"bogus", &"weather.bogus")
	t.eq(bogus_layers.size(), 0)
	t.eq(amb_events.size(), 3)
	# Pause/background pause block tick (captions/fade freeze).
	audio.push_caption("caption.weather.rain")
	audio.play_music(&"music.menu", 2.0)
	audio.set_paused(true)
	audio.tick(5.0)
	t.eq(audio.visible_captions().size(), 1, "captions frozen while paused")
	audio.set_paused(false)
	audio.set_background_paused(true)
	audio.tick(5.0)
	t.eq(audio.visible_captions().size(), 1, "captions frozen while background paused")
	audio.set_background_paused(false)
	audio.tick(5.0)
	t.eq(audio.visible_captions().size(), 0)
	audio.dispose()


func test_audio_settings_and_player_host(t) -> void:
	var store = _new_store()
	t.eq(store.set_value("accessibility/captions", false), true)
	t.eq(store.set_value("audio/pause_on_background", false), true)
	t.eq(store.set_value("audio/master_volume", 0.5), true)
	t.eq(store.set_value("audio/music_volume", 0.25), true)
	t.eq(store.set_value("audio/sfx_volume", 0.0), true)
	t.eq(store.set_value("audio/ui_volume", 1.0), true)
	var audio := AudioDirector.new()
	audio.apply_settings(store)
	t.eq(audio.captions_enabled, false)
	t.eq(audio.pause_on_background, false)
	t.almost(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Master")), linear_to_db(0.5), 0.01)
	t.almost(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")), linear_to_db(0.25), 0.01)
	t.almost(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX")), -80.0, 0.01)
	t.eq(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), true)
	t.eq(AudioServer.is_bus_mute(AudioServer.get_bus_index("UI")), false)
	# background_paused ignores background when pause_on_background=false.
	audio.set_background_paused(true)
	t.eq(audio.background_paused, false)
	# Without an in-tree host the director still tracks pooled voices and streams.
	audio.configure_voices(3)
	t.eq(audio.pool_size(), 3)
	var play: Dictionary = audio.play_sfx(&"sfx.ui_accept")
	t.eq(play["ok"], true)
	t.eq(play["voice"], 0)
	t.check(audio._load_stream("sfx.ui_accept") is AudioStreamWAV, "WAV stream loads from manifest path")
	audio.push_caption("caption.weather.rain")
	t.eq(audio.visible_captions().size(), 0, "captions disabled by settings")
	audio.play_music(&"music.menu", 0.0)
	t.eq(audio.current_music(), &"music.menu")
	var amb: Array[StringName] = audio.set_ambience(&"ambience.verdant_woods", &"weather.rain")
	t.eq(amb.size(), 2)
	audio.dispose()
	_cleanup(STORE_PATH)
	store.free()


# --- PresentationDirector ----------------------------------------------------

func test_presentation_budgets_and_tint(t) -> void:
	var pres := PresentationDirector.new()
	t.check(pres.assets.size() >= 450, "manifest loaded")
	t.eq(pres.load_manifest("res://does_not_exist.json"), false)
	pres.configure({"particles": 400, "lights": 48, "sfx_voices": 16, "weather_multiplier": 1.0, "parallax_layers": 3})
	t.eq(pres.particle_budget, 400)
	t.eq(pres.light_budget, 48)
	pres.configure({"particles": 80, "lights": 12, "sfx_voices": 8, "weather_multiplier": 0.25, "parallax_layers": 1})
	t.eq(pres.particle_budget, 80)
	t.eq(pres.light_budget, 12)
	t.eq(pres.spawn_vfx(&"vfx.nope")["error"], "unknown_vfx")
	# Decor budget: 80 particles, no weather yet.
	var d1: Dictionary = pres.spawn_vfx(&"vfx.ashfall", {"particles": 50, "duration": 0.5})
	t.eq(d1["ok"], true)
	t.eq(d1["particles"], 50)
	var d2: Dictionary = pres.spawn_vfx(&"vfx.ashfall", {"particles": 40, "duration": 0.5})
	t.eq(d2["ok"], false)
	t.eq(d2["reason"], "particle_budget")
	t.eq(pres.dropped_decor_count(), 1)
	t.eq(pres.spawned_decor_count(), 1)
	# Weather particle density drives cap.
	t.eq(pres.spawn_weather_ambient(&"weather.clear"), 0)
	t.eq(pres.spawn_weather_ambient(&"weather.rain"), int(floor(80.0 * 0.35 * 0.25)))
	t.eq(pres.weather_particles(), 7)
	var blizzard: int = pres.spawn_weather_ambient(&"weather.blizzard")
	t.eq(blizzard, mini(int(floor(80.0 * 0.25)), int(floor(80.0 * 0.75 * 0.25))))
	# Critical event evicts decor when needed, but still respects the hard budget.
	pres.spawn_weather_ambient(&"weather.clear")
	var c1: Dictionary = pres.spawn_vfx(&"vfx.cinderhorn_vents", {"particles": 40, "priority": "critical", "duration": 1.0})
	t.eq(c1["ok"], true)
	t.eq(pres.spawned_critical_count(), 1)
	t.eq(pres.active_vfx_ids(), ["vfx.cinderhorn_vents"], "decor evicted for critical event")
	t.check(pres.dropped_decor_count() >= 1, "evicted decor counted as dropped")
	# Critical events respect the hard budget too: oldest critical is evicted.
	var c2: Dictionary = pres.spawn_vfx(&"vfx.cinderhorn_charge", {"particles": 70, "priority": "critical", "duration": 1.0})
	t.eq(c2["ok"], true)
	t.eq(pres.active_particles(), 70, "critical events stay within budget")
	t.check(pres.active_particles() <= pres.particle_budget, "particle budget never exceeded")
	t.eq(pres.active_vfx_ids(), ["vfx.cinderhorn_charge"], "oldest critical evicted for newer critical")
	t.eq(pres.dropped_critical_count(), 1)
	t.eq(pres.spawned_critical_count(), 2)
	t.eq(pres.spawn_vfx(&"vfx.ashfall", {"particles": 11})["ok"], false, "decor rejected while criticals fill budget")
	# A single event larger than the budget is rejected without evicting active events.
	var oversized: Dictionary = pres.spawn_vfx(&"vfx.cinderhorn_charge", {"particles": 81, "priority": "critical", "duration": 1.0})
	t.eq(oversized["ok"], false)
	t.eq(oversized["reason"], "particle_budget")
	t.eq(pres.dropped_critical_count(), 2)
	t.eq(pres.active_vfx_ids(), ["vfx.cinderhorn_charge"], "oversized event leaves active critical intact")
	# Weather ambient shares the hard particle cap with active critical VFX.
	t.eq(pres.spawn_weather_ambient(&"weather.blizzard"), 10, "weather clamped to remaining particle budget")
	t.check(pres.active_particles() + pres.weather_particles() <= pres.particle_budget, "weather + active VFX within hard cap")
	pres.spawn_weather_ambient(&"weather.clear")
	t.eq(pres.weather_particles(), 0)
	# Expiry on tick.
	pres.tick(0.6)
	t.eq(pres.active_vfx_count(), 1, "remaining critical persists")
	pres.tick(0.5)
	t.eq(pres.active_vfx_count(), 0)
	t.eq(pres.active_particles(), 0)
	# Shrinking quality trims active events.
	pres.configure({"particles": 60, "lights": 2, "weather_multiplier": 0.25, "parallax_layers": 1})
	pres.spawn_vfx(&"vfx.ashfall", {"particles": 50, "duration": 2.0})
	t.eq(pres.active_particles(), 50)
	pres.configure({"particles": 40, "lights": 2, "weather_multiplier": 0.25, "parallax_layers": 1})
	t.eq(pres.active_vfx_count(), 0, "configure trims decor to smaller budget")
	# Weather ambient trimmed by configure as well.
	pres.spawn_weather_ambient(&"weather.blizzard")
	pres.configure({"particles": 20, "lights": 2, "weather_multiplier": 0.25, "parallax_layers": 1})
	t.check(pres.weather_particles() <= int(floor(20.0 * 0.25)), "weather particles clamped on configure")
	# Tint: day+clear white, night+rain multiplied, clear_<biome> treated as clear.
	t.eq(pres.world_tint("day", &"weather.clear"), Color(1, 1, 1, 1))
	var night_rain: Color = pres.world_tint("night", &"weather.rain")
	t.almost(night_rain.r, 0.52 * 0.82, 0.001)
	t.almost(night_rain.g, 0.58 * 0.88, 0.001)
	t.almost(night_rain.b, 0.78 * 0.98, 0.001)
	t.eq(pres.world_tint("dusk", &"weather.clear_verdant"), Color(0.92, 0.74, 0.62, 1.0))
	t.eq(pres.world_tint("unknown", &"weather.unknown"), Color(1, 1, 1, 1))


func test_presentation_lights_parallax_animation(t) -> void:
	var pres := PresentationDirector.new()
	pres.configure({"particles": 100, "lights": 3, "weather_multiplier": 1.0, "parallax_layers": 3})
	t.eq(pres.request_light(""), false)
	t.eq(pres.request_light("torch_1"), true)
	t.eq(pres.request_light("torch_1"), true, "duplicate light is idempotent")
	t.eq(pres.active_lights(), 1)
	t.eq(pres.request_light("torch_2"), true)
	t.eq(pres.request_light("torch_3"), true)
	t.eq(pres.request_light("torch_4"), false, "light budget enforced")
	t.eq(pres.active_lights(), 3)
	pres.release_light("torch_2")
	t.eq(pres.active_lights(), 2)
	t.eq(pres.request_light("torch_4"), true)
	pres.configure({"particles": 100, "lights": 1, "weather_multiplier": 1.0, "parallax_layers": 1})
	t.eq(pres.active_lights(), 1, "configure trims lights")
	# Parallax layer cap follows quality budget.
	pres.configure({"particles": 100, "lights": 4, "weather_multiplier": 1.0, "parallax_layers": 3})
	t.eq(pres.parallax_layers_for(&"parallax.verdant_woods"), 3)
	pres.configure({"particles": 100, "lights": 4, "weather_multiplier": 1.0, "parallax_layers": 2})
	t.eq(pres.parallax_layers_for(&"parallax.verdant_woods"), 2)
	t.eq(pres.parallax_layers_for(&"unknown_ref"), 1)
	# Animation clip selection and frame stepping.
	t.eq(pres.animation_clip(&"sfx.ui_accept", "idle")["error"], "unknown_sprite")
	var idle: Dictionary = pres.animation_clip(&"sprite.boss.aurelith", "idle")
	t.eq(idle["ok"], true)
	t.eq(idle["animation"], "idle")
	t.eq(idle["row"], 0)
	t.eq(idle["frames"], 4)
	t.eq(idle["fps"], 8.0)
	t.eq(idle["loop"], true)
	t.eq(idle["fallback"], false)
	t.check(FileAccess.file_exists(String(idle["path"])), "sprite sheet path exists")
	var fallback: Dictionary = pres.animation_clip(&"sprite.boss.aurelith", "does_not_exist")
	t.eq(fallback["ok"], true)
	t.eq(fallback["animation"], "idle")
	t.eq(fallback["fallback"], true)
	var attack: Dictionary = pres.animation_clip(&"sprite.boss.aurelith", "attack")
	t.eq(attack["loop"], false)
	t.eq(pres.animation_frame(idle, 0.0), 0)
	t.eq(pres.animation_frame(idle, 0.25), 2)
	t.eq(pres.animation_frame(idle, 1.0), 0, "looping animation wraps")
	t.eq(pres.animation_frame(attack, 10.0), 3, "non-looping clamps to last frame")
	t.eq(pres.animation_frame({"ok": false}, 1.0), 0)


func test_presentation_accessibility_policy(t) -> void:
	var pres := PresentationDirector.new()
	pres.apply_accessibility({
		"screen_shake_scale": 0.5,
		"damage_numbers": false,
		"flashing_reduction": true,
		"high_contrast": true,
		"colorblind_cues": false,
		"vibration": false,
	})
	t.almost(pres.screen_shake_scale, 0.5, 0.0001)
	t.eq(pres.damage_numbers_enabled, false)
	t.eq(pres.flashing_reduction, true)
	t.eq(pres.high_contrast, true)
	t.eq(pres.colorblind_cues, false)
	t.eq(pres.vibration_enabled, false)
	t.eq(pres.can_show_damage_number(), false)
	# Shake scales with accessibility and zero disables.
	var reduced: Vector2 = pres.screen_shake_offset(4.0, 1.25, 7)
	pres.apply_accessibility({"screen_shake_scale": 1.0})
	var full: Vector2 = pres.screen_shake_offset(4.0, 1.25, 7)
	t.almost(reduced.x, full.x * 0.5, 0.001, "reduced shake halves x magnitude")
	t.almost(reduced.y, full.y * 0.5, 0.001, "reduced shake halves y magnitude")
	t.eq(pres.screen_shake_offset(4.0, 1.25, 7), full, "shake deterministic")
	t.ne(pres.screen_shake_offset(4.0, 1.25, 8), full, "seed changes phase")
	pres.apply_accessibility({"screen_shake_scale": 0.0})
	t.eq(pres.screen_shake_offset(10.0, 0.5), Vector2.ZERO)
	# Flash rate limiting with flashing_reduction on.
	t.eq(pres.request_flash(1.0), 1.0)
	t.eq(pres.request_flash(0.5), 0.5)
	t.eq(pres.request_flash(0.8), 0.8)
	t.eq(pres.flashes_in_window(), 3)
	t.eq(pres.request_flash(1.0), 0.0, "fourth flash within one second reduced")
	t.eq(pres.request_flash(-1.0), 0.0)
	pres.tick(0.5)
	t.eq(pres.request_flash(1.0), 0.0, "still inside one-second window")
	pres.tick(0.5)
	t.eq(pres.flashes_in_window(), 0, "window expires after one second")
	t.eq(pres.request_flash(1.0), 1.0)
	# Flashing reduction off removes the rate cap.
	pres.apply_accessibility({"flashing_reduction": false})
	for i in 5:
		t.eq(pres.request_flash(1.0), 1.0, "no flash cap when reduction disabled")
	t.check(pres.flashes_in_window() >= 5, "flashes tracked without reduction")
	# Vibration respects toggle and duration.
	t.eq(pres.vibrate(40), false, "vibration disabled")
	pres.apply_accessibility({"vibration": true})
	t.eq(pres.vibrate(0), false, "zero duration ignored")
	t.eq(pres.vibrate(40), true)
	t.eq(pres.vibration_requests(), 1)
	# Damage numbers toggle back on.
	pres.apply_accessibility({"damage_numbers": true})
	t.eq(pres.can_show_damage_number(), true)
	# Accessibility map from App shape does not require every key.
	pres.apply_accessibility({})
	t.eq(pres.damage_numbers_enabled, true, "missing keys keep prior values")
