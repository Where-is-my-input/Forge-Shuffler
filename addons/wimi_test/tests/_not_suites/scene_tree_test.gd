extends SceneTree
## Fixture for runner_test.gd, never run directly (its folder starts with "_").
## An older `extends SceneTree` test with a suite's name: the runner must skip
## it without making an instance.


func _init() -> void:
	print("NOT A SUITE: scene_tree_test.gd was instantiated")
