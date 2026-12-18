extends RefCounted
## Phase 6 UI/session integration: real GameUI controls driven through the
## headless GameSession bundle (no display server). Covers menu/screen flow,
## hints/HUD, pause/save slots/recovery/delete/save failure, inventory/crafting/
## equipment/chest, NPC/trade/quests/death, settings/controls/language/
## accessibility and responsive touch overlay.

const STORE_PATH := "user://phase6_ui_settings.cfg"
const SAVE_BASE := "user://phase6_ui_saves"
const SettingsStoreScript = preload("res://core/settings_store.gd")


func _rmrf(path: String) -> void:
	var abs := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs):
		DirAccess.remove_absolute(abs)
		return
	if not DirAccess.dir_exists_absolute(abs):
		return
	var dir := DirAccess.open(abs)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while not name.is_empty():
		if name != "." and name != "..":
			var child := path.path_join(name)
			if dir.current_is_dir():
				_rmrf(child)
			else:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(child))
		name = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(abs)


func _cleanup_settings() -> void:
	for suffix: String in ["", ".tmp", ".bak", ".cfg"]:
		_rmrf(STORE_PATH + suffix)


func _bundle() -> Dictionary:
	_cleanup_settings()
	_rmrf(SAVE_BASE)
	var store: Node = load("res://core/settings_store.gd").new()
	store.load_settings(STORE_PATH)
	var db: Node = load("res://core/content_db.gd").new()
	db.load_all("res://data")
	var loc: Variant = load("res://core/localization_service.gd").new()
	loc.set_locale("en")
	var app: Node = load("res://core/app.gd").new()
	app.store = store
	app.localization = loc
	app._ready()
	var events: Node = load("res://core/game_events.gd").new()
	var svc: Node = load("res://save_system/save_service.gd").new(SAVE_BASE)
	svc.configure_known_ids(db.tiles, db.walls, db.items)
	var audio := AudioDirector.new()
	var presentation := PresentationDirector.new()
	presentation.configure(app.quality_config(), app.accessibility())
	var session: GameSession = load("res://ui/game_session.gd").new()
	session.persist_settings = false
	session.setup(db, svc, store, events, app, audio, presentation)
	var ui: Variant = load("res://ui/game_ui.gd").new()
	ui.setup(session, app)
	ui.set_screen_metrics(Vector2(1280.0, 720.0))
	return {
		"store": store, "db": db, "loc": loc, "app": app, "events": events,
		"svc": svc, "audio": audio, "presentation": presentation,
		"session": session, "ui": ui,
	}


func _free_bundle(b: Dictionary) -> void:
	var ui: Variant = b["ui"]
	if ui != null and is_instance_valid(ui):
		ui.free()
	var audio: Variant = b["audio"]
	if audio != null:
		audio.dispose()
	for key: String in ["app", "events", "svc", "store", "db"]:
		var node: Variant = b[key]
		if node != null and is_instance_valid(node):
			node.free()
	_cleanup_settings()
	_rmrf(SAVE_BASE)


func _find(node: Node, target: String) -> Node:
	if node.name == target:
		return node
	for child: Node in node.get_children():
		var hit := _find(child, target)
		if hit != null:
			return hit
	return null


func _find_label(node: Node, text: String) -> Label:
	if node is Label and (node as Label).text == text:
		return node as Label
	for child: Node in node.get_children():
		var hit := _find_label(child, text)
		if hit != null:
			return hit
	return null


func _same_value(a: Variant, b: Variant) -> bool:
	if typeof(a) in [TYPE_FLOAT, TYPE_INT] and typeof(b) in [TYPE_FLOAT, TYPE_INT]:
		return is_equal_approx(float(a), float(b))
	return a == b


func _press(ui: Node, name: String) -> bool:
	var node := _find(ui, name)
	if node == null or not (node is BaseButton):
		return false
	var btn := node as BaseButton
	if btn.disabled:
		return false
	btn.pressed.emit()
	return true


func _press_in(ui: Node, parent_name: String, child_name: String) -> bool:
	var parent := _find(ui, parent_name)
	if parent == null:
		return false
	var node := _find(parent, child_name)
	if node == null or not (node is BaseButton):
		return false
	var btn := node as BaseButton
	if btn.disabled:
		return false
	btn.pressed.emit()
	return true


func _find_enabled_button(node: Node, target: String) -> BaseButton:
	if node is BaseButton and node.name == target and not (node as BaseButton).disabled:
		return node as BaseButton
	for child: Node in node.get_children():
		var hit := _find_enabled_button(child, target)
		if hit != null:
			return hit
	return null


func _press_option(ui: Node, row_label: String, value: Variant) -> bool:
	var lbl := _find_label(ui, row_label)
	if lbl == null:
		return false
	var row := lbl.get_parent()
	for child: Node in row.get_children():
		if child is BaseButton and child.has_meta("option_value") \
				and _same_value(child.get_meta("option_value"), value):
			var btn := child as BaseButton
			if btn.disabled:
				return false
			btn.pressed.emit()
			return true
	return false


func _toggle(ui: Node, setting_key: String, on: bool) -> bool:
	var node := _find(ui, "Toggle_" + setting_key.get_file())
	if node == null or not (node is CheckButton):
		return false
	var cb := node as CheckButton
	cb.set_pressed_no_signal(on)
	cb.toggled.emit(on)
	return true


func _slider(ui: Node, setting_key: String, value: float) -> bool:
	var node := _find(ui, "Slider_" + setting_key.get_file())
	if node == null or not (node is HSlider):
		return false
	var slider := node as HSlider
	slider.set_value_no_signal(value)
	slider.value_changed.emit(value)
	return true


func _collect_raw_keys(node: Node, out: Array[String]) -> void:
	var text := ""
	if node is Label:
		text = (node as Label).text
	elif node is Button:
		text = (node as Button).text
	elif node is LineEdit:
		text = (node as LineEdit).placeholder_text
	if text.begins_with("ui.") or text.begins_with("caption."):
		out.append(text)
	for child: Node in node.get_children():
		_collect_raw_keys(child, out)


func _raw_keys(ui: Node) -> Array[String]:
	var out: Array[String] = []
	_collect_raw_keys(ui, out)
	return out


func _item_slot_index(session: GameSession, item_id: StringName) -> int:
	for i in session.inventory.slot_count:
		var entry: Variant = session.inventory.get_slot(i)
		if typeof(entry) == TYPE_DICTIONARY and String((entry as Dictionary).get("id", "")) == String(item_id):
			return i
	return -1


