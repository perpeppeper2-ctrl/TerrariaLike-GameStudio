class_name SaveError
extends RefCounted
## Structured save/load error (docs/SAVE_FORMAT.md §10).

var code: String = ""
var message: String = ""
var path: String = ""


func _init(p_code: String = "", p_message: String = "", p_path: String = "") -> void:
	code = p_code
	message = p_message
	path = p_path


func _to_string() -> String:
	return "%s: %s" % [code, message]
