extends WimiNodeTestCase
## Fixture for runner_test.gd, never run directly (its folder starts with "_").
## A node suite with before_all/after_all and an expected script error: all of
## it passes. before_all's instance is in the tree, its members reach each
## test, and the node it made is freed after after_all.

var built: Array = []
var counter := 0
var made_once: Node


func before_all() -> void:
	print("NODE HOOK before_all, in the tree: ", is_inside_tree())
	await frames(1)
	built.append("from before_all")
	counter = 5
	made_once = Node.new()
	add_child(made_once)


func test_a_sees_what_before_all_made() -> void:
	check_eq(built, ["from before_all"], "the array before_all filled")
	check_eq(counter, 5, "the number before_all set")
	check(is_instance_valid(made_once) and made_once.is_inside_tree(), "the node before_all added is in the tree")
	built.append("from test_a")
	counter = 99


func test_b_shares_objects_but_not_numbers() -> void:
	check_eq(built, ["from before_all", "from test_a"], "the array is shared")
	check_eq(counter, 5, "a number set by a test is not")


func test_a_declared_script_error_passes() -> void:
	expect_script_error("Out of bounds get index '9'")
	var empty: Array = []
	var value: Variant = empty[9]
	check(value == null, "the test goes on after the error")


func after_all() -> void:
	check(is_instance_valid(made_once), "the node is there for after_all")
	print("NODE HOOK after_all saw %d" % built.size())
