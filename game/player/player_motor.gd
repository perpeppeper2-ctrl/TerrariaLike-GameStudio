class_name PlayerMotor
extends RefCounted
## Pure side-view movement with axis-separated tile collision (GDD §4.5).
## position is the feet centre; the body box extends upward from it.

const TILE_PX := 16
const EPS := 0.0001

var config: MovementConfig
var position: Vector2 = Vector2.ZERO
var velocity: Vector2 = Vector2.ZERO
var on_floor: bool = false
var on_platform: bool = false
var swimming: bool = false
var creative_flight: bool = false
var drop_timer: float = 0.0
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0


func _init(p_config: MovementConfig, spawn_position: Vector2 = Vector2.ZERO) -> void:
	config = p_config
	position = spawn_position


func body_rect() -> Rect2:
	return Rect2(
		position.x - config.body_width * 0.5,
		position.y - config.body_height,
		config.body_width,
		config.body_height
	)


func step(delta: float, intent: InputIntent, world: WorldState) -> void:
	drop_timer = maxf(0.0, drop_timer - delta)
	var speed_target := intent.move_x * config.move_speed
	var accel := config.ground_accel if on_floor else config.air_accel
	if is_zero_approx(intent.move_x):
		accel = config.ground_friction if on_floor else config.air_friction
	velocity.x = move_toward(velocity.x, speed_target, accel * delta)

	if on_floor:
		coyote_timer = config.coyote_time
	else:
		coyote_timer = maxf(0.0, coyote_timer - delta)
	if intent.jump_pressed:
		jump_buffer_timer = config.jump_buffer_time
	else:
		jump_buffer_timer = maxf(0.0, jump_buffer_timer - delta)

	if creative_flight:
		swimming = false
		on_platform = false
		var flight_target := 0.0
		if intent.jump_held or intent.move_y < -0.1:
			flight_target = -config.move_speed
		elif intent.move_y > 0.1:
			flight_target = config.move_speed * 0.6
		velocity.y = move_toward(velocity.y, flight_target, config.air_accel * delta)
		on_floor = false
		drop_timer = 0.0
		_move_x(velocity.x * delta, world)
		_move_y(velocity.y * delta, world)
		return

	swimming = world.rect_has_liquid(body_rect(), ChunkData.LIQUID_WATER)

	if on_floor and on_platform and drop_timer <= 0.0 and intent.jump_pressed and intent.move_y > 0.5:
		drop_timer = config.platform_drop_time
		jump_buffer_timer = 0.0
		on_floor = false
		on_platform = false
		velocity.y = maxf(velocity.y, 1.0)
	elif jump_buffer_timer > 0.0 and coyote_timer > 0.0:
		velocity.y = -config.jump_velocity
		jump_buffer_timer = 0.0
		coyote_timer = 0.0
		on_floor = false

	if swimming:
		velocity.y = minf(
			velocity.y + config.gravity * config.swim_gravity_scale * delta,
			config.swim_speed
		)
		if intent.move_y < -0.1 or (intent.jump_held and not on_floor):
			velocity.y = move_toward(velocity.y, -config.swim_speed, config.swim_speed * 8.0 * delta)
		elif intent.move_y > 0.1:
			velocity.y = move_toward(velocity.y, config.swim_speed, config.swim_speed * 4.0 * delta)
	else:
		velocity.y = minf(velocity.y + config.gravity * delta, config.max_fall_speed)
		if not intent.jump_held and velocity.y < -config.jump_cut_velocity:
			velocity.y = -config.jump_cut_velocity

	_move_x(velocity.x * delta, world)
	on_floor = false
	on_platform = false
	var prev_y := position.y
	_move_y(velocity.y * delta, world)
	if not on_floor and velocity.y >= 0.0 and drop_timer <= 0.0:
		_try_land_platform(world, prev_y)
	if on_floor:
		coyote_timer = config.coyote_time


func _move_x(dx: float, world: WorldState) -> void:
	position.x += dx
	if not world.rect_collides(body_rect()):
		return
	var half_w := config.body_width * 0.5
	if dx > 0.0:
		var col := floori((position.x + half_w - EPS) / TILE_PX)
		position.x = float(col * TILE_PX) - half_w
	else:
		var col := floori((position.x - half_w) / TILE_PX)
		position.x = float((col + 1) * TILE_PX) + half_w
	velocity.x = 0.0


func _move_y(dy: float, world: WorldState) -> void:
	position.y += dy
	if not world.rect_collides(body_rect()):
		return
	if dy >= 0.0:
		var row := floori((position.y - EPS) / TILE_PX)
		position.y = float(row * TILE_PX)
		velocity.y = 0.0
		on_floor = true
	else:
		var row := floori((position.y - config.body_height) / TILE_PX)
		position.y = float((row + 1) * TILE_PX + config.body_height)
		velocity.y = 0.0


## One-way platform landing when falling: only blocks downward movement from above.
func _try_land_platform(world: WorldState, prev_y: float) -> void:
	var row := floori((position.y + EPS) / TILE_PX)
	var top := float(row * TILE_PX)
	if prev_y > top + 0.5 or position.y < top:
		return
	var half_w := config.body_width * 0.5
	var min_col := floori((position.x - half_w + EPS) / TILE_PX)
	var max_col := floori((position.x + half_w - EPS) / TILE_PX)
	for col in range(min_col, max_col + 1):
		if world.is_platform(Vector2i(col, row)):
			position.y = top
			velocity.y = 0.0
			on_floor = true
			on_platform = true
			return
