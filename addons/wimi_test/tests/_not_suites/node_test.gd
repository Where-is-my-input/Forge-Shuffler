extends Node
## Fixture for runner_test.gd, never run directly (its folder starts with "_").
## A script with a suite's name that is not a WimiTestCase: the runner must
## skip it without making an instance.


func _init() -> void:
	print("NOT A SUITE: node_test.gd was instantiated")
