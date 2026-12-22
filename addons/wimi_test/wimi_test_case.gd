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
## temp_dir() are deleted when the run ends. A suite whose tests must be in the
## scene tree themselves extends WimiNodeTestCase instead.
##
## A suite that needs engine flags of its own (a frame rate, say) declares
## them, const ENGINE_ARGS := ["--fixed-fps", "120"], and runs in a child
## Godot with them after the run's own (see run_tests.gd).

## The running SceneTree (the runner itself). Use it for frames and timers.
var tree: SceneTree
## One message per failed check, in order.
var failures: PackedStringArray = []
## How many checks ran.
var checks: int = 0
## Seconds each of this suite's tests may take before it fails as a hang. 0
## uses the runner's --timeout (60 s by default). Set it in _init().
var time_limit: float = 0.0

var _wimi_nodes: Array[Node] = []


## Runs once before the suite's first test, on an instance of its own. May be
## a coroutine. A suite that declares it hands each test's fresh instance the
## members as before_all left them (objects, arrays and dictionaries shared,
## not copied), so costly set-up is built once. Nodes it gives to add_node()
## are freed after after_all.
func before_all() -> void:
	pass


## Runs before each test_ method. May be a coroutine.
func before_each() -> void:
	pass


## Runs after each test_ method, even when it failed. May be a coroutine.
func after_each() -> void:
	pass


## Runs once after the suite's last test, on before_all's instance. May be a
## coroutine.
func after_all() -> void:
	pass


## Passes when `condition` is true.
func check(condition: bool, label: String = "") -> bool:
	checks += 1
	if not condition:
		_wimi_failed(label if label != "" else "check failed")
	return condition


## Passes when `actual == expected`. Ints and floats compare by value, and a
## String and a StringName by their text.
func check_eq(actual: Variant, expected: Variant, label: String = "") -> bool:
	checks += 1
	var same_kind := _wimi_same_kind(actual, expected)
	if same_kind and actual == expected:
		return true
	_wimi_failed("%s (expected %s, got %s)" % [label, _wimi_show(expected), _wimi_show(actual)])
	return false


## Passes when `actual != expected`.
func check_ne(actual: Variant, expected: Variant, label: String = "") -> bool:
	checks += 1
	var same_kind := _wimi_same_kind(actual, expected)
	if not same_kind or actual != expected:
		return true
	_wimi_failed("%s (did not expect %s)" % [label, _wimi_show(actual)])
	return false


## Passes when `actual` is within `tolerance` of `expected`. Works for floats,
## ints, Vector2/3/4 and Color (distance between them). A vector `tolerance`
## of the same kind as `actual` is a box instead: each component within its own
## (Vector3.ONE * 0.01 lets x, y and z each be 0.01 off).
func check_near(actual: Variant, expected: Variant, tolerance: Variant = 0.0001, label: String = "") -> bool:
	checks += 1
	if _wimi_is_vector(tolerance):
		if typeof(actual) == typeof(expected) and typeof(actual) == typeof(tolerance) \
				and _wimi_within_box(actual, expected, tolerance):
			return true
	elif _wimi_distance(actual, expected) <= float(tolerance):
		return true
	_wimi_failed("%s (expected %s ± %s, got %s)" % [label, _wimi_show(expected), tolerance, _wimi_show(actual)])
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
		_wimi_failed("%s (%s not in %s)" % [label, _wimi_show(item), _wimi_show(container)])
	return found


## Records a failure.
func fail(label: String) -> void:
	checks += 1
	_wimi_failed(label)


## Passes when `actual > expected`. Both must be numbers (int and float mix),
## both text (String and StringName mix), or both the same type.
func check_gt(actual: Variant, expected: Variant, label: String = "") -> bool:
	return _wimi_check_order(actual, expected, ">", label)


## Passes when `actual >= expected`. Same types as check_gt.
func check_ge(actual: Variant, expected: Variant, label: String = "") -> bool:
	return _wimi_check_order(actual, expected, ">=", label)


## Passes when `actual < expected`. Same types as check_gt.
func check_lt(actual: Variant, expected: Variant, label: String = "") -> bool:
	return _wimi_check_order(actual, expected, "<", label)


