## Headless test runner. Exit code 0 when every test passes, 1 otherwise.
##
##   godot --headless --path . -s res://tests/run_tests.gd
##
## Each suite is a RefCounted script with `var t` (this runner) and methods named test_*.
## Tests may be coroutines (the UI smoke test waits for frames).
extends SceneTree

const SUITES := [
	"res://tests/test_sim_rules.gd",
	"res://tests/test_events.gd",
	"res://tests/test_determinism.gd",
	"res://tests/test_save_load.gd",
	"res://tests/test_autoplay.gd",
	# "res://tests/test_ui_smoke.gd",  (added with the UI)
]

var passed := 0
var failed := 0
var checks := 0
var _current_failures := PackedStringArray()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var started := Time.get_ticks_msec()
	print("Ronin: Startup Wars - test run (Godot %s)" % Engine.get_version_info()["string"])
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.get_slice("=", 1)
	for path: String in SUITES:
		if not only.is_empty() and not path.contains(only):
			continue
		var script: GDScript = load(path)
		if script == null:
			failed += 1
			print("FAIL  could not load ", path)
			continue
		print("\n== ", path.get_file())
		for method in script.get_script_method_list():
			var method_name := str(method["name"])
			if not method_name.begins_with("test_"):
				continue
			var suite: Object = script.new()
			suite.set("t", self)
			_current_failures = PackedStringArray()
			var t0 := Time.get_ticks_usec()
			await suite.call(method_name)
			var ms := (Time.get_ticks_usec() - t0) / 1000.0
			if _current_failures.is_empty():
				passed += 1
				print("  ok    %s  (%.1f ms)" % [method_name, ms])
			else:
				failed += 1
				print("  FAIL  %s" % method_name)
				for f in _current_failures:
					print("        - ", f)
			if suite is Node:
				(suite as Node).queue_free()
	var total_s := (Time.get_ticks_msec() - started) / 1000.0
	print("\n%d passed, %d failed, %d checks, %.1f s" % [passed, failed, checks, total_s])
	quit(1 if failed > 0 else 0)


# --- Assertions used by the suites ------------------------------------------------------------------

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		_current_failures.append(message)


func eq(actual: Variant, expected: Variant, message: String) -> void:
	checks += 1
	if actual != expected:
		_current_failures.append("%s (expected %s, got %s)" % [message, str(expected), str(actual)])


func near(actual: float, expected: float, tolerance: float, message: String) -> void:
	checks += 1
	if absf(actual - expected) > tolerance:
		_current_failures.append("%s (expected %.4f +/- %.4f, got %.4f)" % [message, expected, tolerance, actual])
