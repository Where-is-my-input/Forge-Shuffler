extends WimiTestCase
## Runs run_tests.sh itself, through bash, on a small project made in
## temp_dir(), and checks what the script adds to run_tests.gd: with
## WIMI_TEST_COPY=1 every step runs on a copy in build/test-copy; user:// is a
## throwaway folder in build/test-user; a test that spins forever (which
## the runner's own time limit can't stop) is killed at WIMI_TEST_TIMEOUT; and
## the engine flags a project names in project.godot reach every step; and a
## SCRIPT ERROR a test declared passes the step, but one more in the log fails it,
## in a child run (ENGINE_ARGS) too.

const MODULE := "res://addons/wimi_test"
const PROBE_NAME := "WimiShProbe"

## Writes a file to user:// and prints where user:// is.
const PROBE_SUITE := """extends WimiTestCase


func test_writes_to_user() -> void:
	var file := FileAccess.open("user://probe.txt", FileAccess.WRITE)
	file.store_string("probe")
	file.close()
	print("PROBE user:// is " + OS.get_user_data_dir())
	check(FileAccess.file_exists("user://probe.txt"), "probe.txt written")
"""

## Checks physics steps once per frame, what --fixed-fps 60 is for: unpaced,
## headless frames take far less than a 60 Hz physics step. Also prints the
## arguments Godot passed on (flags it doesn't know, such as --not-these).
const FPS_SUITE := """extends WimiTestCase


func test_one_physics_step_per_frame() -> void:
	print("PROBE engine args: " + " ".join(OS.get_cmdline_args()))
	var physics_start := Engine.get_physics_frames()
	var process_start := Engine.get_process_frames()
	await frames(120)
	check_eq(Engine.get_physics_frames() - physics_start, Engine.get_process_frames() - process_start,
			"one physics step per frame")
"""

## Engine flags in project.godot (Windows line ends, as an editor may save
## them), and a same-named key in another section that must not be read.
const FLAGS_SETTINGS := "\r\n[other]\r\n\r\ngodot_args=\"--not-these\"\r\n\r\n[wimi_test]\r\n\r\ngodot_args=\"--fixed-fps 60\"\r\n"

## Never returns and never awaits, so nothing inside Godot can stop it.
const SPIN_SUITE := """extends WimiTestCase


func test_spins() -> void:
	while true:
		pass
"""

## Logs a SCRIPT ERROR it declared, which passes the step.
const EXPECT_SUITE := """extends WimiTestCase


func test_declares_its_error() -> void:
	expect_script_error("Out of bounds get index '4'")
	var empty: Array = []
	var value: Variant = empty[4]
	check(value == null, "never reached")
"""

## Ends the whole run from inside a test: exit 0, but no RESULT line.
const QUIT_SUITE := """extends WimiTestCase


func test_quits() -> void:
	tree.quit()
	await frames(5)
	check(true, "never reached")
"""

## Not a suite, but named like one: loading it logs a SCRIPT ERROR outside any
## test, which the runner can't pin on a test and only the log shows.
const STRAY_SCRIPT := """extends RefCounted

static var flag: bool = _not_a_bool()


static func _not_a_bool() -> Variant:
	return null
"""

## In a child run of its own (ENGINE_ARGS), logs a SCRIPT ERROR it declared.
const CHILD_DECLARED_SUITE := """extends WimiTestCase

const ENGINE_ARGS := ["--fixed-fps", "60"]


func test_declares_its_error_in_a_child() -> void:
	expect_script_error("Out of bounds get index '4'")
	var empty: Array = []
	var value: Variant = empty[4]
	check(value == null, "never reached")
"""

## In a child run, leaves a node that logs a SCRIPT ERROR as the child shuts
## down, outside any test: the child's tests pass, its log does not.
const CHILD_STRAY_SUITE := """extends WimiTestCase

const ENGINE_ARGS := ["--fixed-fps", "60"]


class Strayer:
	extends Node

	func _exit_tree() -> void:
		var empty: Array = []
		var value: Variant = empty[6]
		print(value)


func test_leaves_an_error_behind() -> void:
	tree.root.add_child(Strayer.new())
	check(true, "the test itself passes")
"""

## cd into the project, drop the WIMI_* settings this run inherited, then run
## the rest of the arguments (env assignments and the command).
const DRIVER := """cd "$1" || exit 2
shift
unset WIMI_TEST_LOGS WIMI_TEST_TIMEOUT WIMI_IMPORT_TIMEOUT WIMI_GODOT_ARGS WIMI_TEST_PARTS \\
	WIMI_SKIP_IMPORT WIMI_SKIP_COMPILE WIMI_TEST_COPY WIMI_TEST_ISOLATE_USER
exec env "$@"
"""


