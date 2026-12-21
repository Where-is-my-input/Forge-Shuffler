extends WimiNodeTestCase
## Fixture for runner_test.gd: a node suite in a child run, with before_all,
## after_all, a time_limit above the runner's --timeout=2 and a declared
## script error.

const ENGINE_ARGS := ["--fixed-fps", "120"]

var made: Array[String] = []


func _init() -> void:
	time_limit = 8.0


func before_all() -> void:
	print("CHILD HOOK before_all, in the tree: %s" % is_inside_tree())
	made.append("before_all")


func after_all() -> void:
	print("CHILD HOOK after_all saw %d" % made.size())


func test_runs_in_the_tree_at_120_fps() -> void:
	await frames(2)
	check(is_inside_tree(), "the suite is in the tree")
	check_eq(made, ["before_all"] as Array[String], "before_all's member is handed over")
	check_near(get_process_delta_time(), 1.0 / 120.0, 1e-6, "a frame lasts 1/120 s")


func test_outlasts_the_runner_timeout() -> void:
	var until := Time.get_ticks_msec() + 2500
	check(await wait_until(func() -> bool: return Time.get_ticks_msec() >= until, 6.0), "2.5 s passed")


func test_declares_its_error_in_a_node_suite() -> void:
	expect_script_error("Out of bounds get index '5'")
	var empty: Array = []
	var value: Variant = empty[5]
	check(value == null, "never reached")
