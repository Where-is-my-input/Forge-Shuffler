extends WimiTestCase
## Runs the runner on tests/_hook_fixtures in a child Godot process and checks
## before_all / after_all (run once around a suite's tests, their members
## handed to each test, a failing before_all skipping the tests) and
## expect_script_error (a declared error passes, a missing or an undeclared
## one fails).

const Runner := preload("res://addons/wimi_test/run_tests.gd")
const HOOK_FIXTURES := "res://addons/wimi_test/tests/_hook_fixtures"


func test_before_all_and_after_all_wrap_the_suite() -> void:
	var text := _child_output()
	check_eq(text.count("HOOK before_all"), 1, "before_all runs once")
	var order := PackedInt32Array([text.find("HOOK before_all"), text.find("HOOK test_a"), text.find("HOOK test_b"), text.find("HOOK after_all")])
	check(order[0] >= 0 and order[0] < order[1] and order[1] < order[2] and order[2] < order[3],
			"before_all, then the tests, then after_all")
	check_has(text, "ok    test_a_sees_what_before_all_made", "a test sees what before_all made")
	check_has(text, "ok    test_b_shares_objects_but_not_numbers", "objects are shared, numbers start over")
	check_has(text, "HOOK after_all saw 2", "after_all runs on before_all's instance")
	check(not text.contains("FAIL  test_a_sees") and not text.contains("FAIL  test_b_shares"), "neither test fails")


func test_a_failing_before_all_skips_the_suite() -> void:
	var text := _child_output()
	check_has(text, "FAIL  before_all", "before_all is reported")
	check_has(text, "deliberate set-up failure", "with its check's label")
	check_has(text, "skip  2 test(s): before_all failed", "its tests are skipped")
	check(not text.contains("HOOK should not run"), "and never run")
	check_has(text, "set_up_fails_test.gd::before_all", "it is listed as failed")


func test_a_failing_after_all_is_reported() -> void:
	var text := _child_output()
	check_has(text, "ok    test_passes_before_a_failing_after_all", "the test itself passed")
	check_has(text, "FAIL  after_all", "after_all is reported")
	check_has(text, "deliberate tear-down failure", "with its check's label")
	check_has(text, "tear_down_fails_test.gd::after_all", "it is listed as failed")


func test_expected_script_errors() -> void:
	var text := _child_output()
	check_has(text, "ok    test_a_declared_error_passes", "a declared error is not a failure")
	check_has(text, "FAIL  test_a_declared_error_that_never_comes_fails", "a declared error that never comes is")
	check_has(text, "none was logged", "and says so")
	check_has(text, "FAIL  test_an_undeclared_error_still_fails", "an undeclared error still fails")
	check_has(text, "Out of bounds get index '7'", "and is named")
	check_has(text, "expected script errors: 1", "the runner counts the declared errors it saw")
	check_has(text, "RESULT: 4 test(s) FAILED", "four failures in all: two hooks, two tests")
	check_has(text, "EXIT 1", "the child run fails")
	check(not text.contains("leaked"), "nothing leaks at exit")


## The child run's output (made once per suite run, in its temp_dir()).
func _child_output() -> String:
	var cached := temp_dir().path_join("hooks.out")
	if FileAccess.file_exists(cached):
		return FileAccess.get_file_as_string(cached)
	var output: Array = []
	var args := PackedStringArray([
		"--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", ProjectSettings.globalize_path(temp_dir().path_join("hooks.log")),
	])
	# This run's engine flags: a game with OpenXR on must not start a headset here.
	args.append_array(Runner.run_engine_args())
	args.append_array([
		"--script", "res://addons/wimi_test/run_tests.gd",
		"--", "--dir=" + HOOK_FIXTURES, "--only-dirs", "--timeout=5",
	])
	var code := OS.execute(OS.get_executable_path(), args, output, true)
	var text := "\n".join(output).replace("\r\n", "\n") + "\nEXIT %d\n" % code
	var file := FileAccess.open(cached, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	return text
