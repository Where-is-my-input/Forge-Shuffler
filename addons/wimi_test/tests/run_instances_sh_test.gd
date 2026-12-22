extends WimiTestCase
## Runs run_instances.sh itself, through bash, on a small project made in
## temp_dir(), and checks what it promises: several Godot instances at once
## (they meet each other, which one after another could not), each with its
## own arguments, log and Godot log and a throwaway user://, a delay between
## starts, one timeout that kills an instance that hangs, and one exit code
## that fails on a non-zero exit, a hang or a SCRIPT ERROR logged by an
## instance that still exits 0. A bad call is exit 2.

const MODULE := "res://addons/wimi_test"

## The instance. Its user arguments pick what it does:
##   --sync=<n>   writes its own file in sync/ and waits (20 s at most) for n
##                files there: it only ends if the others run at the same time
##   --mode=fail  exits 3;  --mode=hang  never returns;  --mode=error  makes
##                a runtime error, then exits 0
const PROBE := """extends SceneTree


func _initialize() -> void:
	var mode := "ok"
	var peers := 0
	var who := "?"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mode="):
			mode = arg.trim_prefix("--mode=")
		elif arg.begins_with("--sync="):
			peers = int(arg.trim_prefix("--sync="))
		elif arg.begins_with("--name="):
			who = arg.trim_prefix("--name=")
	print("PROBE start: %.2f" % Time.get_unix_time_from_system())
	print("PROBE args: [" + " ".join(OS.get_cmdline_user_args()) + "]")
	print("PROBE user:// is " + OS.get_user_data_dir())
	print("PROBE timeout setting: [" + OS.get_environment("WIMI_TEST_TIMEOUT") + "]")
	print("PROBE listens on: [" + OS.get_environment("WIMI_NET_BIND") + "]")
	var file := FileAccess.open("user://probe.txt", FileAccess.WRITE)
	file.store_string(who)
	file.close()
	if peers > 0:
		var dir := ProjectSettings.globalize_path("res://sync")
		DirAccess.make_dir_recursive_absolute(dir)
		var mine := FileAccess.open(dir.path_join(who + ".up"), FileAccess.WRITE)
		mine.store_string("up")
		mine.close()
		var waited := 0
		while DirAccess.get_files_at(dir).size() < peers and waited < 200:
			OS.delay_msec(100)
			waited += 1
		if DirAccess.get_files_at(dir).size() < peers:
			print("PROBE nobody came")
			quit(4)
			return
		print("PROBE met %d instances" % DirAccess.get_files_at(dir).size())
	match mode:
		"fail":
			quit(3)
		"hang":
			while true:
				pass
		"error":
			_read([])
			print("PROBE past the error")
			quit(0)
		_:
			quit(0)


func _read(list: Array) -> void:
	var value: Variant = list[2]
	print(value)
"""

## cd into the project, drop the WIMI_* settings this run inherited, then run
## the rest of the arguments (env assignments and the command).
const DRIVER := """cd "$1" || exit 2
shift
unset WIMI_TEST_LOGS WIMI_TEST_TIMEOUT WIMI_INSTANCES_DELAY WIMI_TEST_ISOLATE_USER WIMI_GODOT_ARGS WIMI_NET_BIND
exec env "$@"
"""

var project := ""


func before_all() -> void:
	project = ProjectSettings.globalize_path(temp_dir().path_join("instances"))
	_write(project.path_join("project.godot"), "config_version=5\n\n[application]\n\nconfig/name=\"WimiInstancesProbe\"\n")
	_write(project.path_join("addons/wimi_test/run_instances.sh"), FileAccess.get_file_as_string(MODULE.path_join("run_instances.sh")))
	_write(project.path_join("probe.gd"), PROBE)


