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
	check(inner.failures[0] == "false fails", "plain check keeps its label")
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
