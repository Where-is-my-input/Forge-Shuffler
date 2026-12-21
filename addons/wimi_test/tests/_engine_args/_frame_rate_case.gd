extends WimiTestCase
## Base of the fixtures that check a child run's frame rate (runner_test.gd).
## Its folder starts with "_", so the default search never runs them.


## Prints "PID <tag> <process id>" for runner_test.gd, then checks a frame
## lasts 1/fps s, which only --fixed-fps <fps> gives.
func check_frame_rate(tag: String, fps: float) -> void:
	print("PID %s %d" % [tag, OS.get_process_id()])
	await frames(2)
	check_near(tree.root.get_process_delta_time(), 1.0 / fps, 1e-6, "a frame lasts 1/%d s" % fps)
