extends WimiTestCase
## Fixture for suite_runner_test.gd, run inside _in_game/game.tscn: passes, and
## leaves a node and a file for the clean-up.

var _set_up := 0


func before_each() -> void:
	await frames(1)
	_set_up += 1


func after_each() -> void:
	check_eq(_set_up, 1, "before_each ran once, on this test's own instance")


func test_sees_the_running_game() -> void:
	# By its file: beside an autoload called Game, the scene is renamed.
	check(tree.current_scene != null and tree.current_scene.scene_file_path == "res://addons/wimi_test/tests/_in_game/game.tscn",
			"the game's scene is running")


func test_leaves_things_behind() -> void:
	add_node(Node.new())
	var file := FileAccess.open(temp_dir().path_join("left.txt"), FileAccess.WRITE)
	check(file != null, "a file in temp_dir()")
	file.close()