func test_instances_run_at_once_each_with_its_own_arguments_and_log() -> void:
	_clear_sync()
	var run := _run(["WIMI_TEST_TIMEOUT=120"], ["--logs=build/logs-all", "--tag=all",
			"a=--script res://probe.gd -- --sync=3 --name=a --colour=red",
			"b=--script res://probe.gd -- --sync=3 --name=b",
			"c=--script res://probe.gd -- --sync=3 --name=c --colour=blue"])
	var text: String = run["text"]
	check_eq(run["code"], 0, "every instance passes: " + text)
	check_has(text, "all instances passed", "and the run says so")
	for label in ["all-a", "all-b", "all-c"]:
		check_has(text, "pass  %s (" % label, "%s is reported" % label)
		var log := _log("build/logs-all", label)
		check_has(log, "PROBE met 3 instances", label + " met the other two, so they ran at the same time")
		check(FileAccess.file_exists(project.path_join("build/logs-all/godot/%s.log" % label)),
				label + "'s Godot log is in the log folder's godot/")
	check_has(_log("build/logs-all", "all-a"), "PROBE args: [--sync=3 --name=a --colour=red]", "a gets its own arguments")
	check_has(_log("build/logs-all", "all-b"), "PROBE args: [--sync=3 --name=b]", "b gets its own, and none of a's")
	check_has(_log("build/logs-all", "all-c"), "PROBE args: [--sync=3 --name=c --colour=blue]", "c gets its own")
	check(not _log("build/logs-all", "all-b").contains("red"), "a log holds only its own instance's output")
	# Each has a user:// of its own in build/test-user/<name>, with its file.
	for label in ["all-a", "all-b", "all-c"]:
		var dir := _user_dir(_log("build/logs-all", label))
		check_has(dir, "/build/test-user/%s/" % label, label + "'s user:// is build/test-user/<name>")
		check(FileAccess.file_exists(dir.path_join("probe.txt")), label + "'s file is there")
	check_has(_log("build/logs-all", "all-a"), "PROBE timeout setting: []", "the launcher's settings stay out of the engine's environment")
	check_has(_log("build/logs-all", "all-a"), "PROBE listens on: [127.0.0.1]", "a game it starts is told to listen on this PC only")


func test_the_delay_between_starts() -> void:
	var run := _run([], ["--logs=build/logs-delay", "--delay=3", "--timeout=120",
			"first=--script res://probe.gd", "second=--script res://probe.gd"])
	check_eq(run["code"], 0, "both pass: " + run["text"])
	var first := _started(_log("build/logs-delay", "first"))
	var second := _started(_log("build/logs-delay", "second"))
	check(first > 0.0 and second - first >= 2.5, "the second starts about 3 s after the first: %.2f" % (second - first))


func test_an_instance_that_exits_non_zero_fails_the_run() -> void:
	var run := _run(["WIMI_TEST_TIMEOUT=120"], ["--logs=build/logs-fail",
			"good=--script res://probe.gd", "bad=--script res://probe.gd -- --mode=fail"])
	var text: String = run["text"]
	check_eq(run["code"], 1, "the run fails")
	check_has(text, "pass  good (", "the other one passes")
	check_has(text, "FAIL  bad (", "the failing one is named")
	check_has(text, "- exit 3", "with its exit code")
	check_has(text, "FAILED: bad\n", "and is the only one in the summary")
	check(not text.contains("all instances passed"), "which does not say everything passed")


func test_a_hanging_instance_is_killed_at_the_timeout() -> void:
	var started := Time.get_ticks_msec()
	var run := _run([], ["--logs=build/logs-hang", "--timeout=5",
			"fine=--script res://probe.gd", "stuck=--script res://probe.gd -- --mode=hang"])
	var text: String = run["text"]
	check_eq(run["code"], 1, "the run fails")
	check_has(text, "pass  fine (", "the other one passes")
	check(text.contains("FAIL  stuck (") and (text.contains("exit 124, stopped at the timeout") or text.contains("exit 137, stopped at the timeout")),
			"the stuck one is stopped at the timeout: " + text)
	check_lt(Time.get_ticks_msec() - started, 90000, "within the timeout and the KILL after it")


