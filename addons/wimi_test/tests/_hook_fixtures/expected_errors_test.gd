extends WimiTestCase
## Fixture for suite_hooks_test.gd: script errors a test declares, and ones it
## doesn't.


func test_a_declared_error_passes() -> void:
	expect_script_error("Out of bounds get index '3'")
	var empty: Array = []
	var value: Variant = empty[3]
	check(value == null, "never reached")


func test_a_declared_error_that_never_comes_fails() -> void:
	expect_script_error("an error that is never logged")
	check(true, "fine")


func test_an_undeclared_error_still_fails() -> void:
	expect_script_error("some other error")
	var empty: Array = []
	var value: Variant = empty[7]
	check(value == null, "never reached")
