class_name CameraFollow
extends Camera2D
## Follows a target node with built-in smoothing (ARCHITECTURE.md §6).

@export var target: Node2D
@export var follow_offset: Vector2 = Vector2(0.0, -36.0)
@export var smoothing_speed: float = 8.0


func _ready() -> void:
	position_smoothing_enabled = true
	position_smoothing_speed = smoothing_speed
	make_current()
	snap_to_target()


func _physics_process(_delta: float) -> void:
	follow_target()


func snap_to_target() -> void:
	global_position = _target_position()
	reset_smoothing()


func follow_target() -> void:
	if is_instance_valid(target):
		global_position = _target_position()


func _target_position() -> Vector2:
	if is_instance_valid(target):
		return target.global_position + follow_offset
	return global_position
