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
##   --dir=<res://…> look for suites here too (repeatable)
##   --only-dirs     look only in the --dir folders, not the defaults
##   --part=<i>/<n>  run only part i (from 1) of n of the suites the options
##                   above pick: the sorted list dealt round-robin, so every
##                   suite is in exactly one part (run_tests.sh's
##                   WIMI_TEST_PARTS runs the n parts at once)
##   --timeout=<s>   per-test limit in seconds (default 60); a suite that
##                   sets time_limit higher gets its own
##
## Suites: files named *_test.gd or test_*.gd (not starting with "_") under
## res://tests and res://addons/wimi_*/tests, extending WimiTestCase or
## WimiNodeTestCase. Only a file's own test_ methods run, not ones it inherits
## from another suite. A WimiNodeTestCase is added under the tree's root for
## each test and freed after it; one that declares run() itself runs that as
## its only test. A suite file with no tests (a shared base class) is skipped.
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

var _log := WimiErrorLog.new()
var _filter_file := ""
var _filter_method := ""
var _extra_dirs: Array[String] = []
var _only_dirs := false
var _timeout_s := 60.0
## The --part asked for: part _part of _parts (0 of 0 without one).
var _part := 0
var _parts := 0
## Set when --part's value is not one: the run fails with it.
var _bad_part := ""
## SCRIPT ERRORs logged that a test declared with expect_script_error().
var _expected_errors_seen := 0


func _initialize() -> void:
	_parse_args()
	OS.add_logger(_log)
	_run.call_deferred()


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--test="):
			var spec := arg.trim_prefix("--test=")
			var parts := spec.split("::", true, 1)
			_filter_file = parts[0]
			_filter_method = parts[1] if parts.size() > 1 else ""
		elif arg.begins_with("--dir="):
			_extra_dirs.append(arg.trim_prefix("--dir="))
		elif arg == "--only-dirs":
			_only_dirs = true
		elif arg.begins_with("--part="):
			_parse_part(arg.trim_prefix("--part="))
		elif arg.begins_with("--timeout="):
			_timeout_s = maxf(1.0, arg.trim_prefix("--timeout=").to_float())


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
		print("\n== ", path)
		var methods := all_tests.filter(func(m: String) -> bool:
			return _filter_method == "" or m.contains(_filter_method))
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
	_remove_temp_dirs()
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
	quit(0 if failed.is_empty() else 1)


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


## Deletes every suite's temp_dir() for this run.
func _remove_temp_dirs() -> void:
	var root := "user://wimi_test_run_%d" % OS.get_process_id()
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
