extends Node
## A running game for suite_runner_test.gd: a scene of its own, no --script. It
## runs each suite named with --suite= from _ready(), as a --selftest argument
## would, prints what WimiSuiteRunner returned as JSON on one "GAME" line each,
## and quits with 0 only when all passed.

var _frames := 0


func _process(_delta: float) -> void:
	_frames += 1


func _ready() -> void:
	var ok := true
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--suite="):
			continue
		var path := arg.trim_prefix("--suite=")
		var before := get_tree().root.get_child_count()
		var runner := WimiSuiteRunner.new(get_tree())
		runner.timeout = 2.0
		runner.print_lines = false
		var result := await runner.run(load(path) as GDScript)
		ok = ok and bool(result["ok"])
		result["suite"] = path.get_file()
		result["summary"] = WimiSuiteRunner.summary(result)
		await get_tree().process_frame
		result["nodes_left"] = get_tree().root.get_child_count() - before
		result["temp_left"] = DirAccess.dir_exists_absolute(WimiSuiteRunner.temp_root())
		result["game_frames"] = _frames
		print("GAME ", JSON.stringify(result))
	get_tree().quit(0 if ok else 1)
