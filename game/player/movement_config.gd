class_name MovementConfig
extends Resource
## Single tuning resource for player movement (GDD §4.5). Pixels and seconds.

@export var move_speed: float = 110.0
@export var ground_accel: float = 1200.0
@export var ground_friction: float = 1500.0
@export var air_accel: float = 800.0
@export var air_friction: float = 200.0
@export var gravity: float = 950.0
@export var jump_velocity: float = 315.0
@export var jump_cut_velocity: float = 120.0
@export var max_fall_speed: float = 420.0
@export var coyote_time: float = 0.1
@export var jump_buffer_time: float = 0.1
@export var body_width: float = 12.0
@export var body_height: float = 28.0
@export var swim_speed: float = 90.0
@export var swim_gravity_scale: float = 0.2
@export var platform_drop_time: float = 0.2


func validate() -> String:
	if move_speed <= 0.0 or gravity <= 0.0 or jump_velocity <= 0.0:
		return "speeds and gravity must be > 0"
	if max_fall_speed <= 0.0 or body_width <= 0.0 or body_height <= 0.0:
		return "max fall speed and body size must be > 0"
	if coyote_time < 0.0 or jump_buffer_time < 0.0:
		return "timers must be >= 0"
	if jump_cut_velocity < 0.0:
		return "jump_cut_velocity must be >= 0"
	if swim_speed <= 0.0 or swim_gravity_scale < 0.0 or platform_drop_time <= 0.0:
		return "swim and platform tuning must be positive"
	return ""
