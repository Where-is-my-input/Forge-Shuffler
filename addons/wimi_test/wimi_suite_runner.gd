class_name WimiSuiteRunner
extends RefCounted
## Runs one WimiTestCase or WimiNodeTestCase suite in the scene tree it is
## given: run_tests.gd's own loop, and the way to run a suite inside a game that
## is already running (a --selftest argument, a debug menu).
##
##   var result := await WimiSuiteRunner.new(get_tree()).run(load("res://tests/input_test.gd"))
##   print(WimiSuiteRunner.summary(result))
##   get_tree().quit(0 if result["ok"] else 1)
##
## Everything a suite gets from run_tests.gd holds here too: a fresh instance
## for each test, before_all/after_all, before_each/after_each, what add_node()
## and free_after() were given freed after each test, the time limit, and a
## test failed by a SCRIPT ERROR logged while it runs, unless it declared it
## with expect_script_error(). In a running game that is any script error of the
## process, the game's own nodes included.
##
## What a running game doesn't have: a suite's ENGINE_ARGS (nothing starts a
## child Godot, so it runs with the game's flags), the process killed when a
## test never gives control back, and run_tests.sh's scan of the log (a
## SCRIPT ERROR outside run() fails nothing). user:// is the game's real one.

## Seconds each test and hook may take before it fails as a hang; a suite that
## sets time_limit higher gets its own.
var timeout: float = 60.0
## Print each test's line as it ends ("  ok    test_x (3 checks, 12 ms)").
var print_lines: bool = true
## Leave the suite's temp_dir() for the caller to delete (remove_temp_dirs())
## instead of deleting it when run() ends.
var keep_temp_dir: bool = false
## Start in this very frame instead of the next one: for a caller, like
## run_tests.gd, that is not inside a _ready() and whose tests count frames.
var start_at_once: bool = false

var _tree: SceneTree
var _log := WimiErrorLog.new()
var _expected_errors: int = 0


func _init(tree: SceneTree) -> void:
	_tree = tree


## Runs the tests of `script` whose name contains `method_filter` (all of them
## by default), one after the other, and returns:
##   ok               whether everything passed
##   passed           how many tests passed
##   failed           PackedStringArray of "<file>::<test>", hooks included
##   skipped          how many tests didn't run because before_all failed
##   checks           how many checks ran, the hooks' too
##   expected_errors  how many logged SCRIPT ERRORs a test had declared
##   tests            one {"name", "checks", "failures", "ms"} per test in the
##                    order they ran, plus one for a before_all or after_all
##                    that failed
## A script that isn't a suite, or has no such test, is a failure: a self-test
## that ran nothing must not pass. Safe to call from _ready().
func run(script: GDScript, method_filter: String = "") -> Dictionary:
	var failed: PackedStringArray = []
	var tests: Array[Dictionary] = []
	var result := {"ok": false, "passed": 0, "failed": failed, "skipped": 0, "checks": 0,
			"expected_errors": 0, "tests": tests}
	if script == null or not script.can_instantiate():
		return _refused(result, "the suite", "could not load or compile")
	var file := script.resource_path.get_file()
	if not is_suite(script):
		return _refused(result, file, "does not extend WimiTestCase or WimiNodeTestCase")
	var methods := own_tests(script).filter(func(m: String) -> bool:
		return method_filter == "" or m.contains(method_filter))
	if methods.is_empty():
		return _refused(result, file, "no tests to run")
	_expected_errors = 0
	OS.add_logger(_log)
	# The root takes no children while a scene is still entering the tree.
	if not start_at_once:
		await _tree.process_frame
	# With before_all/after_all, one instance runs them, and hands its members
	# to each test's instance.
	var suite: Object = null
	var set_up := true
	if _declares_suite_hooks(script):
		suite = _make_instance(script, "_suite")
		set_up = _add_hook(result, file, await _run_suite_hook(suite, &"before_all"))
	if set_up:
		for method: String in methods:
			_add_test(result, file, await _run_test(script, method, suite))
	else:
		result["skipped"] = methods.size()
		if print_lines:
			print("  skip  %d test(s): before_all failed" % methods.size())
	if suite != null:
		var torn_down := await _run_suite_hook(suite, &"after_all")
		# After a failed before_all, after_all only cleans up.
		if set_up:
			_add_hook(result, file, torn_down)
		_free_instance(suite)
	OS.remove_logger(_log)
	if not keep_temp_dir:
		_remove_tree(temp_root().path_join(file.get_basename()))
		var left := DirAccess.open(temp_root())
		if left != null and left.get_directories().is_empty() and left.get_files().is_empty():
			DirAccess.remove_absolute(temp_root())
	result["expected_errors"] = _expected_errors
	result["ok"] = (result["failed"] as PackedStringArray).is_empty()
	return result


## "11 passed, 0 failed, 78 checks" for what run() returned.
static func summary(result: Dictionary) -> String:
	return "%d passed, %d failed, %d checks" % [result["passed"],
			(result["failed"] as PackedStringArray).size(), result["checks"]]


