extends RefCounted
## Phase 6 input & layout: InputBindings, InputRouter modes/touch/glyphs, TouchLayout,
## UiLayout HUD/screens/text at PC and phone sizes and UI scales.

const STORE_PATH := "user://phase6_input_settings.cfg"


func _remove(path: String) -> void:
	for suffix: String in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func _new_store():
	var store = load("res://core/settings_store.gd").new()
	store.load_settings(STORE_PATH)
	return store


# --- InputBindings -----------------------------------------------------------

func test_bindings_baseline_apply_and_persist(t) -> void:
	var store = _new_store()
	var bindings := InputBindings.new()
	bindings.load_from_settings(store)
	t.check(bindings.effective_descriptors("move_left", "keyboard").size() >= 1, "default move_left keyboard binding exists")
	t.check(bindings.effective_descriptors("jump", "controller").size() >= 1, "default jump controller binding exists")
	for action: String in InputBindings.REBINDABLE_KEYBOARD:
		t.check(action in InputBindings.ACTIONS, "rebindable action listed: %s" % action)
		t.check(bindings.effective_descriptors(action, "keyboard").size() >= 1, "keyboard default for %s" % action)
	# Pick an unused keycode for rebinding jump.
	var used: Dictionary = {}
	for action: String in InputBindings.ACTIONS:
		for desc: Dictionary in bindings.effective_descriptors(action, "keyboard"):
			used[int(desc["code"])] = true
	var free_code := 90
	while used.has(free_code) or free_code <= 0:
		free_code -= 1
	var res: Dictionary = bindings.rebind_keyboard("jump", {"kind": "key", "code": free_code})
	t.eq(res["ok"], true)
	t.eq(bindings.effective_descriptors("jump", "keyboard")[0], {"kind": "key", "code": free_code})
	# Live InputMap updated: jump now has the new key, not the old default.
	var found_new := false
	for ev: InputEvent in InputMap.action_get_events(&"jump"):
		if ev is InputEventKey and int((ev as InputEventKey).physical_keycode) == free_code:
			found_new = true
	t.check(found_new, "rebound key applied to InputMap")
	# Persisted in settings store.
	var saved_kb: Dictionary = store.get_value("controls/keyboard_bindings")
	t.eq(saved_kb["jump"]["code"], free_code)
	# Duplicate binding is rejected and leaves jump unchanged.
	var left_first: Dictionary = bindings.effective_descriptors("move_left", "keyboard")[0]
	var conflict: Dictionary = bindings.rebind_keyboard("jump", left_first)
	t.eq(conflict["ok"], false)
	t.eq(conflict["error"], "conflict")
	t.eq(conflict["conflict_action"], "move_left")
	t.eq(bindings.effective_descriptors("jump", "keyboard")[0]["code"], free_code)
	t.eq(bindings.rebind_keyboard("not_an_action", {"kind": "key", "code": 1})["error"], "unknown_action")
	t.eq(bindings.rebind_keyboard("jump", {"kind": "key", "code": 0})["error"], "invalid_binding")
	t.eq(bindings.rebind_keyboard("jump", {"kind": "axis", "code": 1})["error"], "invalid_binding")
	t.eq(bindings.rebind_keyboard("jump", "x")["error"], "invalid_binding")
	# Mouse binding accepted.
	var mb: Dictionary = bindings.rebind_keyboard("interact", {"kind": "mouse", "code": 3})
	t.eq(mb["ok"], true)
	t.eq(bindings.effective_descriptors("interact", "keyboard")[0], {"kind": "mouse", "code": 3})
	# Controller rebind + conflict.
	var ctrl_used: Dictionary = {}
	for desc: Dictionary in bindings.effective_descriptors("dash", "controller"):
		if String(desc.get("kind", "")) == "button":
			ctrl_used[int(desc["index"])] = true
	var free_btn := 14
	while ctrl_used.has(free_btn) and free_btn < 41:
		free_btn += 1
	var ctrl_res: Dictionary = bindings.rebind_controller("jump", free_btn)
	t.eq(ctrl_res["ok"], true)
	t.eq(bindings.effective_descriptors("jump", "controller")[0], {"kind": "button", "index": free_btn})
	t.eq(store.get_value("controls/controller_bindings")["jump"], free_btn)
	var dash_btn := -1
	for desc: Dictionary in bindings.effective_descriptors("dash", "controller"):
		if String(desc.get("kind", "")) == "button":
			dash_btn = int(desc["index"])
			break
	t.check(dash_btn >= 0, "dash controller button exists")
	# Reuse dash's current controller button so the conflict check is deterministic.
	var ev := InputEventJoypadButton.new()
	ev.button_index = dash_btn as JoyButton
	var ctrl_conflict: Dictionary = bindings.rebind_controller("jump", ev)
	t.eq(ctrl_conflict["ok"], false)
	t.eq(ctrl_conflict["error"], "conflict")
	t.eq(ctrl_conflict["conflict_action"], "dash")
	t.eq(bindings.rebind_controller("jump", 42)["error"], "invalid_binding")
	# Labels.
	t.check(not bindings.binding_label("jump", "keyboard").is_empty(), "keyboard label non-empty")
	t.check(not bindings.binding_label("jump", "controller").is_empty(), "controller label non-empty")
	# Loading into a new instance restores overrides and then reset restores defaults.
	var reloaded := InputBindings.new()
	reloaded.load_from_settings(store)
	t.eq(reloaded.effective_descriptors("jump", "keyboard")[0]["code"], free_code)
	t.eq(reloaded.effective_descriptors("jump", "controller")[0]["index"], free_btn)
	reloaded.reset_all()
	t.eq(store.get_value("controls/keyboard_bindings"), {})
	t.eq(store.get_value("controls/controller_bindings"), {})
	t.ne(reloaded.effective_descriptors("jump", "keyboard")[0]["code"], free_code)
	t.check(reloaded.effective_descriptors("jump", "controller").size() >= 1, "reset restores default controller binding")
	# event_from_descriptor covers all kinds.
	var k_ev := InputBindings.event_from_descriptor({"kind": "key", "code": 65})
	t.check(k_ev is InputEventKey, "key descriptor")
	var m_ev := InputBindings.event_from_descriptor({"kind": "mouse", "code": 1})
	t.check(m_ev is InputEventMouseButton, "mouse descriptor")
	var b_ev := InputBindings.event_from_descriptor({"kind": "button", "index": 2})
	t.check(b_ev is InputEventJoypadButton, "button descriptor")
	var a_ev := InputBindings.event_from_descriptor({"kind": "axis", "axis": 1, "value": 0.5})
	t.check(a_ev is InputEventJoypadMotion, "axis descriptor")
	t.eq(InputBindings.event_from_descriptor({"kind": "nope"}), null)
	store.free()