func test_boot_main_menu_world_setup_flow(t) -> void:
	var b := _bundle()
	var ui: Variant = b["ui"]
	var session: GameSession = b["session"]
	var loc: Variant = b["loc"]
	var db: Node = b["db"]
	t.check(db.errors.is_empty(), "content loads clean")
	t.eq(session.current_screen, "main_menu")
	t.check(_find(ui, "MainMenuPanel") != null, "main menu panel built")
	var title := _find(ui, "GameTitle") as Label
	t.check(title != null and title.text == String(loc.t("ui.app.title")), "title localized")
	t.eq(_raw_keys(ui), [], "main menu has no raw localization keys")
	var cont := _find(ui, "Btn_continue") as BaseButton
	t.check(cont != null and cont.disabled, "continue disabled without saves")
	t.check(_press(ui, "Btn_slots"), "press slots button")
	t.eq(session.current_screen, "slots")
	t.check(_find(ui, "SlotCard_1") != null, "slot card rendered")
	t.eq(_raw_keys(ui), [], "slots screen localized")
	t.check(_press(ui, "Btn_new"), "press new world")
	t.eq(session.current_screen, "world_setup")
	t.eq(session.world_setup_slot, 1)
	# Invalid seed stays on setup with localized error.
	var input := _find(ui, "SeedInput") as LineEdit
	t.check(input != null, "seed input present")
	input.text = "bad seed!"
	input.text_changed.emit(input.text)
	t.check(_press(ui, "Btn_start"), "press start with invalid seed")
	t.eq(session.current_screen, "world_setup", "invalid seed stays on setup")
	t.eq(session.world_setup_error, "ui.world_setup.invalid_seed")
	t.check(_find(ui, "WorldSetupError") != null, "error label rendered")
	t.eq(_raw_keys(ui), [], "world setup error localized")
	# Valid seed + creative + large via actual controls.
	input = _find(ui, "SeedInput") as LineEdit
	t.check(input != null, "seed input rebuilt")
	input.text = "UiFlow-01"
	input.text_changed.emit(input.text)
	t.check(_press(ui, "Btn_mode_creative"), "select creative")
	t.eq(session.world_setup_mode, "creative")
	t.check(_press(ui, "Btn_size_large"), "select large world")
	t.eq(session.world_setup_size, "large")
	t.check(_press(ui, "Btn_start"), "start world")
	t.check(session.in_world, "world created")
	t.eq(session.mode, "creative")
	t.eq(session.world_size, "large")
	t.eq(session.world_seed, "UiFlow-01")
	t.eq(session.target_slot, 1)
	t.eq(session.current_screen, "tutorial_hint", "hints enabled opens first hint")
	t.eq(session.active_hint, "move")
	t.check(_find(ui, "HintPanel") != null, "hint panel rendered")
	t.eq(_raw_keys(ui), [], "hint screen localized")
	_free_bundle(b)


func test_hints_hud_pause_help_flow(t) -> void:
	var b := _bundle()
	var ui: Variant = b["ui"]
	var session: GameSession = b["session"]
	t.eq(session.new_world("survival", "standard", "HintFlow", 1).get("ok", false), true)
	t.eq(session.current_screen, "tutorial_hint")
	t.eq(session.active_hint, "move")
	t.check(_press(ui, "Btn_next_hint"), "press next hint")
	t.eq(session.active_hint, "mine", "next hint advances")
	t.eq(session.current_screen, "tutorial_hint")
	t.check(session.dismissed_hints.has("move"), "previous hint dismissed")
	t.check(_press(ui, "Btn_dismiss_hint"), "press dismiss hint")
	t.eq(session.active_hint, "", "dismiss clears active hint")
	t.eq(session.current_screen, "hud", "dismiss returns to HUD")
	session.tick(5.0)
	t.eq(session.current_screen, "hud", "tick does not reopen hints")
	t.eq(session.active_hint, "", "tick does not cycle hints")
	# HUD system buttons stay inside safe inner rect below the quest tracker.
	var sys := _find(ui, "HudSystemButtons") as Control
	t.check(sys != null, "HUD system buttons present on desktop")
	var layout: Dictionary = ui.last_hud_layout
	var inner: Rect2 = layout["inner"]
	var quest_rect: Rect2 = (layout["rects"] as Dictionary)["quest_tracker"]
	var sys_rect := Rect2(sys.position, sys.size)
	t.check(inner.grow(0.05).encloses(sys_rect), "HUD system buttons inside inner safe rect")
	t.check(not sys_rect.intersects(quest_rect, false), "HUD system buttons do not overlap quest tracker")
	t.eq(_raw_keys(ui), [], "HUD localized")
	t.check(_find(ui, "TouchRoot").get_child_count() == 0, "no touch overlay on desktop")
	# Inventory open/close from HUD.
	t.check(_press(ui, "Btn_inventory"), "HUD inventory button")
	t.eq(session.current_screen, "inventory")
	t.eq(_raw_keys(ui), [], "inventory screen localized")
	t.check(_press(ui, "Btn_close"), "close inventory")
	t.eq(session.current_screen, "hud")
	# Map from HUD.
	t.check(_press(ui, "Btn_map"), "HUD map button")
	t.eq(session.current_screen, "quest_map")
	t.eq(_raw_keys(ui), [], "quest map localized")
	t.check(_press(ui, "Btn_back"), "back from map")
	t.eq(session.current_screen, "hud")
	# Pause / help / resume.
	t.check(_press(ui, "Btn_pause"), "HUD pause button")
	t.eq(session.current_screen, "pause")
	t.eq(session.simulation_paused(), true, "pause pauses simulation")
	t.eq(_raw_keys(ui), [], "pause screen localized")
	t.check(_press(ui, "Btn_help"), "open help from pause")
	t.eq(session.current_screen, "help")
	t.eq(_raw_keys(ui), [], "help screen localized")
	t.check(_press(ui, "Btn_close_help"), "close help")
	t.eq(session.current_screen, "pause")
	t.check(_press(ui, "Btn_resume"), "resume from pause")
	t.eq(session.current_screen, "hud")
	t.eq(session.simulation_paused(), false, "resume unpauses")
	# Hints can be replayed from settings.
	session.set_setting("gameplay/tutorial_hints", false, false)
	session.dismissed_hints["move"] = true
	session.reset_hints()
	t.eq(session.dismissed_hints.is_empty(), true, "replay clears dismissed hints")
	t.eq(session.hints_enabled(), true)
	_free_bundle(b)


