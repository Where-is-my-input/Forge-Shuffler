extends WimiNodeTestCase
## Fixture for runner_test.gd, never run directly (its folder starts with "_").
## A game's shared base for its suites: a before_each and no tests of its own,
## so the runner skips this file and runs run_fixture_test.gd, which extends it.

var prepared := false


func before_each() -> void:
	await frames(1)
	prepared = is_inside_tree()
