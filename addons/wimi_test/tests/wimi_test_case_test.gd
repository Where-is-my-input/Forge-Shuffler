extends WimiTestCase
## Checks the WimiTestCase helpers themselves, on a separate instance so its
## deliberate failures do not fail this suite.


func test_check_helpers_record_failures() -> void:
	var inner := WimiTestCase.new()
	inner.check(true, "true passes")
	inner.check(false, "false fails")
	inner.check_eq(2, 2.0, "int and float compare by value")
	inner.check_eq("a", "b", "strings differ")
	inner.check_eq(1, "1", "different types never match")
	inner.check_ne(1, 2, "ne passes")
	inner.check_near(1.0, 1.05, 0.1, "within tolerance")
	inner.check_near(Vector3(1, 0, 0), Vector3(1, 0, 0.5), 0.1, "vector too far")
	inner.check_has([1, 2, 3], 2, "array has")
	inner.check_has({"k": 1}, "k", "dictionary has key")
	inner.check_has("hello world", "world", "string has")
	inner.check_has(PackedStringArray(["x"]), "y", "packed array lacks")
	check_eq(inner.checks, 12, "every helper counts a check")
	check_eq(inner.failures.size(), 5, "five deliberate failures")
	check(inner.failures[0].begins_with("false fails at "), "plain check keeps its label")
	check_has(inner.failures[1], "expected \"b\"", "check_eq shows the expected value")


func test_frames_and_wait_until() -> void:
	var start := Engine.get_process_frames()
	await frames(3)
	check(Engine.get_process_frames() >= start + 3, "frames(3) waits three frames")
	var counter := {"n": 0}
	var bump := func() -> bool:
		counter["n"] += 1
		return counter["n"] >= 4
	var became := await wait_until(bump, 2.0)
	check(became, "wait_until returns true once the condition holds")
	var never := await wait_until(func() -> bool: return false, 0.1)
	check(not never, "wait_until gives up after its timeout")


func test_wait_signal() -> void:
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = 0.05
	add_node(timer)
	timer.start()
	check(await wait_signal(timer.timeout, 2.0), "a timer's timeout arrives")
	var idle := Timer.new()
	add_node(idle)
	check(not await wait_signal(idle.timeout, 0.1), "a stopped timer never fires")


func test_add_node_is_freed_after_the_test() -> void:
	var node := Node.new()
	node.name = "WimiTestProbe"
	add_node(node)
	check(node.is_inside_tree(), "add_node puts the node in the tree")


func test_temp_dir_exists() -> void:
	var dir := temp_dir()
	check(DirAccess.dir_exists_absolute(dir), "temp_dir() is created")
	var file := FileAccess.open(dir.path_join("probe.txt"), FileAccess.WRITE)
	check(file != null, "temp_dir() is writable")


func test_ordered_checks() -> void:
	var inner := WimiTestCase.new()
	inner.check_gt(2, 1, "gt passes")
	inner.check_gt(1, 1, "gt fails on equal")
	inner.check_ge(1, 1.0, "ge passes on equal, int and float")
	inner.check_lt(0.5, 1, "lt passes")
	inner.check_le(2, 1, "le fails")
	inner.check_gt("b", &"a", "text compares with text")
	inner.check_lt(1, "2", "a number and a text never compare")
	inner.check_between(5, 0, 10, "between passes")
	inner.check_between(10, 0, 10, "between includes its ends")
	inner.check_between(10.5, 0, 10, "between fails past the top")
	check_eq(inner.checks, 10, "each counts a check")
	check_eq(inner.failures.size(), 4, "four deliberate failures")
	check_has(inner.failures[0], "1 > 1", "a failed order shows both sides")


func test_text_compares_with_string_names() -> void:
	var inner := WimiTestCase.new()
	inner.check_eq(&"walk", "walk", "a StringName equals its String")
	inner.check_ne(&"walk", "run", "and not another")
	inner.check_eq(&"walk", "run", "different text fails")
	check_eq(inner.failures.size(), 1, "only the different text fails")


func test_check_near_with_a_box_tolerance() -> void:
	var inner := WimiTestCase.new()
	# 0.009 off on each axis: inside a 0.01 box, outside a 0.01 sphere.
	inner.check_near(Vector3(1.009, 2.009, 3.009), Vector3(1, 2, 3), Vector3.ONE * 0.01, "inside the box")
	inner.check_near(Vector3(1.009, 2.009, 3.009), Vector3(1, 2, 3), 0.01, "outside the sphere")
	inner.check_near(Vector3(1, 2, 3.02), Vector3(1, 2, 3), Vector3.ONE * 0.01, "past the box on one axis")
	inner.check_near(Vector2(1, 1), Vector2(1, 1.5), Vector2(0, 0.5), "each axis its own tolerance")
	inner.check_near(Vector3(1, 2, 3), Vector3(1, 2, 3), Vector2.ONE, "a tolerance of another kind fails")
	check_eq(inner.failures.size(), 3, "three deliberate failures")
	check_has(inner.failures[0], "outside the sphere", "a float tolerance is still a distance")


