class_name LoadResult
extends RefCounted

var ok: bool = false
var error: SaveError = null
var snapshot: Dictionary = {}
var recovery_available: bool = false
var recovery_candidates: Array[int] = []


func _init(p_ok: bool = false, p_error: SaveError = null) -> void:
	ok = p_ok
	error = p_error


func code() -> String:
	return "" if error == null else error.code
