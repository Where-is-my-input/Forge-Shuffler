extends SceneTree
## Headless test runner for WimiTestCase and WimiNodeTestCase suites.
##
##   godot --headless --path . --script res://addons/wimi_test/run_tests.gd [-- options]
##
## Options (after `--`):
##   --test=<text>   only suites whose path contains <text>; `file::method`
##                   narrows to methods whose name contains the part after ::.
##                   A whole res://….gd path runs that file even when its name
##                   isn't a suite's (a report or harness run on demand)
##   --suite=<res://…> run exactly this file (repeatable); no folder is searched
##   --dir=<res://…> look for suites here too (repeatable)
##   --only-dirs     look only in the --dir folders, not the defaults
##   --part=<i>/<n>  run only part i (from 1) of n of the suites the options
##                   above pick: the sorted list dealt round-robin, so every
##                   suite is in exactly one part (run_tests.sh's
##                   WIMI_TEST_PARTS runs the n parts at once)
##   --timeout=<s>   per-test limit in seconds (default 60); a suite that
##                   sets time_limit higher gets its own
##   --in-process    run every suite in this process, ignoring ENGINE_ARGS
##   --engine-args=<flags>  the engine flags this run was started with, which
##                   child runs get too (run_tests.sh and run_suites.sh pass
##                   them; default: WIMI_GODOT_ARGS or --xr-mode off, then
##                   project.godot's [wimi_test] godot_args)
##   --step-timeout=<s>  the time limit of this whole process (the bash runners
##                   pass WIMI_TEST_TIMEOUT; default that variable, or 900)
##   --log-dir=<path>    where child runs put their --log-file (the bash runners
##                   pass their logs' godot/ folder; default build/test-logs/godot)
##   --results-file=<path>  write the counts there as JSON instead of printing
##                   the summary (how a child run reports)
##
## Suites: files named *_test.gd or test_*.gd (not starting with "_") under
## res://tests and res://addons/wimi_*/tests, extending WimiTestCase or
## WimiNodeTestCase. Only a file's own test_ methods run, not ones it inherits
## from another suite. A WimiNodeTestCase is added under the tree's root for
## each test and freed after it; one that declares run() itself runs that as
## its only test. A suite file with no tests (a shared base class) is skipped.
##
## Engine flags per suite: a suite that declares `const ENGINE_ARGS := [...]`
## (or inherits it from a base script), for example ["--fixed-fps", "120"],
## runs in a child Godot started with this run's engine flags followed by its
## own (so its flag wins over the same flag of the run). Suites asking for the
## same flags share one child, after the other suites. Each child writes its own
## log to <log-dir>/tests_<flags>.log; its tests, checks, failures and expected
## script errors count in this run's result, its lines are printed here, and a
## SCRIPT ERROR in its log that no test declared fails the run. A child is
## killed before this process would run out of its own time (--step-timeout),
## so none outlives its step.
##
## A test fails when a check fails, when a SCRIPT ERROR is logged while it
## runs, or when it does not finish in time (a script error inside a
## coroutine stops it without returning). A SCRIPT ERROR the test declared
## with expect_script_error() is not a failure; their count is printed as
## "expected script errors: N", for run_tests.sh. A suite that declares
## before_all/after_all runs them once, around its tests. The last line is
## "RESULT: …" and the exit code is 0 only when every test passed. Run it
## through addons/wimi_test/run_tests.sh, which imports first and keeps the logs.

const DEFAULT_DIRS: Array[String] = ["res://tests"]
const ADDONS_DIR := "res://addons"
const ADDON_PREFIX := "wimi_"
## The engine flags run_tests.sh gives every step when WIMI_GODOT_ARGS is unset.
const DEFAULT_GODOT_ARGS := "--xr-mode off"
## A project's own engine flags for every step ([wimi_test] godot_args).
const PROJECT_ARGS_SETTING := "wimi_test/godot_args"
const DEFAULT_STEP_TIMEOUT_S := 900.0
const DEFAULT_LOG_DIR := "build/test-logs/godot"
## A child run is killed this long before this process's own time is up, to
## leave time to report it.
const CHILD_MARGIN_MS := 2000
const CHILD_POLL_MS := 20
## Between the last sound stopped and quit(): several steps of the audio thread.
const SOUNDS_END_MS := 150

