extends WimiTestCase
## Checks WimiSuiteRunner where games use it: inside a running game
## (_in_game/game.tscn in a child Godot, no --script), on a suite that passes
## and on the runner's own failing fixtures. The runner's use of it is
## runner_test.gd's and suite_hooks_test.gd's.

const Runner := preload("res://addons/wimi_test/run_tests.gd")
const TESTS := "res://addons/wimi_test/tests"
const GAME := TESTS + "/_in_game/game.tscn"
const PASSING := TESTS + "/_in_game/in_game_test.gd"


func test_a_passing_suite_in_a_running_game() -> void:
	var run := _run_game([PASSING])
	check_eq(run["code"], 0, "the game exits 0")
	var results: Dictionary = run["results"]
	var result: Dictionary = results.get("in_game_test.gd", {})
	check_eq(result.get("ok"), true, "the suite passed")
	check_eq(result.get("summary"), "2 passed, 0 failed, 4 checks", "the summary, after_each's checks counted")
	check_eq(_names(result), ["test_sees_the_running_game", "test_leaves_things_behind"], "one result per test, in order")
	check_eq(result.get("nodes_left"), 0.0, "add_node()'s node is gone")
	check_eq(result.get("temp_left"), false, "and temp_dir()")
	check_gt(result.get("game_frames"), 0.0, "the game went on running")
	check(not str(run["text"]).contains("leaked"), "nothing leaks at exit")


func test_every_failure_in_a_running_game() -> void:
	var run := _run_game([
		TESTS + "/_fixtures/fixture_test.gd",
		TESTS + "/_hook_fixtures/expected_errors_test.gd",
		TESTS + "/_hook_fixtures/set_up_fails_test.gd",
		TESTS + "/_hook_fixtures/tear_down_fails_test.gd",
		TESTS + "/_node_fixtures/node_hooks_test.gd",
		TESTS + "/_not_suites/node_test.gd",
	])
	check_eq(run["code"], 1, "the game exits 1")
	var results: Dictionary = run["results"]

	var fixture: Dictionary = results.get("fixture_test.gd", {})
	check_eq(fixture.get("ok"), false, "a suite with failures isn't ok")
	check_eq(fixture.get("passed"), 1.0, "its good test passed")
	check_eq(fixture.get("failed"), ["fixture_test.gd::test_check_fails", "fixture_test.gd::test_script_error",
			"fixture_test.gd::test_script_error_in_coroutine", "fixture_test.gd::test_hangs"], "and four failed")
	check_has(_failures(fixture, "test_check_fails"), "deliberate failure", "a failed check, by its label")
	check_has(_failures(fixture, "test_script_error"), "SCRIPT ERROR", "a script error fails its test")
	check_has(_failures(fixture, "test_script_error_in_coroutine"), "SCRIPT ERROR", "in a coroutine too")
	check_has(_failures(fixture, "test_hangs"), "did not finish within 2 s", "a hang ends at the time limit")

	var expected: Dictionary = results.get("expected_errors_test.gd", {})
	check_eq(_failures(expected, "test_a_declared_error_passes"), "", "a declared script error passes")
	check_eq(expected.get("expected_errors"), 1.0, "and is counted")
	check_eq((expected.get("failed", []) as Array).size(), 2, "a missing one and an undeclared one fail")

	var set_up: Dictionary = results.get("set_up_fails_test.gd", {})
	check_eq(set_up.get("failed"), ["set_up_fails_test.gd::before_all"], "a failing before_all fails the suite")
	check_eq(set_up.get("skipped"), 2.0, "and skips its tests")
	check(not str(run["text"]).contains("HOOK should not run"), "which never run")
	var tear_down: Dictionary = results.get("tear_down_fails_test.gd", {})
	check_eq(tear_down.get("failed"), ["tear_down_fails_test.gd::after_all"], "a failing after_all is reported")
	check_eq(tear_down.get("passed"), 1.0, "beside the test that passed")

	var node_suite: Dictionary = results.get("node_hooks_test.gd", {})
	check_eq(node_suite.get("ok"), true, "a node suite runs in the game's tree")
	check_eq(node_suite.get("nodes_left"), 0.0, "and leaves it")

	var not_a_suite: Dictionary = results.get("node_test.gd", {})
	check_eq(not_a_suite.get("ok"), false, "a script that isn't a suite fails")
	check_has(_failures(not_a_suite, "node_test.gd"), "does not extend", "and says why")


func test_nothing_to_run_fails() -> void:
	var runner := WimiSuiteRunner.new(tree)
	runner.print_lines = false
	runner.keep_temp_dir = true
	var none := await runner.run(load(PASSING) as GDScript, "no_such_test")
	check_eq(none["ok"], false, "a filter that matches no test")
	var missing := await runner.run(null)
	check_eq(missing["ok"], false, "a suite that did not load")


## In one line, with nothing holding the runner but the run itself.
func test_a_filter_runs_one_test_and_the_runner_outlives_its_caller() -> void:
	var result := await WimiSuiteRunner.new(tree).run(load(TESTS + "/_fixtures/fixture_test.gd") as GDScript, "test_passes")
	check_eq(WimiSuiteRunner.summary(result), "1 passed, 0 failed, 1 checks", "only the test asked for")


## The names of the tests in `result`, in order.
func _names(result: Dictionary) -> Array:
	return (result.get("tests", []) as Array).map(func(test: Dictionary) -> String: return test["name"])


## The failure lines of `name` in `result`, joined; "no such test" without it.
func _failures(result: Dictionary, name: String) -> String:
	for test: Dictionary in result.get("tests", []) as Array:
		if test["name"] == name:
			return "\n".join(PackedStringArray(test["failures"] as Array))
	return "no such test"


## Plays the fixture game with `suites` in a child Godot. Returns its exit code,
## its output, and what each suite's run returned, by file name.
func _run_game(suites: Array[String]) -> Dictionary:
	var args := PackedStringArray([
		"--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", ProjectSettings.globalize_path(temp_dir().path_join("game.log")),
	])
	args.append_array(Runner.run_engine_args())
	args.append_array([GAME, "--"])
	for path in suites:
		args.append("--suite=" + path)
	var output: Array = []
	var code := OS.execute(OS.get_executable_path(), args, output, true)
	var text := "\n".join(output).replace("\r\n", "\n")
	var results := {}
	for line in text.split("\n"):
		if line.begins_with("GAME "):
			var result: Dictionary = JSON.parse_string(line.trim_prefix("GAME "))
			results[result["suite"]] = result
	return {"code": code, "text": text, "results": results}
