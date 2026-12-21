extends WimiTestCase
## Runs run_suites.sh itself, through bash, on a small project made in
## temp_dir(), and checks what it promises: each suite a Godot process of its
## own (a module's through run_tests.gd, named after the module), the engine
## flags a suite asks for in its own text, variants with their arguments,
## known failures, a SCRIPT ERROR failing a suite whatever its RESULT line
## says (but one a module's test declared), user:// in build/test-user unless
## told otherwise, Godot's own log in the log folder, a stuck suite killed, a
## broken script stopping the run, an engine that did not start (exit 127)
## run once more, and its settings kept from the engine's environment.

const MODULE := "res://addons/wimi_test"
const PROBE_NAME := "WimiSuitesProbe"

## Writes to user:// and prints where it is, the arguments it was given and a
## setting of the runner's it must not see.
const PLAIN_SUITE := """extends SceneTree


func _initialize() -> void:
	var file := FileAccess.open("user://plain.txt", FileAccess.WRITE)
	file.store_string("plain")
	file.close()
	print("PROBE user:// is " + OS.get_user_data_dir())
	print("PROBE args: [" + " ".join(OS.get_cmdline_user_args()) + "]")
	print("PROBE variants: [" + OS.get_environment("WIMI_SUITE_VARIANTS") + "]")
	print("PROBE glob: [" + OS.get_environment("WIMI_SUITE_GLOB") + "]")
	print("RESULT: all checks passed")
	quit(0)
"""

## Passes only when physics steps once per frame, which --fixed-fps 60 is for:
## unpaced, headless frames take far less than a 60 Hz physics step.
const FPS_SUITE := """extends SceneTree
## Run with --fixed-fps 60: physics steps once a frame.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var physics_start := Engine.get_physics_frames()
	var process_start := Engine.get_process_frames()
	for _i in 120:
		await process_frame
	var steps := Engine.get_physics_frames() - physics_start
	var frames := Engine.get_process_frames() - process_start
	print("PROBE %d physics steps in %d frames, one a frame: %s" % [steps, frames, absi(steps - frames) <= 1])
	print("RESULT: all checks passed" if absi(steps - frames) <= 1 else "RESULT: 1 check(s) FAILED")
	quit(0 if absi(steps - frames) <= 1 else 1)
"""

## A runtime error stops _read, then the suite says it passed and exits 0.
const ERROR_SUITE := """extends SceneTree


func _initialize() -> void:
	_read([])
	print("RESULT: all checks passed")
	quit(0)


func _read(list: Array) -> void:
	var value: Variant = list[3]
	print(value)
"""

## Fails a check.
const FAIL_SUITE := """extends SceneTree


func _initialize() -> void:
	print("[FAIL] the deliberate one")
	print("RESULT: 1 check(s) FAILED")
	quit(1)
"""

## Named like a suite but starting with "_": never run.
const HELPER_SUITE := """extends SceneTree


func _initialize() -> void:
	print("PROBE the helper ran")
	quit(0)
"""

## Never returns, so nothing inside Godot can stop it.
const SPIN_SUITE := """extends SceneTree


func _initialize() -> void:
	while true:
		pass
"""

## Doesn't parse.
const BROKEN_SCRIPT := """extends Node


func _ready() -> void
	pass
"""

## A module's suite: writes to user:// and prints where it is.
const MODULE_SUITE := """extends WimiTestCase


func test_writes_to_user() -> void:
	var file := FileAccess.open("user://probe.txt", FileAccess.WRITE)
	file.store_string("probe")
	file.close()
	print("PROBE user:// is " + OS.get_user_data_dir())
	check(FileAccess.file_exists("user://probe.txt"), "probe.txt written")
"""

## A module's suite that logs a SCRIPT ERROR it declared.
const DECLARED_SUITE := """extends WimiTestCase


func test_declares_its_error() -> void:
	expect_script_error("Out of bounds get index '4'")
	var empty: Array = []
	var value: Variant = empty[4]
	check(value == null, "never reached")
"""

## A module's suite that asks for engine flags: it runs in a child of the
## module's process, and declares a SCRIPT ERROR there.
const CHILD_SUITE := """extends WimiTestCase

const ENGINE_ARGS := ["--fixed-fps", "60"]


func test_declares_its_error_in_a_child() -> void:
	expect_script_error("Out of bounds get index '5'")
	var empty: Array = []
	var value: Variant = empty[5]
	check(value == null, "never reached")
"""

