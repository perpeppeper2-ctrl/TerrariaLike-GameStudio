class_name PlayerController
extends Node2D
## Scene node wrapper around PlayerMotor; reads InputIntent on physics ticks.

@export var config: MovementConfig
var motor: PlayerMotor
var world: WorldState
## When set, gameplay reads the session's settings-configured InputRouter intent
## (polled once per session tick) instead of polling a private router.
var session: GameSession = null
var router: InputRouter = null


func setup(p_world: WorldState, spawn_position: Vector2, p_config: MovementConfig) -> void:
	world = p_world
	config = p_config
	motor = PlayerMotor.new(p_config, spawn_position)
	_sync_transform()
	queue_redraw()


func _physics_process(delta: float) -> void:
	if motor == null or world == null:
		return
	var intent: InputIntent
	if session != null:
		motor.creative_flight = session.mode == "creative"
		if session.simulation_paused():
			return
		intent = session.input_intent
	else:
		if router == null:
			router = InputRouter.new()
		intent = router.poll()
	motor.step(delta, intent, world)
	_sync_transform()


func _sync_transform() -> void:
	position = motor.position


func _draw() -> void:
	if config == null:
		return
	# Phase 2 placeholder visual; replaced by animation art in Phase 6.
	draw_rect(Rect2(-config.body_width * 0.5, -config.body_height, config.body_width, config.body_height), Color(0.55, 0.85, 0.95, 1.0))
	draw_rect(Rect2(-config.body_width * 0.5, -config.body_height, config.body_width, 4.0), Color(0.95, 0.95, 0.95, 1.0))
