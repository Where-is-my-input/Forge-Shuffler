extends WimiTestCase
## Fixture for suite_hooks_test.gd, never run directly (its folder starts with
## "_"). before_all builds things once; each test's fresh instance starts from
## them; after_all runs once, after the last test.

var built: Array = []
var counter := 0
var made_once: Node
var made_in_test: Node


func before_all() -> void:
	print("HOOK before_all")
	await frames(1)
	built.append("from before_all")
	counter = 5
	made_once = add_node(Node.new())
	made_once.name = "MadeOnce"


func test_a_sees_what_before_all_made() -> void:
	print("HOOK test_a")
	check_eq(built, ["from before_all"], "the array before_all filled")
	check_eq(counter, 5, "the number before_all set")
	check(is_instance_valid(made_once) and made_once.is_inside_tree(), "the node before_all added")
	built.append("from test_a")
	counter = 99


func test_b_shares_objects_but_not_numbers() -> void:
	print("HOOK test_b")
	check_eq(built, ["from before_all", "from test_a"], "the array is shared")
	check_eq(counter, 5, "a number set by a test is not")
	check(is_instance_valid(made_once), "the node outlives each test")
	made_in_test = add_node(Node.new())


func after_all() -> void:
	check(is_instance_valid(made_once), "the node is there for after_all")
	print("HOOK after_all saw %d" % built.size())


# Helpers a GUT suite might well have: WimiTestCase keeps its own under
# _wimi_ names, so these compile.
func _show(value: int) -> String:
	return str(value)


func _distance(a: Vector3, b: Vector3) -> float:
	return a.distance_to(b)