## A stand-in for Godot: records its arguments in calls.txt beside it; a_test
## doesn't start the first time, b_test never does (exit 127, as `timeout`
## gives when it can't run the engine), and everything else passes.
const FAKE_GODOT := """#!/usr/bin/env bash
here="${0%/*}"
label=""
prev=""
for arg in "$@"; do
	[ "$prev" = "--log-file" ] && { label="${arg##*/}"; label="${label%.log}"; }
	prev="$arg"
done
echo "$label: $*" >> "$here/calls.txt"
case "$label" in
	_compile_check) echo "compile check: 0 broken"; echo "RESULT: all checks passed"; exit 0 ;;
	a_test)
		if [ ! -f "$here/a_started" ]; then
			: > "$here/a_started"
			echo "timeout: failed to run command 'godot': No such file or directory"
			exit 127
		fi ;;
	b_test) echo "timeout: failed to run command 'godot': No such file or directory"; exit 127 ;;
esac
echo "RESULT: all checks passed"
exit 0
"""

## cd into the project, drop the WIMI_* settings this run inherited, then run
## the rest of the arguments (env assignments and the command).
const DRIVER := """cd "$1" || exit 2
shift
unset WIMI_TEST_LOGS WIMI_TEST_TIMEOUT WIMI_IMPORT_TIMEOUT WIMI_GODOT_ARGS \\
	WIMI_SKIP_IMPORT WIMI_SKIP_COMPILE WIMI_TEST_COPY WIMI_TEST_ISOLATE_USER \\
	WIMI_COMPILE_ARGS WIMI_SUITE_GLOB WIMI_SUITE_FLAGS WIMI_SUITE_VARIANTS WIMI_KNOWN_FAILING
exec env "$@"
"""

## The project, and the whole run made on it once for the suite.
var project := ""
var full_run: Dictionary = {}


func before_all() -> void:
	project = _make_project("suites")
	full_run = _run_sh(project, ["WIMI_TEST_TIMEOUT=120", "WIMI_KNOWN_FAILING=fail_test",
			"WIMI_SUITE_VARIANTS=plain_test red -- --colour red\nplain_test blue"], [])


func test_each_suite_runs_in_a_process_of_its_own() -> void:
	var text: String = full_run["text"]
	check_eq(full_run["code"], 1, "the run fails (error_test)")
	check_has(text, "== import", "it imports first")
	check_has(text, "== compile check", "then checks every script compiles")
	var order := PackedInt32Array()
	for line in ["== compile check", "pass  wimi_probe (", "FAIL  error_test (", "known fail_test (", "pass  fps_test (",
			"pass  plain_test-red (", "pass  plain_test-blue ("]:
		check_has(text, line, "the output has \"%s\"" % line)
		order.append(text.find(line))
	var sorted := order.duplicate()
	sorted.sort()
	check(order == sorted, "the module first, then the suites in name order")
	for label in ["wimi_probe", "error_test", "fail_test", "fps_test", "plain_test-red", "plain_test-blue"]:
		check(FileAccess.file_exists(_logs().path_join(label + ".log")), label + "'s output in its own log")
		check(FileAccess.file_exists(_logs().path_join("godot").path_join(label + ".log")),
				label + "'s Godot log in the log folder's godot/")
	check(not text.contains("_helper_test") and not FileAccess.file_exists(_logs().path_join("_helper_test.log")),
			"a suite whose name starts with _ is not run")
	check(not text.contains("plain_test ("), "a suite with variants runs only as its variants")


func test_a_project_can_choose_its_suite_filename_glob() -> void:
	check(not String(full_run["text"]).contains("test_prefix"), "the default glob ignores test_*.gd")
	var run := _run_sh(project, ["WIMI_SKIP_IMPORT=1", "WIMI_SKIP_COMPILE=1", "WIMI_TEST_TIMEOUT=120",
			"WIMI_SUITE_GLOB=tests/test_*.gd"], [])
	var text: String = run["text"]
	check_eq(run["code"], 0, "the alternate glob passes")
	check_has(text, "pass  test_prefix (", "the prefix-named suite runs")
	check_has(text, "pass  wimi_probe (", "module suites still run")
	check(not text.contains("plain_test"), "the default suffix-named suites are not selected")
	check(FileAccess.file_exists(_logs().path_join("test_prefix.log")), "the selected suite has its own log")
	check_has(FileAccess.get_file_as_string(_logs().path_join("test_prefix.log")), "PROBE glob: []",
			"the glob stays out of the engine's environment")


