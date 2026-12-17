extends SceneTree
## Headless test runner:
##   godot --headless --path game --script res://tests/run_tests.gd
## Exits with code 1 if any check fails or any script error is raised while a
## test runs (a GDScript runtime error does not stop the caller, so the runner
## listens to the engine log for them).


class ErrorCatcher extends Logger:
	var errors: Array[String] = []
	var mutex := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		mutex.lock()
		errors.append("%s:%d %s" % [file.get_file(), line, rationale if not rationale.is_empty() else code])
		mutex.unlock()

	func take() -> Array[String]:
		mutex.lock()
		var out := errors.duplicate()
		errors.clear()
		mutex.unlock()
		return out


func _initialize() -> void:
	var catcher := ErrorCatcher.new()
	OS.add_logger(catcher)
	var db := RulesDB.load_default()
	var files: Array[String] = []
	for f in DirAccess.get_files_at("res://tests"):
		if f.begins_with("test_") and f.ends_with(".gd") and f != "test_case.gd":
			files.append(f)
	files.sort()
	var total_checks := 0
	var total_tests := 0
	var failures: Array[String] = []
	for e in catcher.take():
		failures.append("startup: script error: %s" % e)
	for f in files:
		var script: GDScript = load("res://tests/" + f)
		var suite: TestCase = script.new() if script != null and script.can_instantiate() else null
		for e in catcher.take():
			failures.append("%s: script error while loading: %s" % [f.get_basename(), e])
		if suite == null:
			failures.append("%s: could not load the test script" % f.get_basename())
			continue
		suite.db = db
		var names: Array[String] = []
		for m in suite.get_method_list():
			var n := String(m["name"])
			if n.begins_with("test_") and not names.has(n):
				names.append(n)
		names.sort()
		var script_errors := 0
		for n in names:
			suite.current_test = "%s::%s" % [f.get_basename(), n]
			suite.call(n)
			total_tests += 1
			for e in catcher.take():
				suite.failures.append("%s: script error: %s" % [suite.current_test, e])
				script_errors += 1
		total_checks += suite.checks
		failures.append_array(suite.failures)
		print("%-22s %3d tests  %4d checks  %d failed" % [f.get_basename(), names.size(), suite.checks, suite.failures.size()])
	print("")
	for line in failures:
		print("FAIL  " + line)
	print("%d tests, %d checks, %d failures" % [total_tests, total_checks, failures.size()])
	OS.remove_logger(catcher)
	quit(1 if not failures.is_empty() else 0)
