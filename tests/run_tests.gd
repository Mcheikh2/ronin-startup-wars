## Headless test runner. Exit code 0 when every test passes, 1 otherwise.
##
##   godot --headless --path . -s res://tests/run_tests.gd [-- --only=<parts of suite file names, comma separated>]
##
## Each suite is a RefCounted script with `var t` (this runner) and methods named test_*.
## Tests may be coroutines (the UI smoke test waits for frames).
##
## Every error or warning the engine reports while a test runs (push_error, push_warning, a failed
## engine check, a script runtime error) fails that test: a Logger catches them. Anything reported
## outside a test fails the run too. A test that has not finished after WATCHDOG_SECONDS stops the
## run with exit code 1.
extends SceneTree

const SUITES := [
	"res://tests/test_sim_rules.gd",
	"res://tests/test_events.gd",
	"res://tests/test_determinism.gd",
	"res://tests/test_save_load.gd",
	"res://tests/test_autoplay.gd",
	"res://tests/test_ui_smoke.gd",
]
const WATCHDOG_SECONDS := 240.0


## Collects what the engine reports through its error macros, push_error and push_warning.
class ErrorCatcher extends Logger:
	const KINDS := ["ERROR", "WARNING", "SCRIPT ERROR", "SHADER ERROR"]
	var _entries := PackedStringArray()
	var _lock := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		var kind: String = KINDS[error_type] if error_type >= 0 and error_type < KINDS.size() else "ERROR"
		var text := rationale if not rationale.is_empty() else code
		_lock.lock()
		_entries.append("%s: %s (%s:%d, %s)" % [kind, text, file.get_file(), line, function])
		_lock.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

	func take() -> PackedStringArray:
		_lock.lock()
		var out := _entries
		_entries = PackedStringArray()
		_lock.unlock()
		return out


var passed := 0
var failed := 0
var checks := 0
var _current_failures := PackedStringArray()
var _catcher := ErrorCatcher.new()
var _running := ""
var _serial := 0


func _initialize() -> void:
	OS.add_logger(_catcher)
	_run.call_deferred()


func _run() -> void:
	var started := Time.get_ticks_msec()
	print("Ronin: Startup Wars - test run (Godot %s)" % Engine.get_version_info()["string"])
	var only := PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.get_slice("=", 1).split(",", false)
	for path: String in SUITES:
		if not only.is_empty() and not _matches(path, only):
			continue
		var script: GDScript = load(path)
		if script == null or not script.can_instantiate():
			failed += 1
			print("FAIL  could not load ", path)
			continue
		print("\n== ", path.get_file())
		_report_stray("while loading " + path.get_file())
		for method in script.get_script_method_list():
			var method_name := str(method["name"])
			if not method_name.begins_with("test_"):
				continue
			var suite: Object = script.new()
			suite.set("t", self)
			_current_failures = PackedStringArray()
			_serial += 1
			_running = "%s %s" % [path.get_file(), method_name]
			create_timer(WATCHDOG_SECONDS).timeout.connect(_on_watchdog.bind(_serial))
			var t0 := Time.get_ticks_usec()
			await suite.call(method_name)
			var ms := (Time.get_ticks_usec() - t0) / 1000.0
			_running = ""
			for entry in _catcher.take():
				_current_failures.append("engine reported " + entry)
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
	# Give queued frees a frame, then make sure nothing was reported after the last test.
	await process_frame
	_report_stray("after the last test")
	var total_s := (Time.get_ticks_msec() - started) / 1000.0
	print("\n%d passed, %d failed, %d checks, %.1f s" % [passed, failed, checks, total_s])
	OS.remove_logger(_catcher)
	quit(1 if failed > 0 else 0)


func _matches(path: String, parts: PackedStringArray) -> bool:
	for part in parts:
		if path.contains(part):
			return true
	return false


func _report_stray(where: String) -> void:
	var stray := _catcher.take()
	if stray.is_empty():
		return
	failed += 1
	print("  FAIL  engine reported problems %s" % where)
	for entry in stray:
		print("        - ", entry)


func _on_watchdog(serial: int) -> void:
	if serial != _serial or _running.is_empty():
		return
	print("\nFAIL  %s did not finish within %d s; stopping the run" % [_running, int(WATCHDOG_SECONDS)])
	OS.remove_logger(_catcher)
	quit(1)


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
