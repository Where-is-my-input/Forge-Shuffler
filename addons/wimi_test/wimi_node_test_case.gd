class_name WimiNodeTestCase
extends Node
## A test suite that is a Node, for tests that live in the scene tree: they
## call get_tree(), add_child(), get_node("/root/<Autoload>") or change scenes.
## res://addons/wimi_test/run_tests.gd adds each instance under the tree's
## root before its test and frees it, with every child it added, afterwards.
## Everything else is as in WimiTestCase: the same check_* helpers, signal
## watching, waits, before_all/after_all, before_each/after_each, time_limit
## and expect_script_error, and a test fails on a failed check, a SCRIPT ERROR
## or a timeout, and ENGINE_ARGS runs the suite in a child Godot with flags of
## its own. (It forwards each helper to a WimiTestCase it holds, so the
## two kinds of suite check and wait the same way.)
##
##   extends WimiNodeTestCase
##   func test_menu_opens() -> void:
##       var menu: Control = load("res://menu.tscn").instantiate()
##       add_child(menu)                  # freed with the suite
##       await settle()
##       check(menu.visible, "the menu shows")
##
## A suite ported from an older runner may keep one long run() instead of
## test_ methods: a suite that declares run() itself runs it as its only test,
## named "run", and its other methods (test_ ones too) are its own helpers.

## The running SceneTree (the runner itself), the same as get_tree().
var tree: SceneTree:
	get:
		return _wimi_case.tree
	set(value):
		_wimi_case.tree = value
## One message per failed check, in order.
var failures: PackedStringArray:
	get:
		return _wimi_case.failures
## How many checks ran.
var checks: int:
	get:
		return _wimi_case.checks
## Seconds each of this suite's tests may take before it fails as a hang. 0
## uses the runner's --timeout (60 s by default). Set it in _init().
var time_limit: float = 0.0

## Holds the state and does the work of the helpers.
var _wimi_case := WimiTestCase.new()
## How many logged errors the last _wimi_unexpected_errors() took out as expected.
var _wimi_expected_seen: int:
	get:
		return _wimi_case._wimi_expected_seen


## Runs once before the suite's first test, on an instance of its own (in the
## tree). May be a coroutine. As in WimiTestCase, each test's fresh instance
## then starts from the members it set (objects shared, not copied).
func before_all() -> void:
	pass


## Runs before each test. May be a coroutine. The suite is already in the tree.
func before_each() -> void:
	pass


## Runs after each test, even when it failed. May be a coroutine.
func after_each() -> void:
	pass


## Runs once after the suite's last test, on before_all's instance. May be a
## coroutine.
func after_all() -> void:
	pass


## A ported suite's only test, when it declares run() itself. May be a coroutine.
func run() -> void:
	pass


## Passes when `condition` is true.
func check(condition: bool, label: String = "") -> bool:
	return _wimi_case.check(condition, label)


## Passes when `actual == expected`. Ints and floats compare by value.
func check_eq(actual: Variant, expected: Variant, label: String = "") -> bool:
	return _wimi_case.check_eq(actual, expected, label)


## Passes when `actual != expected`.
func check_ne(actual: Variant, expected: Variant, label: String = "") -> bool:
	return _wimi_case.check_ne(actual, expected, label)


## Passes when `actual` is within `tolerance` of `expected` (numbers, vectors, colours).
func check_near(actual: Variant, expected: Variant, tolerance: Variant = 0.0001, label: String = "") -> bool:
	return _wimi_case.check_near(actual, expected, tolerance, label)


## Passes when `container` holds `item`.
func check_has(container: Variant, item: Variant, label: String = "") -> bool:
	return _wimi_case.check_has(container, item, label)


## Records a failure.
func fail(label: String) -> void:
	_wimi_case.fail(label)


## Passes when `actual > expected`.
func check_gt(actual: Variant, expected: Variant, label: String = "") -> bool:
	return _wimi_case.check_gt(actual, expected, label)


## Passes when `actual >= expected`.
func check_ge(actual: Variant, expected: Variant, label: String = "") -> bool:
	return _wimi_case.check_ge(actual, expected, label)


