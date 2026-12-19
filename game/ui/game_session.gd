class_name GameSession
extends RefCounted
## UI-facing application/session state and screen-flow model (docs/UI_UX_SPEC.md §2–5).
## Owns the new-world/load/save/pause/delete flow and connects screens to the pure
## Phase 3–5 services. No rendering or display calls; fully headless-testable.

signal screen_changed(screen: String)
signal state_changed
signal toast_changed(text: String, kind: String)
signal save_status_changed(status: String, detail: String)
signal world_loaded
signal world_closed
signal hint_changed(hint_key: String)

const SCREENS: Array[String] = [
	"main_menu", "slots", "world_setup", "recovery", "settings",
	"hud", "pause", "inventory", "trade", "npc", "quest_map",
	"death", "help", "tutorial_hint",
]
const MODAL_SCREENS: Array[String] = [
	"pause", "inventory", "settings", "quest_map", "trade", "npc", "help", "recovery",
]
const HINT_KEYS: Array[String] = ["move", "mine", "craft", "housing", "danger"]
const MOVES: Array[String] = ["survival", "creative"]
const WORLD_SIZES: Array[String] = ["standard", "large"]
const AUTOSAVE_INTERVAL_SEC := 300.0
const RESPAWN_SEC := 3.0
const STARTER_ITEMS: Dictionary = {
	"item.driftwood_pickaxe": 1,
	"item.driftwood_axe": 1,
	"item.driftwood_sword": 1,
	"item.wood_block": 40,
	"item.stone_block": 20,
	"item.moss_fiber": 10,
}
const SEED_REGEX := "^[A-Za-z0-9][A-Za-z0-9_-]{0,63}$"

var db: Variant = null
var save_service: Variant = null
var settings: Variant = null
var events: Variant = null
var app: Variant = null
var audio: Variant = null
var presentation: Variant = null
var loc: Variant = null
var crafter: CraftingService = null
var input_router: InputRouter = null
var persist_settings: bool = true
## Last polled gameplay/UI intent (keyboard/mouse + controller + touch).
var input_intent: InputIntent = InputIntent.new()
## Shared live touch state: layout in logical coords and active contact map.
var touch_layout: Dictionary = {}
var touch_contacts: Dictionary = {}

var current_screen: String = "main_menu"
var screen_stack: Array[String] = []
var in_world: bool = false
var mode: String = "survival"
var world_seed: String = ""
var world_size: String = "standard"
var world_width: int = 2048
var world_height: int = 512
var created_at_unix: int = 0
var play_time_sec: float = 0.0
var target_slot: int = 1
var world: WorldState = null
## True between _apply_loaded() and the next new_world()/menu; start positions come from the save.
var loaded_from_save: bool = false
var world_runtime: Variant = null
var pending_loaded_chunks: Dictionary = {}
var player_tile: Vector2i = Vector2i.ZERO
var player_position: Vector2 = Vector2.ZERO
var inventory: InventoryContainer = null
var equipment: EquipmentState = null
var progression: PlayerProgression = null
var quest_log: QuestLog = null
var time_weather: TimeWeather = null
var npcs: Dictionary = {}
var chest: InventoryContainer = null
var current_npc_id: StringName = &""
var housing_anchor: Vector2i = Vector2i.ZERO
var discovered_shrines: Array[Vector2i] = []
var death_position: Vector2i = Vector2i.ZERO
var has_death_marker: bool = false

# Screen-local UI selections.
var selected_hotbar: int = 0
var selected_inventory_slot: int = -1
var selected_chest_slot: int = -1
var inventory_tab: String = "inventory"
var recipe_category: String = "all"
var craftable_only: bool = false
var quest_tab: String = "main"
var tracked_quest_id: StringName = &""
var settings_tab: String = "video"
var world_setup_mode: String = "survival"
var world_setup_size: String = "standard"
var world_setup_slot: int = 0
var active_statuses: Array = []
var world_setup_seed: String = ""
var world_setup_error: String = ""
var trade_tab: String = "buy"
var load_error: String = ""
var pending_delete_slot: int = 0
var pending_save_quit: bool = false
var save_status: String = "idle"
var save_detail: String = ""
var save_error_visible: bool = false
var toast_text: String = ""
var toast_kind: String = "info"
var interaction_prompt_key: String = ""
var active_boss: Dictionary = {}
var active_hint: String = ""
var dismissed_hints: Dictionary = {}
var respawn_timer: float = 0.0
var last_slot_statuses: Array[Dictionary] = []

var _autosave_timer: float = 0.0
var _background_paused: bool = false
var _background_saved_this_pause: bool = false
var background_save_count: int = 0
var last_background_save_ok: bool = false
var _loaded_created_at: int = 0
var _seed_regex: RegEx = null


func setup(
	p_db: Variant,
	p_save: Variant,
	p_settings: Variant,
	p_events: Variant = null,
	p_app: Variant = null,
	p_audio: Variant = null,
	p_presentation: Variant = null
) -> void:
	db = p_db
	save_service = p_save
	settings = p_settings
	events = p_events
	app = p_app
	audio = p_audio
	presentation = p_presentation
	if crafter == null:
		crafter = CraftingService.new()
	if input_router == null:
		input_router = InputRouter.new()
		input_router.configure(settings)
	if loc == null:
		if app != null and app.get("localization") != null:
			loc = app.localization
		else:
			loc = LocalizationService.new()
			var locale_text := "en"
			if settings != null:
				locale_text = String(settings.get_value("language/locale"))
			if not loc.set_locale(locale_text):
				loc.set_locale("en")
	if audio != null and loc != null:
		audio.localization = loc
	if audio != null and app != null and app.has_method("quality_config") and audio.has_method("configure_voices"):
		audio.configure_voices(int((app.quality_config() as Dictionary).get("sfx_voices", 16)))
	if save_service != null and save_service.has_signal("save_finished"):
		if not save_service.save_finished.is_connected(_on_save_finished):
			save_service.save_finished.connect(_on_save_finished)
	if app != null and app.has_signal("background_paused_changed"):
		if not app.background_paused_changed.is_connected(_on_background_paused_changed):
			app.background_paused_changed.connect(_on_background_paused_changed)
	if app != null and app.has_signal("background_save_requested"):
		if not app.background_save_requested.is_connected(_on_background_save_requested):
			app.background_save_requested.connect(_on_background_save_requested)
	if app != null and app.has_signal("background_resumed"):
		if not app.background_resumed.is_connected(_on_background_resumed):
			app.background_resumed.connect(_on_background_resumed)
	if app != null and app.has_signal("back_requested"):
		if not app.back_requested.is_connected(handle_back_request):
			app.back_requested.connect(handle_back_request)
	if app != null and app.has_signal("close_requested"):
		if not app.close_requested.is_connected(_on_close_requested):
			app.close_requested.connect(_on_close_requested)


func _seed_valid(text: String) -> bool:
	if text.is_empty() or text.length() > 64:
		return false
	if _seed_regex == null:
		_seed_regex = RegEx.new()
		_seed_regex.compile(SEED_REGEX)
	return _seed_regex.search(text) != null


func _reset_screen_stack(screen: String) -> void:
	screen_stack.clear()
	current_screen = screen
	screen_changed.emit(current_screen)


func open_screen(screen: String) -> bool:
	if not (screen in SCREENS):
		return false
	if screen == current_screen:
		return true
	if screen == "hud":
		screen_stack.clear()
	elif current_screen == "settings" and screen in ["main_menu", "pause"]:
		screen_stack.clear()
	else:
		if not screen_stack.is_empty() and screen_stack.back() == screen:
			screen_stack.pop_back()
		else:
			screen_stack.append(current_screen)
	current_screen = screen
	_enter_screen(screen)
	screen_changed.emit(current_screen)
	return true