func test_pause_save_quit_save_failure_and_delete(t) -> void:
	var b := _bundle()
	var ui: Variant = b["ui"]
	var session: GameSession = b["session"]
	var store: Node = b["store"]
	var svc: Node = b["svc"]
	store.set_value("gameplay/tutorial_hints", false)
	t.eq(session.new_world("survival", "standard", "SaveFlow", 1).get("ok", false), true)
	t.eq(session.current_screen, "hud")
	# Pause save writes slot 1.
	t.check(_press(ui, "Btn_pause"), "open pause")
	t.check(_press(ui, "Btn_save"), "save from pause")
	t.eq(session.save_status, "ok")
	t.eq(FileAccess.file_exists(SAVE_BASE.path_join("slot_1/main/state.json")), true, "save file written")
	# Save-quit confirm/cancel flow.
	t.check(_press(ui, "Btn_save_quit"), "request save quit")
	t.eq(session.pending_save_quit, true)
	t.check(_find(ui, "SaveQuitConfirm") != null, "save-quit confirmation shown")
	t.check(_press(ui, "Btn_cancel"), "cancel save quit")
	t.eq(session.pending_save_quit, false)
	t.check(_find(ui, "SaveQuitConfirm") == null, "confirmation hidden")
	t.check(_press(ui, "Btn_save_quit"), "request save quit again")
	t.check(_press(ui, "Btn_confirm"), "confirm save quit")
	t.eq(session.current_screen, "main_menu")
	t.eq(session.in_world, false)
	var cont := _find(ui, "Btn_continue") as BaseButton
	t.check(cont != null and not cont.disabled, "continue enabled after save")
	t.check(_press(ui, "Btn_continue"), "continue latest save")
	t.check(session.in_world, "loaded into world")
	t.eq(session.current_screen, "hud")
	t.eq(_raw_keys(ui), [], "HUD localized after load")
	# Save failure path keeps data and shows error panel.
	var good_base: String = String(svc.repository.base_dir)
	var blocked_path := "user://phase6_ui_not_a_dir"
	_rmrf(blocked_path)
	var blocker := FileAccess.open(blocked_path, FileAccess.WRITE)
	blocker.store_string("x")
	blocker.close()
	svc.repository.base_dir = blocked_path
	session.open_screen("pause")
	var failed: Dictionary = session.save_game()
	t.eq(failed.get("ok", false), false, "save failure reported")
	t.eq(session.save_status, "error")
	t.eq(session.save_error_visible, true)
	t.check(_find(ui, "SaveErrorPanel") != null, "save error panel shown")
	t.eq(_raw_keys(ui), [], "save error localized")
	t.check(_press(ui, "Btn_ack_save_error"), "acknowledge save error")
	t.eq(session.save_status, "idle")
	t.eq(session.save_error_visible, false)
	_rmrf(blocked_path)
	svc.repository.base_dir = good_base
	# Delete flow with confirm_delete=true.
	session.open_main_menu()
	t.check(_press(ui, "Btn_slots"), "open slots")
	var card := _find(ui, "SlotCard_1")
	t.check(card != null, "slot 1 card present")
	t.check(_press(ui, "Btn_delete"), "request delete slot 1")
	t.eq(session.pending_delete_slot, 1)
	t.check(_find(ui, "DeleteConfirm") != null, "delete confirmation shown")
	t.check(_press(ui, "Btn_delete_cancel"), "cancel delete")
	t.eq(session.pending_delete_slot, 0)
	t.check(_find(ui, "SlotCard_1") != null, "slot still present after cancel")
	t.check(_press(ui, "Btn_delete"), "request delete again")
	t.check(_press(ui, "Btn_delete_yes"), "confirm delete")
	t.eq(session.pending_delete_slot, 0)
	t.eq(session.refresh_slots()[0]["status"], "empty", "slot 1 deleted")
	t.check(_find(ui, "SlotCard_1") != null, "empty slot card rebuilt")
	# confirm_delete=false deletes immediately.
	store.set_value("gameplay/confirm_delete", false)
	session.new_world("survival", "standard", "DeleteFast", 2)
	session.save_game()
	session.open_screen("slots")
	t.check(_press(ui, "Btn_delete"), "delete without confirm")
	t.eq(session.pending_delete_slot, 0)
	t.eq(session.refresh_slots()[1]["status"], "empty", "slot 2 deleted directly")
	_free_bundle(b)


func test_corrupt_save_recovery_flow(t) -> void:
	var b := _bundle()
	var ui: Variant = b["ui"]
	var session: GameSession = b["session"]
	var store: Node = b["store"]
	store.set_value("gameplay/tutorial_hints", false)
	session.new_world("survival", "standard", "RecoveryFlow", 1)
	for sec: float in [10.0, 20.0, 30.0]:
		session.play_time_sec = sec
		var saved: Dictionary = session.save_game()
		t.eq(saved.get("ok", false), true, "save at %.0fs" % sec)
	# Corrupt main state.json so only backups remain valid.
	var main_state := SAVE_BASE.path_join("slot_1/main/state.json")
	var f := FileAccess.open(main_state, FileAccess.WRITE)
	f.store_string("{\"broken\": true}")
	f.close()
	session.open_main_menu()
	t.eq(session.latest_slot().is_empty(), true, "corrupt main not treated as valid latest")
	t.check(_press(ui, "Btn_slots"), "open slots with corrupt save")
	var statuses: Array[Dictionary] = session.refresh_slots()
	t.eq(statuses[0]["status"], "recoverable", "slot reported recoverable")
	var card := _find(ui, "SlotCard_1")
	t.check(card != null, "slot card present")
	t.check(_find(card, "Btn_restore") != null, "restore button shown on recoverable card")
	t.check(_find(card, "Btn_load") == null, "load button hidden on corrupt card")
	t.check(_press(ui, "Btn_restore"), "open recovery screen")
	t.eq(session.current_screen, "recovery")
	t.eq(_raw_keys(ui), [], "recovery screen localized")
	t.check(_find(ui, "Btn_restore") != null, "recovery lists a backup")
	t.check(_press(ui, "Btn_restore"), "restore first backup")
	t.check(session.in_world, "restored into world")
	t.eq(session.current_screen, "hud")
	t.almost(session.play_time_sec, 20.0, 0.001, "restored backup_1 state")
	t.eq(session.refresh_slots()[0]["status"], "ok", "slot valid after restore")
	_free_bundle(b)