# --- InputRouter -------------------------------------------------------------

func test_router_toggle_and_hold_primary(t) -> void:
	var store = _new_store()
	store.set_value("controls/primary_mode", "toggle")
	var router := InputRouter.new()
	router.configure(store)
	t.eq(router.primary_mode, "toggle")
	var press := {"primary": true, "primary_held": true}
	var i1 := router.map_gameplay_state(press)
	t.eq(i1.primary_pressed, true)
	t.eq(i1.primary_held, true)
	t.eq(router.is_toggle_active(), true)
	var i2 := router.map_gameplay_state({})
	t.eq(i2.primary_pressed, false)
	t.eq(i2.primary_held, true, "toggle stays held after release")
	var i3 := router.map_gameplay_state(press)
	t.eq(i3.primary_held, false, "second press releases toggle")
	t.eq(router.is_toggle_active(), false)
	var i4 := router.map_gameplay_state(press)
	t.eq(i4.primary_held, true, "third press re-engages toggle")
	t.eq(i4.primary_pressed, true)
	router.set_modes("hold", "cursor")
	t.eq(router.is_toggle_active(), false)
	t.eq(router.primary_mode, "hold")
	var h1 := router.map_gameplay_state(press)
	t.eq(h1.primary_pressed, true)
	t.eq(h1.primary_held, true)
	var h2 := router.map_gameplay_state({"primary": true, "primary_held": false})
	t.eq(h2.primary_held, false)
	router.set_modes("bogus", "bogus")
	t.eq(router.primary_mode, "hold")
	t.eq(router.aim_mode, "cursor")
	store.free()