## Passes when `actual <= expected`. Same types as check_gt.
func check_le(actual: Variant, expected: Variant, label: String = "") -> bool:
	return _wimi_check_order(actual, expected, "<=", label)


## Passes when `low <= actual <= high` (both ends included).
func check_between(actual: Variant, low: Variant, high: Variant, label: String = "") -> bool:
	checks += 1
	if _wimi_same_kind(actual, low) and _wimi_same_kind(actual, high) \
			and _wimi_plain(actual) >= _wimi_plain(low) and _wimi_plain(actual) <= _wimi_plain(high):
		return true
	_wimi_failed("%s (expected %s between %s and %s)" % [label, _wimi_show(actual), _wimi_show(low), _wimi_show(high)])
	return false


# --- Signals -----------------------------------------------------------------

## For each watched object: {signal name: [the arguments of each emission]}.
var _wimi_watched: Dictionary = {}
## [signal, callable] pairs to disconnect after the test.
var _wimi_watch_links: Array = []


## Starts recording every signal `object` emits, with its arguments, until the
## test ends. Then check_signal and the rest, or signal_count and signal_args.
func watch_signals(object: Object) -> void:
	if _wimi_watched.has(object):
		return
	var log := {}
	_wimi_watched[object] = log
	for entry in object.get_signal_list():
		var name: StringName = entry["name"]
		var emissions: Array = []
		log[name] = emissions
		var record := func(...args: Array) -> void:
			emissions.append(args)
		var sig := Signal(object, name)
		sig.connect(record)
		_wimi_watch_links.append([sig, record])


## How many times watched `object` emitted `signal_name`; -1 when it isn't
## watched or has no such signal.
func signal_count(object: Object, signal_name: StringName) -> int:
	var emissions: Variant = _wimi_emissions(object, signal_name)
	return -1 if emissions == null else (emissions as Array).size()


## The arguments of emission `index` of `signal_name` by watched `object` (the
## last one by default), or null when there is none.
func signal_args(object: Object, signal_name: StringName, index: int = -1) -> Variant:
	var emissions: Variant = _wimi_emissions(object, signal_name)
	if emissions == null or (emissions as Array).is_empty():
		return null
	var all: Array = emissions
	if index < 0:
		index += all.size()
	return all[index] if index >= 0 and index < all.size() else null


## Passes when watched `object` emitted `signal_name` at least once.
func check_signal(object: Object, signal_name: StringName, label: String = "") -> bool:
	var count := _wimi_watched_count(object, signal_name, label)
	if count < 0:
		return false
	if count > 0:
		return true
	_wimi_failed("%s (%s was not emitted)" % [label, signal_name])
	return false


## Passes when watched `object` never emitted `signal_name`.
func check_no_signal(object: Object, signal_name: StringName, label: String = "") -> bool:
	var count := _wimi_watched_count(object, signal_name, label)
	if count < 0:
		return false
	if count == 0:
		return true
	_wimi_failed("%s (%s was emitted %d times)" % [label, signal_name, count])
	return false


## Passes when watched `object` emitted `signal_name` exactly `times` times.
func check_signal_count(object: Object, signal_name: StringName, times: int, label: String = "") -> bool:
	var count := _wimi_watched_count(object, signal_name, label)
	if count < 0:
		return false
	if count == times:
		return true
	_wimi_failed("%s (%s emitted %d times, expected %d)" % [label, signal_name, count, times])
	return false


## Passes when watched `object` emitted `signal_name` and emission `index` (the
## last one by default) carried `args`, compared as check_eq does, item by item.
func check_signal_args(object: Object, signal_name: StringName, args: Array, index: int = -1, label: String = "") -> bool:
	var count := _wimi_watched_count(object, signal_name, label)
	if count < 0:
		return false
	if count == 0:
		_wimi_failed("%s (%s was not emitted)" % [label, signal_name])
		return false
	var got: Variant = signal_args(object, signal_name, index)
	if got != null and _wimi_deep_equal(got, args):
		return true
	_wimi_failed("%s (%s emitted with %s, expected %s)" % [label, signal_name, _wimi_show(got), _wimi_show(args)])
	return false