func test_inventory_crafting_equipment_chest_flow(t) -> void:
	var b := _bundle()
	var ui: Variant = b["ui"]
	var session: GameSession = b["session"]
	var db: Node = b["db"]
	session.set_setting("gameplay/tutorial_hints", false, false)
	session.new_world("survival", "standard", "InvFlow", 1)
	t.eq(session.inventory.count_item(&"item.wood_block"), 40)
	t.eq(session.inventory.count_item(&"item.stone_block"), 20)
	session.open_screen("inventory")
	t.eq(session.current_screen, "inventory")
	# Backpack selection, split and drop from the grid.
	var wood_index := _item_slot_index(session, &"item.wood_block")
	t.check(wood_index >= 0, "wood stack in inventory")
	t.check(_press_in(ui, "InventoryGrid", "Slot_%d" % wood_index), "select wood slot")
	t.eq(session.selected_inventory_slot, wood_index)
	t.check(_press(ui, "Btn_split"), "split selected stack")
	var wood_after := session.inventory.count_item(&"item.wood_block")
	t.eq(wood_after, 40, "split preserves total")
	var slot_after: Variant = session.inventory.get_slot(wood_index)
	t.check(typeof(slot_after) == TYPE_DICTIONARY and int((slot_after as Dictionary)["count"]) == 20, "stack halved")
	wood_index = _item_slot_index(session, &"item.wood_block")
	session.selected_inventory_slot = wood_index
	ui.refresh()
	t.check(_press(ui, "Btn_drop"), "drop selected stack")
	t.eq(session.inventory.count_item(&"item.wood_block"), 20, "drop removes the selected stack")
	# Crafting tab: craft a campfire at hand station via the craft button.
	t.check(_press(ui, "Btn_craft_tab"), "open crafting tab")
	t.eq(session.inventory_tab, "crafting")
	t.eq(_raw_keys(ui), [], "crafting tab localized")
	var campfire_btn: Node = null
	for node: Node in _all_nodes(ui):
		if node is BaseButton and node.has_meta("recipe_id") \
				and String(node.get_meta("recipe_id")) == "recipe.campfire":
			campfire_btn = node
	t.check(campfire_btn != null and not (campfire_btn as BaseButton).disabled, "campfire recipe craftable")
	(campfire_btn as BaseButton).pressed.emit()
	t.eq(session.inventory.count_item(&"item.campfire"), 1, "campfire crafted")
	t.eq(session.inventory.count_item(&"item.wood_block"), 17)
	t.eq(session.inventory.count_item(&"item.stone_block"), 18)
	# Category filter buttons exist and select a category.
	t.check(_press(ui, "Btn_cat_all"), "recipe category all button")
	t.eq(session.recipe_category, "all")
	t.eq(_raw_keys(ui), [], "category all has no raw keys")
	# Equipment: equip armor from backpack.
	session.inventory.add_item(&"item.barkbound_helm", 1, db.items)
	var helm_index := _item_slot_index(session, &"item.barkbound_helm")
	t.check(helm_index >= 0, "helm added")
	session.inventory_tab = "inventory"
	session.selected_inventory_slot = helm_index
	ui.refresh()
	t.check(_press(ui, "Btn_equip"), "equip helm")
	t.eq(session.equipment.get_equipped("head"), &"item.barkbound_helm", "helm equipped")
	t.check(_press(ui, "Btn_unequip"), "unequip helm")
	t.eq(session.equipment.get_equipped("head"), &"", "helm unequipped")
	# Chest quick-move both ways.
	session.open_chest(20)
	t.eq(session.current_screen, "inventory")
	t.check(session.chest != null, "chest open")
	var stone_index := _item_slot_index(session, &"item.stone_block")
	session.selected_inventory_slot = stone_index
	ui.refresh()
	t.check(_press(ui, "Btn_quick_move"), "backpack quick move to chest")
	t.eq(session.chest.count_item(&"item.stone_block"), 18, "stone moved into chest")
	t.eq(session.inventory.count_item(&"item.stone_block"), 0)
	t.check(_press_in(ui, "ChestGrid", "Slot_0"), "select chest slot 0")
	t.eq(session.selected_chest_slot, 0)
	t.check(_press(ui, "Btn_chest_quick"), "chest quick move back")
	t.eq(session.inventory.count_item(&"item.stone_block"), 18, "stone returned to backpack")
	t.check(_press(ui, "Btn_close_chest"), "close chest")
	t.eq(session.chest, null)
	t.check(_press(ui, "Btn_close"), "close inventory")
	t.eq(session.current_screen, "hud")
	_free_bundle(b)


func _all_nodes(node: Node) -> Array[Node]:
	var out: Array[Node] = [node]
	for child: Node in node.get_children():
		out.append_array(_all_nodes(child))
	return out


func test_npc_trade_quest_map_and_death_flow(t) -> void:
	var b := _bundle()
	var ui: Variant = b["ui"]
	var session: GameSession = b["session"]
	var loc: Variant = b["loc"]
	session.set_setting("gameplay/tutorial_hints", false, false)
	session.new_world("survival", "standard", "TradeFlow", 1)
	session.progression.lumen = 500
	# NPC recruit and trade.
	t.check(session.open_npc(&"npc.marlow"), "open npc screen")
	t.eq(session.current_screen, "npc")
	t.eq(_raw_keys(ui), [], "npc screen localized")
	# Selling is refused until the NPC is recruited; error keys map to localization.
	var pre_sell_item: StringName = &""
	for entry: Dictionary in session.npc_sell_entries():
		if bool(entry.get("sellable", false)) and int(entry["sell_price"]) > 0 and int(entry["count"]) > 0:
			pre_sell_item = entry["item_id"]
			break
	t.check(not pre_sell_item.is_empty(), "starter inventory has sellable item")
	var blocked_sell: Dictionary = session.trade_sell(pre_sell_item, 1)
	t.eq(blocked_sell["ok"], false)
	t.eq(blocked_sell["error"], "npc_not_recruited")
	t.eq(session._trade_error_key("npc_not_recruited"), "ui.trade.npc_not_recruited")
	t.eq(session._trade_error_key("no_npc"), "ui.trade.no_npc")
	t.check(_press(ui, "Btn_recruit"), "recruit npc")
	t.check(session.current_npc().recruited, "npc recruited")
	t.check(_press(ui, "Btn_trade"), "open trade from npc")
	t.eq(session.current_screen, "trade")
	t.eq(_raw_keys(ui), [], "trade screen localized")
	# Buy first available item via UI + confirm.
	var buy_item := &""
	var buy_price := 0
	for entry: Dictionary in session.npc_trade_entries():
		if int(entry["stock"]) > 0 and int(entry["buy_price"]) > 0:
			buy_item = entry["item_id"]
			buy_price = int(entry["buy_price"])
			break
	t.check(not buy_item.is_empty(), "shop has a tradeable entry")
	var lumen_before := session.progression.lumen
	var buy_before := session.inventory.count_item(buy_item)
	var buy_btn := _find_enabled_button(ui, "Btn_buy")
	t.check(buy_btn != null, "buy button enabled")
	buy_btn.pressed.emit()
	t.check(_find(ui, "TradeConfirm") != null, "trade confirmation shown")
	t.check(_press(ui, "Btn_cancel_trade"), "cancel trade pending")
	t.eq(session.inventory.count_item(buy_item), buy_before, "cancel leaves inventory")
	buy_btn = _find_enabled_button(ui, "Btn_buy")
	t.check(buy_btn != null, "buy button still enabled")
	buy_btn.pressed.emit()
	t.check(_press(ui, "Btn_confirm_trade"), "confirm buy")
	t.eq(session.progression.lumen, lumen_before - buy_price, "lumen spent")
	t.eq(session.inventory.count_item(buy_item), buy_before + 1, "bought item received")
	# Sell first sellable inventory item via UI + confirm.
	t.check(_press(ui, "Btn_trade_sell"), "switch to sell tab")
	t.eq(_raw_keys(ui), [], "sell tab localized")
	var sell_item := &""
	var sell_price := 0
	for entry: Dictionary in session.npc_sell_entries():
		if bool(entry.get("sellable", false)) and int(entry["sell_price"]) > 0 and int(entry["count"]) > 0:
			sell_item = entry["item_id"]
			sell_price = int(entry["sell_price"])
			break
	t.check(not sell_item.is_empty(), "inventory has sellable item")
	var sell_before := session.inventory.count_item(sell_item)
	var lumen_before_sell := session.progression.lumen
	var sell_each_text := String(loc.t("ui.trade.sell_each_format", [sell_price]))
	var row_shows_each := false
	for node: Node in _all_nodes(ui):
		if node is Label and (node as Label).text.contains(sell_each_text):
			row_shows_each = true
	t.check(row_shows_each, "sell list shows per-unit price label")
	var sell_btn := _find_enabled_button(ui, "Btn_sell")
	t.check(sell_btn != null, "sell button enabled")
	sell_btn.pressed.emit()
	var confirm_node := _find(ui, "TradeConfirm")
	t.check(confirm_node != null, "sell confirmation shown")
	var confirm_clear := false
	for node: Node in _all_nodes(confirm_node):
		if node is Label and (node as Label).text.contains("x1") \
				and (node as Label).text.contains(sell_each_text):
			confirm_clear = true
	t.check(confirm_clear, "sell confirmation shows quantity 1 and per-unit price")
	t.check(_press(ui, "Btn_confirm_trade"), "confirm sell")
	t.eq(session.inventory.count_item(sell_item), sell_before - 1, "sold item removed")
	t.eq(session.progression.lumen, lumen_before_sell + sell_price, "lumen gained")
	# Quests from map screen.
	session.open_screen("quest_map")
	t.eq(session.current_screen, "quest_map")
	var qid := &""
	for entry: Dictionary in session.quest_entries("main"):
		if String(entry["state"]) == "available":
			qid = (entry["def"] as QuestDef).id
			break
	t.check(not qid.is_empty(), "main quest available")
	var card_name := "QuestCard_" + String(qid).replace(".", "_")
	var card := _find(ui, card_name)
	t.check(card != null, "quest card rendered")
	t.check(_press_in(ui, card_name, "Btn_accept_quest"), "accept quest via UI")
	t.eq(session.quest_log.get_state(qid), "active", "quest accepted")
	t.check(_press_in(ui, card_name, "Btn_track_quest"), "track quest")
	t.eq(session.tracked_quest_id, qid)
	t.check(_press_in(ui, card_name, "Btn_untrack_quest"), "untrack quest")
	t.eq(session.tracked_quest_id, &"")
	t.check(_press(ui, "Btn_quest_tab_notice"), "notice board tab")
	t.eq(session.quest_tab, "notice")
	t.eq(_raw_keys(ui), [], "notice tab localized")
	# Death screen and respawn.
	t.eq(session.simulation_paused(), true, "modal map pauses simulation")
	session.die()
	t.eq(session.current_screen, "death")
	t.eq(_raw_keys(ui), [], "death screen localized")
	t.check(_find(ui, "RespawnCountdown") != null, "respawn countdown shown")
	session.tick(1.0)
	t.almost(session.respawn_timer, 2.0, 0.01, "countdown ticks down")
	session.tick(3.0)
	t.eq(session.current_screen, "hud", "auto respawn returns to HUD")
	t.eq(session.progression.current_hp, session.progression.max_hp(), "respawn restores hp")
	_free_bundle(b)