func test_router_aim_modes(t) -> void:
	var router := InputRouter.new()
	var state := {"aim_pointer": Vector2(100, 50), "aim_stick": Vector2(0.8, 0.2), "aim_drag": Vector2(0.0, -1.0)}
	router.set_modes("hold", "cursor")
	var ic := router.map_gameplay_state(state)
	t.eq(ic.aim_pointer, Vector2(100, 50))
	t.eq(ic.aim_axis, Vector2.ZERO)
	router.set_modes("hold", "stick")
	var ist := router.map_gameplay_state(state)
	t.eq(ist.aim_pointer, null)
	t.almost(ist.aim_axis.x, 0.8, 0.0001)
	t.almost(ist.aim_axis.y, 0.2, 0.0001)
	router.set_modes("hold", "drag")
	var idr := router.map_gameplay_state(state)
	t.eq(idr.aim_pointer, null)
	t.almost(idr.aim_axis.y, -1.0, 0.0001)
	# Deadzone and clamping.
	t.eq(router.map_gameplay_state({"aim_drag": Vector2(0.1, 0.05)}).aim_axis, Vector2.ZERO)
	var clamped := router.map_gameplay_state({"aim_drag": Vector2(4.0, 0.0)}).aim_axis
	t.almost(clamped.length(), 1.0, 0.001)
	t.eq(router.map_gameplay_state({"aim_drag": "bad"}).aim_axis, Vector2.ZERO)
	t.eq(router.map_gameplay_state({"aim_pointer": null}).aim_pointer, null)
	router.set_modes("hold", "unknown")
	t.eq(router.aim_mode, "cursor")


func test_router_touch_and_device_merge(t) -> void:
	var store = _new_store()
	var router := InputRouter.new()
	router.configure(store)
	var viewport := Vector2(640, 360)
	var layout := TouchLayout.compute_layout(viewport)
	t.eq(TouchLayout.overlapping_pairs(layout).size(), 0, "base touch layout has no overlaps")
	t.check(TouchLayout.targets_ok(layout), "base touch layout within bounds and >=48px")
	# Multi-touch: move pad right side + jump + primary + bag(action inventory).
	var rects: Dictionary = layout["rects"]
	var move_rect: Rect2 = rects["move_pad"]
	var touches := {
		0: Vector2(move_rect.end.x - 4.0, move_rect.get_center().y),
		1: (rects["jump"] as Rect2).get_center(),
		2: (rects["primary"] as Rect2).get_center(),
		3: (rects["bag"] as Rect2).get_center(),
	}
	var state := router.touch_to_state(layout, touches)
	t.check(float(state.get("move_x", 0.0)) > 0.9, "right pad pushes near full speed")
	t.eq(state.get("jump", false), true)
	t.eq(state.get("primary", false), true)
	t.eq(state.get("primary_held", false), true)
	t.eq(state.get("inventory", false), true)
	# Deadzone on move pad center produces no move_x.
	var center_state := router.touch_to_state(layout, {0: move_rect.get_center()})
	t.eq(center_state.has("move_x"), false)
	# Left side of pad moves left.
	var left_state := router.touch_to_state(layout, {0: Vector2(move_rect.position.x + 2.0, move_rect.get_center().y)})
	t.check(float(left_state.get("move_x", 0.0)) < -0.9, "left pad pushes near full speed negative")
	# Merge with keyboard state: explicit move wins; touch does not override primary edge twice.
	router.set_modes("hold", "cursor")
	var m1 := router.map_device_state({"move_x": -0.5, "jump": false}, layout, touches)
	t.almost(m1.move_x, -0.5, 0.001, "explicit device move wins")
	t.eq(m1.jump_pressed, true)
	t.eq(m1.primary_pressed, true, "first touch primary edge")
	t.eq(m1.primary_held, true)
	t.eq(m1.inventory_pressed, true)
	# While touch primary stays down, the edge is not re-fired.
	var m2 := router.map_device_state({}, layout, {2: (rects["primary"] as Rect2).get_center()})
	t.eq(m2.primary_pressed, false, "held touch primary does not repeat edge")
	t.eq(m2.primary_held, true)
	# Toggle mode with touch: edge toggles hold state.
	store.set_value("controls/primary_mode", "toggle")
	router.configure(store)
	var primary_center: Vector2 = (rects["primary"] as Rect2).get_center()
	var t1 := router.map_device_state({}, layout, {2: primary_center})
	t.eq(t1.primary_pressed, true)
	t.eq(t1.primary_held, true)
	var t2 := router.map_device_state({}, layout, {})
	t.eq(t2.primary_held, true, "toggle stays on after release")
	var t3 := router.map_device_state({}, layout, {2: primary_center})
	t.eq(t3.primary_pressed, false)
	t.eq(t3.primary_held, false, "second edge turns toggle off")
	# Empty touches clear primary edge state.
	router.reset_toggle()
	var t4 := router.map_device_state({}, layout, {2: primary_center})
	t.eq(t4.primary_held, true)
	router.map_device_state({}, layout, {})
	router.set_modes("hold", "cursor")
	var h_primary := router.map_device_state({}, layout, {2: primary_center})
	t.eq(h_primary.primary_pressed, true)
	t.eq(h_primary.primary_held, true)
	# Bag maps to inventory, map and pause map through.
	var bag_state := router.touch_to_state(layout, {
		0: (rects["map"] as Rect2).get_center(),
		1: (rects["pause"] as Rect2).get_center(),
		2: (rects["secondary"] as Rect2).get_center(),
		3: (rects["interact"] as Rect2).get_center(),
		4: (rects["dash"] as Rect2).get_center(),
		5: (rects["skill_1"] as Rect2).get_center(),
		6: (rects["skill_2"] as Rect2).get_center(),
	})
	t.eq(bag_state.get("map", false), true)
	t.eq(bag_state.get("pause", false), true)
	t.eq(bag_state.get("secondary", false), true)
	t.eq(bag_state.get("interact", false), true)
	t.eq(bag_state.get("dash", false), true)
	t.eq(bag_state.get("skill_1", false), true)
	t.eq(bag_state.get("skill_2", false), true)
	# Touch buttons are edge-triggered: a held contact does not refire action edges.
	router.map_device_state({}, layout, {})
	var jump_center: Vector2 = (rects["jump"] as Rect2).get_center()
	var j1 := router.map_device_state({}, layout, {1: jump_center})
	t.eq(j1.jump_pressed, true)
	t.eq(j1.jump_held, true)
	var j2 := router.map_device_state({}, layout, {1: jump_center})
	t.eq(j2.jump_pressed, false, "held touch jump does not repeat edge")
	t.eq(j2.jump_held, true)
	var bag_center: Vector2 = (rects["bag"] as Rect2).get_center()
	var e1 := router.map_device_state({}, layout, {3: bag_center})
	t.eq(e1.inventory_pressed, true)
	var e2 := router.map_device_state({}, layout, {3: bag_center})
	t.eq(e2.inventory_pressed, false, "held touch bag edge fires once")
	router.map_device_state({}, layout, {})
	store.free()