func _enter_screen(screen: String) -> void:
	if screen == "pause":
		pending_save_quit = false
		if audio != null:
			audio.set_paused(true)
	elif screen == "hud":
		screen_stack.clear()
		if audio != null:
			audio.set_paused(false)
	elif screen == "inventory":
		inventory_tab = "inventory"
	if screen == "world_setup":
		world_setup_mode = mode if in_world or not mode.is_empty() else "survival"
		world_setup_error = ""
		if world_setup_seed.is_empty():
			world_setup_seed = _default_seed()
	state_changed.emit()


func back() -> bool:
	if pending_delete_slot != 0:
		pending_delete_slot = 0
		state_changed.emit()
		return true
	if pending_save_quit:
		pending_save_quit = false
		state_changed.emit()
		return true
	if screen_stack.is_empty():
		if in_world and current_screen == "settings":
			current_screen = "pause"
			screen_changed.emit(current_screen)
			state_changed.emit()
			return true
		return false
	current_screen = screen_stack.pop_back()
	if current_screen == "hud":
		screen_stack.clear()
		if audio != null:
			audio.set_paused(false)
	elif audio != null:
		audio.set_paused(current_screen == "pause")
	state_changed.emit()
	screen_changed.emit(current_screen)
	return true


## Mode-independent: menus themselves do not advance simulation.
func simulation_paused() -> bool:
	if not in_world or _background_paused:
		return true
	if current_screen == "death":
		return true
	return current_screen in MODAL_SCREENS or current_screen == "main_menu" \
		or current_screen == "slots" or current_screen == "world_setup" or current_screen == "tutorial_hint"


func _default_seed() -> String:
	return "wildroot-%d" % [int(Time.get_unix_time_from_system()) % 1000000]


func open_main_menu() -> void:
	if world_runtime != null and world_runtime.has_method("clear_world"):
		world_runtime.clear_world()
	world_runtime = null
	in_world = false
	world = null
	loaded_from_save = false
	pending_loaded_chunks.clear()
	_background_saved_this_pause = false
	if audio != null:
		audio.set_paused(false)
		audio.play_music("music.menu")
	_reset_screen_stack("main_menu")
	refresh_slots()
	world_closed.emit()


func open_settings(tab: String = "") -> void:
	if not tab.is_empty():
		settings_tab = tab
	open_screen("settings")


func refresh_slots() -> Array[Dictionary]:
	last_slot_statuses = []
	if save_service == null:
		return last_slot_statuses
	for info: SlotInfo in save_service.list_slots():
		var status := "empty"
		if info.exists:
			if info.main_valid:
				status = "ok"
			elif not info.recovery_candidates.is_empty():
				status = "recoverable"
			else:
				status = "corrupt"
			if _slot_incompatible(info.slot):
				status = "incompatible"
		last_slot_statuses.append({
			"slot": info.slot,
			"status": status,
			"info": info,
		})
	return last_slot_statuses


func _slot_incompatible(slot: int) -> bool:
	if save_service == null or not ("repository" in save_service):
		return false
	var repo: Variant = save_service.get("repository")
	if repo == null or not repo.has_method("read_manifest_raw"):
		return false
	var raw: Variant = repo.call("read_manifest_raw", repo.call("candidate_path", slot, 0))
	if typeof(raw) != TYPE_DICTIONARY or not bool((raw as Dictionary).get("ok", false)):
		return false
	var manifest: Dictionary = (raw as Dictionary)["manifest"]
	return SaveSchema.is_int(manifest.get("save_version")) \
		and int(manifest["save_version"]) > SaveSchema.SAVE_VERSION


## Latest valid main save (highest updated_at_unix), or {} when none.
func latest_slot() -> Dictionary:
	var best: Dictionary = {}
	var statuses := refresh_slots()
	for entry: Dictionary in statuses:
		if String(entry["status"]) != "ok":
			continue
		var info: SlotInfo = entry["info"]
		if best.is_empty() or info.updated_at_unix > int((best["info"] as SlotInfo).updated_at_unix):
			best = entry
	return best


func continue_latest() -> Dictionary:
	var best := latest_slot()
	if best.is_empty():
		load_error = "ui.menu.no_saves"
		toast(load_error, "error")
		return {"ok": false, "error": "no_saves"}
	return load_game(int(best["slot"]))


func new_world(
	p_mode: String = "survival",
	p_size: String = "standard",
	p_seed: String = "",
	slot: int = 1
) -> Dictionary:
	var seed_text := p_seed.strip_edges() if not p_seed.is_empty() else _default_seed()
	if not (p_mode in MOVES):
		return {"ok": false, "error": "invalid_mode"}
	if not (p_size in WORLD_SIZES):
		return {"ok": false, "error": "invalid_size"}
	if not _seed_valid(seed_text):
		world_setup_error = "ui.world_setup.invalid_seed"
		return {"ok": false, "error": "invalid_seed"}
	if not SaveSchema.is_valid_slot(slot):
		return {"ok": false, "error": "invalid_slot"}
	if db == null:
		return {"ok": false, "error": "no_content"}
	mode = p_mode
	world_size = p_size
	world_seed = seed_text
	var dims := TerrainGenerator.world_dimensions(p_size)
	world_width = dims.x
	world_height = dims.y
	target_slot = slot
	loaded_from_save = false
	play_time_sec = 0.0
	created_at_unix = int(Time.get_unix_time_from_system())
	_autosave_timer = 0.0
	world = null
	pending_loaded_chunks.clear()
	player_tile = Vector2i.ZERO
	player_position = Vector2.ZERO
	housing_anchor = Vector2i.ZERO
	discovered_shrines.clear()
	has_death_marker = false
	npcs.clear()
	chest = null
	current_npc_id = &""
	inventory = InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
	equipment = EquipmentState.new()
	progression = PlayerProgression.new()
	progression.discipline = "wayfarer"
	_give_starter_kit()
	quest_log = QuestLog.new()
	quest_log.setup(db.quests if db != null else {}, world_seed, 1)
	time_weather = TimeWeather.new()
	if db != null:
		time_weather.setup(world_seed, db.weather, db.biomes)
	tracked_quest_id = &""
	active_boss = {}
	selected_hotbar = 0
	selected_inventory_slot = -1
	active_statuses = []
	save_status = "idle"
	save_detail = ""
	save_error_visible = false
	load_error = ""
	pending_save_quit = false
	pending_delete_slot = 0
	in_world = true
	world_setup_error = ""
	_reset_screen_stack("hud")
	_sync_audio_to_world()
	world_loaded.emit()
	_connect_quest_signals()
	_show_first_hint_if_needed()
	if events != null and events.has_signal("inventory_changed"):
		events.inventory_changed.emit()
	state_changed.emit()
	return {"ok": true, "slot": target_slot}


func _give_starter_kit() -> void:
	if db == null or inventory == null:
		return
	# shortcut: no creative item-spawn catalog UI in Phase 6; creative gets a broad seed kit.
	var item_ids: Array = (db.items as Dictionary).keys()
	item_ids.sort()
	if mode == "creative":
		var limit := mini(item_ids.size(), InventoryContainer.PLAYER_SLOTS - 0)
		var slot := 0
		for i in item_ids.size():
			if slot >= limit:
				break
			var iid: StringName = item_ids[i]
			var idef := db.items[iid] as ItemDef
			if idef == null:
				continue
			inventory.set_slot_direct(slot, iid, maxi(1, idef.max_stack), db.items)
			slot += 1
		return
	for key: String in STARTER_ITEMS:
		var iid := StringName(key)
		if db.items.has(iid):
			inventory.add_item(iid, int(STARTER_ITEMS[key]), db.items)


