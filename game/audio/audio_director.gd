class_name AudioDirector
extends RefCounted
## Audio playback orchestration (docs/AUDIO_VFX_PLAN.md): bus volumes, pooled
## round-robin SFX voices, music crossfade state, bounded ambience layers, captions,
## and pause/background pausing. Works headless without a playback host: state,
## budgets, and pooling are tracked even when raw streams cannot be decoded.

signal sfx_played(sfx_id: StringName, voice_index: int)
signal music_changed(music_id: StringName)
signal ambience_changed(layers: Array)
signal caption_added(text: String, caption_key: String)
signal background_pause_changed(paused: bool)

const MANIFEST_PATH := "res://assets/art_manifest.json"
const MAX_VOICES := 16
const MAX_CAPTIONS := 3
const CAPTION_TTL_SEC := 4.0
const MAX_AMBIENCE_LAYERS := 2
const UI_BUS := "UI"
const AUDIO_BUS_SETTINGS: Dictionary = {
	"Master": "audio/master_volume",
	"Music": "audio/music_volume",
	"Ambience": "audio/ambience_volume",
	"SFX": "audio/sfx_volume",
	"UI": "audio/ui_volume",
}

var assets: Dictionary = {}
var localization: Variant = null
var host: Node = null
var voice_limit: int = MAX_VOICES
var captions_enabled: bool = true
var paused: bool = false
var background_paused: bool = false
var pause_on_background: bool = true

var _stream_cache: Dictionary = {}
var _voices: Array = []
var _voice_players: Array = []
var _next_voice: int = 0
var _music_current: StringName = &""
var _music_previous: StringName = &""
var _music_fade_t: float = 0.0
var _music_fade_dur: float = 0.0
var _music_players: Dictionary = {}
var _ambience_layers: Array[StringName] = []
var _ambience_players: Dictionary = {}
var _captions: Array = []
var _clock: float = 0.0
var _total_sfx_plays: int = 0


func _init(p_host: Node = null) -> void:
	host = p_host
	load_manifest()


func load_manifest(path: String = MANIFEST_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var root: Dictionary = parsed
	if typeof(root.get("assets")) != TYPE_DICTIONARY:
		return false
	assets = root["assets"]
	return true


func configure_voices(limit: int) -> void:
	voice_limit = clampi(limit, 1, MAX_VOICES)
	_teardown_players()
	_rebuild_voices()


## Resizes only the SFX pool (quality tier change); music/ambience keep playing.
func set_voice_limit(limit: int) -> void:
	var next_limit := clampi(limit, 1, MAX_VOICES)
	if next_limit == voice_limit and not _voices.is_empty():
		return
	voice_limit = next_limit
	_dispose_voice_players()
	_rebuild_voices()


func _dispose_voice_players() -> void:
	for player: Variant in _voice_players:
		_release_player(player)
	_voices.clear()
	_voice_players.clear()
	_next_voice = 0


func _rebuild_voices() -> void:
	_voices.clear()
	_voice_players.clear()
	_next_voice = 0
	for i in voice_limit:
		_voices.append({"index": i, "busy_until": 0.0, "uses": 0})
		if host != null and host.is_inside_tree():
			var player := AudioStreamPlayer.new()
			player.bus = "SFX"
			host.add_child(player)
			_voice_players.append(player)
		else:
			_voice_players.append(null)


func _release_player(player: Variant) -> void:
	if not (player is AudioStreamPlayer) or not is_instance_valid(player):
		return
	var ap := player as AudioStreamPlayer
	ap.stop()
	ap.stream = null
	if host != null and ap.get_parent() == host:
		host.remove_child(ap)
	ap.free()


func _teardown_players() -> void:
	for player: Variant in _voice_players:
		_release_player(player)
	for key: Variant in _music_players:
		_release_player(_music_players[key])
	for key: Variant in _ambience_players:
		_release_player(_ambience_players[key])
	_music_players.clear()
	_ambience_players.clear()


func _ensure_bus_player(bus: String) -> AudioStreamPlayer:
	if host == null or not host.is_inside_tree():
		return null
	var player := AudioStreamPlayer.new()
	player.bus = bus
	host.add_child(player)
	return player


func _load_stream(asset_id: String) -> AudioStreamWAV:
	if _stream_cache.has(asset_id):
		return _stream_cache[asset_id]
	var entry: Variant = assets.get(asset_id)
	if typeof(entry) != TYPE_DICTIONARY:
		_stream_cache[asset_id] = null
		return null
	var path := String((entry as Dictionary).get("path", ""))
	var stream: AudioStreamWAV = null
	if not path.is_empty() and FileAccess.file_exists(path):
		var bytes := FileAccess.get_file_as_bytes(path)
		if not bytes.is_empty() and ClassDB.class_has_method("AudioStreamWAV", "load_from_buffer"):
			stream = AudioStreamWAV.load_from_buffer(bytes)
		elif ClassDB.class_has_method("AudioStreamWAV", "load_from_file"):
			stream = AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(path))
	if stream != null and bool((entry as Dictionary).get("loop", false)):
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
	_stream_cache[asset_id] = stream
	return stream