func test_copy_mode_and_a_throwaway_user_dir() -> void:
	var project := _make_project("copy")
	# Left out of the copy.
	_write(project.path_join(".git/HEAD"), "ref: refs/heads/main\n")
	_write(project.path_join("build/old.txt"), "old\n")
	var run := _run_sh(project, ["WIMI_TEST_COPY=1", "WIMI_SKIP_COMPILE=1", "WIMI_TEST_TIMEOUT=120"], "--test=probe")
	var text: String = run["text"]
	check_eq(run["code"], 0, "the run passes")
	check_has(text, "all steps passed", "every step passes")
	var copy := project.path_join("build/test-copy")
	check(FileAccess.file_exists(copy.path_join("project.godot")), "the copy is in build/test-copy")
	check(DirAccess.dir_exists_absolute(copy.path_join(".godot")), "the copy was imported")
	check(not DirAccess.dir_exists_absolute(project.path_join(".godot")), "the project itself was never imported")
	check(not DirAccess.dir_exists_absolute(copy.path_join(".git")), "the copy leaves .git out")
	check(not DirAccess.dir_exists_absolute(copy.path_join("build")), "the copy leaves build/ out")
	check(FileAccess.file_exists(project.path_join("build/.gdignore")), "build/ has a .gdignore")

	var log := FileAccess.get_file_as_string(project.path_join("build/test-logs/tests.log"))
	var at := log.find("PROBE user:// is ")
	check(at >= 0, "the probe suite ran")
	var user_dir := log.substr(at).get_slice("\n", 0).trim_prefix("PROBE user:// is ").strip_edges()
	check_has(user_dir.replace("\\", "/"), "/build/test-user/", "user:// is in the project's build/test-user")
	check(FileAccess.file_exists(user_dir.path_join("probe.txt")), "the probe's file is there")
	# Where user:// would have been without the isolation: under the data
	# folder this run inherited (the real one, unless it is isolated itself).
	for godot_dir in ["Godot", "godot"]:
		var inherited := OS.get_data_dir().path_join(godot_dir).path_join("app_userdata").path_join(PROBE_NAME)
		check(not FileAccess.file_exists(inherited.path_join("probe.txt")), "nothing reached " + inherited)


func test_a_spinning_test_is_killed_at_the_timeout() -> void:
	var project := _make_project("spin")
	var run := _run_sh(project, ["WIMI_TEST_COPY=1", "WIMI_SKIP_COMPILE=1", "WIMI_IMPORT_TIMEOUT=120",
			"WIMI_TEST_TIMEOUT=3"], "--test=spin")
	var text: String = run["text"]
	check_eq(run["code"], 1, "the run fails")
	check_has(text, "FAIL  tests", "the tests step fails")
	check_has(text, "killed after 3s", "it was killed at the timeout")
	check_has(text, "FAILED: tests", "the summary names the step")


func test_engine_flags_from_project_godot() -> void:
	var env := ["WIMI_TEST_COPY=1", "WIMI_SKIP_COMPILE=1", "WIMI_TEST_TIMEOUT=120"]
	var project := _make_project("flags", FLAGS_SETTINGS)
	var run := _run_sh(project, env, "--test=fps")
	var text: String = run["text"]
	check_eq(run["code"], 0, "with the project's --fixed-fps 60, physics steps once per frame")
	check_has(text, "engine flags from project.godot: --fixed-fps 60", "the runner names the project's flags")
	var log := FileAccess.get_file_as_string(project.path_join("build/test-logs/tests.log"))
	var at := log.find("PROBE engine args: ")
	check(at >= 0, "the probe suite ran")
	check(not log.substr(at).get_slice("\n", 0).contains("--not-these"), "a godot_args in another section is not read")
	# The same probe in a project without the setting: physics falls behind.
	var plain := _run_sh(_make_project("no_flags"), env, "--test=fps")
	check_eq(plain["code"], 1, "without it, the probe fails (so it tells the two apart)")
	check(not (plain["text"] as String).contains("engine flags from project.godot"), "no flags are named without the setting")


func test_a_declared_script_error_passes_the_step() -> void:
	var env := ["WIMI_TEST_COPY=1", "WIMI_SKIP_COMPILE=1", "WIMI_TEST_TIMEOUT=120"]
	var project := _make_project("expect")
	var run := _run_sh(project, env, "--test=expect_test")
	check_eq(run["code"], 0, "a SCRIPT ERROR the test declared doesn't fail the step")
	check_has(run["text"], "pass  tests", "the tests step passes")
	# With the stray script too: the runner passes, the log has one error more.
	var stray := _run_sh(project, env, "--test=expect")
	var log := FileAccess.get_file_as_string(project.path_join("build/test-logs/tests.log"))
	check_has(log, "RESULT: all checks passed", "the runner itself passes")
	check_eq(stray["code"], 1, "an error beyond the declared ones fails the step")
	check_has(stray["text"], "Nil", "and the step names it")


