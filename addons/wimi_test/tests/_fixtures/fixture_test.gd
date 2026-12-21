extends WimiTestCase
## Fixture for runner_test.gd, never run directly (its folder starts with "_",
## so the default search skips it). Each test_ method below except the first
## must be reported as failed.


func test_passes() -> void:
	check(true, "fine")


func test_check_fails() -> void:
	check(false, "deliberate failure")


func test_script_error() -> void:
	var empty: Array = []
	var value: Variant = empty[3]
	check(value == null, "never reached with a value")


func test_script_error_in_coroutine() -> void:
	await frames(1)
	var empty: Array = []
	var value: Variant = empty[5]
	check(value == null, "after the error")


func test_hangs() -> void:
	# A minute of real time: a game timer runs out early under --fixed-fps.
	await wait_until(func() -> bool: return false, 60.0)