func _sync_audio_to_world() -> void:
	if audio == null:
		return
	if in_world:
		audio.set_paused(false)
		audio.play_music("music.biome.verdant")
		audio.set_ambience("ambience.verdant_woods")
	else:
		audio.play_music("music.menu")


func _connect_quest_signals() -> void:
	if quest_log == null or events == null:
		return
	if not quest_log.quest_completed.is_connected(_on_quest_completed):
		quest_log.quest_completed.connect(_on_quest_completed)


func _on_quest_completed(quest_id: StringName) -> void:
	toast(String(loc.t("ui.quest.complete") if loc != null else "Complete"), "info")
	if events != null and events.has_signal("quest_progressed"):
		events.quest_progressed.emit(quest_id, 0)


func build_snapshot() -> Dictionary:
	var state := SaveSchema.default_state()
	var player: Dictionary = state["player"]
	if progression != null:
		var pdata: Dictionary = progression.to_save_data()
		for key: Variant in pdata:
			player[key] = pdata[key]
	player["position"] = {"x": player_position.x, "y": player_position.y}
	player["velocity"] = {"x": 0.0, "y": 0.0}
	player["inventory_slots"] = inventory.to_save_data() if inventory != null else SaveSchema.default_state()["player"]["inventory_slots"]
	player["equipment_slots"] = equipment.to_save_data() if equipment != null else SaveSchema.default_state()["player"]["equipment_slots"]
	player["active_statuses"] = active_statuses.duplicate(true)
	var world_data: Dictionary = state["world"]
	world_data["day"] = time_weather.day if time_weather != null else 1
	world_data["time_of_day_sec"] = time_weather.time_of_day_sec if time_weather != null else 0.0
	world_data["weather"] = time_weather.to_save_data()["weather"] if time_weather != null else {}
	world_data["quests"] = _quests_to_save()
	world_data["notice_board"] = {
		"active_notice_id": String(quest_log.active_notice_id) if quest_log != null else "",
		"active_notice_day": quest_log.active_notice_day if quest_log != null else 0,
	}
	var shrine_list: Array = []
	for pos: Vector2i in discovered_shrines:
		shrine_list.append({"x": pos.x, "y": pos.y})
	world_data["discovered_shrines"] = shrine_list
	var now := int(Time.get_unix_time_from_system())
	var persisted_chunks: Dictionary = {}
	if world_runtime != null and world_runtime.has_method("collect_persisted_chunks"):
		persisted_chunks = world_runtime.collect_persisted_chunks()
	return {
		"mode": mode,
		"world_seed": world_seed,
		"world_size": world_size,
		"world_width": world_width,
		"world_height": world_height,
		"generator_version": TerrainGenerator.GENERATOR_VERSION,
		"created_at_unix": created_at_unix if created_at_unix > 0 else (_loaded_created_at if _loaded_created_at > 0 else now),
		"updated_at_unix": now,
		"play_time_sec": play_time_sec,
		"state": state,
		"chunks": persisted_chunks,
	}


## Body tile for a feet-centre player position; shared by load restore and WorldRuntime.
static func tile_for_player_position(pos_px: Vector2) -> Vector2i:
	return Vector2i(
		int(floor(pos_px.x / float(ChunkData.TILE_PX))),
		int(floor((pos_px.y - float(ChunkData.TILE_PX) * 0.5) / float(ChunkData.TILE_PX)))
	)


func _quests_to_save() -> Dictionary:
	var out: Dictionary = {}
	if quest_log == null:
		return out
	for qid: Variant in quest_log.states:
		var prog: Variant = quest_log.progress.get(qid, [])
		out[String(qid)] = {
			"state": String(quest_log.states[qid]),
			"progress": (prog as Array).duplicate() if typeof(prog) == TYPE_ARRAY else [],
		}
	return out


func save_game() -> Dictionary:
	if not in_world or save_service == null:
		return {"ok": false, "error": "no_world"}
	if save_service.has_method("is_saving") and bool(save_service.is_saving(target_slot)):
		save_status = "saving"
		save_status_changed.emit(save_status, "")
		return {"ok": false, "error": "save_in_flight"}
	save_status = "saving"
	save_detail = ""
	save_status_changed.emit(save_status, "")
	var snap := build_snapshot()
	var result: SaveResult = save_service.save_slot(target_slot, snap)
	if result.ok:
		if world_runtime != null and world_runtime.has_method("notify_saved"):
			world_runtime.notify_saved(snap.get("chunks", {}))
		save_status = "ok"
		save_detail = String(loc.t("ui.app.save_success", [target_slot]))
		save_error_visible = false
		_autosave_timer = 0.0
		toast("ui.hud.toast_saved", "info", [target_slot])
	else:
		save_status = "error"
		save_error_visible = true
		save_detail = String(loc.t("ui.app.save_failed"))
		toast("ui.hud.toast_save_failed", "error", [result.code()])
	save_status_changed.emit(save_status, save_detail)
	state_changed.emit()
	return {"ok": result.ok, "error": result.code(), "slot": target_slot}


func _on_save_finished(slot: int, ok: bool) -> void:
	if not in_world or slot != target_slot:
		return
	if ok:
		save_status = "ok"
		_autosave_timer = 0.0
	else:
		save_status = "error"
		save_error_visible = true
	save_status_changed.emit(save_status, save_detail)


func acknowledge_save_error() -> void:
	save_error_visible = false
	save_status = "idle"
	state_changed.emit()


func load_game(slot: int) -> Dictionary:
	if save_service == null:
		return {"ok": false, "error": "no_save_service"}
	if not SaveSchema.is_valid_slot(slot):
		load_error = "ui.error.invalid_slot"
		toast(load_error, "error")
		return {"ok": false, "error": "invalid_slot"}
	var result: LoadResult = save_service.load_slot(slot)
	if not result.ok:
		var code := result.code()
		load_error = _load_error_key(code)
		if result.recovery_available or not result.recovery_candidates.is_empty():
			target_slot = slot
			open_screen("recovery")
		else:
			toast("ui.slots.load_failed", "error", [String(loc.t(load_error))])
		state_changed.emit()
		return {"ok": false, "error": code}
	return _apply_loaded(slot, result.snapshot)


func _load_error_key(code: String) -> String:
	match code:
		"MODE_MISMATCH":
			return "ui.error.mode_mismatch"
		"NEWER_VERSION", "UNSUPPORTED_VERSION":
			return "ui.slots.incompatible"
		"MAIN_MISSING", "NOT_FOUND":
			return "ui.error.load_failed"
		_:
			return "ui.error.load_failed"


func restore_backup(slot: int, backup_index: int) -> Dictionary:
	if save_service == null:
		return {"ok": false, "error": "no_save_service"}
	var result: LoadResult = save_service.restore_backup(slot, backup_index)
	if not result.ok:
		toast("ui.error.recovery_failed", "error")
		return {"ok": false, "error": result.code()}
	return _apply_loaded(slot, result.snapshot)