var _log := WimiErrorLog.new()
var _test_spec := ""
var _filter_file := ""
var _filter_method := ""
var _suites: Array[String] = []
var _extra_dirs: Array[String] = []
var _only_dirs := false
var _timeout_s := 60.0
## The --part asked for: part _part of _parts (0 of 0 without one).
var _part := 0
var _parts := 0
## Set when --part's value is not one: the run fails with it.
var _bad_part := ""
var _in_process := false
var _step_timeout_s := -1.0
var _log_dir := ""
var _results_file := ""
## SCRIPT ERRORs logged that a test declared with expect_script_error().
var _expected_errors_seen := 0


func _initialize() -> void:
	_parse_args()
	OS.add_logger(_log)
	_run.call_deferred()


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--test="):
			_test_spec = arg.trim_prefix("--test=")
			var parts := _test_spec.split("::", true, 1)
			_filter_file = parts[0]
			_filter_method = parts[1] if parts.size() > 1 else ""
		elif arg.begins_with("--suite="):
			_suites.append(arg.trim_prefix("--suite="))
		elif arg.begins_with("--dir="):
			_extra_dirs.append(arg.trim_prefix("--dir="))
		elif arg == "--only-dirs":
			_only_dirs = true
		elif arg.begins_with("--part="):
			_parse_part(arg.trim_prefix("--part="))
		elif arg.begins_with("--timeout="):
			_timeout_s = maxf(1.0, arg.trim_prefix("--timeout=").to_float())
		elif arg == "--in-process":
			_in_process = true
		elif arg.begins_with("--step-timeout="):
			_step_timeout_s = arg.trim_prefix("--step-timeout=").to_float()
		elif arg.begins_with("--log-dir="):
			_log_dir = arg.trim_prefix("--log-dir=")
		elif arg.begins_with("--results-file="):
			_results_file = arg.trim_prefix("--results-file=")


func _parse_part(value: String) -> void:
	var numbers := value.split("/")
	if numbers.size() == 2 and numbers[0].is_valid_int() and numbers[1].is_valid_int():
		_part = numbers[0].to_int()
		_parts = numbers[1].to_int()
		if _part >= 1 and _part <= _parts:
			return
	_bad_part = "bad --part=%s: want <i>/<n> with 1 <= i <= n, such as --part=1/3" % value


