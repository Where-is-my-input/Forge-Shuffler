extends SceneTree
## Renders synth recipes to WAV files and prints a level table, so a sound set
## can be auditioned and compared without running the game:
##
##   godot --headless --path . --log-file build/export.log \
##     --script res://addons/wimi_audio/tools/wimi_export_sfx.gd -- [--recipes=<source>] [--out=<dir>]
##
## <source> (default: the WimiSfxRecipes examples) is one of
##   res://….gd    a script with a static all() -> {name: recipe}
##   res://….tres  a WimiSynthRecipe (named after its file)
##   res://….json  {name: recipe}
## <dir> defaults to user://wimi_sfx_export.
##
## Columns: peak sample (dBFS), loudest 50 ms RMS window (dBFS), samples at full
## scale, length (s), and whether it loops.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var source := ""
	var out := "user://wimi_sfx_export"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--recipes="):
			source = arg.trim_prefix("--recipes=")
		elif arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	var recipes := load_recipes(source)
	if recipes.is_empty():
		printerr("wimi_export_sfx: no recipes found in \"%s\"" % source)
		quit(1)
		return
	var failed := 0
	print("%-18s %8s %8s %6s %6s %5s" % ["sound", "peak", "rms50", "clip", "len", "loop"])
	for row in WimiSynth.export_wavs(recipes, out):
		print("%-18s %8.1f %8.1f %6d %6.2f %5s" % [row["name"], row["peak_db"], row["loudness_db"], row["clipped"],
			row["seconds"], "yes" if bool(row["loops"]) else "no"])
		if int(row["error"]) != OK:
			printerr("  could not write %s (error %d)" % [row["path"], row["error"]])
			failed += 1
	print("WAV files written to ", ProjectSettings.globalize_path(out))
	quit(1 if failed > 0 else 0)


## name -> recipe from `source` (see the script doc); the examples for "".
static func load_recipes(source: String) -> Dictionary:
	if source == "":
		return WimiSfxRecipes.all()
	match source.get_extension().to_lower():
		"gd":
			var script := load(source) as GDScript
			if script == null:
				return {}
			for method in script.get_script_method_list():
				if str(method["name"]) == "all":
					var made: Variant = script.call("all")
					if made is Dictionary:
						return made
		"tres", "res":
			var recipe := load(source) as WimiSynthRecipe
			if recipe != null:
				return {source.get_file().get_basename(): recipe}
		"json":
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(source))
			if parsed is Dictionary:
				return parsed
	return {}