func test_the_flags_a_suite_asks_for() -> void:
	check_has(full_run["text"], "pass  fps_test (", "fps_test, which asks for --fixed-fps 60, passes")
	var log := FileAccess.get_file_as_string(_logs().path_join("fps_test.log"))
	check_has(log, "one a frame: true", "physics stepped once a frame")
	var without := _run_sh(project, ["WIMI_SKIP_IMPORT=1", "WIMI_SKIP_COMPILE=1", "WIMI_TEST_TIMEOUT=120",
			"WIMI_SUITE_FLAGS="], ["fps_test"])
	check_eq(without["code"], 1, "without a rule it fails (so the probe tells the two apart)")
	check_has(without["text"], "FAIL  fps_test (", "and says so")
	var own_rule := _run_sh(project, ["WIMI_SKIP_IMPORT=1", "WIMI_SKIP_COMPILE=1", "WIMI_TEST_TIMEOUT=120",
			"WIMI_SUITE_FLAGS=steps once a frame => --fixed-fps 60"], ["fps_test"])
	check_eq(own_rule["code"], 0, "a rule of its own, on other words of its header, passes it again")
	check_has(own_rule["text"], "all suites passed", "the run says so")


func test_variants_get_their_arguments() -> void:
	check_has(FileAccess.get_file_as_string(_logs().path_join("plain_test-red.log")), "PROBE args: [--colour red]",
			"the red variant gets its arguments")
	check_has(FileAccess.get_file_as_string(_logs().path_join("plain_test-blue.log")), "PROBE args: []",
			"the blue one has none")


func test_known_failures_and_script_errors() -> void:
	var text: String = full_run["text"]
	check_has(text, "known fail_test (", "a known failure is shown as such")
	check_has(text, ") - RESULT: 1 check(s) FAILED", "with its RESULT line")
	check_has(text, "known failures (not counted): fail_test", "and listed apart in the summary")
	check_has(text, "FAIL  error_test (", "a SCRIPT ERROR fails a suite")
	var at := text.find("FAIL  error_test (")
	check_has(text.substr(at).get_slice("\n", 0), "- RESULT: all checks passed", "and says all its checks passed")
	check_has(text.substr(at).get_slice("\n", 1), "SCRIPT ERROR: Out of bounds get index '3'", "the error is shown with it")
	check_has(text.substr(at).get_slice("\n", 1), "_read (res://tests/error_test.gd:", "with where it happened")
	check_has(text, "script errors (each fails its suite):\n  error_test - SCRIPT ERROR", "and again in the summary")
	check_has(text, "FAILED: error_test\n", "only error_test fails the run")
	check_has(text, "pass  wimi_probe (", "a module's declared SCRIPT ERROR passes it")
	check_has(FileAccess.get_file_as_string(_logs().path_join("wimi_probe.log")), "expected script errors: 2",
			"(its log has the errors and their declarations, one from a child run)")
	check(FileAccess.file_exists(_logs().path_join("godot/wimi_probe/tests_fixed-fps_60.log")),
			"the child run of a module keeps its Godot log in a folder of the module's")