func test_router_glyphs_prompts_and_rebind_delegation(t) -> void:
	var store = _new_store()
	var router := InputRouter.new()
	router.configure(store)
	var loc: Variant = load("res://core/localization_service.gd").new()
	loc.set_locale("en")
	t.eq(router.action_glyph("jump", InputRouter.TOUCH_DEVICE), "")
	var kb_glyph := router.action_glyph("jump", InputRouter.KEYBOARD_DEVICE)
	t.check(not kb_glyph.is_empty(), "keyboard glyph non-empty")
	var ctrl_glyph := router.action_glyph("jump", InputRouter.CONTROLLER_DEVICE)
	t.check(not ctrl_glyph.is_empty(), "controller glyph non-empty")
	var kb_prompt := router.device_prompt("jump", InputRouter.KEYBOARD_DEVICE, loc)
	t.check(kb_prompt.contains(loc.t("ui.action.jump")), "keyboard prompt includes action label")
	t.check(kb_prompt.contains(kb_glyph), "keyboard prompt includes glyph")
	var touch_prompt := router.device_prompt("jump", InputRouter.TOUCH_DEVICE, loc)
	t.eq(touch_prompt, loc.t("ui.touch.jump"))
	t.eq(router.device_prompt("primary", InputRouter.TOUCH_DEVICE, loc), loc.t("ui.touch.primary"))
	t.eq(router.device_prompt("skill_1", InputRouter.TOUCH_DEVICE, loc), loc.t("ui.touch.skill1"))
	t.eq(router.device_prompt("inventory", InputRouter.TOUCH_DEVICE, loc), loc.t("ui.action.inventory"))
	# Rebind through router changes glyph and conflicts reject.
	var conflict := router.rebind_keyboard("jump", router.bindings.effective_descriptors("move_right", "keyboard")[0])
	t.eq(conflict["ok"], false)
	t.eq(conflict["error"], "conflict")
	var prior_glyph := kb_glyph
	var used: Dictionary = {}
	for action: String in InputBindings.ACTIONS:
		for desc: Dictionary in router.bindings.effective_descriptors(action, "keyboard"):
			used[int(desc["code"])] = true
	var code := 89
	while used.has(code) and code > 1:
		code -= 1
	var ok_res := router.rebind_keyboard("jump", {"kind": "key", "code": code})
	t.eq(ok_res["ok"], true)
	t.eq(store.get_value("controls/keyboard_bindings")["jump"]["code"], code)
	t.ne(router.action_glyph("jump", InputRouter.KEYBOARD_DEVICE), prior_glyph)
	router.reset_bindings()
	t.eq(router.action_glyph("jump", InputRouter.KEYBOARD_DEVICE), prior_glyph)
	# Hotbar prev/next are cycle deltas, not fixed slots; direct selection wins.
	var prev_i := router.map_state({"hotbar_prev": true})
	t.eq(prev_i.hotbar_select, -1)
	t.eq(prev_i.hotbar_delta, -1)
	var next_i := router.map_state({"hotbar_next": true})
	t.eq(next_i.hotbar_select, -1)
	t.eq(next_i.hotbar_delta, 1)
	var direct_i := router.map_state({"hotbar_3": true, "hotbar_next": true})
	t.eq(direct_i.hotbar_select, 2)
	t.eq(direct_i.hotbar_delta, 0)
	var none_i := router.map_state({})
	t.eq(none_i.hotbar_select, -1)
	t.eq(none_i.hotbar_delta, 0)
	store.free()


