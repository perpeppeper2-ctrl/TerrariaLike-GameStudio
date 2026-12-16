class_name CraftResult
extends RefCounted

var ok: bool = false
var error: String = ""
var recipe_id: StringName = &""
var outputs: Array[Dictionary] = []


func _init(p_ok: bool = false, p_error: String = "") -> void:
	ok = p_ok
	error = p_error
