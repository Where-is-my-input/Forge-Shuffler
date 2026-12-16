extends SceneTree
## Bakes BattleSounds' recipes into sfx/synth/<name>.wav with WimiSynth and
## writes each one's fingerprint to sfx/synth/baked.cfg, which
## tests/battle_sounds_test.gd checks against the recipes. Run it after
## changing a recipe (Git Bash, from the project root), then import:
##   godot --headless --path . --log-file build/bake.log --script res://tools/bake_sounds.gd
##   godot --headless --path . --log-file build/import.log --import
## Prints each sound's level; quits with 1 if a file can't be written or clips.


func _init() -> void:
	var recipes: Dictionary = BattleSounds.all()
	var rows: Array[Dictionary] = WimiSynth.export_wavs(recipes, BattleSounds.SYNTH_DIR)
	var failed: bool = false
	for row: Dictionary in rows:
		var error: int = row["error"]
		var clipped: int = row["clipped"]
		print("%-12s %5.2f s  loudness %6.1f dB  peak %6.1f dB  clipped %d%s" % [row["name"], row["seconds"],
			row["loudness_db"], row["peak_db"], clipped, "" if error == OK else "  WRITE ERROR %d" % error])
		failed = failed or error != OK or clipped > 0
	var manifest: ConfigFile = ConfigFile.new()
	manifest.set_value("baked", "engine_version", WimiSynth.ENGINE_VERSION)
	for key: Variant in recipes:
		manifest.set_value("fingerprints", str(key), WimiSynth.fingerprint(recipes[key]))
	var saved: int = manifest.save(BattleSounds.MANIFEST)
	if saved != OK:
		printerr("Can't write %s: %d" % [BattleSounds.MANIFEST, saved])
		failed = true
	print("Baked %d sounds into %s" % [rows.size(), BattleSounds.SYNTH_DIR])
	quit(1 if failed else 0)
