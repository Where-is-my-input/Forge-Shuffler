class_name WimiTestCase
extends RefCounted
## Base class for headless test suites run by res://addons/wimi_test/run_tests.gd.
##
## A suite is a file named `*_test.gd` (or `test_*.gd`) under res://tests or
## res://addons/wimi_*/tests that extends this class. Every method whose name
## starts with `test_` runs on a fresh instance; it may be a coroutine (await
## frames, timers, signals). Report with the check_* helpers: a test fails if
## any check failed, a SCRIPT ERROR happened while it ran, or it timed out.
##
##   extends WimiTestCase
##   func test_adds() -> void:
##       check_eq(1 + 1, 2, "one plus one")
##
## Nodes given to add_node() are freed after the test; files written under
## temp_dir() are deleted when the run ends.

## The running SceneTree (the runner itself). Use it for frames and timers.
var tree: SceneTree
## One message per failed check, in order.
var failures: PackedStringArray = []
## How many checks ran.
var checks: int = 0

var _nodes: Array[Node] = []


## Runs before each test_ method. May be a coroutine.
func before_each() -> void:
	pass


## Runs after each test_ method, even when it failed. May be a coroutine.
func after_each() -> void:
	pass


## Passes when `condition` is true.
func check(condition: bool, label: String = "") -> bool:
	checks += 1
	if not condition:
		failures.append(label if label != "" else "check failed")
	return condition


## Passes when `actual == expected`. Ints and floats compare by value.
func check_eq(actual: Variant, expected: Variant, label: String = "") -> bool:
	checks += 1
	var same_kind := typeof(actual) == typeof(expected) or (_is_number(actual) and _is_number(expected))
	if same_kind and actual == expected:
		return true
	failures.append("%s (expected %s, got %s)" % [label, _show(expected), _show(actual)])
	return false


## Passes when `actual != expected`.
func check_ne(actual: Variant, expected: Variant, label: String = "") -> bool:
	checks += 1
	var same_kind := typeof(actual) == typeof(expected) or (_is_number(actual) and _is_number(expected))
	if not same_kind or actual != expected:
		return true
	failures.append("%s (did not expect %s)" % [label, _show(actual)])
	return false


## Passes when `actual` is within `tolerance` of `expected`. Works for floats,
## ints, Vector2/3/4 and Color (distance between them).
func check_near(actual: Variant, expected: Variant, tolerance: float = 0.0001, label: String = "") -> bool:
	checks += 1
	var gap := _distance(actual, expected)
	if gap <= tolerance:
		return true
	failures.append("%s (expected %s ± %s, got %s)" % [label, _show(expected), tolerance, _show(actual)])
	return false


## Passes when `container` (Array, Dictionary key set, String, Packed*Array) holds `item`.
func check_has(container: Variant, item: Variant, label: String = "") -> bool:
	checks += 1
	var found := false
	match typeof(container):
		TYPE_DICTIONARY:
			found = (container as Dictionary).has(item)
		TYPE_STRING, TYPE_STRING_NAME:
			found = String(container).contains(String(item))
		_:
			found = item in container
	if not found:
		failures.append("%s (%s not in %s)" % [label, _show(item), _show(container)])
	return found


## Records a failure.
func fail(label: String) -> void:
	checks += 1
	failures.append(label)


## Adds `node` under the tree root; it is freed after the test.
func add_node(node: Node) -> Node:
	_nodes.append(node)
	tree.root.add_child(node)
	return node


## Waits `count` process frames. `await process_frame` resumes before that
## frame's _process calls, so one frame is rarely enough to see their effect.
func frames(count: int = 1) -> void:
	for i in count:
		await tree.process_frame


## Waits `count` physics frames.
func physics_frames(count: int = 1) -> void:
	for i in count:
		await tree.physics_frame


## Waits a physics frame and then two process frames: physics moved, and
## everything that reacts to it in _process ran.
func settle() -> void:
	await tree.physics_frame
	await tree.process_frame
	await tree.process_frame


## Waits until `condition.call()` is true, up to `timeout` seconds. Returns
## whether it became true.
func wait_until(condition: Callable, timeout: float = 5.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(timeout * 1000.0)
	while not condition.call():
		if Time.get_ticks_msec() > deadline:
			return false
		await tree.process_frame
	return true


## Waits for `sig` to fire, up to `timeout` seconds. Returns whether it fired.
func wait_signal(sig: Signal, timeout: float = 5.0) -> bool:
	var state := {"fired": false}
	var on_fire := func(_a: Variant = null, _b: Variant = null, _c: Variant = null, _d: Variant = null) -> void:
		state["fired"] = true
	sig.connect(on_fire, CONNECT_ONE_SHOT)
	var fired := await wait_until(func() -> bool: return state["fired"], timeout)
	if sig.is_connected(on_fire):
		sig.disconnect(on_fire)
	return fired


## A per-run scratch folder under user:// for this suite. It exists on return
## and is deleted when the run ends.
func temp_dir() -> String:
	var path := "user://wimi_test_run_%d/%s" % [OS.get_process_id(), (get_script() as Script).resource_path.get_file().get_basename()]
	DirAccess.make_dir_recursive_absolute(path)
	return path


## Called by the runner after each test: frees what add_node() added.
func _wimi_clean_up() -> void:
	for node in _nodes:
		if is_instance_valid(node):
			node.queue_free()
	_nodes.clear()


func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


func _distance(a: Variant, b: Variant) -> float:
	if _is_number(a) and _is_number(b):
		return absf(float(a) - float(b))
	if typeof(a) != typeof(b):
		return INF
	match typeof(a):
		TYPE_VECTOR2, TYPE_VECTOR2I:
			return Vector2(a).distance_to(Vector2(b))
		TYPE_VECTOR3, TYPE_VECTOR3I:
			return Vector3(a).distance_to(Vector3(b))
		TYPE_VECTOR4, TYPE_VECTOR4I:
			return Vector4(a).distance_to(Vector4(b))
		TYPE_COLOR:
			var ca: Color = a
			var cb: Color = b
			return Vector4(ca.r, ca.g, ca.b, ca.a).distance_to(Vector4(cb.r, cb.g, cb.b, cb.a))
	return 0.0 if a == b else INF


func _show(value: Variant) -> String:
	if typeof(value) == TYPE_STRING:
		return "\"%s\"" % value
	var text := str(value)
	return text if text.length() <= 200 else text.left(200) + "…"
