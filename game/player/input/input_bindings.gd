class_name InputBindings
extends RefCounted
## Input bindings: captures project.godot defaults, applies rebinds to InputMap,
## rejects duplicate bindings, resets to defaults and persists through SettingsStore.

signal bindings_changed

const ACTIONS: Array[String] = [
	"move_left", "move_right", "jump", "primary", "secondary", "interact",
	"dash", "skill_1", "skill_2", "inventory", "map", "pause",
	"hotbar_1", "hotbar_2", "hotbar_3", "hotbar_4", "hotbar_5",
	"hotbar_6", "hotbar_7", "hotbar_8", "hotbar_9", "hotbar_10",
	"hotbar_prev", "hotbar_next",
]
## Actions that support keyboard/mouse and controller rebinding (all 24 input actions).
const REBINDABLE_KEYBOARD := [
	"move_left", "move_right", "jump", "primary", "secondary", "interact",
	"dash", "skill_1", "skill_2", "inventory", "map", "pause",
	"hotbar_1", "hotbar_2", "hotbar_3", "hotbar_4", "hotbar_5",
	"hotbar_6", "hotbar_7", "hotbar_8", "hotbar_9", "hotbar_10",
	"hotbar_prev", "hotbar_next",
]
const MAX_KEY_CODE := 0x7FFFFFFF
const MAX_JOY_BUTTON := 41
const MOUSE_BUTTON_NAMES: Dictionary = {
	1: "Left Mouse", 2: "Right Mouse", 3: "Middle Mouse", 4: "Wheel Up", 5: "Wheel Down",
}
const JOY_BUTTON_NAMES: Dictionary = {
	0: "A", 1: "B", 2: "X", 3: "Y", 4: "Back", 5: "Guide", 6: "Start",
	7: "Left Stick", 8: "Right Stick", 9: "LB", 10: "RB",
	11: "D-pad Up", 12: "D-pad Down", 13: "D-pad Left", 14: "D-pad Right",
}

static var _class_baseline_kb: Dictionary = {}
static var _class_baseline_joy: Dictionary = {}
static var _class_baseline_captured: bool = false

var _baseline_kb: Dictionary = {}   # action -> Array[Dictionary]
var _baseline_joy: Dictionary = {}  # action -> Array[Dictionary]
var _kb_overrides: Dictionary = {}  # action -> {"kind": "key"|"mouse", "code": int}
var _joy_overrides: Dictionary = {} # action -> int button index
var settings_store: Node = null


func _init() -> void:
	_capture_physical_baseline()
	apply()


## Defaults captured from project.godot's InputMap once per process so later
## instances never mistake an applied override for the default binding set.
func _capture_physical_baseline() -> void:
	if not _class_baseline_captured:
		for action: String in ACTIONS:
			var kb: Array = []
			var joy: Array = []
			if InputMap.has_action(StringName(action)):
				for ev: InputEvent in InputMap.action_get_events(StringName(action)):
					var kb_desc := _kb_descriptor_from_event(ev)
					if not kb_desc.is_empty():
						kb.append(kb_desc)
						continue
					var joy_desc := _joy_descriptor_from_event(ev)
					if not joy_desc.is_empty():
						joy.append(joy_desc)
			_class_baseline_kb[action] = kb
			_class_baseline_joy[action] = joy
		_class_baseline_captured = true
	_baseline_kb = _class_baseline_kb.duplicate(true)
	_baseline_joy = _class_baseline_joy.duplicate(true)
	apply()


static func _kb_descriptor_from_event(ev: InputEvent) -> Dictionary:
	if ev is InputEventKey:
		var key := ev as InputEventKey
		var code := int(key.physical_keycode)
		if code == 0:
			code = int(key.keycode)
		return {"kind": "key", "code": code}
	if ev is InputEventMouseButton:
		return {"kind": "mouse", "code": int((ev as InputEventMouseButton).button_index)}
	return {}


