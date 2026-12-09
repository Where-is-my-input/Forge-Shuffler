extends SceneTree
## Loads every script and scene in the project so any parse, compile or
## broken-reference error shows up at once.
##
##   godot --headless --path . --script res://addons/wimi_test/compile_check.gd [-- options]
##
## Options (after `--`):
##   --root=<res://…>   check only under this folder (repeatable; default res://)
##   --skip=<res://…>   leave this folder out (repeatable)
##   --no-scenes        scripts only
##   --all-addons       also check third-party addons (by default only
##                      addons/wimi_* are checked: others may need their
##                      GDExtension, which headless runs often lack)
##
## Prints "compile check: N broken" and exits 1 when N > 0. Run it after an
## import pass (`--import`), or new class_names are not known yet.

const ALWAYS_SKIP: Array[String] = ["res://.godot", "res://build", "res://export_templates"]

var _roots: Array[String] = []
var _skips: Array[String] = []
var _scenes := true
var _all_addons := false
var _log := WimiErrorLog.new()


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--root="):
			_roots.append(arg.trim_prefix("--root="))
		elif arg.begins_with("--skip="):
			_skips.append(arg.trim_prefix("--skip="))
		elif arg == "--no-scenes":
			_scenes = false
		elif arg == "--all-addons":
			_all_addons = true
	if _roots.is_empty():
		_roots.append("res://")
	_skips.append_array(ALWAYS_SKIP)
	OS.add_logger(_log)
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var files: Array[String] = []
	for root in _roots:
		_collect(root, files)
	files.sort()
	var broken := 0
	var scripts := 0
	var scenes := 0
	for path in files:
		_log.take()
		var ok := true
		var resource := load(path)
		if path.ends_with(".gd"):
			scripts += 1
			var script := resource as Script
			ok = script != null and (script.can_instantiate() or _is_abstract(script))
		else:
			scenes += 1
			var scene := resource as PackedScene
			ok = scene != null and scene.can_instantiate()
		var errors := _log.take()
		if not ok or not errors.is_empty():
			broken += 1
			print("BROKEN ", path)
			for line in errors:
				print("    ", line)
	print("checked %d scripts, %d scenes" % [scripts, scenes])
	print("compile check: %d broken" % broken)
	print("RESULT: all checks passed" if broken == 0 else "RESULT: %d file(s) broken" % broken)
	OS.remove_logger(_log)
	quit(1 if broken > 0 else 0)


func _is_abstract(script: Script) -> bool:
	return script.has_method("is_abstract") and bool(script.call("is_abstract"))


func _collect(dir_path: String, out: Array[String]) -> void:
	for skip in _skips:
		if dir_path.trim_suffix("/") == skip.trim_suffix("/"):
			return
	if not _all_addons and dir_path.get_base_dir() == "res://addons" and not dir_path.get_file().begins_with("wimi_"):
		return
	var dir := DirAccess.open(dir_path)
	if dir == null or dir.file_exists(".gdignore"):
		return
	for sub in dir.get_directories():
		if not sub.begins_with("."):
			_collect(dir_path.path_join(sub), out)
	for file in dir.get_files():
		if file.ends_with(".gd") or (_scenes and file.ends_with(".tscn")):
			out.append(dir_path.path_join(file))