func _apply_loaded(slot: int, snapshot: Dictionary) -> Dictionary:
	if db == null or typeof(snapshot) != TYPE_DICTIONARY or snapshot.is_empty():
		return {"ok": false, "error": "invalid_snapshot"}
	var loaded_state: Variant = snapshot.get("state")
	if typeof(loaded_state) != TYPE_DICTIONARY:
		return {"ok": false, "error": "invalid_snapshot"}
	var state_dict: Dictionary = loaded_state
	var player: Dictionary = state_dict.get("player", {})
	var world_state: Dictionary = state_dict.get("world", {})
	mode = String(snapshot.get("mode", "survival"))
	world_size = String(snapshot.get("world_size", "standard"))
	world_seed = String(snapshot.get("world_seed", ""))
	world_width = int(snapshot.get("world_width", 2048))
	world_height = int(snapshot.get("world_height", 512))
	target_slot = slot
	play_time_sec = maxf(0.0, float(snapshot.get("play_time_sec", 0.0)))
	_loaded_created_at = int(snapshot.get("created_at_unix", 0))
	created_at_unix = _loaded_created_at
	_autosave_timer = 0.0
	inventory = InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
	inventory.from_save_data(player.get("inventory_slots", []), db.items)
	equipment = EquipmentState.new()
	var equip_raw: Variant = player.get("equipment_slots", [])
	if typeof(equip_raw) == TYPE_ARRAY:
		equipment.from_save_data(equip_raw, db.items)
	progression = PlayerProgression.new()
	progression.from_save_data(player)
	var pos: Variant = player.get("position", {})
	if typeof(pos) == TYPE_DICTIONARY:
		player_position = Vector2(float((pos as Dictionary).get("x", 0.0)), float((pos as Dictionary).get("y", 0.0)))
	else:
		player_position = Vector2.ZERO
	player_tile = tile_for_player_position(player_position)
	housing_anchor = player_tile
	world = null
	pending_loaded_chunks.clear()
	var loaded_chunks_raw: Variant = snapshot.get("chunks", {})
	if typeof(loaded_chunks_raw) == TYPE_DICTIONARY:
		for ccoord: Variant in loaded_chunks_raw:
			if typeof(ccoord) == TYPE_VECTOR2I and loaded_chunks_raw[ccoord] is ChunkData:
				pending_loaded_chunks[ccoord] = (loaded_chunks_raw[ccoord] as ChunkData).clone()
	discovered_shrines.clear()
	var shrines: Variant = world_state.get("discovered_shrines", [])
	if typeof(shrines) == TYPE_ARRAY:
		for entry: Variant in (shrines as Array):
			if typeof(entry) == TYPE_DICTIONARY:
				discovered_shrines.append(Vector2i(int((entry as Dictionary).get("x", 0)), int((entry as Dictionary).get("y", 0))))
	has_death_marker = false
	npcs.clear()
	chest = null
	current_npc_id = &""
	active_boss = {}
	selected_inventory_slot = -1
	var statuses_raw: Variant = player.get("active_statuses", [])
	active_statuses = (statuses_raw as Array).duplicate(true) if typeof(statuses_raw) == TYPE_ARRAY else []
	save_status = "idle"
	save_detail = ""
	save_error_visible = false
	load_error = ""
	time_weather = TimeWeather.new()
	time_weather.setup(world_seed, db.weather, db.biomes)
	var tw_data := {
		"day": int(world_state.get("day", 1)),
		"time_of_day_sec": float(world_state.get("time_of_day_sec", TimeWeather.START_TIME_OF_DAY_SEC)),
		"weather": world_state.get("weather", {}),
	}
	time_weather.from_save_data(tw_data, db.weather, db.biomes)
	quest_log = QuestLog.new()
	quest_log.setup(db.quests, world_seed, int(world_state.get("day", 1)))
	_restore_quests(world_state.get("quests", {}), world_state.get("notice_board", {}))
	tracked_quest_id = &""
	loaded_from_save = true
	in_world = true
	_reset_screen_stack("hud")
	_sync_audio_to_world()
	world_loaded.emit()
	_connect_quest_signals()
	state_changed.emit()
	return {"ok": true, "slot": slot, "mode": mode}


func _restore_quests(saved: Variant, notice_board: Variant) -> void:
	if quest_log == null or db == null or typeof(saved) != TYPE_DICTIONARY:
		return
	var allowed_states: Array[String] = ["hidden", "available", "active", "complete", "turned_in"]
	for qid: Variant in (saved as Dictionary):
		var sid := StringName(String(qid))
		if not db.quests.has(sid):
			continue
		var entry: Variant = (saved as Dictionary)[qid]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var qdef := db.quests[sid] as QuestDef
		if qdef == null:
			continue
		var st := String((entry as Dictionary).get("state", "hidden"))
		if not (st in allowed_states):
			continue
		quest_log.states[sid] = st
		var saved_prog: Variant = (entry as Dictionary).get("progress", [])
		if typeof(saved_prog) == TYPE_ARRAY:
			var counts: Array[int] = []
			for i in qdef.objectives.size():
				var need := int((qdef.objectives[i] as Dictionary).get("count", 1))
				var val := 0
				if i < (saved_prog as Array).size():
					val = clampi(int((saved_prog as Array)[i]), 0, need)
				counts.append(val)
			quest_log.progress[sid] = counts
	if typeof(notice_board) == TYPE_DICTIONARY:
		var nb: Dictionary = notice_board
		var nid := StringName(String(nb.get("active_notice_id", "")))
		if not nid.is_empty() and db.quests.has(nid):
			quest_log.active_notice_id = nid
			quest_log.active_notice_day = maxi(0, int(nb.get("active_notice_day", 0)))


func request_delete_slot(slot: int) -> Dictionary:
	if save_service == null or not SaveSchema.is_valid_slot(slot):
		return {"ok": false, "error": "invalid_slot"}
	var confirm := true
	if settings != null:
		confirm = bool(settings.get_value("gameplay/confirm_delete"))
	if confirm:
		if pending_delete_slot == slot:
			return {"ok": false, "error": "confirm_required", "armed": true}
		pending_delete_slot = slot
		state_changed.emit()
		return {"ok": false, "error": "confirm_required", "armed": true}
	var ok := bool(save_service.delete_slot(slot))
	refresh_slots()
	state_changed.emit()
	return {"ok": ok, "deleted": ok, "slot": slot}


func confirm_delete_slot(slot: int) -> Dictionary:
	if save_service == null or not SaveSchema.is_valid_slot(slot):
		return {"ok": false, "error": "invalid_slot"}
	if pending_delete_slot != slot:
		return {"ok": false, "error": "not_armed"}
	pending_delete_slot = 0
	var ok := bool(save_service.delete_slot(slot))
	refresh_slots()
	state_changed.emit()
	return {"ok": ok, "deleted": ok, "slot": slot}


func cancel_delete() -> void:
	pending_delete_slot = 0
	state_changed.emit()


func delete_slot_direct(slot: int) -> bool:
	if save_service == null or not SaveSchema.is_valid_slot(slot):
		return false
	var ok := bool(save_service.delete_slot(slot))
	refresh_slots()
	return ok


func request_save_quit() -> void:
	pending_save_quit = true
	state_changed.emit()


func cancel_save_quit() -> void:
	pending_save_quit = false
	state_changed.emit()


func save_and_quit_to_menu() -> Dictionary:
	if not pending_save_quit:
		return {"ok": false, "error": "not_confirmed"}
	var result := save_game()
	if not bool(result.get("ok", false)):
		return result
	pending_save_quit = false
	open_main_menu()
	return {"ok": true}


func tick(delta: float) -> void:
	if delta <= 0.0 or _background_paused:
		return
	if audio != null:
		audio.tick(delta)
	if not in_world:
		return
	if input_router != null:
		input_intent = input_router.poll(touch_layout, touch_contacts)
		apply_input_intent(input_intent)
	if current_screen == "death":
		respawn_timer = maxf(0.0, respawn_timer - delta)
		if respawn_timer <= 0.0:
			respawn()
		return
	if simulation_paused():
		return
	play_time_sec += delta
	_tick_statuses(delta)
	if time_weather != null and db != null:
		time_weather.step(delta, db.weather, db.biomes, false)
	if presentation != null:
		presentation.tick(delta)
	_autosave_timer += delta
	if _autosave_timer >= AUTOSAVE_INTERVAL_SEC and save_service != null:
		_autosave_timer = 0.0
		save_game()


