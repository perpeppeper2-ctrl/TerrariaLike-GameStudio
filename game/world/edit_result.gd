class_name EditResult
extends RefCounted
## Result of a WorldState edit request.

var ok: bool = false
var error: String = ""


func _init(p_ok: bool = false, p_error: String = "") -> void:
	ok = p_ok
	error = p_error