# --- TouchLayout -------------------------------------------------------------

func test_touch_layout_sizes_handedness_and_custom(t) -> void:
	var sizes: Array[Vector2] = [Vector2(640, 360), Vector2(640, 400), Vector2(800, 360), Vector2(360, 640), Vector2(1280, 720)]
	for size: Vector2 in sizes:
		for handedness: String in ["left", "right"]:
			for btn_size: float in [0.9, 1.0, 1.2, 1.5]:
				var layout := TouchLayout.compute_layout(size, Rect2(), {
					"handedness": handedness, "button_size": btn_size, "button_alpha": 0.8,
				})
				t.check(TouchLayout.targets_ok(layout), "targets ok %s %s %.1f" % [str(size), handedness, btn_size])
				t.eq(TouchLayout.overlapping_pairs(layout).size(), 0,
					"no overlaps %s %s %.1f: %s" % [str(size), handedness, btn_size, str(TouchLayout.overlapping_pairs(layout))])
				t.almost(float(layout["alpha"]), 0.8, 0.0001)
				var rects: Dictionary = layout["rects"]
				t.eq(rects.size(), 11)
				if handedness == "left":
					t.check((rects["move_pad"] as Rect2).position.x < (rects["primary"] as Rect2).position.x, "left-handed pad on left side")
				else:
					t.check((rects["move_pad"] as Rect2).position.x > (rects["primary"] as Rect2).position.x, "right-handed pad on right side")
				if btn_size >= 1.5:
					t.check(float(layout["button_px"]) > 48.0, "button grows at 150%% on %s" % str(size))
				# Hit test returns the control containing a center point.
				t.eq(TouchLayout.hit_test(layout, (rects["jump"] as Rect2).get_center()), "jump")
				t.eq(TouchLayout.hit_test(layout, Vector2(-50, -50)), "")
	# Invalid options clamp to defaults.
	var fallback := TouchLayout.compute_layout(Vector2(640, 360), Rect2(), {
		"handedness": "diagonal", "button_size": 9.0, "button_alpha": 0.0, "custom_positions": "bad",
	})
	t.eq(fallback["handedness"], "left")
	t.almost(float(fallback["alpha"]), 0.2, 0.0001)
	t.check(TouchLayout.targets_ok(fallback), "clamped options still valid")
	# Custom position moves a control and is clamped into bounds.
	var custom := TouchLayout.compute_layout(Vector2(640, 360), Rect2(), {
		"custom_positions": {"jump": Vector2(0.5, 0.5), "dash": Vector2(-1.0, 2.0)},
	})
	var crects: Dictionary = custom["rects"]
	t.check((crects["jump"] as Rect2).get_center().distance_to(Vector2(320, 180)) < 0.01, "custom center applied")
	t.check(TouchLayout.targets_ok(custom), "clamped custom layout stays valid")
	t.eq(custom["clamped"], false, "rejected clamped custom candidate does not mark layout clamped")
	t.eq(custom["custom_rejected"], 1, "custom position rolled back when it collides")
	t.eq(TouchLayout.overlapping_pairs(custom).size(), 0, "rolled back custom layout has no overlaps")
	var accepted_clamp := TouchLayout.compute_layout(Vector2(640, 360), Rect2(), {
		"custom_positions": {"interact": Vector2(-1.0, 0.5)},
	})
	t.eq(accepted_clamp["custom_rejected"], 0)
	t.eq(accepted_clamp["clamped"], true, "accepted custom position clamped into bounds")
	var colliding := TouchLayout.compute_layout(Vector2(640, 360), Rect2(), {
		"custom_positions": {"jump": Vector2(0.1, 0.9), "primary": Vector2(0.5, 0.5), "secondary": Vector2(0.5, 0.5)},
	})
	t.check(TouchLayout.targets_ok(colliding), "colliding custom layout stays valid")
	t.eq(TouchLayout.overlapping_pairs(colliding).size(), 0, "custom collisions rolled back")
	t.eq(colliding["custom_rejected"], 2, "overlapping custom positions rejected")
	# Safe area mapping and layout clipping.
	var safe := TouchLayout.safe_area_to_viewport(Rect2i(40, 0, 1200, 720), Vector2i(1280, 720), Vector2(640, 360))
	t.almost(safe.position.x, 20.0, 0.01)
	t.almost(safe.size.x, 600.0, 0.01)
	var degenerate := TouchLayout.safe_area_to_viewport(Rect2i(0, 0, 0, 0), Vector2i(1280, 720), Vector2(640, 360))
	t.eq(degenerate, Rect2(0, 0, 640, 360))
	var tiny := TouchLayout.safe_area_to_viewport(Rect2i(0, 0, 10, 10), Vector2i(1280, 720), Vector2(640, 360))
	t.eq(tiny, Rect2(0, 0, 640, 360), "tiny safe area falls back to full viewport")
	var safe_rect := Rect2(20, 10, 600, 340)
	var clipped := TouchLayout.compute_layout(Vector2(640, 360), safe_rect)
	t.check(TouchLayout.targets_ok(clipped), "layout fits safe area")
	var bounds: Rect2 = clipped["bounds"]
	for name: String in TouchLayout.CONTROL_NAMES:
		var r: Rect2 = (clipped["rects"] as Dictionary)[name]
		t.check(r.position.x >= bounds.position.x - 0.01 and r.end.x <= bounds.end.x + 0.01
			and r.position.y >= bounds.position.y - 0.01 and r.end.y <= bounds.end.y + 0.01,
			"safe rect contains %s" % name)


