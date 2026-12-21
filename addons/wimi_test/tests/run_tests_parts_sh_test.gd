extends WimiTestCase
## Runs run_tests.sh with WIMI_TEST_PARTS, and the runner's --part, on a small
## project made in temp_dir(): every suite runs in exactly one part, one total
## line sums them, each part has its own user://, and a failing test or a
## SCRIPT ERROR in one part fails the run. Two parts at most, so this run is
## three Godot processes at once (five while both parts run a child of their own).

const MODULE := "res://addons/wimi_test"

## Says which suite ran and in which user://.
const OK_SUITE := """extends WimiTestCase


func test_runs() -> void:
	print("PROBE ran %s in " + OS.get_user_data_dir())
	check(true, "ran")
"""

const FAILING_SUITE := """extends WimiTestCase


func test_fails() -> void:
	check(false, "PROBE made to fail")
"""

## Asks for engine flags of its own, so it runs in a child Godot of its part.
const FLAGS_SUITE := """extends WimiTestCase

const ENGINE_ARGS := ["--fixed-fps", "120"]


func test_runs_at_120() -> void:
	print("PROBE ran %s in " + OS.get_user_data_dir())
	check(true, "ran")
	await frames(2)
	check_near(tree.root.get_process_delta_time(), 1.0 / 120.0, 0.0001, "at 120 frames a second")
"""

## Not a suite, but named like one: loading it logs a SCRIPT ERROR outside any
## test, which only the part's log shows.
const STRAY_SCRIPT := """extends RefCounted

static var flag: bool = _not_a_bool()


static func _not_a_bool() -> Variant:
	return null
"""

## Never returns and never awaits, so only the part's timeout stops it.
const SPIN_SUITE := """extends WimiTestCase


func test_spins() -> void:
	while true:
		pass
"""

## cd into the project, drop the WIMI_* settings this run inherited, then run
## the rest of the arguments (env assignments and the command).
const DRIVER := """cd "$1" || exit 2
shift
unset WIMI_TEST_LOGS WIMI_TEST_TIMEOUT WIMI_IMPORT_TIMEOUT WIMI_GODOT_ARGS WIMI_TEST_PARTS \\
	WIMI_SKIP_IMPORT WIMI_SKIP_COMPILE WIMI_TEST_COPY WIMI_TEST_ISOLATE_USER
exec env "$@"
"""

const ENV: Array[String] = ["WIMI_SKIP_COMPILE=1", "WIMI_TEST_TIMEOUT=60"]


func test_parts_run_every_suite_once() -> void:
	var project := _make_project("split", ["a", "b", "c"])
	var run := _run_sh(project, ["WIMI_TEST_PARTS=2"], [])
	var text: String = run["text"]
	check_eq(run["code"], 0, "the run passes")
	check_has(text, "pass  tests_1", "part 1 passes")
	check_has(text, "pass  tests_2", "part 2 passes")
	check_has(text, "      3 passed, 0 failed, 3 checks (", "one total line sums the parts")
	var first := _log(project, "tests_1")
	var second := _log(project, "tests_2")
	for suite: String in ["a", "b", "c"]:
		var line := "PROBE ran %s in " % suite
		check_eq(first.count(line) + second.count(line), 1, "%s ran exactly once" % suite)
	check_has(first, "PROBE ran c in ", "dealt round-robin: a and c in part 1")
	check_has(second, "PROBE ran b in ", "b in part 2")
	check_has(_user_dir(first), "/build/test-user/part_1/", "part 1 has its own user://")
	check_has(_user_dir(second), "/build/test-user/part_2/", "part 2 has its own user://")
	check(not FileAccess.file_exists(project.path_join("build/test-logs/tests.log")), "no one-process log")

	# A part with no suites passes and says so.
	var one := _run_sh(project, ["WIMI_TEST_PARTS=2", "WIMI_SKIP_IMPORT=1"], ["--test=a_test"])
	check_eq(one["code"], 0, "an empty part passes")
	check_has(_log(project, "tests_2"), "no suites in part 2/2", "and says it had none")
	check_has(one["text"], "      1 passed, 0 failed, 1 checks (", "the total counts the other")


func test_a_failure_or_script_error_in_one_part_fails_the_run() -> void:
	var project := _make_project("fails", ["a"])
	_write(project.path_join("tests/b_test.gd"), FAILING_SUITE)
	var failed := _run_sh(project, ["WIMI_TEST_PARTS=2"], [])
	var text: String = failed["text"]
	check_eq(failed["code"], 1, "a failing test fails the run")
	check_has(text, "pass  tests_1", "the other part passes")
	check_has(text, "FAIL  tests_2", "its part fails")
	check_has(text, "PROBE made to fail", "the failure is shown")
	check_has(text, "1 passed, 1 failed", "the total counts it")
	check_has(text, "FAILED: tests_2 (", "the summary names the part")

	_write(project.path_join("tests/b_test.gd"), STRAY_SCRIPT)
	var stray := _run_sh(project, ["WIMI_TEST_PARTS=2", "WIMI_SKIP_IMPORT=1"], [])
	check_eq(stray["code"], 1, "a SCRIPT ERROR in one part fails the run")
	check_has(stray["text"], "FAIL  tests_2", "that part")
	check_has(stray["text"], "SCRIPT ERROR", "and it is shown")

	# A part killed at the timeout: no total, which would read as the whole run's.
	_write(project.path_join("tests/b_test.gd"), SPIN_SUITE)
	var spun := _run_sh(project, ["WIMI_TEST_PARTS=2", "WIMI_SKIP_IMPORT=1", "WIMI_TEST_TIMEOUT=8"], [])
	check_eq(spun["code"], 1, "a part that hangs fails the run")
	check_has(spun["text"], "killed after 8s", "it was killed at its timeout")
	check_has(spun["text"], "no total: no counts from tests_2", "and no total is made up")


