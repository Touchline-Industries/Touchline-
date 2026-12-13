extends SceneTree
## Minimal headless test runner, no add-ons needed.
## Run: godot --headless --script res://tests/run_tests.gd
## Loads every res://tests/test_*.gd, calls each test_* method and exits 1 on any failure.

var failures := 0
var warnings := 0
var current := ""

func _init() -> void:
	var files := Array(DirAccess.get_files_at("res://tests")).filter(func(f): return f.begins_with("test_") and f.ends_with(".gd"))
	files.sort()
	var count := 0
	for file in files:
		var script = load("res://tests/" + file)
		if script == null or not script.can_instantiate():
			failures += 1
			printerr("FAIL  %s does not compile" % file)
			continue
		var suite = script.new()
		suite.set("runner", self)
		for m in suite.get_method_list():
			if not str(m.name).begins_with("test_"):
				continue
			current = "%s::%s" % [file, m.name]
			var before := failures
			suite.call(m.name)
			count += 1
			print(("PASS  " if failures == before else "FAIL  ") + current)
	print("\n%d tests, %d failed checks, %d warnings" % [count, failures, warnings])
	quit(1 if failures else 0)

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("  check failed in %s: %s" % [current, message])

## For known problems tracked in an issue: printed, but does not fail the run.
func warn(ok: bool, message: String) -> void:
	if not ok:
		warnings += 1
		print("  WARNING in %s: %s" % [current, message])