## Headless runs have no audio device to play to; skip creating playback objects
## (state/pool tests still run), avoiding dummy-driver playbacks at shutdown.
func _can_play() -> bool:
	return DisplayServer.get_name() != "headless"


func _ensure_voice_pool() -> void:
	if _voices.is_empty():
		configure_voices(voice_limit)


## Plays a pooled SFX. Returns {ok, error?, voice?, duration?}.
func play_sfx(sfx_id: Variant, opts: Dictionary = {}) -> Dictionary:
	var sid := StringName(String(sfx_id))
	if background_paused:
		return {"ok": false, "error": "background_paused"}
	if paused and not bool(opts.get("ui", false)):
		return {"ok": false, "error": "paused"}
	_ensure_voice_pool()
	var entry: Variant = assets.get(String(sid))
	if typeof(entry) != TYPE_DICTIONARY or String((entry as Dictionary).get("category", "")) != "sfx":
		return {"ok": false, "error": "unknown_sfx"}
	var duration := float((entry as Dictionary).get("duration_sec", 0.1))
	var voice_index := _select_voice()
	var voice: Dictionary = _voices[voice_index]
	voice["busy_until"] = _clock + duration
	voice["uses"] = int(voice["uses"]) + 1
	voice["last_sfx"] = sid
	_next_voice = (voice_index + 1) % _voices.size()
	_total_sfx_plays += 1
	var bus := String(opts.get("bus", UI_BUS if bool(opts.get("ui", false)) else "SFX"))
	var player: Variant = _voice_players[voice_index] if voice_index < _voice_players.size() else null
	if player is AudioStreamPlayer:
		var ap := player as AudioStreamPlayer
		ap.bus = bus
		ap.stream = _load_stream(String(sid))
		ap.pitch_scale = clampf(float(opts.get("pitch", 1.0)), 0.5, 2.0)
		ap.volume_db = float(opts.get("volume_db", 0.0))
		if _can_play() and ap.is_inside_tree() and ap.stream != null and not paused:
			ap.play()
	var caption_key := String(opts.get("caption_key", ""))
	if not caption_key.is_empty():
		push_caption(caption_key, opts.get("caption_args", []))
	sfx_played.emit(sid, voice_index)
	return {"ok": true, "voice": voice_index, "duration": duration, "bus": bus}


func _select_voice() -> int:
	if _voices.is_empty():
		return 0
	for offset in _voices.size():
		var idx := (_next_voice + offset) % _voices.size()
		if float((_voices[idx] as Dictionary).get("busy_until", 0.0)) <= _clock:
			return idx
	# All voices busy: steal the next round-robin voice (pooled, bounded, no allocation).
	return _next_voice % _voices.size()


func play_ui_sfx(sfx_id: Variant) -> Dictionary:
	return play_sfx(sfx_id, {"ui": true})


func play_critical_cue(sfx_id: Variant, caption_key: String, caption_args: Variant = [], opts: Dictionary = {}) -> Dictionary:
	var merged: Dictionary = opts.duplicate()
	merged["caption_key"] = caption_key
	merged["caption_args"] = caption_args
	return play_sfx(sfx_id, merged)


func play_weather_warning(weather_id: StringName) -> Dictionary:
	var suffix := String(weather_id).trim_prefix("weather.")
	return play_critical_cue(
		&"sfx.weather_warning",
		"caption.weather.%s" % suffix
	)