func _run() -> void:
	if _bad_part != "":
		print(_bad_part)
		print("RESULT: " + _bad_part)
		OS.remove_logger(_log)
		quit(1)
		return
	var started := Time.get_ticks_msec()
	var passed := 0
	var failed: PackedStringArray = []
	var total_checks := 0
	# Suites that ask for engine flags, by flags, in the order first seen.
	var groups := {}
	var suites := _find_suites()
	if _parts > 0:
		var all_count := suites.size()
		suites = _part_of(suites)
		print("part %d/%d: %d of %d suite(s)" % [_part, _parts, suites.size(), all_count])
		if suites.is_empty():
			print("no suites in part %d/%d" % [_part, _parts])
	elif suites.is_empty():
		print("no test suites found")
	for path in suites:
		var script := load(path) as GDScript
		if script == null or not script.can_instantiate():
			print("\n== %s\n  FAIL could not load or compile" % path)
			failed.append(path)
			_log.take()
			continue
		if not _is_suite(script):
			print("\n== %s\n  skip (does not extend WimiTestCase or WimiNodeTestCase)" % path)
			continue
		var all_tests := _own_tests(script)
		if all_tests.is_empty():
			print("\n== %s\n  skip (no tests)" % path)
			continue
		var methods := all_tests.filter(func(m: String) -> bool:
			return _filter_method == "" or m.contains(_filter_method))
		var flags: Variant = _engine_args_constant(script)
		if flags != null and not (flags is String or flags is Array or flags is PackedStringArray):
			print("\n== %s\n  FAIL ENGINE_ARGS must be an array of strings" % path)
			failed.append("%s: ENGINE_ARGS must be an array of strings" % path.get_file())
			continue
		var wanted := engine_args_of(script)
		if not wanted.is_empty() and not _in_process and not methods.is_empty():
			var key := " ".join(wanted)
			if not groups.has(key):
				var paths: Array[String] = []
				groups[key] = {"args": wanted, "suites": paths}
			var group_suites: Array[String] = groups[key]["suites"]
			group_suites.append(path)
			continue
		print("\n== ", path)
		# A suite with before_all/after_all: one instance runs them, and hands
		# its members to each test's instance.
		var suite: Object = null
		if not methods.is_empty() and _declares_suite_hooks(script):
			suite = _make_instance(script, "_suite")
			var set_up := await _run_suite_hook(suite, &"before_all")
			total_checks += int(suite.get(&"checks"))
			if not set_up.is_empty():
				failed.append("%s::before_all" % path.get_file())
				print("  FAIL  before_all")
				for line in set_up:
					print("        - ", line)
				print("  skip  %d test(s): before_all failed" % methods.size())
				await _run_suite_hook(suite, &"after_all")
				_free_instance(suite)
				continue
		for method: String in methods:
			var result := await _run_test(script, method, suite)
			total_checks += int(result["checks"])
			var ms: float = result["ms"]
			if (result["failures"] as PackedStringArray).is_empty():
				passed += 1
				print("  ok    %s (%d checks, %.0f ms)" % [method, result["checks"], ms])
			else:
				failed.append("%s::%s" % [path.get_file(), method])
				print("  FAIL  %s (%.0f ms)" % [method, ms])
				for line in result["failures"]:
					print("        - ", line)
		if suite != null:
			var checks_before := int(suite.get(&"checks"))
			var torn_down := await _run_suite_hook(suite, &"after_all")
			total_checks += int(suite.get(&"checks")) - checks_before
			_free_instance(suite)
			if not torn_down.is_empty():
				failed.append("%s::after_all" % path.get_file())
				print("  FAIL  after_all")
				for line in torn_down:
					print("        - ", line)
	for key: String in groups:
		var group: Dictionary = groups[key]
		var child := await _run_child(group["args"], group["suites"])
		passed += int(child["passed"])
		total_checks += int(child["checks"])
		failed.append_array(child["failed"] as PackedStringArray)
	_remove_temp_dirs()
	if _results_file != "":
		_write_results(passed, failed, total_checks)
	else:
		var took := (Time.get_ticks_msec() - started) / 1000.0
		if _expected_errors_seen > 0:
			print("\nexpected script errors: %d" % _expected_errors_seen)
		print("\n%d passed, %d failed, %d checks (%.1f s)" % [passed, failed.size(), total_checks, took])
		if failed.is_empty():
			print("RESULT: all checks passed")
		else:
			print("failed:\n  " + "\n  ".join(failed))
			print("RESULT: %d test(s) FAILED" % failed.size())
	OS.remove_logger(_log)
	await _end_sounds()
	quit(0 if failed.is_empty() else 1)


## Stops every sound and gives the audio thread the time to let go of them. A
## sound stopped, freed or still playing in the last moments before quit() is
## reported as leaked at exit (its AudioStream and playback), now and then, in
## a run that leaks nothing. In real time: with --fixed-fps, game time flies.
func _end_sounds() -> void:
	for kind: String in ["AudioStreamPlayer", "AudioStreamPlayer2D", "AudioStreamPlayer3D"]:
		for player in root.find_children("*", kind, true, false):
			player.call(&"stop")
	var until := Time.get_ticks_msec() + SOUNDS_END_MS
	while Time.get_ticks_msec() < until:
		await process_frame