# --- Expected errors ---------------------------------------------------------

var _wimi_expected_errors: PackedStringArray = []


## Declares that this test will log a SCRIPT ERROR whose text contains `text`
## (its message, or the file:line it names). The first such error is then not
## a failure; the test fails if none comes. Call it once per error expected.
func expect_script_error(text: String) -> void:
	_wimi_expected_errors.append(text)


## Called by the runner after each test with the errors it logged: takes out
## the ones the test expected and returns the rest, plus a failure for each
## expected error that never came.
func _wimi_unexpected_errors(errors: PackedStringArray) -> PackedStringArray:
	var left := errors.duplicate()
	var missing: PackedStringArray = []
	for text in _wimi_expected_errors:
		var found := -1
		for i in left.size():
			if left[i].contains(text):
				found = i
				break
		if found >= 0:
			left.remove_at(found)
		else:
			missing.append("expected a script error containing \"%s\"; none was logged" % text)
	_wimi_expected_errors.clear()
	_wimi_expected_seen = errors.size() - left.size()
	left.append_array(missing)
	return left


## How many logged errors the last _wimi_unexpected_errors() took out as expected.
var _wimi_expected_seen: int = 0


## Frees `object` after the test without putting it in the tree: a Node still
## outside the tree then (or never added) is freed at once, one inside it is
## queued for freeing like add_node()'s. Returns `object`.
func free_after(object: Object) -> Object:
	_wimi_objects.append(object)
	return object


var _wimi_objects: Array[Object] = []


## Adds `node` under the tree root; it is freed after the test.
func add_node(node: Node) -> Node:
	_wimi_nodes.append(node)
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


## Watches `root` and every CanvasItem under it for `count` frames and names who
## draws again (paths from `root`, "." for itself), for a screen where nothing
## changes: `check_eq(await who_draws(hud), PackedStringArray())`. A control
## that isn't visible never draws.
func who_draws(root: Node, count: int = 20) -> PackedStringArray:
	var drew := {}
	var heard: Array = []
	for node: Node in [root] + root.find_children("*", "CanvasItem", true, false):
		var item := node as CanvasItem
		if item == null:
			continue
		var path := str(root.get_path_to(item))
		var hear := func() -> void: drew[path] = true
		item.draw.connect(hear)
		heard.append([item, hear])
	await frames(count)
	for pair: Array in heard:
		if is_instance_valid(pair[0]):
			(pair[0] as CanvasItem).draw.disconnect(pair[1])
	return PackedStringArray(drew.keys())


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
	return _make_temp_dir(get_script() as Script)


## The per-run scratch folder for the suite `script`, made if missing.
static func _make_temp_dir(script: Script) -> String:
	var path := "user://wimi_test_run_%d/%s" % [OS.get_process_id(), script.resource_path.get_file().get_basename()]
	DirAccess.make_dir_recursive_absolute(path)
	return path


## Called by the runner after each test: frees what add_node() added.
func _wimi_clean_up() -> void:
	# (and what free_after() was given, and stops watching signals)
	for link: Array in _wimi_watch_links:
		var sig: Signal = link[0]
		if not sig.is_null() and sig.is_connected(link[1]):
			sig.disconnect(link[1])
	_wimi_watch_links.clear()
	_wimi_watched.clear()
	for node in _wimi_nodes:
		if is_instance_valid(node):
			node.queue_free()
	_wimi_nodes.clear()
	for object in _wimi_objects:
		if not is_instance_valid(object) or object is RefCounted:
			continue
		var node := object as Node
		if node != null and node.is_inside_tree():
			node.queue_free()
		else:
			object.free()
	_wimi_objects.clear()


func _wimi_is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


func _wimi_is_text(value: Variant) -> bool:
	return typeof(value) == TYPE_STRING or typeof(value) == TYPE_STRING_NAME


func _wimi_is_vector(value: Variant) -> bool:
	return typeof(value) in [TYPE_VECTOR2, TYPE_VECTOR2I, TYPE_VECTOR3, TYPE_VECTOR3I, TYPE_VECTOR4, TYPE_VECTOR4I]