func test_unequip_error_reporting(t) -> void:
	var b := _bundle()
	var ui: Variant = b["ui"]
	var session: GameSession = b["session"]
	var db: Node = b["db"]
	var loc: Variant = b["loc"]
	session.set_setting("gameplay/tutorial_hints", false, false)
	session.new_world("survival", "standard", "UnequipFlow", 1)
	session.open_screen("inventory")
	var unknown: Dictionary = session.unequip_slot("bogus")
	t.eq(unknown["ok"], false)
	t.eq(unknown["error"], "unknown_slot")
	var empty: Dictionary = session.unequip_slot("head")
	t.eq(empty["ok"], false)
	t.eq(empty["error"], "empty_slot")
	# UI maps each failure to a distinct localized toast.
	ui._on_equipment_unequip("bogus")
	t.eq(session.toast_text, String(loc.t("ui.inventory.unknown_slot")))
	ui._on_equipment_unequip("head")
	t.eq(session.toast_text, String(loc.t("ui.inventory.empty_slot")))
	# Equip a helm, fill every inventory slot, then unequip fails as inventory_full.
	session.inventory.add_item(&"item.barkbound_helm", 1, db.items)
	var helm_index := _item_slot_index(session, &"item.barkbound_helm")
	t.check(helm_index >= 0, "helm in inventory")
	var equip_result: Dictionary = session.equip_inventory_slot(helm_index)
	t.check(bool(equip_result.get("ok", false)), "helm equipped")
	var wood_def: ItemDef = db.items[&"item.wood_block"] as ItemDef
	for i in session.inventory.slot_count:
		session.inventory.set_slot_direct(i, &"item.wood_block", maxi(1, wood_def.max_stack), db.items)
	var full: Dictionary = session.unequip_slot("head")
	t.eq(full["ok"], false)
	t.eq(full["error"], "inventory_full")
	ui._on_equipment_unequip("head")
	t.eq(session.toast_text, String(loc.t("ui.error.inventory_full")))
	_free_bundle(b)


func test_live_input_routing_touch_hotbar_and_screen_actions(t) -> void:
	var b := _bundle()
	var ui: Variant = b["ui"]
	var session: GameSession = b["session"]
	var store: Node = b["store"]
	var app: Node = b["app"]
	store.set_value("gameplay/tutorial_hints", false)
	t.eq(session.new_world("survival", "standard", "LiveInputFlow", 1).get("ok", false), true)
	t.eq(session.current_screen, "hud")
	# Live InputMap action polled by GameSession.tick drives hotbar cycling.
	session.select_hotbar(0)
	Input.action_press(&"hotbar_next")
	session.tick(0.016)
	Input.action_release(&"hotbar_next")
	t.eq(session.selected_hotbar, 1, "live hotbar_next action selects next slot")
	var prev := InputIntent.new()
	prev.hotbar_delta = -1
	session.apply_input_intent(prev)
	t.eq(session.selected_hotbar, 0, "hotbar delta wraps from slot 0 to 9")
	# Touch mode: ScreenTouch events arrive in logical viewport coords and reach intent.
	app.set_current_device("touch")
	ui.set_screen_metrics(Vector2(1280.0, 720.0))
	t.check(_find(ui, "Touch_jump") != null, "touch overlay active for live input")
	var rects: Dictionary = ui.last_touch_layout["rects"]
	var jump_point: Vector2 = (rects["jump"] as Rect2).get_center()
	var down := InputEventScreenTouch.new()
	down.index = 5
	down.position = jump_point
	down.pressed = true
	ui._input(down)
	t.check(ui._touch_contacts.has(5), "screen touch contact recorded")
	t.check((ui._touch_contacts[5] as Vector2).distance_to(jump_point) < 0.01, "touch contact matches logical layout point")
	session.tick(0.016)
	t.check(session.input_intent.jump_pressed, "live touch jump reaches session intent")
	t.eq(session.input_intent.jump_held, true)
	session.tick(0.016)
	t.eq(session.input_intent.jump_pressed, false, "held touch jump edge fires once")
	t.eq(session.input_intent.jump_held, true)
	var up := InputEventScreenTouch.new()
	up.index = 5
	up.position = jump_point
	up.pressed = false
	ui._input(up)
	session.tick(0.016)
	t.eq(session.input_intent.jump_held, false, "touch release clears held jump")
	# Touch bag opens inventory through the live poll/dispatch path.
	var bag_point: Vector2 = (rects["bag"] as Rect2).get_center()
	var bag_ev := InputEventScreenTouch.new()
	bag_ev.index = 6
	bag_ev.position = bag_point
	bag_ev.pressed = true
	ui._input(bag_ev)
	session.tick(0.016)
	t.eq(session.current_screen, "inventory", "live touch bag opens inventory")
	t.check(ui._touch_contacts.is_empty(), "screen change clears active touches")
	session.open_screen("hud")
	t.eq(session.current_screen, "hud")
	# Pause/inventory/map intent edges toggle their screens.
	var pause_i := InputIntent.new()
	pause_i.pause_pressed = true
	session.apply_input_intent(pause_i)
	t.eq(session.current_screen, "pause")
	session.apply_input_intent(pause_i)
	t.eq(session.current_screen, "hud", "pause intent toggles back")
	var inv_i := InputIntent.new()
	inv_i.inventory_pressed = true
	session.apply_input_intent(inv_i)
	t.eq(session.current_screen, "inventory")
	session.apply_input_intent(inv_i)
	t.eq(session.current_screen, "hud", "inventory intent toggles back")
	var map_i := InputIntent.new()
	map_i.map_pressed = true
	session.apply_input_intent(map_i)
	t.eq(session.current_screen, "quest_map")
	session.apply_input_intent(map_i)
	t.eq(session.current_screen, "hud", "map intent toggles back")
	_free_bundle(b)


