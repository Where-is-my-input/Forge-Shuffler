extends WimiTestCase
## Fixture for runner_test.gd: in a child run, a declared script error, and a
## node left on the root that logs one more as the child shuts down, when no
## test is running: only the child's log has it.

const ENGINE_ARGS := ["--fixed-fps", "120"]


class Strayer:
	extends Node

	func _exit_tree() -> void:
		var empty: Array = []
		var value: Variant = empty[6]
		print(value)


func test_declares_its_error() -> void:
	expect_script_error("Out of bounds get index '3'")
	var empty: Array = []
	var value: Variant = empty[3]
	check(value == null, "never reached")


func test_leaves_an_error_behind() -> void:
	tree.root.add_child(Strayer.new())
	check(true, "the test itself passes")
