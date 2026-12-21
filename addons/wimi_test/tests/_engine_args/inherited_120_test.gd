extends "res://addons/wimi_test/tests/_engine_args/_base_120.gd"
## Fixture for runner_test.gd: inherits ENGINE_ARGS, so it shares the child of
## fps_120_test.gd.


func test_inherits_120() -> void:
	await check_frame_rate("inherited_120", 120.0)