func test_a_script_error_fails_an_instance_that_exits_zero() -> void:
	var run := _run(["WIMI_TEST_TIMEOUT=120"], ["--logs=build/logs-error",
			"good=--script res://probe.gd", "broken=--script res://probe.gd -- --mode=error"])
	var text: String = run["text"]
	check_eq(run["code"], 1, "the run fails")
	check_has(_log("build/logs-error", "broken"), "PROBE past the error", "the instance went on and exited 0")
	check_has(text, "FAIL  broken (", "it is named")
	check_has(text, "exit 0, but it logged a script error", "with the reason")
	check_has(text, "SCRIPT ERROR: Out of bounds get index '2'", "and its first script error")
	check_has(text, "_read (res://probe.gd:", "with where it happened")
	check_has(text, "pass  good (", "the clean one passes")
	check_has(text, "FAILED: broken\n", "only the broken one is in the summary")


func test_show_picks_lines_of_each_log() -> void:
	var run := _run(["WIMI_TEST_TIMEOUT=120"], ["--logs=build/logs-show", "--show=PROBE args",
			"x=--script res://probe.gd -- --name=x"])
	check_eq(run["code"], 0, "it passes")
	check_has(run["text"], "      | PROBE args: [--name=x]", "the matching line is shown under its instance")
	check(not (run["text"] as String).contains("PROBE user://"), "and no other")


func test_a_bad_call_is_exit_2() -> void:
	check_eq(_run([], ["--logs=build/logs-bad"])["code"], 2, "no instance")
	check_eq(_run([], ["--logs=build/logs-bad", "notaspec"])["code"], 2, "an instance without a name=")
	check_eq(_run([], ["--logs=build/logs-bad", "a=--script res://probe.gd", "a=--script res://probe.gd"])["code"], 2,
			"two instances with one name")
	check_eq(_run([], ["--logs=build/logs-bad", "--nonsense=1", "a=--script res://probe.gd"])["code"], 2, "an unknown option")
	check_eq(_run([], ["--logs=build/logs-bad", "--timeout=soon", "a=--script res://probe.gd"])["code"], 2, "a timeout that is not seconds")
	var no_engine := _run(["GODOT=" + project.path_join("no-such-godot")], ["--logs=build/logs-bad", "a=--script res://probe.gd"], false)
	check_eq(no_engine["code"], 2, "a Godot that does not exist")
	check(not DirAccess.dir_exists_absolute(project.path_join("build/test-user/a")), "and nothing started")


func _clear_sync() -> void:
	var dir := project.path_join("sync")
	for file in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))


## <log folder>/<label>.log, as text.
func _log(folder: String, label: String) -> String:
	return FileAccess.get_file_as_string(project.path_join(folder).path_join(label + ".log"))


## Where the instance whose log is `text` said its user:// was ("" if it didn't).
func _user_dir(text: String) -> String:
	var at := text.find("PROBE user:// is ")
	if at < 0:
		return ""
	return text.substr(at).get_slice("\n", 0).trim_prefix("PROBE user:// is ").strip_edges().replace("\\", "/")


## The time an instance said it started, in seconds (0 if it didn't).
func _started(text: String) -> float:
	var at := text.find("PROBE start: ")
	if at < 0:
		return 0.0
	return text.substr(at).get_slice("\n", 0).trim_prefix("PROBE start: ").to_float()


## Runs run_instances.sh in the project through bash with `env` (KEY=value)
## and `args`, with this Godot unless `real_godot` is false (then env names its
## own). Returns its exit code and output.
func _run(env: Array, args: Array, real_godot: bool = true) -> Dictionary:
	var driver := project.path_join("_drive.sh")
	_write(driver, DRIVER)
	var all := PackedStringArray([driver, project])
	if real_godot:
		all.append("GODOT=" + OS.get_executable_path())
	all.append_array(PackedStringArray(env))
	all.append_array(PackedStringArray(["bash", "addons/wimi_test/run_instances.sh"]))
	all.append_array(PackedStringArray(args))
	var output: Array = []
	var code := OS.execute(_bash(), all, output, true)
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