## Whether check_eq and the ordered checks may compare `a` and `b`: the same
## type, two numbers or two texts.
func _wimi_same_kind(a: Variant, b: Variant) -> bool:
	return typeof(a) == typeof(b) or (_wimi_is_number(a) and _wimi_is_number(b)) or (_wimi_is_text(a) and _wimi_is_text(b))


## Whether each component of `actual` is within that of `tolerance` of `expected`'s.
func _wimi_within_box(actual: Variant, expected: Variant, tolerance: Variant) -> bool:
	var lower: Variant = expected - tolerance
	var upper: Variant = expected + tolerance
	return actual.clamp(lower, upper) == actual


func _wimi_check_order(actual: Variant, expected: Variant, op: String, label: String) -> bool:
	checks += 1
	var ok := false
	if _wimi_same_kind(actual, expected):
		var a: Variant = _wimi_plain(actual)
		var b: Variant = _wimi_plain(expected)
		match op:
			">":
				ok = a > b
			">=":
				ok = a >= b
			"<":
				ok = a < b
			"<=":
				ok = a <= b
	if ok:
		return true
	_wimi_failed("%s (expected %s %s %s)" % [label, _wimi_show(actual), op, _wimi_show(expected)])
	return false


## `value`, with a StringName as its String (they don't order against each other).
func _wimi_plain(value: Variant) -> Variant:
	return String(value) if typeof(value) == TYPE_STRING_NAME else value


## The recorded emissions of `signal_name` by watched `object`, or null.
func _wimi_emissions(object: Object, signal_name: StringName) -> Variant:
	if not _wimi_watched.has(object):
		return null
	return (_wimi_watched[object] as Dictionary).get(signal_name)


## signal_count(), recording a failed check when it is -1 and counting one
## check either way.
func _wimi_watched_count(object: Object, signal_name: StringName, label: String) -> int:
	checks += 1
	if not _wimi_watched.has(object):
		_wimi_failed("%s (%s is not watched: call watch_signals() first)" % [label, _wimi_show(object)])
		return -1
	var count := signal_count(object, signal_name)
	if count < 0:
		_wimi_failed("%s (%s has no signal %s)" % [label, _wimi_show(object), signal_name])
	return count


## check_eq's equality, item by item through arrays and dictionaries.
func _wimi_deep_equal(a: Variant, b: Variant) -> bool:
	if typeof(a) == TYPE_ARRAY and typeof(b) == TYPE_ARRAY:
		var aa: Array = a
		var bb: Array = b
		if aa.size() != bb.size():
			return false
		for i in aa.size():
			if not _wimi_deep_equal(aa[i], bb[i]):
				return false
		return true
	if typeof(a) == TYPE_DICTIONARY and typeof(b) == TYPE_DICTIONARY:
		var da: Dictionary = a
		var db: Dictionary = b
		if da.size() != db.size():
			return false
		for key: Variant in da:
			if not db.has(key) or not _wimi_deep_equal(da[key], db[key]):
				return false
		return true
	return _wimi_same_kind(a, b) and a == b


func _wimi_distance(a: Variant, b: Variant) -> float:
	if _wimi_is_number(a) and _wimi_is_number(b):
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


func _wimi_show(value: Variant) -> String:
	if typeof(value) == TYPE_STRING:
		return "\"%s\"" % value
	var text := str(value)
	return text if text.length() <= 200 else text.left(200) + "…"


## Records a failed check, with the file and line of the test code that made
## it (the first frame outside WimiTestCase and its kin).
func _wimi_failed(message: String) -> void:
	for backtrace in Engine.capture_script_backtraces():
		for i in backtrace.get_frame_count():
			var file := backtrace.get_frame_file(i)
			if file.begins_with("res://addons/wimi_test/wimi_"):
				continue
			# No label: the message starts with its " (expected ...)", no space first.
			failures.append("%s at %s:%d" % [message.lstrip(" "), file.get_file(), backtrace.get_frame_line(i)])
			return
	failures.append(message)
