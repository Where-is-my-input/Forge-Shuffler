extends WimiTestCase
## Fixture for suite_hooks_test.gd: before_all fails, so its tests never run.


func before_all() -> void:
	check(false, "deliberate set-up failure")


func test_one() -> void:
	print("HOOK should not run")


func test_two() -> void:
	print("HOOK should not run")
