extends WimiTestCase
## Fixture for runner_test.gd: asks for no flags, so it runs in the runner's
## own process.


func test_runs_here() -> void:
	print("PID plain %d" % OS.get_process_id())
	check(true, "fine")