## Registers the touch layout/contact dictionaries shared by GameUI (live references).
func set_touch_state(layout: Dictionary, contacts: Dictionary) -> void:
	touch_layout = layout
	touch_contacts = contacts


## Applies screen/hotbar intent edges from live input or tests.
func apply_input_intent(intent: InputIntent) -> void:
	if intent == null or not in_world:
		return
	if intent.pause_pressed:
		if current_screen in ["hud", "tutorial_hint"]:
			open_screen("pause")
		elif current_screen == "pause":
			open_screen("hud")
	if intent.inventory_pressed:
		if current_screen == "hud":
			open_screen("inventory")
		elif current_screen == "inventory":
			back()
	if intent.map_pressed:
		if current_screen == "hud":
			open_screen("quest_map")
		elif current_screen == "quest_map":
			back()
	if current_screen in ["hud", "tutorial_hint"]:
		if intent.hotbar_select >= 0:
			select_hotbar(intent.hotbar_select)
		elif intent.hotbar_delta != 0 and inventory != null:
			select_hotbar(posmod(selected_hotbar + intent.hotbar_delta, InventoryContainer.HOTBAR_SLOTS))


func _on_background_paused_changed(paused: bool) -> void:
	var should_pause := paused and bool(settings.get_value("audio/pause_on_background") if settings != null else true)
	set_background_paused(should_pause)
	if not paused:
		_background_saved_this_pause = false


func _on_background_save_requested() -> Dictionary:
	if not in_world or save_service == null or _background_saved_this_pause:
		return {"ok": false, "skipped": true}
	var res := save_game()
	last_background_save_ok = bool(res.get("ok", false))
	if last_background_save_ok:
		_background_saved_this_pause = true
		background_save_count += 1
	return res


func _on_background_resumed() -> void:
	_background_saved_this_pause = false


func _on_close_requested() -> Dictionary:
	return _on_background_save_requested()


## Handles Android back button / gesture (NOTIFICATION_WM_GO_BACK_REQUEST).
func handle_back_request() -> bool:
	if current_screen == "death":
		return false
	if pending_save_quit or pending_delete_slot != 0:
		return back()
	if current_screen in ["hud", "tutorial_hint"]:
		return open_screen("pause")
	if current_screen == "pause":
		return open_screen("hud")
	return back()


func set_background_paused(paused: bool) -> void:
	_background_paused = paused
	if not paused:
		_background_saved_this_pause = false
	if audio != null:
		audio.set_background_paused(paused and bool(settings.get_value("audio/pause_on_background") if settings != null else true))
	state_changed.emit()


func is_background_paused() -> bool:
	return _background_paused


func format_play_time(seconds: float) -> String:
	if loc == null:
		return "%d:%02d" % [int(seconds / 60.0), int(seconds) % 60]
	return String(loc.format_time(seconds))


func slot_status_key(status: String) -> String:
	match status:
		"ok":
			return "ui.slots.ok"
		"recoverable":
			return "ui.slots.recoverable"
		"corrupt":
			return "ui.slots.corrupt"
		"incompatible":
			return "ui.slots.incompatible"
		_:
			return "ui.slots.empty"


func slot_summary(entry: Dictionary) -> String:
	var info: SlotInfo = entry["info"]
	if String(entry["status"]) == "empty":
		return String(loc.t("ui.slots.empty"))
	var mode_key := "ui.slots.mode_creative" if info.mode == "creative" else "ui.slots.mode_survival"
	var size_key := "ui.world_setup.size_large" if info.world_size == "large" else ("ui.world_setup.size_standard" if info.world_size == "standard" else "ui.app.unknown")
	return String(loc.t("ui.slots.meta_format", [
		loc.t(mode_key), loc.t(size_key), info.world_seed,
	]))


# --- Inventory / equipment / chest -------------------------------------------

func select_hotbar(index: int) -> void:
	if index < 0 or index >= InventoryContainer.HOTBAR_SLOTS:
		return
	selected_hotbar = index
	state_changed.emit()


func hotbar_item(slot_index: int) -> Variant:
	if inventory == null:
		return null
	return inventory.get_slot(slot_index)


func selected_inventory() -> InventoryContainer:
	if current_screen == "inventory" and chest != null:
		return chest
	return inventory


func select_inventory_slot(index: int) -> void:
	selected_inventory_slot = index
	state_changed.emit()


func open_chest(slot_count: int = InventoryContainer.CHEST_SLOTS) -> void:
	chest = InventoryContainer.new(slot_count)
	selected_chest_slot = -1
	inventory_tab = "chest"
	open_screen("inventory")


func close_chest() -> void:
	chest = null
	selected_chest_slot = -1
	if inventory_tab == "chest":
		inventory_tab = "inventory"
	state_changed.emit()


func inventory_select_slot(index: int) -> Dictionary:
	if inventory == null:
		return {"ok": false, "error": "missing_inventory"}
	selected_inventory_slot = index
	state_changed.emit()
	return {"ok": true, "slot": index}


func inventory_move(from_index: int, to_index: int) -> bool:
	if inventory == null:
		return false
	var ok := inventory.move_slot(from_index, to_index, db.items if db != null else {})
	state_changed.emit()
	return ok


func inventory_split(index: int, count: int, target_index: int = -1) -> bool:
	if inventory == null:
		return false
	var ok := inventory.split_stack(index, maxi(1, count), target_index)
	state_changed.emit()
	return ok


func inventory_drop(index: int, count: int = -1) -> Dictionary:
	if inventory == null:
		return {"ok": false, "error": "missing_inventory"}
	var dropped := inventory.drop_slot(index, count)
	state_changed.emit()
	return dropped


func inventory_quick_move(index: int) -> bool:
	if inventory == null or chest == null:
		return false
	var ok := inventory.quick_move(index, chest, db.items if db != null else {})
	state_changed.emit()
	return ok


func chest_quick_move(index: int) -> bool:
	if inventory == null or chest == null:
		return false
	var ok := chest.quick_move(index, inventory, db.items if db != null else {})
	state_changed.emit()
	return ok


func equip_inventory_slot(index: int, slot_name: String = "") -> Dictionary:
	if inventory == null or equipment == null or db == null:
		return {"ok": false, "error": "missing_inventory"}
	var entry: Variant = inventory.get_slot(index)
	if typeof(entry) != TYPE_DICTIONARY:
		return {"ok": false, "error": "empty_slot"}
	var item_id := StringName(String((entry as Dictionary)["id"]))
	var idef := db.items.get(item_id) as ItemDef
	if idef == null:
		return {"ok": false, "error": "unknown_item"}
	var target := slot_name
	if target.is_empty():
		for candidate: String in EquipmentState.SLOT_ORDER:
			if equipment.can_equip(idef, candidate):
				target = candidate
				break
	if target.is_empty() or not equipment.can_equip(idef, target):
		return {"ok": false, "error": "cannot_equip"}
	var ok := equipment.equip_from_inventory(inventory, index, target, db.items)
	state_changed.emit()
	return {"ok": ok, "error": "" if ok else "cannot_equip", "slot": target}


func unequip_slot(slot_name: String) -> Dictionary:
	if inventory == null or equipment == null or db == null:
		return {"ok": false, "error": "missing_inventory"}
	var err := equipment.unequip_error(slot_name, inventory, db.items)
	if not err.is_empty():
		state_changed.emit()
		return {"ok": false, "error": err, "slot": slot_name}
	var ok := equipment.unequip_to_inventory(slot_name, inventory, db.items)
	state_changed.emit()
	return {"ok": ok, "error": "" if ok else "inventory_full", "slot": slot_name}


