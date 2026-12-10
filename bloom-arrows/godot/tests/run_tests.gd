extends SceneTree
## Usage: godot --headless --path godot -s tests/run_tests.gd   (run `godot --headless --import` once first)
## TEST_ONLY=popup_audit runs only test files whose name contains that text.

func _init() -> void:
	TestCase.tree = self
	var total := 0
	var failed_tests := 0
	var all_failures: Array[String] = []
	var dir := DirAccess.open("res://tests")
	var files: Array[String] = []
	var only := OS.get_environment("TEST_ONLY")
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd") and f != "test_case.gd" and (only == "" or f.contains(only)):
			files.append(f)
	files.sort()
	for f in files:
		var script: GDScript = load("res://tests/" + f)
		var inst: TestCase = script.new()
		for m in script.get_script_method_list():
			var method_name: String = m["name"]
			if not method_name.begins_with("test_"):
				continue
			total += 1
			inst.current = "%s::%s" % [f, method_name]
			var before := inst.failures.size()
			inst.call(method_name)
			inst.after_each()
			if inst.failures.size() > before:
				failed_tests += 1
		all_failures.append_array(inst.failures)
	for msg in all_failures:
		printerr("FAIL " + msg)
	print("tests: %d, failed: %d" % [total, failed_tests])
	quit(1 if failed_tests > 0 else 0)