func test_settings_tabs_live_apply_reset(t) -> void:
	var b := _bundle()
	var ui: Variant = b["ui"]
	var session: GameSession = b["session"]
	var store: Node = b["store"]
	var app: Node = b["app"]
	var loc: Variant = b["loc"]
	var audio: AudioDirector = b["audio"]
	var presentation: PresentationDirector = b["presentation"]
	t.check(_press(ui, "Btn_settings"), "open settings from main menu")
	t.eq(session.current_screen, "settings")
	# Cycle all six tabs.
	for tab: String in ["video", "audio", "controls", "accessibility", "language", "gameplay"]:
		t.check(_press(ui, "Btn_tab_" + tab), "press tab " + tab)
		t.eq(session.settings_tab, tab)
		t.eq(_raw_keys(ui), [], "settings tab %s localized" % tab)
	# Video options.
	t.check(_press(ui, "Btn_tab_video"), "video tab clickable")
	t.check(_press_option(ui, String(loc.t("ui.settings.window_mode")), "fullscreen"), "window mode option")
	t.eq(store.get_value("display/window_mode"), "fullscreen")
	t.eq(app.applied_display()["window_mode"], "fullscreen")
	t.check(_press_option(ui, String(loc.t("ui.settings.resolution")), "1600x900"), "resolution option")
	t.eq(store.get_value("display/resolution"), "1600x900")
	t.eq(app.applied_display()["resolution"], "1600x900")
	t.check(_toggle(ui, "display/vsync", false), "vsync off")
	t.eq(store.get_value("display/vsync"), false)
	t.eq(app.applied_display()["vsync"], false)
	t.check(_press_option(ui, String(loc.t("ui.settings.quality")), "low"), "quality low")
	t.eq(store.get_value("display/quality_tier"), "low")
	t.eq(app.effective_tier(), "low")
	var low_cfg: Dictionary = app.quality_config()
	t.eq(presentation.particle_budget, int(low_cfg["particles"]))
	t.eq(presentation.light_budget, int(low_cfg["lights"]))
	t.eq(presentation.parallax_budget, int(low_cfg["parallax_layers"]))
	t.eq(audio.pool_size(), int(low_cfg["sfx_voices"]), "audio pool resized to quality tier")
	t.check(_press_option(ui, String(loc.t("ui.settings.screen_shake")), "off"), "shake off")
	t.eq(app.screen_shake_scale(), 0.0)
	t.almost(presentation.screen_shake_scale, 0.0, 0.001)
	t.check(_toggle(ui, "display/damage_numbers", false), "damage numbers off")
	t.eq(app.damage_numbers_enabled(), false)
	t.eq(presentation.damage_numbers_enabled, false)
	t.check(_press_option(ui, String(loc.t("ui.settings.ui_scale")), 1.5), "ui scale 150%")
	t.almost(float(store.get_value("ui/ui_scale")), 1.5, 0.001)
	t.almost(float(app.ui_scale()), 1.5, 0.001)
	t.check(_press_option(ui, String(loc.t("ui.settings.touch_button_size")), 1.5), "touch size option")
	t.almost(float(store.get_value("ui/touch_button_size")), 1.5, 0.001)
	t.check(_press_option(ui, String(loc.t("ui.settings.touch_button_alpha")), 0.4), "touch alpha option")
	t.almost(float(store.get_value("ui/touch_button_alpha")), 0.4, 0.001)
	# Audio sliders + buses + background pause.
	t.check(_press(ui, "Btn_tab_audio"), "audio tab clickable")
	t.check(_slider(ui, "audio/master_volume", 0.4), "master slider")
	t.almost(float(store.get_value("audio/master_volume")), 0.4, 0.001)
	t.almost(app.applied_audio_volume_db("Master"), linear_to_db(0.4), 0.01)
	t.check(_slider(ui, "audio/music_volume", 0.0), "music slider mute")
	t.eq(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), true, "music bus muted at zero")
	t.check(_toggle(ui, "audio/pause_on_background", false), "pause_on_background off")
	t.eq(audio.pause_on_background, false)
	app._set_background_paused(true)
	t.eq(session.is_background_paused(), false, "background pause ignored when disabled")
	app._set_background_paused(false)
	t.check(_toggle(ui, "audio/pause_on_background", true), "pause_on_background on")
	t.eq(audio.pause_on_background, true)
	app._set_background_paused(true)
	t.eq(session.is_background_paused(), true, "background pause applies")
	t.eq(audio.background_paused, true)
	t.eq(audio.play_sfx(&"sfx.ui_accept")["error"], "background_paused")
	app._set_background_paused(false)
	t.eq(audio.background_paused, false)
	# Controls modes + touch handedness.
	t.check(_press(ui, "Btn_tab_controls"), "controls tab clickable")
	t.check(_press_option(ui, String(loc.t("ui.settings.primary_mode")), "toggle"), "primary toggle mode")
	t.eq(store.get_value("controls/primary_mode"), "toggle")
	t.eq(session.input_router.primary_mode, "toggle")
	t.check(_press_option(ui, String(loc.t("ui.settings.aim_mode")), "stick"), "aim stick mode")
	t.eq(store.get_value("controls/aim_mode"), "stick")
	t.eq(session.input_router.aim_mode, "stick")
	t.check(_press_option(ui, String(loc.t("ui.settings.touch_handedness")), "right"), "right handed")
	t.eq(app.touch_constraints()["handedness"], "right")
	# Accessibility toggles propagate to app/presentation/audio/theme.
	t.check(_press(ui, "Btn_tab_accessibility"), "accessibility tab clickable")
	t.check(_toggle(ui, "accessibility/high_contrast", true), "high contrast on")
	t.eq(app.accessibility()["high_contrast"], true)
	t.eq(presentation.high_contrast, true)
	t.eq(ui._high_contrast(), true, "UI theme reads high contrast")
	t.check(_toggle(ui, "accessibility/colorblind_cues", false), "colorblind cues off")
	t.eq(presentation.colorblind_cues, false)
	t.check(_toggle(ui, "accessibility/captions", false), "captions off")
	t.eq(audio.captions_enabled, false)
	t.check(_toggle(ui, "accessibility/vibration", false), "vibration off")
	t.eq(presentation.vibration_enabled, false)
	t.check(_toggle(ui, "accessibility/flashing_reduction", false), "flashing reduction off")
	t.eq(presentation.flashing_reduction, false)
	# Language switch EN -> TH -> EN refreshes the UI and Thai font.
	t.check(_press(ui, "Btn_tab_language"), "language tab clickable")
	t.check(_press(ui, "Btn_lang_th"), "switch to Thai")
	t.eq(String(loc.get_locale()), "th")
	t.eq(String(store.get_value("language/locale")), "th")
	t.check(ui._active_font() == ui.font_thai, "Thai font active")
	t.check(_find(ui, "SettingsPanel") != null, "settings rebuilt in Thai")
	t.eq(_raw_keys(ui), [], "Thai settings has no raw keys")
	var th_title: Label = null
	for node: Node in _all_nodes(ui):
		if node is Label and (node as Label).text == String(loc.t("ui.settings.title")):
			th_title = node as Label
			break
	t.check(th_title != null, "Thai title label present")
	t.check(_press(ui, "Btn_lang_en"), "switch back to English")
	t.eq(String(loc.get_locale()), "en")
	t.check(ui._active_font() == ui.font_latin, "Latin font active")
	# Rebind capture, conflict rejection, reset bindings and touch layout.
	t.check(_press(ui, "Btn_tab_controls"), "controls tab clickable")
	t.check(_press(ui, "Btn_rebind_keyboard_jump"), "start keyboard rebind")
	t.check(_find(ui, "RebindPrompt") != null, "rebind prompt shown")
	t.check(_press(ui, "Btn_cancel"), "cancel rebind")
	t.check(_find(ui, "RebindPrompt") == null, "rebind prompt cleared")
	t.check(_press(ui, "Btn_rebind_keyboard_jump"), "start keyboard rebind again")
	var key_ev := InputEventKey.new()
	key_ev.physical_keycode = KEY_F12
	key_ev.pressed = true
	ui._input(key_ev)
	t.check(session.input_router.bindings.effective_descriptors("jump", "keyboard").has({"kind": "key", "code": KEY_F12}), "F12 captured for jump")
	var kb_overrides: Dictionary = store.get_value("controls/keyboard_bindings")
	t.check(kb_overrides.has("jump"), "keyboard override stored")
	t.check(_find(ui, "RebindPrompt") == null, "prompt cleared after success")
	t.check(_press(ui, "Btn_rebind_keyboard_interact"), "start rebind interact")
	var conflict_ev := InputEventKey.new()
	conflict_ev.physical_keycode = KEY_F12
	conflict_ev.pressed = true
	ui._input(conflict_ev)
	t.check(session.toast_kind == "error", "conflict shows error toast")
	t.eq(session.input_router.bindings.effective_descriptors("interact", "keyboard"), [{"kind": "key", "code": KEY_E}, {"kind": "key", "code": KEY_F}], "conflicting binding rejected")
	t.check(_press(ui, "Btn_cancel"), "cancel conflicted rebind")
	t.check(_press(ui, "Btn_rebind_controller_jump"), "start controller rebind")
	var joy_ev := InputEventJoypadButton.new()
	joy_ev.button_index = 7
	joy_ev.pressed = true
	ui._input(joy_ev)
	t.eq(session.input_router.bindings.effective_descriptors("jump", "controller"), [{"kind": "button", "index": 7}], "controller button captured")
	t.eq((store.get_value("controls/controller_bindings") as Dictionary).get("jump", -1), 7)
	session.set_setting("controls/touch_layout", {"jump": Vector2(0.5, 0.5)}, false)
	t.check(not (store.get_value("controls/touch_layout") as Dictionary).is_empty(), "custom touch layout stored")
	t.check(_press(ui, "Btn_reset_touch"), "reset touch layout")
	t.eq(store.get_value("controls/touch_layout"), {})
	t.check(_press(ui, "Btn_reset_bindings"), "reset bindings")
	t.eq(store.get_value("controls/keyboard_bindings"), {})
	t.eq(store.get_value("controls/controller_bindings"), {})
	t.check(session.input_router.bindings.effective_descriptors("jump", "keyboard").has({"kind": "key", "code": KEY_SPACE}), "jump reset to baseline")
	# Gameplay tab + reset all settings restores every prefix default.
	t.check(_press(ui, "Btn_tab_gameplay"), "gameplay tab clickable")
	t.check(_toggle(ui, "gameplay/confirm_delete", false), "confirm delete off")
	t.check(_toggle(ui, "gameplay/tutorial_hints", false), "tutorial hints off")
	t.check(_press(ui, "Btn_replay_hints"), "replay hints")
	t.eq(store.get_value("gameplay/tutorial_hints"), true)
	t.check(_press(ui, "Btn_reset_all"), "reset all settings")
	for key: String in SettingsStoreScript.DEFAULTS:
		if key == "meta/schema_version":
			continue
		t.check(_same_value(store.get_value(key), SettingsStoreScript.DEFAULTS[key]), "default restored: " + key)
	t.eq(String(loc.get_locale()), "en")
	t.eq(session.input_router.primary_mode, "hold")
	t.eq(session.input_router.aim_mode, "cursor")
	t.eq(app.effective_tier(), "high" if app.platform_class() == "desktop" else app.effective_tier())
	t.almost(app.applied_audio_volume_db("Master"), linear_to_db(0.8), 0.01)
	t.eq(presentation.high_contrast, false)
	t.eq(presentation.vibration_enabled, true)
	t.eq(_raw_keys(ui), [], "settings after reset localized")
	_free_bundle(b)