func push_caption(caption_key: String, args: Variant = []) -> String:
	if not captions_enabled or caption_key.is_empty():
		return ""
	var text := caption_key
	if localization != null:
		text = String(localization.t(caption_key, args))
	for i in _captions.size():
		if String((_captions[i] as Dictionary)["key"]) == caption_key:
			# Repeated cue refreshes the existing caption instead of stacking duplicates.
			var existing: Dictionary = _captions[i]
			existing["text"] = text
			existing["remaining"] = CAPTION_TTL_SEC
			_captions.remove_at(i)
			_captions.append(existing)
			return text
	if _captions.size() >= MAX_CAPTIONS:
		_captions.pop_front()
	_captions.append({"key": caption_key, "text": text, "remaining": CAPTION_TTL_SEC})
	caption_added.emit(text, caption_key)
	return text


func visible_captions() -> Array[String]:
	var out: Array[String] = []
	for item: Dictionary in _captions:
		out.append(String(item["text"]))
	return out


func set_captions_enabled(enabled: bool) -> void:
	captions_enabled = enabled
	if not enabled:
		_captions.clear()


func play_music(music_id: Variant, crossfade_sec: float = 1.0) -> Dictionary:
	var mid := StringName(String(music_id))
	var entry: Variant = assets.get(String(mid))
	if typeof(entry) != TYPE_DICTIONARY or String((entry as Dictionary).get("category", "")) != "music":
		return {"ok": false, "error": "unknown_music"}
	if mid == _music_current:
		return {"ok": true, "unchanged": true}
	_music_previous = _music_current
	_music_current = mid
	_music_fade_dur = maxf(0.0, crossfade_sec)
	_music_fade_t = 0.0
	_start_music_player(mid, 0.0)
	if _music_fade_dur <= 0.0:
		_finish_crossfade()
	music_changed.emit(mid)
	return {"ok": true, "unchanged": false}


func stop_music(fade_sec: float = 0.5) -> void:
	if _music_current.is_empty():
		return
	_music_previous = _music_current
	_music_current = &""
	_music_fade_dur = maxf(0.0, fade_sec)
	_music_fade_t = 0.0
	if _music_fade_dur <= 0.0:
		_finish_crossfade()
	music_changed.emit(&"")


func _start_music_player(mid: StringName, fade_from_db: float) -> void:
	if host == null or not host.is_inside_tree():
		return
	var key := String(mid)
	if not _music_players.has(key):
		var player := _ensure_bus_player("Music")
		if player != null:
			_music_players[key] = player
	var mp: Variant = _music_players.get(key)
	if mp is AudioStreamPlayer:
		var player2 := mp as AudioStreamPlayer
		player2.stream = _load_stream(key)
		player2.volume_db = fade_from_db
		if _can_play() and player2.is_inside_tree() and player2.stream != null and not paused and not background_paused:
			player2.play()


func _finish_crossfade() -> void:
	if not _music_previous.is_empty():
		var prev: Variant = _music_players.get(String(_music_previous))
		if prev is AudioStreamPlayer:
			(prev as AudioStreamPlayer).stop()
		_music_players.erase(String(_music_previous))
	_music_previous = &""
	var cur: Variant = _music_players.get(String(_music_current))
	if cur is AudioStreamPlayer:
		(cur as AudioStreamPlayer).volume_db = 0.0


func current_music() -> StringName:
	return _music_current


func previous_music() -> StringName:
	return _music_previous


func music_fade_progress() -> float:
	if _music_fade_dur <= 0.0:
		return 1.0
	return clampf(_music_fade_t / _music_fade_dur, 0.0, 1.0)


func set_ambience(biome_id: Variant, weather_id: Variant = &"") -> Array[StringName]:
	var layers: Array[StringName] = []
	var biome_entry := String(biome_id)
	if assets.has(biome_entry) and String((assets[biome_entry] as Dictionary).get("category", "")) == "ambience":
		layers.append(StringName(biome_entry))
	var weather_key := "ambience.weather.%s" % String(weather_id).trim_prefix("weather.")
	if not String(weather_id).is_empty() and assets.has(weather_key):
		layers.append(StringName(weather_key))
	while layers.size() > MAX_AMBIENCE_LAYERS:
		layers.pop_back()
	_update_ambience_players(layers)
	_ambience_layers = layers
	ambience_changed.emit(layers.duplicate())
	return layers


