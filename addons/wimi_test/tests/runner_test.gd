extends WimiTestCase
## Runs the runner on tests/_fixtures in a child Godot process and checks it
## reports each kind of failure: a failed check, a script error, a script
## error inside a coroutine and a test that never finishes. Then runs it on
## tests/_not_suites, scripts with a suite's name that aren't WimiTestCases,
## and on tests/_node_fixtures, WimiNodeTestCase suites (one test_ method each,
## and a ported suite with one run()).

const FIXTURES := "res://addons/wimi_test/tests/_fixtures"
const NOT_SUITES := "res://addons/wimi_test/tests/_not_suites"
const NODE_FIXTURES := "res://addons/wimi_test/tests/_node_fixtures"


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


func test_runner_runs_a_file_named_by_its_path() -> void:
	var run := _run_child(["--test=" + NODE_FIXTURES.path_join("report_harness.gd"), "--timeout=2"], "harness.log")
	var text: String = run["text"]
	check_eq(run["code"], 0, "the harness passes")
	check(text.contains("REPORT HARNESS ran"), "the file runs although its name isn't a suite's")
	check(text.contains("1 passed, 0 failed"), "it is the only test run")


## Runs res://addons/wimi_test/run_tests.gd with `runner_args` in a child
## Godot, its log in this run's temp_dir(). Returns its exit code and output.
func _run_child(runner_args: Array, log_name: String) -> Dictionary:
	var output: Array = []
	var args := PackedStringArray([
		"--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", ProjectSettings.globalize_path(temp_dir().path_join(log_name)),
		"--script", "res://addons/wimi_test/run_tests.gd", "--",
	])
	args.append_array(PackedStringArray(runner_args))
	var code := OS.execute(OS.get_executable_path(), args, output, true)
	return {"code": code, "text": "\n".join(output).replace("\r\n", "\n")}