func test_touch_overlay_and_responsive_desktop(t) -> void:
	var b := _bundle()
	var ui: Variant = b["ui"]
	var session: GameSession = b["session"]
	var store: Node = b["store"]
	var app: Node = b["app"]
	store.set_value("gameplay/tutorial_hints", false)
	app.set_current_device("touch")
	ui.set_screen_metrics(Vector2(2400.0, 1080.0), Rect2(60.0, 0.0, 2280.0, 1080.0))
	session.new_world("survival", "standard", "TouchFlow", 1)
	t.eq(session.current_screen, "hud")
	t.check(_find(ui, "Touch_jump") != null, "touch overlay built on touch device")
	t.check(_find(ui, "HudSystemButtons") == null, "desktop HUD system buttons hidden on touch")
	t.check(is_equal_approx(float(ui.last_hud_layout["scale"]), 1.0), "default HUD scale is 1.0")
	var layout: Dictionary = ui.last_touch_layout
	t.check(TouchLayout.targets_ok(layout), "touch targets inside safe area and >= 48px")
	t.eq(TouchLayout.overlapping_pairs(layout), [], "touch controls do not overlap")
	var bounds: Rect2 = layout["bounds"]
	t.check(bounds.position.x >= 19.0 and bounds.end.x <= ui.logical_size.x - 19.0, "safe area inset applied to touch layout in logical units")
	for cname: String in TouchLayout.CONTROL_NAMES:
		var node := _find(ui, "Touch_" + cname) as Control
		t.check(node != null, "overlay node " + cname)
		var rect: Rect2 = (layout["rects"] as Dictionary)[cname]
		t.check(node.position.is_equal_approx(rect.position) and node.size.is_equal_approx(rect.size), "node rect matches layout: " + cname)
		t.check(node.modulate.a >= 0.2, "alpha applied: " + cname)
	t.eq(_raw_keys(ui), [], "touch HUD localized")
	# Taps map to intents.
	var jump_intent: InputIntent = ui.tap_touch_control("jump")
	t.check(jump_intent.jump_pressed, "jump tap")
	ui.release_all_touches()
	t.eq(ui.touch_state_snapshot().jump_pressed, false, "jump released")
	t.check(ui.tap_touch_control("bag").inventory_pressed, "bag tap")
	ui.release_all_touches()
	t.check(ui.tap_touch_control("map").map_pressed, "map tap")
	ui.release_all_touches()
	t.check(ui.tap_touch_control("pause").pause_pressed, "pause tap")
	ui.release_all_touches()
	# Move pad produces directional axis within deadzone rules.
	var pad: Rect2 = (layout["rects"] as Dictionary)["move_pad"]
	var pad_center := pad.get_center()
	var left_intent: InputIntent = ui.handle_touch(1, Vector2(pad.position.x + pad.size.x * 0.1, pad_center.y), true)
	t.check(left_intent.move_x < -0.5, "move pad left")
	ui.release_all_touches()
	t.eq(ui.touch_state_snapshot().move_x, 0.0, "move pad released")
	# Hold vs toggle primary mode.
	var hold_press: InputIntent = ui.tap_touch_control("primary")
	t.check(hold_press.primary_pressed and hold_press.primary_held, "hold mode both press and held")
	ui.release_all_touches()
	var hold_up: InputIntent = ui.touch_state_snapshot()
	t.eq(hold_up.primary_pressed or hold_up.primary_held, false, "hold mode stops on release")
	session.set_setting("controls/primary_mode", "toggle", false)
	var toggle_on: InputIntent = ui.tap_touch_control("primary")
	t.check(toggle_on.primary_pressed and toggle_on.primary_held, "toggle mode turns on")
	ui.release_all_touches()
	var toggle_held: InputIntent = ui.touch_state_snapshot()
	t.check(toggle_held.primary_pressed == false and toggle_held.primary_held, "toggle stays held after release")
	ui.tap_touch_control("primary")
	var toggle_off: InputIntent = ui.touch_state_snapshot()
	t.eq(toggle_off.primary_pressed or toggle_off.primary_held, false, "second press toggles off")
	ui.release_all_touches()
	session.set_setting("controls/primary_mode", "hold", false)
	# Options update live overlay: size, alpha and handedness.
	var default_pad_x: float = (layout["rects"] as Dictionary)["move_pad"].position.x
	session.set_setting("ui/touch_button_size", 1.5, false)
	session.set_setting("ui/touch_button_alpha", 0.4, false)
	session.set_setting("controls/touch_handedness", "right", false)
	var right_layout: Dictionary = ui.last_touch_layout
	t.check(int(right_layout["button_px"]) >= int(layout["button_px"]), "button size option grows controls")
	t.almost(float(right_layout["alpha"]), 0.4, 0.001)
	var jump_btn := _find(ui, "Touch_jump") as Button
	t.almost(jump_btn.modulate.a, 0.4, 0.001)
	var right_pad: Rect2 = (right_layout["rects"] as Dictionary)["move_pad"]
	t.check(right_pad.position.x > default_pad_x, "right handedness moves pad side")
	t.check((right_layout["rects"] as Dictionary)["primary"].get_center().x < 720.0, "primary moves to left side")
	# Custom position persists into overlay.
	session.set_setting("controls/touch_layout", {"jump": Vector2(0.5, 0.4)}, false)
	t.check(_find(ui, "Touch_jump") != null, "overlay rebuilt after custom position")
	var custom_jump: Rect2 = (ui.last_touch_layout["rects"] as Dictionary)["jump"]
	t.check(absf(custom_jump.get_center().x - bounds.position.x - bounds.size.x * 0.5) < 2.0, "custom position applied")
	session.set_setting("controls/touch_layout", {}, false)
	# Back to desktop: overlay disappears, HUD buttons return, scales survive.
	app.set_current_device("keyboard_mouse")
	ui.set_screen_metrics(Vector2(1280.0, 720.0))
	t.check(_find(ui, "Touch_jump") == null, "touch overlay hidden on desktop")
	t.check(_find(ui, "HudSystemButtons") != null, "desktop HUD buttons return")
	for viewport_size: Vector2 in [Vector2(1024.0, 768.0), Vector2(1280.0, 720.0), Vector2(1920.0, 1080.0), Vector2(1600.0, 720.0)]:
		ui.set_screen_metrics(viewport_size)
		var hl: Dictionary = ui.last_hud_layout
		var inner: Rect2 = hl["inner"]
		t.check(Rect2(Vector2.ZERO, ui.logical_size).grow(0.05).encloses(inner), "inner within viewport at %s" % str(viewport_size))
		t.eq(UiLayout.overlaps(hl["rects"] as Dictionary), [], "HUD rects non-overlapping at %s scale %.2f" % [str(viewport_size), float(hl["scale"])])
		var sys := _find(ui, "HudSystemButtons") as Control
		t.check(inner.grow(0.05).encloses(Rect2(sys.position, sys.size)), "system buttons inside inner at %s" % str(viewport_size))
	# UI scale 0.8 and 1.5 apply to HUD layout.
	for scale_value: float in [0.8, 1.5]:
		session.set_setting("ui/ui_scale", scale_value, false)
		ui.set_screen_metrics(Vector2(1280.0, 720.0))
		var scaled_layout: Dictionary = ui.last_hud_layout
		t.almost(float(scaled_layout["scale"]), scale_value, 0.001)
		t.eq(UiLayout.overlaps(scaled_layout["rects"] as Dictionary), [], "HUD non-overlap at scale %.1f" % scale_value)
		var sys_scaled := _find(ui, "HudSystemButtons") as Control
		var inner_scaled: Rect2 = scaled_layout["inner"]
		var sys_rect := Rect2(sys_scaled.position, sys_scaled.size)
		t.check(inner_scaled.grow(0.05).encloses(sys_rect), "system buttons fit inner at scale %.1f" % scale_value)
		t.check(not sys_rect.intersects((scaled_layout["rects"] as Dictionary)["quest_tracker"], false), "system buttons clear of quest tracker at scale %.1f" % scale_value)
	_free_bundle(b)