# --- UiLayout ----------------------------------------------------------------

func test_ui_layout_viewport_safe_and_text(t) -> void:
	t.eq(UiLayout.logical_viewport(Vector2(1280, 720)), Vector2(640, 360))
	t.eq(UiLayout.logical_viewport(Vector2(1920, 1080)), Vector2(640, 360))
	t.eq(UiLayout.logical_viewport(Vector2(2400, 1080)), Vector2(800, 360))
	t.eq(UiLayout.logical_viewport(Vector2(1280, 800)), Vector2(640, 400))
	t.eq(UiLayout.logical_viewport(Vector2(0, 0)), Vector2(640, 360))
	t.eq(UiLayout.logical_viewport(Vector2(720, 1280)), Vector2(640, 1138))
	var safe := UiLayout.safe_rect_logical(Vector2(1280, 720), Vector2i(1280, 720), Rect2i(32, 0, 1216, 720))
	t.almost(safe.position.x, 16.0, 0.01)
	t.almost(safe.size.x, 608.0, 0.01)
	var tiny_safe := UiLayout.safe_rect_logical(Vector2(1280, 720), Vector2i(1280, 720), Rect2i(0, 0, 10, 10))
	t.eq(tiny_safe, Rect2(0, 0, 640, 360))
	t.almost(UiLayout.clamp_scale(0.3), 0.8, 0.0001)
	t.almost(UiLayout.clamp_scale(3.0), 1.5, 0.0001)
	t.eq(UiLayout.font_size(10.0, 0.8), 8)
	t.eq(UiLayout.font_size(10.0, 1.5), 15)
	t.check(UiLayout.estimate_text_width("hello", 10.0, "en") > 0.0, "EN width estimate positive")
	t.check(UiLayout.estimate_text_width("สวัสดี", 10.0, "th") > 0.0, "TH width estimate positive")
	var long_en := "The quick brown fox jumps over the lazy dog and keeps running far away."
	var lines := UiLayout.wrap_lines(long_en, 120.0, 10.0, "en")
	t.check(lines.size() > 1, "long English wraps")
	var wrap_text := " ".join(lines)
	t.eq(wrap_text, long_en, "wrap preserves content")
	var fit := UiLayout.text_fits("Short text", 120.0, 10.0, "en", 2)
	t.eq(fit["fits"], true)
	var no_fit := UiLayout.text_fits(long_en, 30.0, 20.0, "en", 1)
	t.eq(no_fit["fits"], false)
	var th_fit := UiLayout.text_fits("ภาษาไทย", 120.0, 10.0, "th", 2)
	t.eq(th_fit["fits"], true)
	# Screen panels stay within safe area.
	for safe_r: Rect2 in [Rect2(0, 0, 640, 360), Rect2(20, 12, 600, 336), Rect2(0, 0, 640, 400)]:
		var panel := UiLayout.screen_panel(Vector2(640, 360), safe_r, 0.9, 0.95)
		t.check(safe_r.encloses(panel) or (panel.position.x >= safe_r.position.x - 0.01 and panel.end.x <= safe_r.end.x + 0.01
			and panel.position.y >= safe_r.position.y - 0.01 and panel.end.y <= safe_r.end.y + 0.01),
			"panel inside safe rect %s: %s" % [str(safe_r), str(panel)])


