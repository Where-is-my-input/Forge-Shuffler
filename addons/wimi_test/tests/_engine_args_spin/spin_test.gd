extends WimiTestCase
## Fixture for runner_test.gd: a child run that never returns and never awaits,
## so only killing its process stops it.

const ENGINE_ARGS := ["--fixed-fps", "60"]


func test_spins() -> void:
	while true:
		pass