## Passes when `actual < expected`.
func check_lt(actual: Variant, expected: Variant, label: String = "") -> bool:
	return _wimi_case.check_lt(actual, expected, label)


## Passes when `actual <= expected`.
func check_le(actual: Variant, expected: Variant, label: String = "") -> bool:
	return _wimi_case.check_le(actual, expected, label)


## Passes when `low <= actual <= high`.
func check_between(actual: Variant, low: Variant, high: Variant, label: String = "") -> bool:
	return _wimi_case.check_between(actual, low, high, label)


## Starts recording every signal `object` emits, until the test ends.
func watch_signals(object: Object) -> void:
	_wimi_case.watch_signals(object)


## How many times watched `object` emitted `signal_name`; -1 when it isn't watched.
func signal_count(object: Object, signal_name: StringName) -> int:
	return _wimi_case.signal_count(object, signal_name)


## The arguments of emission `index` (the last by default) of a watched signal, or null.
func signal_args(object: Object, signal_name: StringName, index: int = -1) -> Variant:
	return _wimi_case.signal_args(object, signal_name, index)


## Passes when watched `object` emitted `signal_name` at least once.
func check_signal(object: Object, signal_name: StringName, label: String = "") -> bool:
	return _wimi_case.check_signal(object, signal_name, label)


## Passes when watched `object` never emitted `signal_name`.
func check_no_signal(object: Object, signal_name: StringName, label: String = "") -> bool:
	return _wimi_case.check_no_signal(object, signal_name, label)


## Passes when watched `object` emitted `signal_name` exactly `times` times.
func check_signal_count(object: Object, signal_name: StringName, times: int, label: String = "") -> bool:
	return _wimi_case.check_signal_count(object, signal_name, times, label)


## Passes when emission `index` of watched `signal_name` carried `args`.
func check_signal_args(object: Object, signal_name: StringName, args: Array, index: int = -1, label: String = "") -> bool:
	return _wimi_case.check_signal_args(object, signal_name, args, index, label)


## Declares that this test will log a SCRIPT ERROR whose text contains `text`.
func expect_script_error(text: String) -> void:
	_wimi_case.expect_script_error(text)


## Frees `object` after the test without putting it in the tree. Returns `object`.
func free_after(object: Object) -> Object:
	return _wimi_case.free_after(object)


## Adds `node` under the tree root; it is freed after the test. (A child added
## with add_child() is freed with the suite.)
func add_node(node: Node) -> Node:
	return _wimi_case.add_node(node)


## Waits `count` process frames.
func frames(count: int = 1) -> void:
	await _wimi_case.frames(count)


## Waits `count` physics frames.
func physics_frames(count: int = 1) -> void:
	await _wimi_case.physics_frames(count)


## Waits a physics frame and then two process frames.
func settle() -> void:
	await _wimi_case.settle()


## Waits until `condition.call()` is true, up to `timeout` seconds. Returns
## whether it became true.
func wait_until(condition: Callable, timeout: float = 5.0) -> bool:
	return await _wimi_case.wait_until(condition, timeout)


## Names every CanvasItem in `root` that draws again within `count` frames.
func who_draws(root: Node, count: int = 20) -> PackedStringArray:
	return await _wimi_case.who_draws(root, count)


## Waits for `sig` to fire, up to `timeout` seconds. Returns whether it fired.
func wait_signal(sig: Signal, timeout: float = 5.0) -> bool:
	return await _wimi_case.wait_signal(sig, timeout)


## A per-run scratch folder under user:// for this suite, deleted when the run ends.
func temp_dir() -> String:
	return WimiTestCase._make_temp_dir(get_script() as Script)


## Called by the runner after each test: frees what add_node() and free_after() were given.
func _wimi_clean_up() -> void:
	_wimi_case._wimi_clean_up()


## Called by the runner with the errors a test logged: the ones it did not expect.
func _wimi_unexpected_errors(errors: PackedStringArray) -> PackedStringArray:
	return _wimi_case._wimi_unexpected_errors(errors)