## Whether `script` extends WimiTestCase or WimiNodeTestCase.
static func is_suite(script: Script) -> bool:
	return _suite_kind(script) != &""


## The tests `script` declares itself, in declaration order: its test_
## methods, or just "run" for a WimiNodeTestCase that declares run().
static func own_tests(script: GDScript) -> Array[String]:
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


## This process's folder for every suite's temp_dir().
static func temp_root() -> String:
	return "user://wimi_test_run_%d" % OS.get_process_id()


## Deletes every suite's temp_dir() of this process.
static func remove_temp_dirs() -> void:
	_remove_tree(temp_root())


## `result` as a run that couldn't start: `what` failed because of `why`.
func _refused(result: Dictionary, what: String, why: String) -> Dictionary:
	_add_test(result, "", {"name": what, "checks": 0, "failures": PackedStringArray([why]), "ms": 0.0})
	return result


## Counts one test's result, and prints its line.
func _add_test(result: Dictionary, file: String, test: Dictionary) -> void:
	(result["tests"] as Array[Dictionary]).append(test)
	result["checks"] += int(test["checks"])
	var failures: PackedStringArray = test["failures"]
	if failures.is_empty():
		result["passed"] += 1
		if print_lines:
			print("  ok    %s (%d checks, %.0f ms)" % [test["name"], test["checks"], test["ms"]])
		return
	_add_failure(result, file, test, " (%.0f ms)" % test["ms"])


## Counts what a hook did; it is listed only when it failed. Returns whether it
## passed.
func _add_hook(result: Dictionary, file: String, hook: Dictionary) -> bool:
	result["checks"] += int(hook["checks"])
	if (hook["failures"] as PackedStringArray).is_empty():
		return true
	(result["tests"] as Array[Dictionary]).append(hook)
	_add_failure(result, file, hook, "")
	return false


func _add_failure(result: Dictionary, file: String, test: Dictionary, took: String) -> void:
	var failed: PackedStringArray = result["failed"]
	failed.append(test["name"] if file == "" else "%s::%s" % [file, test["name"]])
	result["failed"] = failed
	if not print_lines:
		return
	print("  FAIL  %s%s" % [test["name"], took])
	for line in test["failures"] as PackedStringArray:
		print("        - ", line)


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
	var limit := maxf(timeout, float(test.get(&"time_limit")))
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
	# What it left held down would play on in the next test.
	WimiTestInput.release_all()
	test.call(&"_wimi_clean_up")
	var checks := int(test.get(&"checks"))
	var failures: PackedStringArray = test.get(&"failures")
	failures.append_array(late)
	await _tree.process_frame
	failures.append_array(test.call(&"_wimi_unexpected_errors", _log.take()))
	_expected_errors += int(test.get(&"_wimi_expected_seen"))
	# Freed at once, with the children the test added; what that logs counts too.
	_free_instance(test)
	failures.append_array(_log.take())
	return {
		"name": method,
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
		await _tree.process_frame
	return true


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


## A new instance of `script` with its tree set. A WimiNodeTestCase is added
## under the tree's root, named after its file (plus `suffix`).
func _make_instance(script: GDScript, suffix: String = "") -> Object:
	var test: Object = script.new()
	test.set(&"tree", _tree)
	var node := test as Node
	if node != null:
		node.name = (script.resource_path.get_file().get_basename() + suffix).validate_node_name()
		_tree.root.add_child(node)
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
## script-error capture. Returns {"name", "checks", "failures", "ms"}, of this
## hook alone. After after_all, frees what before_all gave add_node() and
## free_after().
func _run_suite_hook(suite: Object, hook: StringName) -> Dictionary:
	_log.take()
	var limit := maxf(timeout, float(suite.get(&"time_limit")))
	var before: PackedStringArray = suite.get(&"failures")
	var from := before.size()
	var checks := int(suite.get(&"checks"))
	var t0 := Time.get_ticks_usec()
	var out: PackedStringArray = []
	if not await _finish_within(Callable(suite, hook), limit):
		out.append("%s did not finish within %.0f s" % [hook, limit])
	if hook == &"after_all":
		suite.call(&"_wimi_clean_up")
		await _tree.process_frame
	var failures: PackedStringArray = suite.get(&"failures")
	var made := failures.slice(from)
	made.append_array(out)
	made.append_array(suite.call(&"_wimi_unexpected_errors", _log.take()))
	_expected_errors += int(suite.get(&"_wimi_expected_seen"))
	return {
		"name": String(hook),
		"checks": int(suite.get(&"checks")) - checks,
		"failures": made,
		"ms": (Time.get_ticks_usec() - t0) / 1000.0,
	}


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


## Deletes the folder `path` with everything in it.
static func _remove_tree(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_remove_tree(path.path_join(sub))
	for file in dir.get_files():
		dir.remove(file)
	DirAccess.remove_absolute(path)


