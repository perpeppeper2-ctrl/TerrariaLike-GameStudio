class_name InteractionResult
extends RefCounted
## Outcome of a mining or placement request (Phase 3 subset).

var ok: bool = false
var error: String = ""
var tile_id: StringName = &""
var wall_id: StringName = &""
var drops: Dictionary = {}


func _init(p_ok: bool = false, p_error: String = "") -> void:
	ok = p_ok
	error = p_error