static func _joy_descriptor_from_event(ev: InputEvent) -> Dictionary:
	if ev is InputEventJoypadButton:
		return {"kind": "button", "index": int((ev as InputEventJoypadButton).button_index)}
	if ev is InputEventJoypadMotion:
		var motion := ev as InputEventJoypadMotion
		return {"kind": "axis", "axis": int(motion.axis), "value": float(motion.axis_value)}
	return {}


## Shared persisted/rebind validation (also used by SettingsStore sanitization).
static func is_valid_keyboard_binding(action: String, binding: Variant) -> bool:
	if not (action in REBINDABLE_KEYBOARD) or typeof(binding) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = binding
	if typeof(d.get("kind")) != TYPE_STRING or typeof(d.get("code")) != TYPE_INT:
		return false
	var kind := String(d["kind"])
	var code := int(d["code"])
	if kind == "key":
		return code > 0 and code <= MAX_KEY_CODE
	if kind == "mouse":
		return code >= 1 and code <= 5
	return false


static func is_valid_controller_binding(action: String, binding: Variant) -> bool:
	return (action in REBINDABLE_KEYBOARD) and typeof(binding) == TYPE_INT \
		and int(binding) >= 0 and int(binding) <= MAX_JOY_BUTTON


static func event_from_descriptor(desc: Dictionary) -> InputEvent:
	var kind := String(desc.get("kind", ""))
	if kind == "key":
		var ev := InputEventKey.new()
		ev.physical_keycode = int(desc["code"]) as Key
		return ev
	if kind == "mouse":
		var ev := InputEventMouseButton.new()
		ev.button_index = int(desc["code"]) as MouseButton
		return ev
	if kind == "button":
		var ev := InputEventJoypadButton.new()
		ev.button_index = int(desc["index"]) as JoyButton
		return ev
	if kind == "axis":
		var ev := InputEventJoypadMotion.new()
		ev.axis = int(desc["axis"]) as JoyAxis
		ev.axis_value = float(desc.get("value", 1.0))
		return ev
	return null


## Loads persisted overrides from SettingsStore and applies them.
func load_from_settings(store: Node) -> void:
	settings_store = store
	if store == null:
		return
	var kb_raw: Variant = store.get_value("controls/keyboard_bindings")
	var joy_raw: Variant = store.get_value("controls/controller_bindings")
	_kb_overrides = (kb_raw as Dictionary).duplicate(true) if typeof(kb_raw) == TYPE_DICTIONARY else {}
	_joy_overrides = (joy_raw as Dictionary).duplicate(true) if typeof(joy_raw) == TYPE_DICTIONARY else {}
	apply()
	bindings_changed.emit()


func apply() -> void:
	for action: String in ACTIONS:
		if not InputMap.has_action(StringName(action)):
			continue
		var events: Array[InputEvent] = []
		if _kb_overrides.has(action):
			var ev := event_from_descriptor(_kb_overrides[action])
			if ev != null:
				events.append(ev)
		else:
			for desc: Dictionary in _baseline_kb.get(action, []):
				events.append(event_from_descriptor(desc))
		if _joy_overrides.has(action):
			var ev := event_from_descriptor({"kind": "button", "index": int(_joy_overrides[action])})
			if ev != null:
				events.append(ev)
		else:
			for desc: Dictionary in _baseline_joy.get(action, []):
				events.append(event_from_descriptor(desc))
		InputMap.action_erase_events(StringName(action))
		for ev: InputEvent in events:
			if ev != null:
				InputMap.action_add_event(StringName(action), ev)


func effective_descriptors(action: String, group: String = "keyboard") -> Array:
	var out: Array = []
	if group == "keyboard":
		if _kb_overrides.has(action):
			out.append((_kb_overrides[action] as Dictionary).duplicate())
		else:
			for desc: Dictionary in _baseline_kb.get(action, []):
				out.append(desc.duplicate())
	else:
		if _joy_overrides.has(action):
			out.append({"kind": "button", "index": int(_joy_overrides[action])})
		else:
			for desc: Dictionary in _baseline_joy.get(action, []):
				out.append(desc.duplicate())
	return out


