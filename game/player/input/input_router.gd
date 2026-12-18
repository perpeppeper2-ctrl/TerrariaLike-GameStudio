class_name InputRouter
extends RefCounted
## Converts device input to InputIntent. Gameplay reads only InputIntent (ADR-0005).
## Phase 6 adds controller/touch snapshots, pointer/stick/drag aiming, hold/toggle
## primary mode, rebinding delegation, and device-appropriate prompt labels.

const HOTBAR_ACTIONS: Array[String] = [
	"hotbar_1", "hotbar_2", "hotbar_3", "hotbar_4", "hotbar_5",
	"hotbar_6", "hotbar_7", "hotbar_8", "hotbar_9", "hotbar_10",
]
const KEYBOARD_DEVICE := "keyboard_mouse"
const CONTROLLER_DEVICE := "controller"
const TOUCH_DEVICE := "touch"
const AIM_MODES: Array[String] = ["cursor", "stick", "drag"]
const PRIMARY_MODES: Array[String] = ["hold", "toggle"]
const TOUCH_ACTION_MAP: Dictionary = {
	"jump": "jump", "primary": "primary", "secondary": "secondary",
	"interact": "interact", "dash": "dash", "skill_1": "skill_1", "skill_2": "skill_2",
	"bag": "inventory", "map": "map", "pause": "pause",
}
const TOUCH_STICK_DEADZONE := 0.15
const JOY_BUTTON_LABELS: Dictionary = {
	0: "A", 1: "B", 2: "X", 3: "Y", 4: "Back", 5: "Guide", 6: "Start",
	7: "LS", 8: "RS", 9: "LB", 10: "RB", 11: "D-Up", 12: "D-Down", 13: "D-Left", 14: "D-Right",
}
const MOUSE_LABELS: Dictionary = {
	1: "LMB", 2: "RMB", 3: "MMB", 4: "Wheel+", 5: "Wheel-",
}

var bindings: InputBindings = null
var primary_mode: String = "hold"
var aim_mode: String = "cursor"
var _toggle_active: bool = false
var _touch_primary_down: bool = false
var _touch_actions_down: Dictionary = {}


func configure(store: Node) -> void:
	if store != null:
		primary_mode = String(store.get_value("controls/primary_mode"))
		aim_mode = String(store.get_value("controls/aim_mode"))
	if not (primary_mode in PRIMARY_MODES):
		primary_mode = "hold"
	if not (aim_mode in AIM_MODES):
		aim_mode = "cursor"
	_toggle_active = false
	_touch_primary_down = false
	_touch_actions_down.clear()
	bindings = InputBindings.new()
	bindings.load_from_settings(store)


func set_modes(p_primary_mode: String, p_aim_mode: String) -> void:
	primary_mode = p_primary_mode if p_primary_mode in PRIMARY_MODES else "hold"
	aim_mode = p_aim_mode if p_aim_mode in AIM_MODES else "cursor"
	_toggle_active = false
	_touch_primary_down = false
	_touch_actions_down.clear()


func reset_toggle() -> void:
	_toggle_active = false
	_touch_primary_down = false
	_touch_actions_down.clear()


func is_toggle_active() -> bool:
	return _toggle_active


## Polls live engine input for this tick, merging touch contacts through the shared layout.
func poll(layout: Dictionary = {}, touches: Dictionary = {}) -> InputIntent:
	var move_y := 0.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move_y = 1.0
	for joy_id: int in Input.get_connected_joypads():
		var axis_y := Input.get_joy_axis(joy_id, JOY_AXIS_LEFT_Y)
		if absf(axis_y) > 0.5 and is_zero_approx(move_y):
			move_y = signf(axis_y)
	var state: Dictionary = {
		"move_x": Input.get_axis(&"move_left", &"move_right"),
		"move_y": move_y,
		"jump": Input.is_action_just_pressed(&"jump"),
		"jump_held": Input.is_action_pressed(&"jump"),
		"primary": Input.is_action_just_pressed(&"primary"),
		"primary_held": Input.is_action_pressed(&"primary"),
		"secondary": Input.is_action_just_pressed(&"secondary"),
		"secondary_held": Input.is_action_pressed(&"secondary"),
		"interact": Input.is_action_just_pressed(&"interact"),
		"dash": Input.is_action_just_pressed(&"dash"),
		"skill_1": Input.is_action_just_pressed(&"skill_1"),
		"skill_2": Input.is_action_just_pressed(&"skill_2"),
		"inventory": Input.is_action_just_pressed(&"inventory"),
		"map": Input.is_action_just_pressed(&"map"),
		"pause": Input.is_action_just_pressed(&"pause"),
		"hotbar_prev": Input.is_action_just_pressed(&"hotbar_prev"),
		"hotbar_next": Input.is_action_just_pressed(&"hotbar_next"),
	}
	for i in HOTBAR_ACTIONS.size():
		state[HOTBAR_ACTIONS[i]] = Input.is_action_just_pressed(StringName(HOTBAR_ACTIONS[i]))
	return map_device_state(state, layout, touches)


