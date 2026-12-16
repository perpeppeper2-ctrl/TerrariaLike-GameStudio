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

	if jump_buffer_timer > 0.0 and coyote_timer > 0.0:
		velocity.y = -config.jump_velocity
		jump_buffer_timer = 0.0
		coyote_timer = 0.0
		on_floor = false

	velocity.y = minf(velocity.y + config.gravity * delta, config.max_fall_speed)
	if not intent.jump_held and velocity.y < -config.jump_cut_velocity:
		velocity.y = -config.jump_cut_velocity

	_move_x(velocity.x * delta, world)
	on_floor = false
	_move_y(velocity.y * delta, world)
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