func test_free_after() -> void:
	var inner := WimiTestCase.new()
	inner.tree = tree
	var loose: Node = inner.free_after(Node.new())
	var in_tree := Node.new()
	inner.free_after(in_tree)
	tree.root.add_child(in_tree)
	var plain: Object = inner.free_after(Object.new())
	inner._wimi_clean_up()
	check(not is_instance_valid(loose), "a node outside the tree is freed at once")
	check(not is_instance_valid(plain), "so is a plain Object")
	check(is_instance_valid(in_tree) and in_tree.is_queued_for_deletion(), "a node in the tree is queued for freeing")
	await frames(1)
	check(not is_instance_valid(in_tree), "and gone a frame later")


class Emitter:
	extends RefCounted
	signal moved(to: Vector2, speed: float)
	signal stopped


func test_signal_watching() -> void:
	var inner := WimiTestCase.new()
	var emitter := Emitter.new()
	inner.watch_signals(emitter)
	check_eq(inner.signal_count(emitter, &"moved"), 0, "nothing yet")
	emitter.moved.emit(Vector2(1, 2), 3.0)
	emitter.moved.emit(Vector2(4, 5), 6)
	check_eq(inner.signal_count(emitter, &"moved"), 2, "two emissions counted")
	check_eq(inner.signal_args(emitter, &"moved"), [Vector2(4, 5), 6], "the last one's arguments")
	check_eq(inner.signal_args(emitter, &"moved", 0), [Vector2(1, 2), 3.0], "the first one's")
	check(inner.signal_args(emitter, &"stopped") == null, "none for a signal never emitted")
	check_eq(inner.signal_count(emitter, &"no_such_signal"), -1, "-1 for no such signal")
	check_eq(inner.signal_count(Emitter.new(), &"moved"), -1, "-1 for an object not watched")
	inner.check_signal(emitter, &"moved", "moved was emitted")
	inner.check_no_signal(emitter, &"stopped", "stopped was not")
	inner.check_signal_count(emitter, &"moved", 2, "twice")
	inner.check_signal_args(emitter, &"moved", [Vector2(4, 5), 6.0], -1, "an int and a float compare by value")
	inner.check_signal_args(emitter, &"moved", [Vector2(1, 2), 3], 0, "the first emission's")
	check_eq(inner.failures.size(), 0, "the right checks pass")
	inner.check_signal(emitter, &"stopped", "never emitted")
	inner.check_no_signal(emitter, &"moved", "emitted after all")
	inner.check_signal_count(emitter, &"moved", 1, "not once")
	inner.check_signal_args(emitter, &"moved", [Vector2(1, 2), 3.0], -1, "the last emission differs")
	inner.check_signal_args(emitter, &"stopped", [], -1, "no emission to compare")
	inner.check_signal(Emitter.new(), &"moved", "not watched")
	inner.check_signal(emitter, &"no_such_signal", "no such signal")
	check_eq(inner.failures.size(), 7, "the wrong ones fail")
	check_eq(inner.checks, 12, "each counts one check")
	check_has(inner.failures[5], "not watched", "an unwatched object is named as such")
	inner._wimi_clean_up()
	emitter.moved.emit(Vector2.ZERO, 0.0)
	check_eq(inner.signal_count(emitter, &"moved"), -1, "the test's end stops the watching")
	check_eq(emitter.moved.get_connections().size(), 0, "nothing is left connected")


func test_a_failed_check_names_its_line() -> void:
	var inner := WimiTestCase.new()
	var line := _line_here() + 1
	inner.check_eq(1, 2, "one is not two")
	inner.fail("by hand")
	check_eq(inner.failures[0], "one is not two (expected 2, got 1) at wimi_test_case_test.gd:%d" % line,
			"the file and line of the check, not of WimiTestCase")
	check(inner.failures[1].ends_with("wimi_test_case_test.gd:%d" % (line + 1)), "fail() names its line too")
	var bare := WimiTestCase.new()
	bare.check_eq(1, 2)
	check(bare.failures[0].begins_with("(expected 2, got 1) at "), "no label: no space before the values")


## The line this is called from.
func _line_here() -> int:
	return Engine.capture_script_backtraces()[0].get_frame_line(1)


func test_who_draws_names_what_draws_again() -> void:
	var root := Control.new()
	var still := ColorRect.new()
	still.name = "Still"
	still.size = Vector2(10, 10)
	var busy := ColorRect.new()
	busy.name = "Busy"
	busy.size = Vector2(10, 10)
	root.add_child(still)
	root.add_child(busy)
	add_node(root)
	await frames(3)
	check_eq(await who_draws(root, 5), PackedStringArray(), "nothing changes, nobody draws")
	tree.process_frame.connect(busy.queue_redraw)
	var drew := await who_draws(root, 5)
	tree.process_frame.disconnect(busy.queue_redraw)
	check_eq(drew, PackedStringArray(["Busy"]), "one draws every frame, and only it is named")
	check_eq(busy.draw.get_connections().size(), 0, "and nothing goes on listening")
