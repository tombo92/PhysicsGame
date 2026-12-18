extends SceneTree
## Headless test runner.
##   godot --headless --path godot -s tests/run_tests.gd
##   godot --headless --path godot -s tests/run_tests.gd -- test_layout  (only suites
##   whose file name contains one of the words after --)
## Exits non-zero if any test fails. Add new files to SUITES.

const SUITES := [
	"res://tests/test_kernel.gd",
	"res://tests/test_rule_stack.gd",
	"res://tests/test_level_data.gd",
	"res://tests/test_levels.gd",
	"res://tests/test_waves.gd",
	"res://tests/test_optics.gd",
	"res://tests/test_momentum.gd",
	"res://tests/test_thermo.gd",
	"res://tests/test_sim3d.gd",
	"res://tests/test_level_screen_3d.gd",
	"res://tests/test_smash.gd",
	"res://tests/test_relativity.gd",
	"res://tests/test_gas.gd",
	"res://tests/test_rotation.gd",
	"res://tests/test_em.gd",
	"res://tests/test_abilities.gd",
	"res://tests/test_nuclear.gd",
	"res://tests/test_progress.gd",
	"res://tests/test_input.gd",
	"res://tests/test_chapters.gd",
	"res://tests/test_content.gd",
	"res://tests/test_audio.gd",
	"res://tests/test_web_shell.gd",
	"res://tests/test_easter_eggs.gd",
	"res://tests/test_trophies.gd",
	"res://tests/test_bob_form.gd",
	"res://tests/test_level_screen.gd",
	"res://tests/test_smoke.gd",
	"res://tests/test_scripts.gd",
	"res://tests/test_layout.gd",
	"res://tests/test_spike3d.gd",
	"res://tests/test_engine_prefetch.gd",
]


## Counts engine and script errors so a test that triggers one fails even
## when its own checks pass (e.g. a bad draw call in the smoke test).
class ErrorCounter extends Logger:
	var messages: PackedStringArray = []
	var _mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		_mutex.lock()
		messages.append("%s (%s:%d %s)" % [rationale if rationale != "" else code, file.get_file(), line, function])
		_mutex.unlock()

	func take() -> PackedStringArray:
		_mutex.lock()
		var out := messages.duplicate()
		messages.clear()
		_mutex.unlock()
		return out


var _errors := ErrorCounter.new()


func _init() -> void:
	OS.add_logger(_errors)
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var passed := 0
	var failed := 0
	var only := OS.get_cmdline_user_args()
	for path in SUITES:
		if not only.is_empty() and not Array(only).any(func(w: String) -> bool: return w in path):
			continue
		var script: GDScript = load(path)
		if script == null or not script.can_instantiate():
			print("FAIL  %s: could not load" % path)
			failed += 1
			continue
		var names := []
		for m in script.get_script_method_list():
			if str(m.name).begins_with("test_"):
				names.append(m.name)
		for name in names:
			var t: TestCase = script.new()
			t.tree = self
			# Awaiting a plain call is a no-op; coroutine tests get awaited.
			_errors.take()
			await t.call(name)
			for e in _errors.take():
				if t.failures.size() < 20:
					t.failures.append("engine error: " + e)
			if t.failures.is_empty():
				passed += 1
				print("ok    %s :: %s" % [path.get_file(), name])
			else:
				failed += 1
				print("FAIL  %s :: %s" % [path.get_file(), name])
				for f in t.failures:
					print("        - " + f)
	print("\n%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