func test_a_throwaway_user_dir_for_each() -> void:
	var module_dir := _probe_user_dir(_logs().path_join("wimi_probe.log"))
	check_has(module_dir, "/build/test-user/wimi_probe/", "the module's user:// is build/test-user/<module>")
	check(FileAccess.file_exists(module_dir.path_join("probe.txt")), "its file is there")
	var suite_dir := _probe_user_dir(_logs().path_join("plain_test-red.log"))
	check_has(suite_dir, "/build/test-user/plain_test-red/", "a suite's user:// is build/test-user/<suite>")
	check(FileAccess.file_exists(suite_dir.path_join("plain.txt")), "its file is there")
	check_has(FileAccess.get_file_as_string(_logs().path_join("plain_test-red.log")), "PROBE variants: []",
			"the runner's settings stay out of the engine's environment")
	# With WIMI_TEST_ISOLATE_USER=0, a suite gets the user:// this run has; a
	# module still gets its own.
	var real := _run_sh(project, ["WIMI_SKIP_IMPORT=1", "WIMI_SKIP_COMPILE=1", "WIMI_TEST_TIMEOUT=120",
			"WIMI_TEST_ISOLATE_USER=0"], ["plain_test", "wimi_probe"])
	check_eq(real["code"], 0, "the run passes")
	var inherited := _probe_user_dir(_logs().path_join("plain_test.log"))
	check(inherited != "" and not inherited.begins_with(project.replace("\\", "/")),
			"a suite uses the user:// it inherits, not one in the project: " + inherited)
	check_has(_probe_user_dir(_logs().path_join("wimi_probe.log")), "/build/test-user/wimi_probe/", "a module still has its own")
	if inherited != "":
		DirAccess.remove_absolute(inherited.path_join("plain.txt"))


func test_a_stuck_suite_is_killed() -> void:
	_write(project.path_join("tests/spin_test.gd"), SPIN_SUITE)
	var started := Time.get_ticks_msec()
	var run := _run_sh(project, ["WIMI_SKIP_IMPORT=1", "WIMI_SKIP_COMPILE=1", "WIMI_TEST_TIMEOUT=3"], ["spin_test"])
	DirAccess.remove_absolute(project.path_join("tests/spin_test.gd"))
	var text: String = run["text"]
	check_eq(run["code"], 1, "the run fails")
	check(text.contains("FAIL  spin_test (") and (text.contains("- exit 124") or text.contains("- exit 137")),
			"the suite is stopped at the timeout: " + text)
	check_lt(Time.get_ticks_msec() - started, 60000, "within the timeout, and the KILL after it")


func test_a_broken_script_stops_the_run() -> void:
	_write(project.path_join("scripts/broken.gd"), BROKEN_SCRIPT)
	var broken := _run_sh(project, ["WIMI_SKIP_IMPORT=1", "WIMI_TEST_TIMEOUT=120"], ["plain_test"])
	var skipped := _run_sh(project, ["WIMI_SKIP_IMPORT=1", "WIMI_TEST_TIMEOUT=120", "WIMI_COMPILE_ARGS=--skip=res://scripts"],
			["plain_test"])
	DirAccess.remove_absolute(project.path_join("scripts/broken.gd"))
	DirAccess.remove_absolute(project.path_join("scripts"))
	check_eq(broken["code"], 1, "a script that doesn't parse fails the run")
	check_has(broken["text"], "BROKEN res://scripts/broken.gd", "the compile check names it")
	check_has(broken["text"], "FAIL compile check", "and fails")
	check(not (broken["text"] as String).contains("plain_test"), "no suite runs after it")
	check_eq(skipped["code"], 0, "WIMI_COMPILE_ARGS reach the compile check (it skips the folder)")
	check_has(skipped["text"], "pass  plain_test (", "and the suites run")


