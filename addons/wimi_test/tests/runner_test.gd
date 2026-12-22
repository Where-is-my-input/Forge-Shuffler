extends WimiTestCase
## Runs the runner on tests/_fixtures in a child Godot process and checks it
## reports each kind of failure: a failed check, a script error, a script
## error inside a coroutine and a test that never finishes. Then runs it on
## tests/_not_suites, scripts with a suite's name that aren't WimiTestCases,
## and on tests/_node_fixtures, WimiNodeTestCase suites (one test_ method each,
## and a ported suite with one run()).

const RUNNER_PATH := "res://addons/wimi_test/run_tests.gd"
const Runner := preload("res://addons/wimi_test/run_tests.gd")
const FIXTURES := "res://addons/wimi_test/tests/_fixtures"
const NOT_SUITES := "res://addons/wimi_test/tests/_not_suites"
const NODE_FIXTURES := "res://addons/wimi_test/tests/_node_fixtures"
const ENGINE_ARGS_FIXTURES := "res://addons/wimi_test/tests/_engine_args"
const HOOK_CHILD_FIXTURES := "res://addons/wimi_test/tests/_engine_args_hooks"
const STRAY_FIXTURES := "res://addons/wimi_test/tests/_engine_args_stray"
const SPIN_FIXTURES := "res://addons/wimi_test/tests/_engine_args_spin"
const SOUND_FIXTURES := "res://addons/wimi_test/tests/_sound_fixtures"


func test_runner_reports_every_kind_of_failure() -> void:
	var run := _run_child(["--dir=" + FIXTURES, "--only-dirs", "--timeout=2"], "child.log")
	var text: String = run["text"]
	check_eq(run["code"], 1, "the child run fails")
	check(text.contains("ok    test_passes"), "the passing fixture passes")
	for name in ["test_check_fails", "test_script_error", "test_script_error_in_coroutine", "test_hangs"]:
		check(text.contains("FAIL  %s " % name), "%s is reported as failed" % name)
	check(text.contains("deliberate failure"), "the failed check's label is shown")
	check(text.contains("SCRIPT ERROR"), "script errors are named")
	check(text.contains("did not finish within 2 s"), "the hang is reported as a timeout")
	check(text.contains("RESULT: 4 test(s) FAILED"), "the RESULT line counts four failures")


func test_runner_skips_other_scripts_without_making_them() -> void:
	var run := _run_child(["--dir=" + NOT_SUITES, "--only-dirs", "--timeout=2"], "not_suites.log")
	var text: String = run["text"]
	check_eq(run["code"], 0, "a run with only skipped scripts passes")
	check_eq(text.count("skip (does not extend WimiTestCase or WimiNodeTestCase)"), 2, "the SceneTree and the Node script are both skipped")
	check(not text.contains("was instantiated"), "neither script is instantiated")
	check(not text.contains("leaked"), "nothing leaks at exit")


func test_runner_hosts_node_suites() -> void:
	var run := _run_child(["--dir=" + NODE_FIXTURES, "--only-dirs", "--timeout=1"], "node_suites.log")
	var text: String = run["text"]
	check_eq(run["code"], 1, "the child run fails")
	check(text.contains("ok    test_in_the_tree"), "a node suite runs in the tree, under the root")
	check(text.contains("ok    test_children_go_with_the_suite"), "a node suite's children are freed with it after each test")
	check(text.contains("ok    test_outlasts_the_runner_timeout"), "a suite's time_limit outlasts the runner's --timeout")
	for name in ["test_check_fails", "test_script_error_in_coroutine", "test_hangs"]:
		check(text.contains("FAIL  %s " % name), "%s is reported as failed" % name)
	check(text.contains("deliberate node failure"), "the failed check's label is shown")
	check(text.contains("SCRIPT ERROR"), "a script error in a node suite is named")
	check(text.contains("did not finish within 3 s"), "the hang is cut at the suite's own time_limit")
	check(text.contains("test_shared_base.gd\n  skip (no tests)"), "a shared base with no tests is skipped")
	check(text.contains("ok    run (2 checks"), "a ported suite's run() runs once, after the base's before_each")
	check_eq(text.count("RUN FIXTURE helper"), 1, "its helper named like a test runs only inside run()")
	check(not text.contains("test_helper_named_like_a_test ("), "the helper is not run as a test of its own")
	check(not text.contains("REPORT HARNESS"), "a file not named like a suite is not found by the search")
	check_eq(text.count("NODE HOOK before_all, in the tree: true"), 1, "a node suite's before_all runs once, in the tree")
	check(text.contains("ok    test_a_sees_what_before_all_made"), "a test sees what before_all made")
	check(text.contains("ok    test_b_shares_objects_but_not_numbers"), "objects are shared, numbers start over")
	check(text.contains("NODE HOOK after_all saw 2"), "after_all runs on before_all's instance")
	check(text.contains("ok    test_a_declared_script_error_passes"), "a declared script error passes in a node suite")
	check(text.contains("expected script errors: 1"), "the runner counts it")
	check(text.contains("RESULT: 3 test(s) FAILED"), "the RESULT line counts three failures")
	check(not text.contains("leaked"), "nothing leaks at exit")


