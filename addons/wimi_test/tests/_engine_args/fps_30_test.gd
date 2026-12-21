extends "res://addons/wimi_test/tests/_engine_args/_frame_rate_case.gd"
## Fixture for runner_test.gd: runs in a child Godot with --fixed-fps 30, given
## as one string. The last two tests must be reported as failed.

const ENGINE_ARGS := "--fixed-fps 30"


func test_runs_at_30_fps() -> void:
	await check_frame_rate("fps_30", 30.0)


func test_fails_in_child() -> void:
	check(false, "deliberate failure in a child")


func test_script_error_in_child() -> void:
	var empty: Array = []
	var value: Variant = empty[7]
	check(value == null, "never reached with a value")
