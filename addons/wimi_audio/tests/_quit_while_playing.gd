extends SceneTree
## Run by sfx_test.gd in a Godot of its own: a game that quits in the middle of
## its sounds, one of them on a player of a scene's own.


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var sfx := WimiSfx.new()
	sfx.exit_wait = 0.1
	sfx.auto_click_buttons = false
	sfx.add_event(&"long", {"streams": [WimiSynth.to_wav(WimiSynth.silence(20.0, 8000), 8000)]})
	root.add_child(sfx)
	sfx.play(&"long")
	var scene := Node.new()
	root.add_child(scene)
	var own := sfx.create_player(&"long") as AudioStreamPlayer
	scene.add_child(own)
	own.play()
	await create_timer(0.3).timeout
	print("PLAYING %s %s" % [sfx.playing_count(), own.playing])
	quit()