func test_ui_layout_hud_no_overlaps_across_sizes(t) -> void:
	var cases: Array[Array] = [
		[Vector2(640, 360), Rect2()],
		[Vector2(640, 400), Rect2()],
		[Vector2(800, 360), Rect2()],
		[Vector2(640, 360), Rect2(16, 8, 608, 344)],
		[Vector2(640, 400), Rect2(20, 0, 600, 400)],
	]
	var scales: Array[float] = [0.8, 1.0, 1.25, 1.5]
	for combo: Array in cases:
		var viewport: Vector2 = combo[0]
		var safe: Rect2 = combo[1]
		var effective_safe := safe if safe.size.x >= 160.0 and safe.size.y >= 90.0 else Rect2(Vector2.ZERO, viewport)
		for scale: float in scales:
			var hud := UiLayout.hud_layout(viewport, safe, scale)
			var rects: Dictionary = hud["rects"]
			t.eq(rects.size(), 8)
			var overlaps := UiLayout.overlaps(rects)
			t.eq(overlaps.size(), 0, "HUD no overlaps %s safe=%s scale=%.2f: %s" % [str(viewport), str(safe), scale, str(overlaps)])
			t.check(UiLayout.inside_safe_area(rects, effective_safe), "HUD inside safe %s scale=%.2f" % [str(viewport), scale])
			for key: String in UiLayout.HUD_KEYS:
				t.check(rects.has(key), "HUD key %s" % key)
			# Touch controls must not cover HUD clusters.
			var touch := TouchLayout.compute_layout(viewport, safe)
			var touch_hud := UiLayout.hud_layout(viewport, safe, scale, touch)
			var touch_overlaps := UiLayout.touch_hud_overlaps(touch_hud, touch)
			t.eq(touch_overlaps.size(), 0,
				"touch/HUD no overlaps %s scale=%.2f: %s" % [str(viewport), scale, str(touch_overlaps)])
			t.check(UiLayout.inside_safe_area(touch_hud["rects"], effective_safe),
				"touch HUD inside safe %s scale=%.2f" % [str(viewport), scale])
	t.eq(UiLayout.touch_hud_overlaps({}, {}), [])
	# Explicit overlap helper catches an intersection.
	var pair := UiLayout.overlaps({"a": Rect2(0, 0, 10, 10), "b": Rect2(5, 5, 10, 10)})
	t.eq(pair.size(), 1)
	t.eq(UiLayout.overlaps({"a": Rect2(0, 0, 10, 10), "b": Rect2(10, 0, 10, 10)}).size(), 0, "touching edges allowed")