func _find_conflict(action: String, desc: Dictionary, group: String) -> String:
	for other: String in ACTIONS:
		if other == action:
			continue
		for existing: Dictionary in effective_descriptors(other, group):
			if existing == desc:
				return other
	return ""


## Rebinds keyboard/mouse for an action. Accepts InputEventKey/MouseButton or descriptor dict.
## Returns {"ok": bool, "error": ""|"unknown_action"|"invalid_binding"|"conflict", "conflict_action": String}.
func rebind_keyboard(action: String, binding: Variant) -> Dictionary:
	if not (action in REBINDABLE_KEYBOARD):
		return {"ok": false, "error": "unknown_action", "conflict_action": ""}
	var candidate: Variant = binding
	if binding is InputEvent:
		candidate = _kb_descriptor_from_event(binding)
	if not is_valid_keyboard_binding(action, candidate):
		return {"ok": false, "error": "invalid_binding", "conflict_action": ""}
	var desc := {"kind": String((candidate as Dictionary)["kind"]), "code": int((candidate as Dictionary)["code"])}
	var conflict := _find_conflict(action, desc, "keyboard")
	if not conflict.is_empty():
		return {"ok": false, "error": "conflict", "conflict_action": conflict}
	_kb_overrides[action] = desc
	apply()
	_persist()
	bindings_changed.emit()
	return {"ok": true, "error": "", "conflict_action": ""}


## Rebinds controller button for an action. Accepts int button index or InputEventJoypadButton.
func rebind_controller(action: String, binding: Variant) -> Dictionary:
	if not (action in REBINDABLE_KEYBOARD):
		return {"ok": false, "error": "unknown_action", "conflict_action": ""}
	var index := -1
	if typeof(binding) == TYPE_INT:
		index = int(binding)
	elif binding is InputEventJoypadButton:
		index = int((binding as InputEventJoypadButton).button_index)
	elif typeof(binding) == TYPE_DICTIONARY:
		var d: Dictionary = binding
		if String(d.get("kind", "")) == "button" and typeof(d.get("index")) == TYPE_INT:
			index = int(d["index"])
	if not is_valid_controller_binding(action, index):
		return {"ok": false, "error": "invalid_binding", "conflict_action": ""}
	var desc := {"kind": "button", "index": index}
	var conflict := _find_conflict(action, desc, "controller")
	if not conflict.is_empty():
		return {"ok": false, "error": "conflict", "conflict_action": conflict}
	_joy_overrides[action] = index
	apply()
	_persist()
	bindings_changed.emit()
	return {"ok": true, "error": "", "conflict_action": ""}


func reset_all() -> void:
	_kb_overrides.clear()
	_joy_overrides.clear()
	apply()
	_persist()
	bindings_changed.emit()


func _persist() -> void:
	if settings_store == null:
		return
	settings_store.set_value("controls/keyboard_bindings", _kb_overrides.duplicate(true))
	settings_store.set_value("controls/controller_bindings", _joy_overrides.duplicate(true))


func binding_label(action: String, group: String = "keyboard") -> String:
	var parts: Array[String] = []
	for desc: Dictionary in effective_descriptors(action, group):
		var kind := String(desc.get("kind", ""))
		if kind == "key":
			var s := OS.get_keycode_string(int(desc["code"]) as Key)
			parts.append(s if not s.is_empty() else "Key %d" % int(desc["code"]))
		elif kind == "mouse":
			parts.append(String(MOUSE_BUTTON_NAMES.get(int(desc["code"]), "Mouse %d" % int(desc["code"]))))
		elif kind == "button":
			parts.append(String(JOY_BUTTON_NAMES.get(int(desc["index"]), "Button %d" % int(desc["index"]))))
		elif kind == "axis":
			var axis := int(desc.get("axis", 0))
			var axis_names := ["Stick X", "Stick Y", "Right Stick X", "Right Stick Y", "Left Trigger", "Right Trigger"]
			parts.append(String(axis_names[axis]) if axis >= 0 and axis < axis_names.size() else "Axis %d" % axis)
	return " / ".join(parts)