## Runs one test method on a fresh instance with before_each/after_each, a
## time limit, and script-error capture. With `suite` (the instance that ran
## before_all), the test's instance starts from its members. A
## WimiNodeTestCase is in the tree from before_each to after_each and freed
## afterwards.
func _run_test(script: GDScript, method: String, suite: Object = null) -> Dictionary:
	_log.take()
	# A WimiTestCase or a WimiNodeTestCase: the same members, different bases.
	var test: Object = _make_instance(script)
	if suite != null:
		_hand_over(suite, test)
	var limit := maxf(_timeout_s, float(test.get(&"time_limit")))
	var late: PackedStringArray = []
	var t0 := Time.get_ticks_usec()
	var finished := await _finish_within(Callable(test, &"before_each"), limit)
	if finished:
		finished = await _finish_within(Callable(test, method), limit)
		if not finished:
			late.append("did not finish within %.0f s (a script error inside a coroutine also ends here)" % limit)
	else:
		late.append("before_each did not finish within %.0f s" % limit)
	if not await _finish_within(Callable(test, &"after_each"), limit):
		late.append("after_each did not finish within %.0f s" % limit)
	test.call(&"_wimi_clean_up")
	var checks := int(test.get(&"checks"))
	var failures: PackedStringArray = test.get(&"failures")
	failures.append_array(late)
	await process_frame
	failures.append_array(test.call(&"_wimi_unexpected_errors", _log.take()))
	_expected_errors_seen += int(test.get(&"_wimi_expected_seen"))
	# Freed at once, with the children the test added; what that logs counts too.
	_free_instance(test)
	failures.append_array(_log.take())
	return {
		"checks": checks,
		"failures": failures,
		"ms": (Time.get_ticks_usec() - t0) / 1000.0,
	}


## Calls `callable` (a coroutine or not) and waits for it, giving up after
## `limit` seconds. Returns whether it finished.
func _finish_within(callable: Callable, limit: float) -> bool:
	var state := {"done": false}
	var wrapper := func() -> void:
		await callable.call()
		state["done"] = true
	wrapper.call()
	var deadline := Time.get_ticks_msec() + int(limit * 1000.0)
	while not state["done"]:
		if Time.get_ticks_msec() > deadline:
			return false
		await process_frame
	return true


## Whether `script` extends WimiTestCase or WimiNodeTestCase.
static func _is_suite(script: Script) -> bool:
	return _suite_kind(script) != &""


## WimiTestCase or WimiNodeTestCase, whichever `script` extends, else &"".
## Read from its chain of base scripts without making an instance: an older
## `extends SceneTree` test with a suite's name would build a second scene
## tree, and an `extends Node` script would leak a node, both reported as
## leaks at exit.
static func _suite_kind(script: Script) -> StringName:
	var base: Script = script
	while base != null:
		var name := base.get_global_name()
		if name == &"WimiTestCase" or name == &"WimiNodeTestCase":
			return name
		base = base.get_base_script()
	return &""


## The ENGINE_ARGS constant of `script` or of its nearest base script that has
## one, as it is written; null when none declares it.
static func _engine_args_constant(script: Script) -> Variant:
	var base: Script = script
	while base != null:
		var constants := base.get_script_constant_map()
		if constants.has("ENGINE_ARGS"):
			return constants["ENGINE_ARGS"]
		base = base.get_base_script()
	return null


## The engine flags a suite asks for with ENGINE_ARGS (an array of strings, or
## one string split at spaces). Empty when it declares none.
static func engine_args_of(script: Script) -> PackedStringArray:
	var value: Variant = _engine_args_constant(script)
	if value is String:
		return _split_flags(value as String)
	var out := PackedStringArray()
	if value is Array or value is PackedStringArray:
		for flag: Variant in value:
			out.append(str(flag))
	return out


static func _split_flags(text: String) -> PackedStringArray:
	return text.replace("\t", " ").replace("\n", " ").split(" ", false)


## The tests `script` declares itself, in declaration order: its test_
## methods, or just "run" for a WimiNodeTestCase that declares run().
func _own_tests(script: GDScript) -> Array[String]:
	var out: Array[String] = []
	var source := script.source_code
	if _suite_kind(script) == &"WimiNodeTestCase" and _declares_run(source):
		out.append("run")
		return out
	for entry in script.get_script_method_list():
		var method: String = entry["name"]
		if not method.begins_with("test_") or out.has(method):
			continue
		# get_script_method_list() includes inherited methods; keep a method
		# only when this file itself declares it.
		if source != "" and not source.contains("func %s(" % method):
			continue
		out.append(method)
	return out


