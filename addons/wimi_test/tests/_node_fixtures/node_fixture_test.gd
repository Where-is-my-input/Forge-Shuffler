extends WimiNodeTestCase
## Fixture for runner_test.gd, never run directly (its folder starts with "_").
## The runner gives it --timeout=1; this suite's own time_limit is longer. Each
## test_ method below from test_check_fails on must be reported as failed.

static var _child_id := 0


func _init() -> void:
	time_limit = 3.0


func test_in_the_tree() -> void:
	check(is_inside_tree(), "the suite is in the tree")
	check(get_tree() == tree, "get_tree() is the runner")
	check(get_parent() == tree.root, "the suite is under the root")
	var child := Node.new()
	add_child(child)
	_child_id = child.get_instance_id()


func test_children_go_with_the_suite() -> void:
	check(_child_id != 0 and not is_instance_id_valid(_child_id), "the last test's child was freed with its suite")


func test_outlasts_the_runner_timeout() -> void:
	var until := Time.get_ticks_msec() + 1500
	check(await wait_until(func() -> bool: return Time.get_ticks_msec() >= until, 5.0), "waited past the runner's --timeout")


func test_check_fails() -> void:
	check(false, "deliberate node failure")


func test_script_error_in_coroutine() -> void:
	await frames(1)
	var empty: Array = []
	var value: Variant = empty[4]
	check(value == null, "after the error")


func test_hangs() -> void:
	# A minute of real time: a game timer runs out early under --fixed-fps.
	await wait_until(func() -> bool: return false, 60.0)