func _update_ambience_players(layers: Array[StringName]) -> void:
	for key: Variant in _ambience_players.keys():
		if not (StringName(String(key)) in layers):
			_release_player(_ambience_players[key])
			_ambience_players.erase(key)
	for layer: StringName in layers:
		if not _ambience_players.has(String(layer)) and host != null and host.is_inside_tree():
			var player2 := _ensure_bus_player("Ambience")
			if player2 != null:
				player2.stream = _load_stream(String(layer))
				_ambience_players[String(layer)] = player2
		var ap: Variant = _ambience_players.get(String(layer))
		if ap is AudioStreamPlayer:
			if _can_play() and (ap as AudioStreamPlayer).is_inside_tree() and (ap as AudioStreamPlayer).stream != null \
				and not paused and not background_paused:
				(ap as AudioStreamPlayer).play()


func ambience_layers() -> Array[StringName]:
	return _ambience_layers.duplicate()


func apply_settings(store: Node) -> void:
	if store == null:
		return
	var maybe_loc: Variant = store.get("localization")
	if maybe_loc != null:
		localization = maybe_loc
	captions_enabled = bool(store.get_value("accessibility/captions"))
	if not captions_enabled:
		_captions.clear()
	pause_on_background = bool(store.get_value("audio/pause_on_background"))
	if not pause_on_background:
		set_background_paused(false)
	_apply_bus_volumes(store)


func _apply_bus_volumes(store: Node) -> void:
	for bus_name: String in AUDIO_BUS_SETTINGS:
		var index := AudioServer.get_bus_index(bus_name)
		if index < 0:
			if bus_name == "Master":
				index = 0
			else:
				AudioServer.add_bus()
				index = AudioServer.bus_count - 1
				AudioServer.set_bus_name(index, bus_name)
				AudioServer.set_bus_send(index, "Master")
		var linear := clampf(float(store.get_value(String(AUDIO_BUS_SETTINGS[bus_name]))), 0.0, 1.0)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(linear, 0.0001)) if linear > 0.0 else -80.0)
		AudioServer.set_bus_mute(index, linear <= 0.0)


func set_paused(value: bool) -> void:
	if paused == value:
		return
	paused = value
	_sync_stream_pause()


func set_background_paused(value: bool) -> void:
	var next := value and pause_on_background
	if background_paused == next:
		return
	background_paused = next
	_sync_stream_pause()
	background_pause_changed.emit(background_paused)


func _sync_stream_pause() -> void:
	var should_pause := paused or background_paused
	for player: Variant in _voice_players:
		if player is AudioStreamPlayer:
			(player as AudioStreamPlayer).stream_paused = should_pause
	for key: Variant in _music_players:
		var mp: Variant = _music_players[key]
		if mp is AudioStreamPlayer:
			(mp as AudioStreamPlayer).stream_paused = should_pause
	for key: Variant in _ambience_players:
		var ap: Variant = _ambience_players[key]
		if ap is AudioStreamPlayer:
			(ap as AudioStreamPlayer).stream_paused = should_pause


func tick(delta: float) -> void:
	if delta <= 0.0 or background_paused:
		return
	_clock += delta
	if not paused:
		for i in range(_captions.size() - 1, -1, -1):
			var item: Dictionary = _captions[i]
			item["remaining"] = float(item["remaining"]) - delta
			if float(item["remaining"]) <= 0.0:
				_captions.remove_at(i)
		if _music_fade_dur > 0.0 and _music_fade_t < _music_fade_dur:
			_music_fade_t = minf(_music_fade_dur, _music_fade_t + delta)
			var progress := _music_fade_t / _music_fade_dur
			var cur: Variant = _music_players.get(String(_music_current))
			if cur is AudioStreamPlayer:
				(cur as AudioStreamPlayer).volume_db = linear_to_db(maxf(0.0001, progress))
			var prev: Variant = _music_players.get(String(_music_previous))
			if prev is AudioStreamPlayer:
				(prev as AudioStreamPlayer).volume_db = linear_to_db(maxf(0.0001, 1.0 - progress))
			if _music_fade_t >= _music_fade_dur:
				_finish_crossfade()


func pool_size() -> int:
	return _voices.size()


func active_voice_count() -> int:
	var count := 0
	for voice: Dictionary in _voices:
		if float(voice["busy_until"]) > _clock:
			count += 1
	return count


func voice_uses() -> Array[int]:
	var out: Array[int] = []
	for voice: Dictionary in _voices:
		out.append(int(voice["uses"]))
	return out


func total_sfx_plays() -> int:
	return _total_sfx_plays


func dispose() -> void:
	_teardown_players()
	_voices.clear()
	_voice_players.clear()
	_stream_cache.clear()