## Whether `source` declares a run() method of its own (at the start of a line).
static func _declares_run(source: String) -> bool:
	var pattern := RegEx.create_from_string("(?m)^func run\\(")
	return pattern.search(source) != null


func _find_suites() -> Array[String]:
	# The files a parent run named for this one.
	if not _suites.is_empty():
		var named: Array[String] = []
		for path in _suites:
			if not named.has(path):
				named.append(path)
		named.sort()
		if _filter_file != "":
			named = named.filter(func(p: String) -> bool: return p.contains(_filter_file))
		return named
	# A whole path to a script runs that file, whatever its name.
	if _filter_file.begins_with("res://") and _filter_file.ends_with(".gd") and FileAccess.file_exists(_filter_file):
		var only: Array[String] = [_filter_file]
		return only
	var dirs: Array[String] = []
	if not _only_dirs:
		dirs.append_array(DEFAULT_DIRS)
		var addons := DirAccess.open(ADDONS_DIR)
		if addons != null:
			for name in addons.get_directories():
				if name.begins_with(ADDON_PREFIX):
					dirs.append(ADDONS_DIR.path_join(name).path_join("tests"))
	dirs.append_array(_extra_dirs)
	var out: Array[String] = []
	for dir in dirs:
		_collect(dir, out)
	out.sort()
	if _filter_file != "":
		out = out.filter(func(p: String) -> bool: return p.contains(_filter_file))
	return out


