extends WimiNodeTestCase
## Checks WimiNodeTestCase from the inside: the runner puts it in the tree, and
## its helpers check and wait as WimiTestCase's do (they share the code). The
## deliberate failures go to a separate instance, so this suite still passes.


func test_runs_in_the_tree_under_the_root() -> void:
	check(is_inside_tree(), "the suite is in the tree")
	check(get_tree() == tree, "get_tree() is the runner's tree")
	check(get_parent() == tree.root, "the suite is a child of the root")
	check_eq(String(name), "wimi_node_test_case_test", "the suite node is named after its file")
	var child := Node2D.new()
	add_child(child)
	await frames(1)
	check(child.is_inside_tree(), "a child added with add_child() is in the tree")


func test_helpers_record_like_wimi_test_case() -> void:
	var inner := WimiNodeTestCase.new()
	inner.check(true, "true passes")
	inner.check(false, "false fails")
	inner.check_eq(2, 2.0, "int and float compare by value")
	inner.check_eq("a", "b", "strings differ")
	inner.check_ne(1, 1, "ne fails on equal values")
	inner.check_near(Vector2(1, 0), Vector2(1, 0.05), 0.1, "within tolerance")
	inner.check_has([1, 2], 3, "array lacks")
	inner.fail("explicit failure")
	check_eq(inner.checks, 8, "every helper counts a check")
	check_eq(inner.failures.size(), 5, "five deliberate failures")
	check(inner.failures[0].begins_with("false fails at wimi_node_test_case_test.gd:"), "a plain check keeps its label, with the file and line of the check")
	check_has(inner.failures[1], "expected \"b\"", "check_eq shows the expected value")
	check_eq(inner.time_limit, 0.0, "no time limit of its own by default")
	inner.free()


func test_waits_use_the_tree() -> void:
	var start := Engine.get_process_frames()
	await frames(2)
	check(Engine.get_process_frames() >= start + 2, "frames(2) waits two frames")
	await settle()
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = 0.05
	add_child(timer)
	timer.start()
	check(await wait_signal(timer.timeout, 2.0), "wait_signal sees a child timer fire")
	check(not await wait_until(func() -> bool: return false, 0.1), "wait_until gives up after its timeout")


func test_add_node_and_temp_dir() -> void:
	var added: Node = add_node(Node.new())
	check(added.get_parent() == tree.root, "add_node() puts a node under the root")
	var dir := temp_dir()
	check(DirAccess.dir_exists_absolute(dir), "temp_dir() exists")
	check_eq(dir.get_file(), "wimi_node_test_case_test", "temp_dir() is named after this suite")


func test_ordered_checks_signals_and_free_after() -> void:
	check_gt(2, 1, "gt")
	check_ge(2, 2, "ge")
	check_lt(1, 2, "lt")
	check_le(2.0, 2, "le")
	check_between(5, 1, 9, "between")
	var timer := Timer.new()
	free_after(timer)
	watch_signals(timer)
	timer.timeout.emit()
	check_signal(timer, "timeout", "the watched signal was seen")
	check_signal_count(timer, "timeout", 1, "once")
	check_signal_args(timer, "timeout", [], -1, "with no arguments")
	check_no_signal(timer, "ready", "and not another")
	var inner := WimiNodeTestCase.new()
	inner.check_gt(1, 2, "gt fails")
	check_eq(inner.failures.size(), 1, "a failed order check is recorded")
	inner.free()
