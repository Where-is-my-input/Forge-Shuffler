extends WimiTestCase
## Fixture for suite_hooks_test.gd: its test passes, its after_all fails.


func test_passes_before_a_failing_after_all() -> void:
	check(true, "fine")


func after_all() -> void:
	check(false, "deliberate tear-down failure")