func equipment_stats() -> Dictionary:
	if equipment == null or db == null:
		return {}
	return equipment.aggregate_stats(db.items)


# --- Crafting ---------------------------------------------------------------

func crafting_stations() -> Array[StringName]:
	var stations: Array[StringName] = [&"station.hand"]
	if world != null and db != null:
		var found := CraftingService.nearby_stations(world, player_tile, db.tiles)
		for sid: StringName in found:
			if not (sid in stations):
				stations.append(sid)
	return stations


func crafting_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if db == null or inventory == null:
		return out
	var stations := crafting_stations()
	var items_sorted: Array = (db.recipes as Dictionary).keys()
	items_sorted.sort()
	for rid: Variant in items_sorted:
		var recipe := db.recipes[rid] as RecipeDef
		if recipe == null:
			continue
		if recipe_category != "all" and recipe.category != recipe_category:
			continue
		var check := crafter.check(recipe.id, db.recipes, inventory, stations, progression.progression_flags if progression != null else {}, db.items)
		if craftable_only and not check.ok:
			continue
		out.append({
			"recipe": recipe,
			"check": check,
			"craftable": check.ok,
			"station_ok": recipe.station_id == CraftingService.STATION_HAND or recipe.station_id in stations,
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra: RecipeDef = a["recipe"]
		var rb: RecipeDef = b["recipe"]
		if ra.sort_order != rb.sort_order:
			return ra.sort_order < rb.sort_order
		return String(ra.id) < String(rb.id)
	)
	return out


func craft_recipe(recipe_id: StringName, count: int = 1) -> Dictionary:
	if db == null or inventory == null or progression == null:
		return {"ok": false, "error": "missing_inventory"}
	if count < 1 or count > 99:
		return {"ok": false, "error": "invalid_count"}
	var stations := crafting_stations()
	# Dry-run on a scratch container so multi-craft is all-or-nothing.
	var scratch := InventoryContainer.new(inventory.slot_count)
	scratch.from_save_data(inventory.to_save_data(), db.items)
	var scratch_prog_flags: Dictionary = progression.progression_flags
	for i in count:
		var sim := crafter.craft(recipe_id, db.recipes, scratch, stations, scratch_prog_flags, db.items)
		if not sim.ok:
			return {"ok": false, "error": sim.error, "recipe_id": recipe_id}
	var total := 0
	var last_recipe: Variant = null
	for i in count:
		var res := crafter.craft(recipe_id, db.recipes, inventory, stations, scratch_prog_flags, db.items)
		if not res.ok:
			return {"ok": false, "error": res.error, "recipe_id": recipe_id}
		total += 1
		last_recipe = db.recipes.get(recipe_id)
		if events != null and events.has_signal("item_crafted"):
			events.item_crafted.emit(recipe_id, 1)
		if quest_log != null and last_recipe != null:
			quest_log.record_event("craft", recipe_id, 1, db.quests, mode == "creative")
			if last_recipe.outputs.size() == 1:
				var out_entry: Dictionary = last_recipe.outputs[0]
				quest_log.record_event("craft", StringName(str(out_entry.get("item_id", ""))), int(out_entry.get("count", 1)), db.quests, mode == "creative")
	state_changed.emit()
	var name_text := ""
	if last_recipe is RecipeDef and loc != null:
		name_text = String(loc.t((last_recipe as RecipeDef).name_key))
	toast("ui.inventory.crafted_toast", "info", [total])
	state_changed.emit()
	return {"ok": true, "crafted": total, "recipe_id": recipe_id, "name": name_text}


# --- Quests / map ------------------------------------------------------------

func quest_entries(tab: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if db == null or quest_log == null:
		return out
	var wanted := tab if not tab.is_empty() else quest_tab
	var ids: Array = (db.quests as Dictionary).keys()
	ids.sort()
	for qid: Variant in ids:
		var qdef := db.quests[qid] as QuestDef
		if qdef == null:
			continue
		if qdef.kind != wanted:
			continue
		var state := quest_log.get_state(qdef.id)
		if state == "hidden":
			continue
		out.append({"def": qdef, "state": state, "progress": quest_log.progress.get(qdef.id, [])})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var qa: QuestDef = a["def"]
		var qb: QuestDef = b["def"]
		if qa.sort_order != qb.sort_order:
			return qa.sort_order < qb.sort_order
		return String(qa.id) < String(qb.id)
	)
	return out


func accept_quest(quest_id: StringName) -> Dictionary:
	if db == null or quest_log == null or progression == null:
		return {"ok": false, "error": "no_content"}
	var accepted := quest_log.accept_quest(quest_id, db.quests, progression.progression_flags, current_npc_id, mode == "creative")
	state_changed.emit()
	if not accepted:
		return {"ok": false, "error": "creative_refused" if mode == "creative" else "not_available"}
	return {"ok": true, "quest_id": quest_id}


func turn_in_quest(quest_id: StringName) -> Dictionary:
	if db == null or quest_log == null or inventory == null or progression == null:
		return {"ok": false, "error": "no_content"}
	var res := quest_log.turn_in(quest_id, db.quests, inventory, progression, db.items, mode == "creative", current_npc_id)
	state_changed.emit()
	if not bool(res.get("ok", false)):
		var err := String(res.get("error", "error"))
		var key := "ui.quest.creative_refused" if err == "creative_mode_no_quest_credit" else ("ui.quest.wrong_npc" if err == "wrong_npc" else "ui.error.unknown")
		toast(key, "error")
	return res


func track_quest(quest_id: StringName) -> void:
	tracked_quest_id = quest_id
	state_changed.emit()


func current_objective_text(quest_def: QuestDef, progress_index: int) -> String:
	if quest_def == null or progress_index < 0 or progress_index >= quest_def.objectives.size() or loc == null:
		return ""
	var obj: Dictionary = quest_def.objectives[progress_index]
	return String(loc.t(String(obj.get("description_key", ""))))

func objective_progress(qid: StringName, objective_index: int) -> Dictionary:
	if db == null or quest_log == null:
		return {}
	var qdef := db.quests.get(qid) as QuestDef
	if qdef == null or objective_index < 0 or objective_index >= qdef.objectives.size():
		return {}
	var need := int((qdef.objectives[objective_index] as Dictionary).get("count", 1))
	var prog: Variant = quest_log.progress.get(qid, [])
	var have := int((prog as Array)[objective_index]) if typeof(prog) == TYPE_ARRAY and objective_index < (prog as Array).size() else 0
	return {"have": have, "need": need}


func map_markers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append({"kind": "player", "pos": player_tile, "shape": "triangle", "label_key": "ui.map.player"})
	for pos: Vector2i in discovered_shrines:
		out.append({"kind": "shrine", "pos": pos, "shape": "diamond", "label_key": "ui.map.shrine"})
	for nid: Variant in npcs:
		var rt := npcs[nid] as NpcRuntime
		if rt != null and rt.housed:
			out.append({"kind": "npc", "pos": Vector2i(rt.position_tiles.round()), "shape": "square", "label_key": "ui.map.npc"})
	if has_death_marker:
		out.append({"kind": "death", "pos": death_position, "shape": "cross", "label_key": "ui.map.death"})
	return out


# --- NPC / trade / housing ---------------------------------------------------

func ensure_npc(npc_id: StringName, cabin_tile: Vector2i = Vector2i.ZERO) -> NpcRuntime:
	if npcs.has(npc_id):
		return npcs[npc_id] as NpcRuntime
	if db == null:
		return null
	var def := db.npcs.get(npc_id) as NpcDef
	if def == null:
		return null
	var rt := NpcRuntime.new()
	rt.setup(def, cabin_tile)
	npcs[npc_id] = rt
	return rt


func open_npc(npc_id: StringName) -> bool:
	if ensure_npc(npc_id) == null:
		return false
	current_npc_id = npc_id
	return open_screen("npc")


func current_npc() -> NpcRuntime:
	if current_npc_id.is_empty() or not npcs.has(current_npc_id):
		return null
	return npcs[current_npc_id] as NpcRuntime


func recruit_current_npc() -> bool:
	var rt := current_npc()
	if rt == null:
		return false
	if not rt.recruited:
		rt.recruit()
		toast("ui.npc.recruited_toast", "info", [String(loc.t(rt.def.name_key))])
	state_changed.emit()
	return true


func npc_greeting() -> String:
	var rt := current_npc()
	if rt == null or rt.def == null or loc == null:
		return ""
	var key := "npc.%s.dialogue.greeting_day" % String(rt.def.id).trim_prefix("npc.")
	var greetings: Dictionary = rt.def.dialogue_keys
	if time_weather != null and time_weather.is_night() and greetings.has("greeting_night"):
		key = String(greetings["greeting_night"])
	elif greetings.has("greeting_day"):
		key = String(greetings["greeting_day"])
	return String(loc.t(key))


func npc_trade_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rt := current_npc()
	if rt == null or rt.def == null or db == null:
		return out
	for entry: Dictionary in rt.def.shop_entries:
		var iid := StringName(str(entry.get("item_id", "")))
		if not db.items.has(iid):
			continue
		var idef := db.items[iid] as ItemDef
		out.append({
			"item_id": iid,
			"item": idef,
			"name": String(loc.t(idef.name_key)) if loc != null else String(iid),
			"buy_price": int(entry.get("buy_price", 0)),
			"stock": int(rt.shop_stock.get(iid, 0)),
			"sell_price": TradeService.sell_price_for(idef, rt.def),
		})
	return out


func npc_sell_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if inventory == null or db == null:
		return out
	var rt := current_npc()
	var seen: Dictionary = {}
	for i in inventory.slot_count:
		var entry: Variant = inventory.get_slot(i)
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var iid := StringName(String((entry as Dictionary)["id"]))
		if seen.has(iid):
			continue
		seen[iid] = true
		var idef := db.items.get(iid) as ItemDef
		if idef == null:
			continue
		var price := TradeService.sell_price_for(idef, null if rt == null else rt.def)
		out.append({
			"item_id": iid,
			"item": idef,
			"name": String(loc.t(idef.name_key)) if loc != null else String(iid),
			"count": inventory.count_item(iid),
			"sell_price": price,
			"sellable": price > 0,
		})
	return out


func trade_buy(item_id: StringName, count: int = 1) -> Dictionary:
	var rt := current_npc()
	if rt == null:
		return {"ok": false, "error": "no_npc"}
	if not rt.recruited:
		return {"ok": false, "error": "npc_not_recruited"}
	var res := TradeService.buy_item(rt, item_id, count, inventory, progression, db.items)
	if bool(res.get("ok", false)):
		toast("ui.trade.buy_success", "info", [String(loc.t((db.items.get(item_id) as ItemDef).name_key))])
	else:
		toast(_trade_error_key(String(res.get("error", "error"))), "error")
	state_changed.emit()
	return res


func trade_sell(item_id: StringName, count: int = 1) -> Dictionary:
	var rt := current_npc()
	if rt == null:
		return {"ok": false, "error": "no_npc"}
	if not rt.recruited:
		return {"ok": false, "error": "npc_not_recruited"}
	var res := TradeService.sell_item(rt, item_id, count, inventory, progression, db.items)
	if bool(res.get("ok", false)):
		toast("ui.trade.sell_success", "info", [String(loc.t((db.items.get(item_id) as ItemDef).name_key))])
	else:
		toast(_trade_error_key(String(res.get("error", "error"))), "error")
	state_changed.emit()
	return res


func _trade_error_key(err: String) -> String:
	match err:
		"item_not_sold":
			return "ui.trade.item_not_sold"
		"out_of_stock":
			return "ui.trade.out_of_stock"
		"insufficient_lumen":
			return "ui.trade.insufficient_lumen"
		"insufficient_items":
			return "ui.error.unsellable"
		"unsellable":
			return "ui.trade.unsellable"
		"invalid_price":
			return "ui.trade.invalid_price"
		"inventory_full":
			return "ui.inventory.inventory_full"
		"no_npc":
			return "ui.trade.no_npc"
		"npc_not_recruited":
			return "ui.trade.npc_not_recruited"
		_:
			return "ui.error.unknown"


func set_world_state(p_world: WorldState, p_tile: Vector2i) -> void:
	world = p_world
	player_tile = p_tile
	housing_anchor = p_tile


func housing_check(anchor: Vector2i = Vector2i(2147483647, 0)) -> Dictionary:
	var use_anchor := housing_anchor if anchor.x == 2147483647 else anchor
	if world == null or db == null:
		return {"valid": false, "reason": "unloaded", "interior_tiles": 0}
	return HousingValidator.validate_room(world, use_anchor, db.tiles)


## Scans loaded interior tiles near an NPC cabin/work tile for distinct valid rooms.
## Returns [{anchor: Vector2i, interior_tiles: int, door_pos: Vector2i}], max 8.
func housing_candidates(npc_id: StringName, radius: int = 12) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if world == null or db == null:
		return out
	var rt := npcs.get(npc_id) as NpcRuntime
	var center := Vector2i.ZERO
	if rt != null:
		center = Vector2i(rt.cabin_tile) if rt.cabin_tile != Vector2i.ZERO else Vector2i(rt.position_tiles.round())
	if center == Vector2i.ZERO:
		center = player_tile
	var seen_doors: Dictionary = {}
	var limit := clampi(radius, 2, 24)
	for dy in range(-limit, limit + 1):
		for dx in range(-limit, limit + 1):
			if out.size() >= 8:
				return out
			var pos := center + Vector2i(dx, dy)
			if not world.is_loaded(pos) or world.get_tile(pos) != ChunkData.AIR:
				continue
			var check := HousingValidator.validate_room(world, pos, db.tiles)
			if not bool(check.get("valid", false)):
				continue
			var door: Vector2i = check.get("door_pos", Vector2i.ZERO)
			var key := "%d:%d" % [door.x, door.y]
			if seen_doors.has(key):
				continue
			seen_doors[key] = true
			out.append({"anchor": pos, "interior_tiles": int(check.get("interior_tiles", 0)), "door_pos": door})
	return out


func housing_reason_key(reason: String) -> String:
	return "ui.housing.reason_%s" % (reason if not reason.is_empty() else "not_enclosed")


func assign_housing(npc_id: StringName, anchor: Vector2i = Vector2i(2147483647, 0)) -> Dictionary:
	var rt: NpcRuntime = (npcs.get(npc_id) as NpcRuntime) if npcs.has(npc_id) else ensure_npc(npc_id)
	if rt == null:
		return {"ok": false, "error": "no_npc"}
	if not rt.recruited:
		return {"ok": false, "error": "not_recruited"}
	var use_anchor := housing_anchor if anchor.x == 2147483647 else anchor
	var check := housing_check(use_anchor)
	if not bool(check.get("valid", false)):
		return {"ok": false, "error": String(check.get("reason", "unloaded"))}
	rt.assign_house(use_anchor)
	housing_anchor = use_anchor
	if loc != null:
		toast("ui.housing.assigned_toast", "info", [String(loc.t(rt.def.name_key))])
	state_changed.emit()
	return {"ok": true, "anchor": use_anchor, "interior_tiles": int(check.get("interior_tiles", 0))}


# --- Death / help / hints ----------------------------------------------------

func die() -> Dictionary:
	if not in_world or progression == null:
		return {"ok": false, "error": "no_world"}
	if mode == "creative":
		return {"ok": false, "error": "creative_cannot_die"}
	death_position = player_tile
	has_death_marker = true
	progression.current_hp = 0
	respawn_timer = RESPAWN_SEC
	open_screen("death")
	return {"ok": true}


func respawn() -> void:
	if progression == null:
		return
	progression.current_hp = progression.max_hp()
	progression.current_stamina = float(progression.max_stamina())
	progression.current_mana = float(progression.max_mana())
	respawn_timer = 0.0
	_apply_respawn_weakened()
	if current_screen == "death":
		current_screen = "hud"
		screen_changed.emit("hud")
	state_changed.emit()


func _apply_respawn_weakened() -> void:
	var duration := 60.0
	if db != null and db.statuses.has(&"status.weakened"):
		var def := db.statuses[&"status.weakened"] as StatusEffectDef
		if def != null:
			duration = def.duration_default_sec
	var found := false
	for entry: Variant in active_statuses:
		if typeof(entry) == TYPE_DICTIONARY and String((entry as Dictionary).get("id", "")) == "status.weakened":
			(entry as Dictionary)["remaining_sec"] = duration
			found = true
			break
	if not found:
		active_statuses.append({"id": "status.weakened", "remaining_sec": duration})


func _tick_statuses(delta: float) -> void:
	if active_statuses.is_empty():
		return
	var kept: Array = []
	var changed := false
	for entry: Variant in active_statuses:
		if typeof(entry) == TYPE_DICTIONARY:
			var remaining := float((entry as Dictionary).get("remaining_sec", 0.0)) - delta
			if remaining > 0.0:
				(entry as Dictionary)["remaining_sec"] = remaining
				kept.append(entry)
			else:
				changed = true
		else:
			changed = true
	active_statuses = kept
	if changed:
		state_changed.emit()


func hints_enabled() -> bool:
	if settings == null:
		return true
	return bool(settings.get_value("gameplay/tutorial_hints"))


func _show_first_hint_if_needed() -> void:
	active_hint = ""
	if not hints_enabled():
		return
	_maybe_show_hint()


func _maybe_show_hint() -> void:
	if not in_world or current_screen != "hud":
		return
	for key: String in HINT_KEYS:
		if not dismissed_hints.has(key):
			show_hint(key)
			return


func show_hint(key: String) -> bool:
	if not (key in HINT_KEYS):
		return false
	if not hints_enabled() or dismissed_hints.has(key):
		return false
	active_hint = key
	if in_world and current_screen == "hud":
		screen_stack.append("hud")
		current_screen = "tutorial_hint"
		screen_changed.emit(current_screen)
	hint_changed.emit(active_hint)
	return true


func dismiss_hint() -> void:
	if not active_hint.is_empty():
		dismissed_hints[active_hint] = true
	active_hint = ""
	if current_screen == "tutorial_hint":
		screen_stack.clear()
		current_screen = "hud"
		screen_changed.emit("hud")
	hint_changed.emit(active_hint)
	state_changed.emit()


## Marks the current hint dismissed and shows the next undismissed hint, or
## closes back to the HUD when none remain.
func next_hint() -> bool:
	if not in_world or not hints_enabled():
		return false
	if not active_hint.is_empty():
		dismissed_hints[active_hint] = true
	active_hint = ""
	for key: String in HINT_KEYS:
		if not dismissed_hints.has(key):
			return show_hint(key)
	if current_screen == "tutorial_hint":
		screen_stack.clear()
		current_screen = "hud"
		screen_changed.emit("hud")
	hint_changed.emit(active_hint)
	state_changed.emit()
	return false


func reset_hints() -> void:
	dismissed_hints.clear()
	if settings != null:
		settings.set_value("gameplay/tutorial_hints", true)
	active_hint = ""
	state_changed.emit()


# --- Shared UI helpers -------------------------------------------------------

func _settings_is_autoload() -> bool:
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		var node := (loop as SceneTree).root.get_node_or_null("SettingsStore")
		return node != null and node == settings
	return false


func set_setting(key: String, value: Variant, persist: bool = true) -> bool:
	if settings == null:
		return false
	var ok := bool(settings.set_value(key, value))
	if not ok:
		return false
	if app != null and not _settings_is_autoload() and app.has_method("apply_setting"):
		app.apply_setting(key, value)
	_after_setting_changed(key, value)
	if persist and persist_settings and settings.has_method("save_settings"):
		settings.save_settings()
	state_changed.emit()
	return ok


func _after_setting_changed(key: String, value: Variant) -> void:
	if input_router != null:
		if key == "controls/primary_mode" or key == "controls/aim_mode":
			input_router.set_modes(
				String(settings.get_value("controls/primary_mode")),
				String(settings.get_value("controls/aim_mode"))
			)
		elif key == "controls/keyboard_bindings" or key == "controls/controller_bindings":
			if input_router.bindings != null:
				input_router.bindings.load_from_settings(settings)
	if key == "display/quality_tier" and app != null:
		if presentation != null:
			presentation.configure(app.quality_config(), app.accessibility())
		if audio != null and audio.has_method("set_voice_limit"):
			audio.set_voice_limit(int((app.quality_config() as Dictionary).get("sfx_voices", 16)))
	elif presentation != null and app != null and (key.begins_with("accessibility/") or key in ["display/screen_shake", "display/damage_numbers"]):
		presentation.apply_accessibility(app.accessibility())
	if audio != null and key.begins_with("audio/"):
		audio.apply_settings(settings)
	if key == "accessibility/captions" and audio != null:
		audio.set_captions_enabled(bool(value))
	if key == "gameplay/tutorial_hints" and bool(value):
		dismissed_hints.clear()


func reset_setting_prefix(prefix: String) -> void:
	if settings == null:
		return
	if settings.has_method("reset_prefix"):
		settings.reset_prefix(prefix)
	var raw_values: Variant = settings.get("_values")
	if typeof(raw_values) == TYPE_DICTIONARY:
		var keys: Array = (raw_values as Dictionary).keys()
		for key_v: Variant in keys:
			var key := String(key_v)
			if key.begins_with(prefix):
				if app != null and not _settings_is_autoload() and app.has_method("apply_setting"):
					app.apply_setting(key, settings.get_value(key))
				_after_setting_changed(key, settings.get_value(key))
	if persist_settings and settings.has_method("save_settings"):
		settings.save_settings()
	state_changed.emit()


func toast(key_or_text: String, kind: String = "info", args: Variant = []) -> void:
	toast_kind = kind
	if key_or_text.begins_with("ui.") or key_or_text.begins_with("caption."):
		toast_text = String(loc.t(key_or_text, args)) if loc != null else key_or_text
	else:
		toast_text = key_or_text
	toast_changed.emit(toast_text, toast_kind)


func clear_toast() -> void:
	toast_text = ""
	state_changed.emit()


func translate(key: String, args: Variant = []) -> String:
	if loc == null:
		return key
	return String(loc.t(key, args))


func item_display_name(item_id: Variant) -> String:
	if db == null or loc == null:
		return String(item_id)
	var idef := db.items.get(StringName(String(item_id))) as ItemDef
	return String(loc.t(idef.name_key)) if idef != null else String(item_id)