func test_script_errors_in_a_child_run_reach_the_step() -> void:
	var env := ["WIMI_TEST_COPY=1", "WIMI_SKIP_COMPILE=1", "WIMI_TEST_TIMEOUT=120"]
	var project := _make_project("children")
	var run := _run_sh(project, env, "--test=child_declared")
	check_eq(run["code"], 0, "a SCRIPT ERROR a child's test declared doesn't fail the step")
	check_has(run["text"], "pass  tests", "the tests step passes")
	var logs := project.path_join("build/test-logs")
	var log := FileAccess.get_file_as_string(logs.path_join("tests.log"))
	check_eq(log.count("SCRIPT ERROR"), 1, "the child's error is in the step's log once")
	check_eq(log.count("expected script errors: 1"), 1, "and counted once")
	check(FileAccess.file_exists(logs.path_join("godot/tests_fixed-fps_60.log")),
			"the child's own Godot log is next to the step's")
	var stray := _run_sh(project, env, "--test=child_")
	log = FileAccess.get_file_as_string(logs.path_join("tests.log"))
	check_has(log, "2 passed, 1 failed", "both child tests pass, and the child counts as a failure")
	check_eq(stray["code"], 1, "a stray error in a child fails the step")
	check_has(stray["text"], "FAIL  tests", "the tests step fails")
	check_has(log, "Out of bounds get index '6'", "the stray error is in the step's log")


## A project with this module (without its tests), the probe suites, and
## `settings` added to its project.godot.
func _make_project(folder: String, settings: String = "") -> String:
	var project := ProjectSettings.globalize_path(temp_dir().path_join(folder))
	_write(project.path_join("project.godot"),
			"config_version=5\n\n[application]\n\nconfig/name=\"%s\"\n" % PROBE_NAME + settings)
	var addon := project.path_join("addons/wimi_test")
	DirAccess.make_dir_recursive_absolute(addon)
	for file in DirAccess.get_files_at(MODULE):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(MODULE.path_join(file)), addon.path_join(file))
	_write(project.path_join("tests/probe_test.gd"), PROBE_SUITE)
	_write(project.path_join("tests/spin_test.gd"), SPIN_SUITE)
	_write(project.path_join("tests/fps_test.gd"), FPS_SUITE)
	_write(project.path_join("tests/expect_test.gd"), EXPECT_SUITE)
	_write(project.path_join("tests/expect_stray_test.gd"), STRAY_SCRIPT)
	_write(project.path_join("tests/child_declared_test.gd"), CHILD_DECLARED_SUITE)
	_write(project.path_join("tests/child_stray_test.gd"), CHILD_STRAY_SUITE)
	return project


## Runs run_tests.sh in `project` through bash with `env` (KEY=value) and the
## runner argument `arg`. Returns its exit code and output.
func _run_sh(project: String, env: Array, arg: String) -> Dictionary:
	var driver := project.path_join("_drive.sh")
	_write(driver, DRIVER)
	var args := PackedStringArray([driver, project, "GODOT=" + OS.get_executable_path()])
	args.append_array(PackedStringArray(env))
	args.append_array(PackedStringArray(["bash", "addons/wimi_test/run_tests.sh", arg]))
	var output: Array = []
	var code := OS.execute(_bash(), args, output, true)
	return {"code": code, "text": "\n".join(output)}


## The bash running run_tests.sh (it exports its own path), else `bash` on PATH.
func _bash() -> String:
	var own := OS.get_environment("WIMI_TEST_BASH")
	return own if own != "" else "bash"


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_a_dot_folder_is_not_copied() -> void:
	var project := _make_project("dots")
	_write(project.path_join(".claude/settings.local.json"), "{}\n")
	_write(project.path_join(".vscode/settings.json"), "{}\n")
	_write(project.path_join(".gutconfig.json"), "{}\n")
	var run := _run_sh(project, ["WIMI_TEST_COPY=1", "WIMI_SKIP_COMPILE=1", "WIMI_TEST_TIMEOUT=120"], "--test=probe")
	check_eq(run["code"], 0, "the run passes")
	var copy := project.path_join("build/test-copy")
	check(FileAccess.file_exists(copy.path_join("project.godot")), "the project was copied")
	check(not DirAccess.dir_exists_absolute(copy.path_join(".claude")), ".claude is left out")
	check(not DirAccess.dir_exists_absolute(copy.path_join(".vscode")), ".vscode is left out")
	check(FileAccess.file_exists(copy.path_join(".gutconfig.json")), "a dot-file is still copied")


func test_a_suite_that_quits_the_tree_fails_the_step() -> void:
	var project := _make_project("quits")
	_write(project.path_join("tests/quit_test.gd"), QUIT_SUITE)
	var run := _run_sh(project, ["WIMI_TEST_COPY=1", "WIMI_SKIP_COMPILE=1", "WIMI_TEST_TIMEOUT=120"], "--test=quit_test")
	check_eq(run["code"], 1, "an early quit with exit 0 fails the run")
	check_has(run["text"], "FAIL  tests", "the tests step fails")
	check_has(run["text"], "ended early", "and says why")
	# The same project, a suite that doesn't quit: the step passes.
	var ok := _run_sh(project, ["WIMI_TEST_COPY=1", "WIMI_SKIP_COMPILE=1", "WIMI_TEST_TIMEOUT=120"], "--test=probe")
	check_eq(ok["code"], 0, "without the quit it passes")