## The suites of part _part of _parts: `suites` (sorted) dealt round-robin.
func _part_of(suites: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for index in range(_part - 1, suites.size(), _parts):
		out.append(suites[index])
	return out


func _collect(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		if not sub.begins_with(".") and not sub.begins_with("_"):
			_collect(dir_path.path_join(sub), out)
	for file in dir.get_files():
		if file.begins_with("_") or not file.ends_with(".gd"):
			continue
		if file.ends_with("_test.gd") or file.begins_with("test_"):
			var path := dir_path.path_join(file)
			if not out.has(path):
				out.append(path)


# ---------------------------------------------------------------- child runs

## Runs `suites` in a child Godot started with this run's engine flags followed
## by `wanted`, and returns what it reported: {"passed", "failed", "checks"}.
## Its declared script errors are added to this run's count.
func _run_child(wanted: PackedStringArray, suites: Array[String]) -> Dictionary:
	var label := " ".join(wanted)
	var log_dir := _child_log_dir()
	DirAccess.make_dir_recursive_absolute(log_dir)
	var log_path := log_dir.path_join("tests_%s.log" % _slug(wanted))
	var results_dir := _temp_root().path_join("_children")
	DirAccess.make_dir_recursive_absolute(results_dir)
	var results_path := ProjectSettings.globalize_path(results_dir.path_join("%s.json" % _slug(wanted)))
	DirAccess.remove_absolute(log_path)
	DirAccess.remove_absolute(results_path)
	var run_flags := run_engine_args()
	var args := PackedStringArray()
	if DisplayServer.get_name() == "headless" and not run_flags.has("--headless"):
		args.append("--headless")
	args.append_array(["--path", ProjectSettings.globalize_path("res://"), "--log-file", log_path])
	var child_flags := run_flags.duplicate()
	child_flags.append_array(wanted)
	args.append_array(child_flags)
	args.append_array(["--script", (get_script() as Script).resource_path, "--", "--in-process",
			"--results-file=" + results_path, "--timeout=%s" % _timeout_s,
			"--engine-args=" + " ".join(child_flags)])
	if _test_spec != "":
		args.append("--test=" + _test_spec)
	for path in suites:
		args.append("--suite=" + path)

	var passed := 0
	var checks := 0
	var expected := 0
	var failed: PackedStringArray = []
	print("\n-- %d suite(s) in a child Godot with %s (log: %s)" % [suites.size(), label, log_path])
	var limit_ms := _child_limit_ms()
	if limit_ms <= 0:
		failed.append("[%s]: not started, no time left in this step" % label)
		print("-- [%s]: not started" % label)
		return {"passed": passed, "checks": checks, "failed": failed}
	var t0 := Time.get_ticks_msec()
	var pid := OS.create_process(OS.get_executable_path(), args)
	if pid <= 0:
		failed.append("[%s]: could not start a child Godot" % label)
		print("-- [%s]: could not start" % label)
		return {"passed": passed, "checks": checks, "failed": failed}
	var killed := false
	while OS.is_process_running(pid):
		if Time.get_ticks_msec() - t0 > limit_ms:
			OS.kill(pid)
			killed = true
			break
		OS.delay_msec(CHILD_POLL_MS)
		await process_frame
	var code := -1 if killed else OS.get_process_exit_code(pid)
	var took := (Time.get_ticks_msec() - t0) / 1000.0

	var log_text := FileAccess.get_file_as_string(log_path)
	# On Windows the child has no output of its own here: its log is printed.
	# Elsewhere it shares this process's output, so it is here already.
	if OS.get_name() == "Windows":
		_print_child_log(log_text)
	var results: Variant = null
	if FileAccess.file_exists(results_path):
		results = JSON.parse_string(FileAccess.get_file_as_string(results_path))
	var reported := results is Dictionary
	if reported:
		var report: Dictionary = results
		passed = int(report.get("passed", 0))
		checks = int(report.get("checks", 0))
		expected = int(report.get("expected_errors", 0))
		var names: Variant = report.get("failed", [])
		if names is Array:
			for name: Variant in names:
				failed.append(str(name))
	_expected_errors_seen += expected
	if killed:
		failed.append("[%s]: killed after %.0f s (the step's time limit)" % [label, limit_ms / 1000.0])
	elif not reported:
		failed.append("[%s]: the child reported no results (exit code %d)" % [label, code])
	elif failed.is_empty() and code != 0:
		failed.append("[%s]: the child exited with code %d" % [label, code])
	elif failed.is_empty() and log_text.count("SCRIPT ERROR") > expected:
		failed.append("[%s]: a SCRIPT ERROR no test declared, in its log" % label)
	print("-- [%s]: %d passed, %d failed, %d checks (%.1f s)" % [label, passed, failed.size(), checks, took])
	return {"passed": passed, "checks": checks, "failed": failed}


## Prints a child's log here (without Godot's banner and the blank lines at its
## ends), so its suites' lines, failures and SCRIPT ERRORs are in this run's
## output.
func _print_child_log(text: String) -> void:
	var lines := text.replace("\r", "").split("\n")
	var start := 0
	while start < lines.size() and (lines[start].begins_with("Godot Engine v") or lines[start].strip_edges() == ""):
		start += 1
	var end := lines.size()
	while end > start and lines[end - 1].strip_edges() == "":
		end -= 1
	for i in range(start, end):
		print(lines[i])


func _write_results(passed: int, failed: PackedStringArray, checks: int) -> void:
	var file := FileAccess.open(_results_file, FileAccess.WRITE)
	if file == null:
		print("could not write " + _results_file)
		return
	file.store_string(JSON.stringify({"passed": passed, "failed": Array(failed), "checks": checks,
			"expected_errors": _expected_errors_seen}))
	file.close()


## The engine flags this run was started with, which every child run gets
## first: the last --engine-args=, else what run_tests.sh would give a step
## (WIMI_GODOT_ARGS or its default, --xr-mode off, then project.godot's
## [wimi_test] godot_args). A test that starts Godot itself passes them on too,
## so a child of an OpenXR project never tries to start a headset.
static func run_engine_args() -> PackedStringArray:
	var given := ""
	var found := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--engine-args="):
			given = arg.trim_prefix("--engine-args=")
			found = true
	if not found:
		var env := OS.get_environment("WIMI_GODOT_ARGS")
		given = env if env != "" else DEFAULT_GODOT_ARGS
		given += " " + str(ProjectSettings.get_setting(PROJECT_ARGS_SETTING, ""))
	return _split_flags(given)


## Milliseconds a child run may take: what is left of this process's time
## limit, less a margin to report it.
func _child_limit_ms() -> int:
	var limit_s := _step_timeout_s
	if limit_s <= 0.0:
		var env := OS.get_environment("WIMI_TEST_TIMEOUT")
		limit_s = env.to_float() if env.is_valid_float() else DEFAULT_STEP_TIMEOUT_S
	return int(limit_s * 1000.0) - Time.get_ticks_msec() - CHILD_MARGIN_MS


func _child_log_dir() -> String:
	var dir := _log_dir
	if dir == "":
		var env := OS.get_environment("WIMI_TEST_LOGS")
		dir = env.path_join("godot") if env != "" else DEFAULT_LOG_DIR
	if dir.is_absolute_path():
		return dir
	return ProjectSettings.globalize_path("res://").path_join(dir)


## "fixed-fps_120" for ["--fixed-fps", "120"]: a file name for a set of flags.
static func _slug(flags: PackedStringArray) -> String:
	var parts := PackedStringArray()
	for flag in flags:
		var part := flag.lstrip("-").validate_filename().replace(" ", "_")
		if part != "":
			parts.append(part)
	return "_".join(parts) if not parts.is_empty() else "flags"


## This process's folder for every suite's temp_dir().
static func _temp_root() -> String:
	return "user://wimi_test_run_%d" % OS.get_process_id()


## Deletes every suite's temp_dir() for this run.
func _remove_temp_dirs() -> void:
	var root := _temp_root()
	if DirAccess.dir_exists_absolute(root):
		_remove_tree(root)


func _remove_tree(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_remove_tree(path.path_join(sub))
	for file in dir.get_files():
		dir.remove(file)
	DirAccess.remove_absolute(path)


## A new instance of `script` with its tree set. A WimiNodeTestCase is added
## under the tree's root, named after its file (plus `suffix`).
func _make_instance(script: GDScript, suffix: String = "") -> Object:
	var test: Object = script.new()
	test.set(&"tree", self)
	var node := test as Node
	if node != null:
		node.name = (script.resource_path.get_file().get_basename() + suffix).validate_node_name()
		root.add_child(node)
	return test


## Frees `test` at once: a node leaves the tree with every child it added.
static func _free_instance(test: Object) -> void:
	var node := test as Node
	if node != null and is_instance_valid(node):
		node.free()


## Whether `script` or a suite it extends declares before_all or after_all.
static func _declares_suite_hooks(script: Script) -> bool:
	var base: Script = script
	while base != null and not _is_base_class(base):
		var source := (base as GDScript).source_code if base is GDScript else ""
		if source == "" or source.contains("func before_all(") or source.contains("func after_all("):
			return true
		base = base.get_base_script()
	return false


## Whether `script` is WimiTestCase or WimiNodeTestCase itself.
static func _is_base_class(script: Script) -> bool:
	var name := script.get_global_name()
	return name == &"WimiTestCase" or name == &"WimiNodeTestCase"


## Runs `suite`'s before_all or after_all (`hook`) with a time limit and
## script-error capture. Returns its failures (empty when it passed). After
## after_all, frees what before_all gave add_node() and free_after().
func _run_suite_hook(suite: Object, hook: StringName) -> PackedStringArray:
	_log.take()
	var limit := maxf(_timeout_s, float(suite.get(&"time_limit")))
	var before: PackedStringArray = suite.get(&"failures")
	var from := before.size()
	var out: PackedStringArray = []
	if not await _finish_within(Callable(suite, hook), limit):
		out.append("%s did not finish within %.0f s" % [hook, limit])
	if hook == &"after_all":
		suite.call(&"_wimi_clean_up")
		await process_frame
	var failures: PackedStringArray = suite.get(&"failures")
	var made := failures.slice(from)
	made.append_array(out)
	made.append_array(suite.call(&"_wimi_unexpected_errors", _log.take()))
	_expected_errors_seen += int(suite.get(&"_wimi_expected_seen"))
	return made


## Sets each member `from`'s suite declares (not the base class's own) on `to`,
## as it is: objects, arrays and dictionaries are shared, not copied.
static func _hand_over(from: Object, to: Object) -> void:
	var base: Script = from.get_script()
	while base != null and not _is_base_class(base):
		base = base.get_base_script()
	var own := {}
	if base != null:
		for property in base.get_script_property_list():
			own[property["name"]] = true
	for property in from.get_property_list():
		var name: String = property["name"]
		if int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and not own.has(name):
			to.set(name, from.get(name))