## Pure mapping from an action snapshot; shared by poll() and tests.
func map_state(state: Dictionary) -> InputIntent:
	var intent := InputIntent.new()
	intent.move_x = clampf(float(state.get("move_x", 0.0)), -1.0, 1.0)
	intent.move_y = clampf(float(state.get("move_y", 0.0)), -1.0, 1.0)
	intent.jump_pressed = bool(state.get("jump", false))
	intent.jump_held = bool(state.get("jump_held", false))
	intent.primary_pressed = bool(state.get("primary", false))
	intent.primary_held = bool(state.get("primary_held", false))
	intent.secondary_pressed = bool(state.get("secondary", false))
	intent.secondary_held = bool(state.get("secondary_held", false))
	intent.interact_pressed = bool(state.get("interact", false))
	intent.dash_pressed = bool(state.get("dash", false))
	intent.skill_1_pressed = bool(state.get("skill_1", false))
	intent.skill_2_pressed = bool(state.get("skill_2", false))
	intent.inventory_pressed = bool(state.get("inventory", false))
	intent.map_pressed = bool(state.get("map", false))
	intent.pause_pressed = bool(state.get("pause", false))
	intent.aim_pointer = state.get("aim_pointer", null)
	intent.aim_axis = state.get("aim_axis", Vector2.ZERO)
	intent.hotbar_select = _hotbar_from_state(state)
	intent.hotbar_delta = _hotbar_delta_from_state(state)
	return intent


## Stateful mapping applying hold/toggle primary mode and cursor/stick/drag aim mode.
func map_gameplay_state(state: Dictionary) -> InputIntent:
	var intent := map_state(state)
	var pressed := bool(state.get("primary", false))
	if primary_mode == "toggle":
		if pressed:
			_toggle_active = not _toggle_active
		intent.primary_pressed = pressed and _toggle_active
		intent.primary_held = _toggle_active
	else:
		_toggle_active = false
	var pointer: Variant = state.get("aim_pointer", null)
	var stick: Variant = state.get("aim_stick", null)
	var drag: Variant = state.get("aim_drag", null)
	match aim_mode:
		"stick":
			intent.aim_pointer = null
			intent.aim_axis = _clamp_axis(stick)
		"drag":
			intent.aim_pointer = null
			intent.aim_axis = _clamp_axis(drag)
		_:
			intent.aim_axis = Vector2.ZERO
			intent.aim_pointer = pointer if pointer != null else state.get("aim_pointer", null)
	return intent


static func _clamp_axis(raw: Variant) -> Vector2:
	if typeof(raw) != TYPE_VECTOR2:
		return Vector2.ZERO
	var v: Vector2 = raw
	if v.length() < TOUCH_STICK_DEADZONE:
		return Vector2.ZERO
	return v.limit_length(1.0)


func _hotbar_from_state(state: Dictionary) -> int:
	for i in HOTBAR_ACTIONS.size():
		if bool(state.get(HOTBAR_ACTIONS[i], false)):
			return i
	return -1


func _hotbar_delta_from_state(state: Dictionary) -> int:
	if _hotbar_from_state(state) >= 0:
		return 0
	var prev := bool(state.get("hotbar_prev", false))
	var next := bool(state.get("hotbar_next", false))
	if next and not prev:
		return 1
	if prev and not next:
		return -1
	return 0


## Converts active touch contacts through a TouchLayout result into an action snapshot.
## `touches`: {contact_id: Vector2 position}. Supports multi-touch pads + buttons.
func touch_to_state(layout: Dictionary, touches: Dictionary) -> Dictionary:
	var state: Dictionary = {}
	var rects: Dictionary = layout.get("rects", {})
	var move_x := 0.0
	var move_y := 0.0
	for id: Variant in touches:
		var pos: Vector2 = touches[id]
		var control := TouchLayout.hit_test(layout, pos)
		if control.is_empty():
			continue
		if control == "move_pad":
			var rect: Rect2 = rects["move_pad"]
			var center := rect.position + rect.size * 0.5
			var dx := clampf((pos.x - center.x) / (rect.size.x * 0.5), -1.0, 1.0)
			var dy := clampf((pos.y - center.y) / (rect.size.y * 0.5), -1.0, 1.0)
			if absf(dx) >= TOUCH_STICK_DEADZONE:
				move_x = dx
			if absf(dy) >= TOUCH_STICK_DEADZONE:
				move_y = dy
			continue
		var action: String = TOUCH_ACTION_MAP.get(control, "")
		if action.is_empty():
			continue
		state[action] = true
		if action == "primary":
			state["primary_held"] = true
		elif action == "jump":
			state["jump_held"] = true
	if not is_zero_approx(move_x):
		state["move_x"] = move_x
	if not is_zero_approx(move_y):
		state["move_y"] = move_y
	return state


