class_name SaveResult
extends RefCounted

var ok: bool = false
var queued: bool = false
var slot: int = 0
var error: SaveError = null


func _init(p_ok: bool = false, p_error: SaveError = null, p_slot: int = 0) -> void:
	ok = p_ok
	error = p_error
	slot = p_slot


func code() -> String:
	return "" if error == null else error.code
