extends SceneTree
# Builds a runnable PCK without the Godot editor (editor mode crashes on this device).
# Run: godot --headless --path game --script ../tools/pack_pck.gd
# Output defaults to dist/pck/TerrariaLikeGameStudio.pck; override with PCK_OUT.

func walk(dir: String, out_list: Array[String]) -> void:
	var da := DirAccess.open(dir)
	if da == null:
		return
	da.include_hidden = true
	da.list_dir_begin()
	var n := da.get_next()
	while n != "":
		if n != "." and n != "..":
			var abs := dir.path_join(n)
			if da.current_is_dir():
				if not (n == "editor" and dir.ends_with(".godot")):
					walk(abs, out_list)
			else:
				out_list.append(abs)
		n = da.get_next()
	da.list_dir_end()

var cache_entries: Array[String] = []

func scan_classes(dir: String, game_root: String) -> void:
	var da := DirAccess.open(dir)
	if da == null:
		return
	da.include_hidden = true
	da.list_dir_begin()
	var n := da.get_next()
	while n != "":
		if n != "." and n != "..":
			var abs := dir.path_join(n)
			if da.current_is_dir():
				if n != ".godot":
					scan_classes(abs, game_root)
			elif n.ends_with(".gd"):
				var text := FileAccess.get_file_as_string(abs)
				var re_class := RegEx.create_from_string("(?m)^class_name\\s+(\\w+)")
				var mc := re_class.search(text)
				if mc != null:
					var base := "RefCounted"
					var re_ext := RegEx.create_from_string("(?m)^extends\\s+(\\w+)")
					var me := re_ext.search(text)
					if me != null:
						base = me.get_string(1)
					var rel := abs.trim_prefix(game_root)
					cache_entries.append("{\n\"base\": &\"%s\",\n\"class\": &\"%s\",\n\"icon\": \"\",\n\"is_abstract\": false,\n\"is_tool\": false,\n\"language\": &\"GDScript\",\n\"path\": \"res://%s\"\n}" % [base, mc.get_string(1), rel])
		n = da.get_next()
	da.list_dir_end()

func ensure_class_cache(game_root: String) -> void:
	scan_classes(game_root, game_root)
	cache_entries.sort()
	var dir := game_root.path_join(".godot")
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir.path_join("global_script_class_cache.cfg"), FileAccess.WRITE)
	if f == null:
		printerr("cannot write class cache")
		return
	f.store_string("list=[" + ",\n".join(cache_entries) + "]\n")
	f.close()

func _init() -> void:
	var game_root := ProjectSettings.globalize_path("res://")
	ensure_class_cache(game_root)
	var out := OS.get_environment("PCK_OUT")
	if out.is_empty():
		out = game_root.path_join("../dist/pck/TerrariaLikeGameStudio.pck").simplify_path()
	var pb := out.get_base_dir().path_join("project.binary")
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	var err := ProjectSettings.save_custom(pb)
	if err != OK:
		printerr("save_custom failed: ", err)
		quit(1)
		return
	var files: Array[String] = []
	walk(game_root, files)
	var p := PCKPacker.new()
	var e := p.pck_start(out, 32)
	if e != OK:
		printerr("pck_start failed: ", e)
		quit(1)
		return
	var count := 0
	for abs in files:
		var rel := abs.trim_prefix(game_root)
		if rel == "project.binary" or rel.ends_with(".gdignore"):
			continue
		var ae := p.add_file("res://" + rel, abs)
		if ae != OK:
			printerr("add failed ", rel, " ", ae)
			quit(1)
			return
		count += 1
	var pe := p.add_file("res://project.binary", pb)
	if pe != OK:
		printerr("add project.binary failed: ", pe)
		quit(1)
		return
	p.flush()
	DirAccess.remove_absolute(pb)
	print("PACKED ", out, " files=", count + 1, " bytes=", FileAccess.get_file_as_bytes(out).size())
	quit()
