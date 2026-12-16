class_name InputRouter
extends RefCounted
## Converts device input to InputIntent. Gameplay reads only InputIntent (ADR-0005).
## Phase 2 scope: keyboard/mouse actions from project.godot; controller/touch and
## rebinding are added in Phase 6.

const HOTBAR_ACTIONS: Array[String] = [
	"hotbar_1", "hotbar_2", "hotbar_3", "hotbar_4", "hotbar_5",
	"hotbar_6", "hotbar_7", "hotbar_8", "hotbar_9", "hotbar_10",
]


## Polls live engine input for this physics tick.
func poll() -> InputIntent:
	var state: Dictionary = {
		"move_x": Input.get_axis(&"move_left", &"move_right"),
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
	}
	for i in HOTBAR_ACTIONS.size():
		state[HOTBAR_ACTIONS[i]] = Input.is_action_just_pressed(StringName(HOTBAR_ACTIONS[i]))
	return map_state(state)


## Pure mapping from an action snapshot; shared by poll() and tests.
func map_state(state: Dictionary) -> InputIntent:
	var intent := InputIntent.new()
	intent.move_x = clampf(float(state.get("move_x", 0.0)), -1.0, 1.0)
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
	intent.hotbar_select = -1
	for i in HOTBAR_ACTIONS.size():
		if bool(state.get(HOTBAR_ACTIONS[i], false)):
			intent.hotbar_select = i
			break
	return intent