func test_an_engine_that_did_not_start_runs_once_more() -> void:
	var fake_project := ProjectSettings.globalize_path(temp_dir().path_join("fake"))
	_write(fake_project.path_join("project.godot"), "config_version=5\n")
	_write(fake_project.path_join("addons/wimi_test/run_suites.sh"),
			FileAccess.get_file_as_string(MODULE.path_join("run_suites.sh")))
	_write(fake_project.path_join("tests/a_test.gd"), "extends SceneTree\n")
	_write(fake_project.path_join("tests/b_test.gd"), "extends SceneTree\n")
	var fake := fake_project.path_join("fake/godot.sh")
	_write(fake, FAKE_GODOT)
	if OS.get_name() != "Windows":
		FileAccess.set_unix_permissions(fake, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER
				| FileAccess.UNIX_EXECUTE_OWNER)
	var run := _run_sh(fake_project, ["GODOT=" + fake, "WIMI_TEST_TIMEOUT=60", "WIMI_TEST_ISOLATE_USER=0"], [], false)
	var text: String = run["text"]
	check_eq(run["code"], 1, "the run fails (b_test never starts)")
	check_has(text, "retry a_test - exit 127, the engine did not start; running it once more", "a_test is run again")
	check_has(text, "pass  a_test (", "and passes")
	check_has(text, "retry b_test - exit 127", "b_test is run again")
	check_has(text, "FAIL  b_test (", "and fails")
	check_has(text, "- exit 127", "with its exit code")
	check_has(text, "retried once after exit 127 (the engine did not start): a_test b_test", "both are named in the summary")
	var log := FileAccess.get_file_as_string(fake_project.path_join("build/test-logs/a_test.log"))
	check(log.begins_with("[run_tests] the first attempt exited 127 (the engine did not start; it said: timeout: failed"),
			"the log's first line says what the first attempt said")
	check_has(log, "RESULT: all checks passed", "then the retry's output")
	var calls := FileAccess.get_file_as_string(fake_project.path_join("fake/calls.txt"))
	check_eq(calls.count("a_test: "), 2, "a_test was started twice")
	var a_call := calls.substr(calls.find("a_test: ")).get_slice("\n", 0)
	check(a_call.begins_with("a_test: --log-file ") and a_call.ends_with(
			"/build/test-logs/godot/a_test.log --headless --path . --script res://tests/a_test.gd"),
			"its command line: " + a_call)


## A project with this module (without its tests), the suites above, a
## module of its own (wimi_probe) and its import done.
func _make_project(folder: String) -> String:
	var path := ProjectSettings.globalize_path(temp_dir().path_join(folder))
	_write(path.path_join("project.godot"), "config_version=5\n\n[application]\n\nconfig/name=\"%s\"\n" % PROBE_NAME)
	var addon := path.path_join("addons/wimi_test")
	DirAccess.make_dir_recursive_absolute(addon)
	for file in DirAccess.get_files_at(MODULE):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(MODULE.path_join(file)), addon.path_join(file))
	_write(path.path_join("addons/wimi_probe/tests/probe_test.gd"), MODULE_SUITE)
	_write(path.path_join("addons/wimi_probe/tests/declared_test.gd"), DECLARED_SUITE)
	_write(path.path_join("addons/wimi_probe/tests/child_test.gd"), CHILD_SUITE)
	_write(path.path_join("tests/plain_test.gd"), PLAIN_SUITE)
	_write(path.path_join("tests/test_prefix.gd"), PLAIN_SUITE)
	_write(path.path_join("tests/fps_test.gd"), FPS_SUITE)
	_write(path.path_join("tests/error_test.gd"), ERROR_SUITE)
	_write(path.path_join("tests/fail_test.gd"), FAIL_SUITE)
	_write(path.path_join("tests/_helper_test.gd"), HELPER_SUITE)
	return path


## The project's log folder.
func _logs() -> String:
	return project.path_join("build/test-logs")


## Where the suite whose log is `log` said its user:// was ("" if it didn't).
func _probe_user_dir(log: String) -> String:
	var text := FileAccess.get_file_as_string(log)
	var at := text.find("PROBE user:// is ")
	if at < 0:
		return ""
	return text.substr(at).get_slice("\n", 0).trim_prefix("PROBE user:// is ").strip_edges().replace("\\", "/")


## Runs run_suites.sh in `project` through bash with `env` (KEY=value) and
## the suites `suites`, with this Godot unless `real_godot` is false (then
## env names its own). Returns its exit code and output.
func _run_sh(path: String, env: Array, suites: Array, real_godot: bool = true) -> Dictionary:
	var driver := path.path_join("_drive.sh")
	_write(driver, DRIVER)
	var args := PackedStringArray([driver, path])
	if real_godot:
		args.append("GODOT=" + OS.get_executable_path())
	args.append_array(PackedStringArray(env))
	args.append_array(PackedStringArray(["bash", "addons/wimi_test/run_suites.sh"]))
	args.append_array(PackedStringArray(suites))
	var output: Array = []
	var code := OS.execute(_bash(), args, output, true)
	return {"code": code, "text": "\n".join(output).replace("\r\n", "\n")}


## The bash running the tests (the runners export its path), else `bash` on PATH.
func _bash() -> String:
	var own := OS.get_environment("WIMI_TEST_BASH")
	return own if own != "" else "bash"


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
