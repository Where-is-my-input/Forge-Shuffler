extends WimiTestCase
## Runs the runner on tests/_fixtures in a child Godot process and checks it
## reports each kind of failure: a failed check, a script error, a script
## error inside a coroutine and a test that never finishes.

const FIXTURES := "res://addons/wimi_test/tests/_fixtures"


func test_runner_reports_every_kind_of_failure() -> void:
	var output: Array = []
	var args := PackedStringArray([
		"--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", ProjectSettings.globalize_path(temp_dir().path_join("child.log")),
		"--script", "res://addons/wimi_test/run_tests.gd",
		"--", "--dir=" + FIXTURES, "--only-dirs", "--timeout=2",
	])
	var code := OS.execute(OS.get_executable_path(), args, output, true)
	var text := "\n".join(output)
	check_eq(code, 1, "the child run fails")
	check(text.contains("ok    test_passes"), "the passing fixture passes")
	for name in ["test_check_fails", "test_script_error", "test_script_error_in_coroutine", "test_hangs"]:
		check(text.contains("FAIL  %s " % name), "%s is reported as failed" % name)
	check(text.contains("deliberate failure"), "the failed check's label is shown")
	check(text.contains("SCRIPT ERROR"), "script errors are named")
	check(text.contains("did not finish within 2 s"), "the hang is reported as a timeout")
	check(text.contains("RESULT: 4 test(s) FAILED"), "the RESULT line counts four failures")
