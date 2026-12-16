class_name CraftCheck
extends RefCounted

var ok: bool = false
var error: String = ""
var missing: Array[String] = []


func _init(p_ok: bool = false, p_error: String = "", p_missing: Array[String] = []) -> void:
	ok = p_ok
	error = p_error
	missing = p_missing