func test_sounds_left_playing_are_not_reported_as_leaks() -> void:
	var run := _run_child(["--dir=" + SOUND_FIXTURES, "--only-dirs", "--timeout=5"], "sounds.log")
	var text: String = run["text"]
	check_eq(run["code"], 0, "the child run passes")
	check(text.contains("ok    test_leaves_sounds_playing"), "with sixty sounds playing at its end")
	check(not text.contains("leaked") and not text.contains("still in use at exit"), "nothing leaks at exit")
	if not failures.is_empty():
		print("  what the child run printed:\n", text.indent("    | "))


func test_runner_runs_a_file_named_by_its_path() -> void:
	var run := _run_child(["--test=" + NODE_FIXTURES.path_join("report_harness.gd"), "--timeout=2"], "harness.log")
	var text: String = run["text"]
	check_eq(run["code"], 0, "the harness passes")
	check(text.contains("REPORT HARNESS ran"), "the file runs although its name isn't a suite's")
	check(text.contains("1 passed, 0 failed"), "it is the only test run")


func test_engine_args_constant_is_read_from_the_suite_or_its_base() -> void:
	var own := Runner.engine_args_of(load(ENGINE_ARGS_FIXTURES.path_join("fps_120_test.gd")) as Script)
	check_eq(own, PackedStringArray(["--fixed-fps", "120"]), "a suite's own ENGINE_ARGS")
	var inherited := Runner.engine_args_of(load(ENGINE_ARGS_FIXTURES.path_join("inherited_120_test.gd")) as Script)
	check_eq(inherited, PackedStringArray(["--fixed-fps", "120"]), "ENGINE_ARGS inherited from a base script")
	var one_string := Runner.engine_args_of(load(ENGINE_ARGS_FIXTURES.path_join("fps_30_test.gd")) as Script)
	check_eq(one_string, PackedStringArray(["--fixed-fps", "30"]), "ENGINE_ARGS given as one string")
	var none := Runner.engine_args_of(load(ENGINE_ARGS_FIXTURES.path_join("plain_test.gd")) as Script)
	check(none.is_empty(), "a suite without ENGINE_ARGS asks for nothing")


func test_suites_with_engine_args_run_in_child_processes() -> void:
	var logs := ProjectSettings.globalize_path(temp_dir().path_join("engine_logs"))
	var run := _run_child(["--dir=" + ENGINE_ARGS_FIXTURES, "--only-dirs", "--timeout=5", "--log-dir=" + logs],
			"engine_args.log")
	var text: String = run["text"]
	check_eq(run["code"], 1, "the run fails: a child has two failing tests")
	for name in ["test_runs_here", "test_runs_at_120_fps", "test_inherits_120", "test_runs_at_30_fps"]:
		check_eq(text.count("ok    %s " % name), 1, "%s passes, its line printed once" % name)
	for name in ["test_fails_in_child", "test_script_error_in_child"]:
		check(text.contains("FAIL  %s " % name), "%s is reported as failed" % name)
	check(text.contains("deliberate failure in a child"), "a child's failed check is shown")
	check(text.contains("SCRIPT ERROR"), "a child's script error is shown")
	check(text.contains("4 passed, 2 failed"), "the summary counts the children's tests")
	check(text.contains("RESULT: 2 test(s) FAILED"), "the RESULT line counts the children's failures")
	var pids := _pids(text)
	check_eq(pids.size(), 4, "every fixture printed its process id")
	check(pids.get("fps_120", -1) == pids.get("inherited_120", -2), "suites asking for the same flags share a child")
	var processes := {}
	for tag: String in pids:
		processes[pids[tag]] = true
	check_eq(processes.size(), 3, "the runner, the --fixed-fps 120 child and the --fixed-fps 30 child are three processes")
	check(pids.get("plain", -1) != pids.get("fps_120", -1) and pids.get("plain", -1) != pids.get("fps_30", -1),
			"a suite without flags runs in neither child")
	check(FileAccess.file_exists(logs.path_join("tests_fixed-fps_120.log")), "the 120 child has its own log")
	check(FileAccess.file_exists(logs.path_join("tests_fixed-fps_30.log")), "the 30 child has its own log")