func test_each_part_runs_its_own_suites_with_engine_flags() -> void:
	# a and b ask for the same flags and land in different parts, so two child
	# Godots with one flag set run at the same time.
	var project := _make_project("flags", ["c"])
	for suite: String in ["a", "b"]:
		_write(project.path_join("tests/%s_test.gd" % suite), FLAGS_SUITE % suite)
	var run := _run_sh(project, ["WIMI_TEST_PARTS=2"], [])
	check_eq(run["code"], 0, "the run passes")
	check_has(run["text"], "      3 passed, 0 failed, 5 checks (", "the total counts the children's tests")
	for i in 2:
		var suite: String = ["a", "b"][i]
		var part := "part_%d" % (i + 1)
		var log := _log(project, "tests_%d" % (i + 1))
		check_eq(log.count("PROBE ran %s in " % suite), 1, "%s ran in %s's child" % [suite, part])
		check_has(_log(project, "godot/%s/tests_fixed-fps_120" % part), "PROBE ran %s in " % suite,
				"%s keeps its child's log apart" % part)


func test_the_part_option_and_bad_values() -> void:
	var project := _make_project("option", ["a", "b", "c"])
	var run := _run_sh(project, [], ["--part=2/3"])
	check_eq(run["code"], 0, "--part runs on its own")
	var log := _log(project, "tests")
	check_has(log, "PROBE ran b in ", "part 2 of 3 is the second suite")
	check_eq(log.count("PROBE ran "), 1, "and only it")
	for bad: String in ["0/3", "4/3", "x"]:
		var refused := _run_sh(project, ["WIMI_SKIP_IMPORT=1"], ["--part=" + bad])
		check_eq(refused["code"], 1, "--part=%s fails the run" % bad)
		check_has(refused["text"], "bad --part=" + bad, "and says why")
		check(not _log(project, "tests").contains("PROBE ran "), "nothing ran")
	var setting := _run_sh(project, ["WIMI_TEST_PARTS=x"], [])
	check_eq(setting["code"], 2, "a bad WIMI_TEST_PARTS is refused")
	var both := _run_sh(project, ["WIMI_TEST_PARTS=2"], ["--part=1/2"])
	check_eq(both["code"], 2, "--part with WIMI_TEST_PARTS is refused")


## A project with this module (without its tests) and one passing suite,
## tests/<name>_test.gd, for each of `names`.
func _make_project(folder: String, names: Array[String]) -> String:
	var project := ProjectSettings.globalize_path(temp_dir().path_join(folder))
	_write(project.path_join("project.godot"),
			"config_version=5\n\n[application]\n\nconfig/name=\"WimiPartsProbe\"\n")
	var addon := project.path_join("addons/wimi_test")
	DirAccess.make_dir_recursive_absolute(addon)
	for file in DirAccess.get_files_at(MODULE):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(MODULE.path_join(file)), addon.path_join(file))
	for suite in names:
		_write(project.path_join("tests/%s_test.gd" % suite), OK_SUITE % suite)
	return project


## Runs run_tests.sh in `project` with `extra` settings (KEY=value) on top of
## ENV and the runner arguments `args`. Returns its exit code and output.
func _run_sh(project: String, extra: Array[String], args: Array[String]) -> Dictionary:
	var driver := project.path_join("_drive.sh")
	_write(driver, DRIVER)
	var command := PackedStringArray([driver, project, "GODOT=" + OS.get_executable_path()])
	command.append_array(PackedStringArray(ENV))
	command.append_array(PackedStringArray(extra))
	command.append_array(PackedStringArray(["bash", "addons/wimi_test/run_tests.sh"]))
	command.append_array(PackedStringArray(args))
	var output: Array = []
	var own := OS.get_environment("WIMI_TEST_BASH")
	var code := OS.execute(own if own != "" else "bash", command, output, true)
	return {"code": code, "text": "\n".join(output)}


func _log(project: String, name: String) -> String:
	return FileAccess.get_file_as_string(project.path_join("build/test-logs/%s.log" % name))


## The user:// the first probe line of `log` names, with forward slashes.
func _user_dir(log: String) -> String:
	var at := log.find("PROBE ran ")
	return log.substr(maxi(at, 0)).get_slice("\n", 0).get_slice(" in ", 1).strip_edges().replace("\\", "/")


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
