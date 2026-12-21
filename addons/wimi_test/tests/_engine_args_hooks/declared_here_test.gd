extends WimiTestCase
## Fixture for runner_test.gd: a declared script error in the runner's own
## process, so the count adds up across it and the child.


func test_declares_its_error_here() -> void:
	expect_script_error("Out of bounds get index '2'")
	var empty: Array = []
	var value: Variant = empty[2]
	check(value == null, "never reached")
