extends SceneTree
## Headless test runner for WimiTestCase suites.
##
##   godot --headless --path . --script res://addons/wimi_test/run_tests.gd [-- options]
##
## Options (after `--`):
##   --test=<text>   only suites whose path contains <text>; `file::method`
##                   narrows to methods whose name contains the part after ::
##   --dir=<res://…> look for suites here too (repeatable)
##   --only-dirs     look only in the --dir folders, not the defaults
##   --timeout=<s>   per-test limit in seconds (default 60)
##
## Suites: files named *_test.gd or test_*.gd (not starting with "_") under
## res://tests and res://addons/wimi_*/tests, extending WimiTestCase. Only a
## file's own test_ methods run, not ones it inherits from another suite.
##
## A test fails when a check fails, when a SCRIPT ERROR is logged while it
## runs, or when it does not finish in time (a script error inside a
## coroutine stops it without returning). The last line is "RESULT: …" and
## the exit code is 0 only when every test passed. Run it through
## addons/wimi_test/run_tests.sh, which imports first and keeps the logs.

const DEFAULT_DIRS: Array[String] = ["res://tests"]
const ADDONS_DIR := "res://addons"
const ADDON_PREFIX := "wimi_"

var _log := WimiErrorLog.new()
var _filter_file := ""
var _filter_method := ""
var _extra_dirs: Array[String] = []
var _only_dirs := false
var _timeout_s := 60.0


func _initialize() -> void:
	_parse_args()
	OS.add_logger(_log)
	_run.call_deferred()


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--test="):
			var spec := arg.trim_prefix("--test=")
			var parts := spec.split("::", true, 1)
			_filter_file = parts[0]
			_filter_method = parts[1] if parts.size() > 1 else ""
		elif arg.begins_with("--dir="):
			_extra_dirs.append(arg.trim_prefix("--dir="))
		elif arg == "--only-dirs":
			_only_dirs = true
		elif arg.begins_with("--timeout="):
			_timeout_s = maxf(1.0, arg.trim_prefix("--timeout=").to_float())


func _run() -> void:
	var started := Time.get_ticks_msec()
	var passed := 0
	var failed: PackedStringArray = []
	var total_checks := 0
	var suites := _find_suites()
	if suites.is_empty():
		print("no test suites found")
	for path in suites:
		var script := load(path) as GDScript
		if script == null or not script.can_instantiate():
			print("\n== %s\n  FAIL could not load or compile" % path)
			failed.append(path)
			_log.take()
			continue
		var probe: Variant = script.new()
		if not (probe is WimiTestCase):
			print("\n== %s\n  skip (does not extend WimiTestCase)" % path)
			continue
		print("\n== ", path)
		for method in _own_tests(script):
			if _filter_method != "" and not method.contains(_filter_method):
				continue
			var result := await _run_test(script, method)
			total_checks += int(result["checks"])
			var ms: float = result["ms"]
			if (result["failures"] as PackedStringArray).is_empty():
				passed += 1
				print("  ok    %s (%d checks, %.0f ms)" % [method, result["checks"], ms])
			else:
				failed.append("%s::%s" % [path.get_file(), method])
				print("  FAIL  %s (%.0f ms)" % [method, ms])
				for line in result["failures"]:
					print("        - ", line)
	_remove_temp_dirs()
	var took := (Time.get_ticks_msec() - started) / 1000.0
	print("\n%d passed, %d failed, %d checks (%.1f s)" % [passed, failed.size(), total_checks, took])
	if failed.is_empty():
		print("RESULT: all checks passed")
	else:
		print("failed:\n  " + "\n  ".join(failed))
		print("RESULT: %d test(s) FAILED" % failed.size())
	OS.remove_logger(_log)
	quit(0 if failed.is_empty() else 1)


## Runs one test_ method on a fresh instance with before_each/after_each, a
## time limit, and script-error capture.
func _run_test(script: GDScript, method: String) -> Dictionary:
	_log.take()
	var test: WimiTestCase = script.new()
	test.tree = self
	var t0 := Time.get_ticks_usec()
	var finished := await _finish_within(test.before_each, _timeout_s)
	if finished:
		finished = await _finish_within(Callable(test, method), _timeout_s)
		if not finished:
			test.failures.append("did not finish within %.0f s (a script error inside a coroutine also ends here)" % _timeout_s)
	else:
		test.failures.append("before_each did not finish within %.0f s" % _timeout_s)
	if not await _finish_within(test.after_each, _timeout_s):
		test.failures.append("after_each did not finish within %.0f s" % _timeout_s)
	test._wimi_clean_up()
	await process_frame
	for error in _log.take():
		test.failures.append(error)
	return {
		"checks": test.checks,
		"failures": test.failures,
		"ms": (Time.get_ticks_usec() - t0) / 1000.0,
	}


## Calls `callable` (a coroutine or not) and waits for it, giving up after
## `limit` seconds. Returns whether it finished.
func _finish_within(callable: Callable, limit: float) -> bool:
	var state := {"done": false}
	var wrapper := func() -> void:
		await callable.call()
		state["done"] = true
	wrapper.call()
	var deadline := Time.get_ticks_msec() + int(limit * 1000.0)
	while not state["done"]:
		if Time.get_ticks_msec() > deadline:
			return false
		await process_frame
	return true


## The test_ methods `script` declares itself, in declaration order.
func _own_tests(script: GDScript) -> Array[String]:
	var out: Array[String] = []
	var source := script.source_code
	for entry in script.get_script_method_list():
		var method: String = entry["name"]
		if not method.begins_with("test_") or out.has(method):
			continue
		# get_script_method_list() includes inherited methods; keep a method
		# only when this file itself declares it.
		if source != "" and not source.contains("func %s(" % method):
			continue
		out.append(method)
	return out


func _find_suites() -> Array[String]:
	var dirs: Array[String] = []
	if not _only_dirs:
		dirs.append_array(DEFAULT_DIRS)
		var addons := DirAccess.open(ADDONS_DIR)
		if addons != null:
			for name in addons.get_directories():
				if name.begins_with(ADDON_PREFIX):
					dirs.append(ADDONS_DIR.path_join(name).path_join("tests"))
	dirs.append_array(_extra_dirs)
	var out: Array[String] = []
	for dir in dirs:
		_collect(dir, out)
	out.sort()
	if _filter_file != "":
		out = out.filter(func(p: String) -> bool: return p.contains(_filter_file))
	return out


func _collect(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		if not sub.begins_with(".") and not sub.begins_with("_"):
			_collect(dir_path.path_join(sub), out)
	for file in dir.get_files():
		if file.begins_with("_") or not file.ends_with(".gd"):
			continue
		if file.ends_with("_test.gd") or file.begins_with("test_"):
			var path := dir_path.path_join(file)
			if not out.has(path):
				out.append(path)


## Deletes every suite's temp_dir() for this run.
func _remove_temp_dirs() -> void:
	var root := "user://wimi_test_run_%d" % OS.get_process_id()
	if DirAccess.dir_exists_absolute(root):
		_remove_tree(root)


func _remove_tree(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_remove_tree(path.path_join(sub))
	for file in dir.get_files():
		dir.remove(file)
	DirAccess.remove_absolute(path)
