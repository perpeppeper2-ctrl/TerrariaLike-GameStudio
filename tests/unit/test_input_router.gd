extends RefCounted

const REQUIRED_ACTIONS: Array[String] = [
	"move_left", "move_right", "jump", "primary", "secondary", "interact",
	"dash", "skill_1", "skill_2", "inventory", "map", "pause",
	"hotbar_1", "hotbar_2", "hotbar_3", "hotbar_4", "hotbar_5",
	"hotbar_6", "hotbar_7", "hotbar_8", "hotbar_9", "hotbar_10",
]


func test_project_actions_exist(t) -> void:
	for action in REQUIRED_ACTIONS:
		t.check(InputMap.has_action(StringName(action)), "missing input action %s" % action)


func test_empty_snapshot(t) -> void:
	var router := InputRouter.new()
	var intent := router.map_state({})
	t.eq(intent.move_x, 0.0)
	t.eq(intent.jump_pressed, false)
	t.eq(intent.jump_held, false)
	t.eq(intent.primary_pressed, false)
	t.eq(intent.secondary_held, false)
	t.eq(intent.interact_pressed, false)
	t.eq(intent.dash_pressed, false)
	t.eq(intent.skill_1_pressed, false)
	t.eq(intent.skill_2_pressed, false)
	t.eq(intent.inventory_pressed, false)
	t.eq(intent.map_pressed, false)
	t.eq(intent.pause_pressed, false)
	t.eq(intent.hotbar_select, -1)
	t.eq(intent.aim_axis, Vector2.ZERO)
	t.eq(intent.aim_pointer, null)


func test_clamps_move_axis(t) -> void:
	var router := InputRouter.new()
	t.eq(router.map_state({"move_x": 2.5}).move_x, 1.0)
	t.eq(router.map_state({"move_x": -7.0}).move_x, -1.0)
	t.almost(router.map_state({"move_x": 0.4}).move_x, 0.4, 0.0001)


func test_maps_buttons_and_hotbar(t) -> void:
	var router := InputRouter.new()
	var intent := router.map_state({
		"jump": true, "jump_held": true,
		"primary": true, "primary_held": true,
		"secondary": true, "secondary_held": false,
		"interact": true, "dash": true,
		"skill_1": true, "skill_2": true,
		"inventory": true, "map": true, "pause": true,
		"hotbar_3": true, "hotbar_7": true,
	})
	t.eq(intent.jump_pressed, true)
	t.eq(intent.jump_held, true)
	t.eq(intent.primary_pressed, true)
	t.eq(intent.primary_held, true)
	t.eq(intent.secondary_pressed, true)
	t.eq(intent.secondary_held, false)
	t.eq(intent.interact_pressed, true)
	t.eq(intent.dash_pressed, true)
	t.eq(intent.skill_1_pressed, true)
	t.eq(intent.skill_2_pressed, true)
	t.eq(intent.inventory_pressed, true)
	t.eq(intent.map_pressed, true)
	t.eq(intent.pause_pressed, true)
	t.eq(intent.hotbar_select, 2, "first pressed hotbar action in slot order")
	t.eq(router.map_state({"hotbar_10": true}).hotbar_select, 9)


func test_live_poll_defaults(t) -> void:
	var router := InputRouter.new()
	var intent := router.poll()
	t.eq(intent.move_x, 0.0)
	t.eq(intent.jump_pressed, false)
	t.eq(intent.hotbar_select, -1)
