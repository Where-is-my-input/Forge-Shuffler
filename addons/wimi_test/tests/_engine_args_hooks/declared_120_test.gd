extends WimiTestCase
## Fixture for runner_test.gd: a declared script error in a child run.

const ENGINE_ARGS := ["--fixed-fps", "120"]


func test_declares_its_error_in_the_child() -> void:
	expect_script_error("Out of bounds get index '3'")
	var empty: Array = []
	var value: Variant = empty[3]
	check(value == null, "never reached")