## Merges an explicit device snapshot (keyboard/mouse or controller) with touch contacts.
func map_device_state(device_state: Dictionary, layout: Dictionary = {}, touches: Dictionary = {}) -> InputIntent:
	var merged: Dictionary = device_state.duplicate()
	if not layout.is_empty() and not touches.is_empty():
		var touch_state := touch_to_state(layout, touches)
		var touch_primary := bool(touch_state.get("primary", false))
		var primary_edge := touch_primary and not _touch_primary_down
		_touch_primary_down = touch_primary
		var active_actions: Dictionary = {}
		for key: Variant in touch_state:
			if key in ["move_x", "move_y"]:
				if not merged.has(key) or is_zero_approx(float(merged.get(key, 0.0))):
					merged[key] = touch_state[key]
			elif key == "primary":
				if primary_edge:
					merged["primary"] = true
			elif key == "primary_held":
				if bool(touch_state[key]) and primary_mode == "hold":
					merged["primary_held"] = true
			elif key == "jump_held":
				if bool(touch_state[key]):
					merged["jump_held"] = true
			elif bool(touch_state[key]):
				# Touch buttons are edge-triggered like physical presses; holding does not repeat.
				active_actions[key] = true
				if not _touch_actions_down.has(key):
					merged[key] = true
		_touch_actions_down = active_actions
	else:
		_touch_primary_down = false
		_touch_actions_down.clear()
	return map_gameplay_state(merged)


## Device-appropriate glyph for an action (e.g. "Space", "A", "RT").
func action_glyph(action: String, device: String) -> String:
	if device == TOUCH_DEVICE:
		return ""
	if device == CONTROLLER_DEVICE:
		if bindings != null:
			var label := bindings.binding_label(action, "controller")
			if not label.is_empty():
				return label
		return _default_glyph(action, true)
	return _default_glyph(action, false) if bindings == null else bindings.binding_label(action, "keyboard")


func _default_glyph(action: String, controller: bool) -> String:
	if not InputMap.has_action(StringName(action)):
		return ""
	for ev: InputEvent in InputMap.action_get_events(StringName(action)):
		if controller and ev is InputEventJoypadButton:
			return String(JOY_BUTTON_LABELS.get(int((ev as InputEventJoypadButton).button_index), "Btn"))
		if controller and ev is InputEventJoypadMotion:
			var motion := ev as InputEventJoypadMotion
			return "RT" if motion.axis == JOY_AXIS_TRIGGER_RIGHT else ("LT" if motion.axis == JOY_AXIS_TRIGGER_LEFT else "Stick")
		if not controller and ev is InputEventKey:
			var key := ev as InputEventKey
			var code := int(key.physical_keycode)
			if code == 0:
				code = int(key.keycode)
			return OS.get_keycode_string(code as Key)
		if not controller and ev is InputEventMouseButton:
			return String(MOUSE_LABELS.get(int((ev as InputEventMouseButton).button_index), "Mouse"))
	return ""


## Localized prompt "[glyph] Action" or touch label; falls back to action label when no glyph.
func device_prompt(action: String, device: String, loc: Variant) -> String:
	var action_label := ""
	if loc != null:
		action_label = String(loc.t("ui.action.%s" % action))
	if device == TOUCH_DEVICE:
		var touch_key: String = TOUCH_ACTION_MAP.get(action, action)
		if loc != null and action in ["jump", "primary", "secondary", "interact", "dash", "skill_1", "skill_2", "pause"]:
			var touch_label := String(loc.t("ui.touch.%s" % ("skill1" if action == "skill_1" else ("skill2" if action == "skill_2" else touch_key))))
			return touch_label
		return action_label
	var glyph := action_glyph(action, device)
	if glyph.is_empty():
		return action_label
	return "%s  %s" % [glyph, action_label]


func rebind_keyboard(action: String, binding: Variant) -> Dictionary:
	if bindings == null:
		return {"ok": false, "error": "unknown_action", "conflict_action": ""}
	return bindings.rebind_keyboard(action, binding)


func rebind_controller(action: String, binding: Variant) -> Dictionary:
	if bindings == null:
		return {"ok": false, "error": "unknown_action", "conflict_action": ""}
	return bindings.rebind_controller(action, binding)


func reset_bindings() -> void:
	if bindings != null:
		bindings.reset_all()