func test_filters_reach_the_child_runs() -> void:
	var logs := ProjectSettings.globalize_path(temp_dir().path_join("filter_logs"))
	var args := ["--dir=" + ENGINE_ARGS_FIXTURES, "--only-dirs", "--timeout=5", "--log-dir=" + logs]
	var run := _run_child(args + ["--test=_120"], "engine_filter.log")
	var text: String = run["text"]
	check_eq(run["code"], 0, "--test=_120 runs only passing suites")
	check(text.contains("ok    test_runs_at_120_fps ") and text.contains("ok    test_inherits_120 "), "both 120 suites run")
	check(not text.contains("test_runs_here") and not text.contains("test_runs_at_30_fps"), "the other suites don't")
	check(text.contains("2 passed, 0 failed"), "two tests counted")
	run = _run_child(args + ["--test=fps_30::runs_at"], "engine_method_filter.log")
	text = run["text"]
	check_eq(run["code"], 0, "--test=fps_30::runs_at runs only the passing method")
	check(text.contains("ok    test_runs_at_30_fps "), "the method runs in its child")
	check(not text.contains("test_fails_in_child") and not text.contains("test_script_error_in_child"), "the other methods don't")
	check(text.contains("1 passed, 0 failed"), "one test counted")


func test_hooks_time_limit_and_declared_errors_work_in_a_child() -> void:
	var logs := ProjectSettings.globalize_path(temp_dir().path_join("hook_logs"))
	var run := _run_child(["--dir=" + HOOK_CHILD_FIXTURES, "--only-dirs", "--timeout=2", "--log-dir=" + logs],
			"engine_hooks.log")
	var text: String = run["text"]
	check_eq(run["code"], 0, "declared script errors pass, in a child too")
	check_eq(text.count("CHILD HOOK before_all, in the tree: true"), 1, "before_all runs once in the child, in the tree")
	check_eq(text.count("CHILD HOOK after_all saw 1"), 1, "after_all too")
	check(text.contains("ok    test_runs_in_the_tree_at_120_fps "), "a node suite runs in a child, at its frame rate")
	check(text.contains("ok    test_outlasts_the_runner_timeout "), "its time_limit outlasts the runner's --timeout there")
	check_eq(text.count("expected script errors:"), 1, "one count for the whole run")
	check(text.contains("expected script errors: 3"), "it adds the child's two to the runner's one")
	check(text.contains("5 passed, 0 failed"), "five tests")
	check(text.contains("RESULT: all checks passed"), "and the run passes")


func test_a_stray_script_error_in_a_child_fails_the_run() -> void:
	var logs := ProjectSettings.globalize_path(temp_dir().path_join("stray_logs"))
	var run := _run_child(["--dir=" + STRAY_FIXTURES, "--only-dirs", "--timeout=5", "--log-dir=" + logs],
			"engine_stray.log")
	var text: String = run["text"]
	check_eq(run["code"], 1, "the run fails although every test passed")
	check(text.contains("ok    test_declares_its_error ") and text.contains("ok    test_leaves_an_error_behind "),
			"both tests pass")
	check(text.contains("Out of bounds get index '6'"), "the stray error is shown")
	check(text.contains("a SCRIPT ERROR no test declared, in its log"), "and named as the failure")
	check(text.contains("expected script errors: 1"), "the declared one is still counted")
	check(text.contains("2 passed, 1 failed"), "the child counts as one failure")
	check(text.contains("RESULT: 1 test(s) FAILED"), "the RESULT line says so")


func test_a_spinning_child_is_killed_before_the_step_runs_out() -> void:
	var logs := ProjectSettings.globalize_path(temp_dir().path_join("spin_logs"))
	var started := Time.get_ticks_msec()
	var run := _run_child(["--dir=" + SPIN_FIXTURES, "--only-dirs", "--timeout=2", "--log-dir=" + logs,
			"--step-timeout=12"], "spin.log")
	var took := (Time.get_ticks_msec() - started) / 1000.0
	var text: String = run["text"]
	check_eq(run["code"], 1, "the run fails")
	check(text.contains("killed after"), "the child is reported as killed")
	check(text.contains("RESULT: 1 test(s) FAILED"), "the kill counts as a failure")
	check(took < 30.0, "the runner ends soon after its step's 12 s (took %.1f s)" % took)


## "PID <tag> <id>" lines printed by the fixtures, as {tag: id}.
func _pids(text: String) -> Dictionary:
	var out := {}
	for line in text.split("\n"):
		var at := line.find("PID ")
		if at < 0:
			continue
		var parts := line.substr(at + 4).strip_edges().split(" ", false)
		if parts.size() == 2 and parts[1].is_valid_int():
			out[parts[0]] = parts[1].to_int()
	return out


## Runs res://addons/wimi_test/run_tests.gd with `runner_args` in a child
## Godot with this run's engine flags, its log in this run's temp_dir().
## Returns its exit code and output.
func _run_child(runner_args: Array, log_name: String) -> Dictionary:
	var output: Array = []
	var args := PackedStringArray([
		"--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", ProjectSettings.globalize_path(temp_dir().path_join(log_name)),
	])
	var flags := Runner.run_engine_args()
	args.append_array(flags)
	args.append_array(["--script", RUNNER_PATH, "--", "--engine-args=" + " ".join(flags)])
	args.append_array(PackedStringArray(runner_args))
	var code := OS.execute(OS.get_executable_path(), args, output, true)
	return {"code": code, "text": "\n".join(output).replace("\r\n", "\n")}
