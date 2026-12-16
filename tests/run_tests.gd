extends SceneTree
## Engine-native headless test runner (ADR-0007, docs/TEST_PLAN.md §2).
## Run from the repo root:
##   godot --headless --path game --script <abs>/tests/run_tests.gd
## Optional user args after `--`: --dir=tests/unit  --filter=substring

var _checks := 0
var _assertion_failures := 0
var _failures: Array[String] = []
var _current := ""
var _test_failed := false
var _tests_passed := 0
var _tests_failed := 0
var _files_run := 0


func _initialize() -> void:
	var repo_root := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	var test_dir := "tests/unit"
	var filter := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--dir="):
			test_dir = arg.trim_prefix("--dir=")
		elif arg.begins_with("--filter="):
			filter = arg.trim_prefix("--filter=")
	var abs_dir := repo_root.path_join(test_dir)
	var files: Array[String] = []
	var dir := DirAccess.open(abs_dir)
	if dir == null:
		printerr("Cannot open test directory: %s" % abs_dir)
		quit(1)
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while not entry.is_empty():
		if not dir.current_is_dir() and entry.begins_with("test_") and entry.ends_with(".gd"):
			if filter.is_empty() or entry.contains(filter):
				files.append(abs_dir.path_join(entry))
		entry = dir.get_next()
	dir.list_dir_end()
	files.sort()

	for path in files:
		_run_file(path)

	print("")
	print("Tests: %d passed, %d failed | Assertions: %d (%d failed) | Files: %d"
		% [_tests_passed, _tests_failed, _checks, _assertion_failures, _files_run])
	for failure in _failures:
		printerr("FAIL " + failure)
	if _files_run == 0:
		printerr("No test files found in " + abs_dir)
		quit(1)
		return
	quit(1 if _failures.size() > 0 else 0)


func _run_file(path: String) -> void:
	_files_run += 1
	var source := FileAccess.get_file_as_string(path)
	if source.is_empty():
		_failures.append("%s: empty or unreadable test file" % path)
		_tests_failed += 1
		return
	var script := GDScript.new()
	script.source_code = source
	var reload_err := script.reload()
	if reload_err != OK:
		_failures.append("%s: failed to compile" % path)
		_tests_failed += 1
		return
	var instance: Variant = script.new()
	if instance == null:
		_failures.append("%s: failed to instantiate" % path)
		_tests_failed += 1
		return
	var methods: Array[String] = []
	for info: Dictionary in script.get_script_method_list():
		var method_name: String = info["name"]
		if method_name.begins_with("test_"):
			methods.append(method_name)
	methods.sort()
	if methods.is_empty():
		_failures.append("%s: no test_* methods" % path.get_file())
		_tests_failed += 1
		return
	for method_name in methods:
		_current = "%s::%s" % [path.get_file(), method_name]
		_test_failed = false
		# shortcut: GDScript runtime errors are not catchable here; tests must assert state.
		instance.call(method_name, self)
		if _test_failed:
			_tests_failed += 1
		else:
			_tests_passed += 1


func check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_test_failed = true
		_assertion_failures += 1
		_failures.append("%s: %s" % [_current, message])


func eq(actual: Variant, expected: Variant, message: String = "") -> void:
	check(actual == expected, "%s (expected %s, got %s)" % [message, str(expected), str(actual)])


func ne(actual: Variant, unexpected: Variant, message: String = "") -> void:
	check(actual != unexpected, "%s (did not expect %s)" % [message, str(unexpected)])


func almost(actual: float, expected: float, eps: float, message: String = "") -> void:
	check(
		absf(actual - expected) <= eps,
		"%s (expected %s +/- %s, got %s)" % [message, str(expected), str(eps), str(actual)]
	)
