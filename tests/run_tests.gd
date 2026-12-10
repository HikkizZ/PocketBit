extends SceneTree
## Headless test runner: runs every test_* method of every tests/test_*.gd file.

const TEST_DIR := "res://tests"


## Counts engine and script errors, so a test that crashes halfway cannot pass.
class ErrorCounter extends Logger:
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String,
			_rationale: String, _editor_notify: bool, error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_WARNING:
			count += 1


func _initialize() -> void:
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	var total := 0
	var failed := 0
	for file in DirAccess.get_files_at(TEST_DIR):
		if not (file.begins_with("test_") and file.ends_with(".gd")):
			continue
		var script: GDScript = load(TEST_DIR.path_join(file))
		if script == null or not script.can_instantiate():
			failed += 1
			printerr("FAIL %s: does not compile" % file)
			continue
		for method in script.get_script_method_list():
			var test_name: String = method.name
			if not test_name.begins_with("test_"):
				continue
			total += 1
			var case: RefCounted = script.new()
			var errors_before := errors.count
			case.call(test_name)
			var problems: Array = case.get("failures").duplicate()
			if errors.count > errors_before:
				problems.append("script error (see log above)")
			if case.get("checks") == 0:
				problems.append("no assertions ran")
			if not problems.is_empty():
				failed += 1
				printerr("FAIL %s.%s: %s" % [file, test_name, "; ".join(problems)])
	OS.remove_logger(errors)
	print("%d tests, %d failed" % [total, failed])
	quit(1 if failed > 0 or total == 0 else 0)
