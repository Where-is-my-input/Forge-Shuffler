extends "res://addons/wimi_test/tests/_engine_args/_frame_rate_case.gd"
## Fixture for runner_test.gd: runs in a child Godot with --fixed-fps 120.

const ENGINE_ARGS := ["--fixed-fps", "120"]


func test_runs_at_120_fps() -> void:
	await check_frame_rate("fps_120", 120.0)
