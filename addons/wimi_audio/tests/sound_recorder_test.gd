extends WimiTestCase
## WimiSoundRecorder: what reaches a bus, recorded as it plays (the mixer runs headless
## too), its levels and its loudest moments.

const BUS := &"WimiTestRecorder"


func before_each() -> void:
	WimiAudioBus.ensure(BUS)


func after_each() -> void:
	WimiAudioBus.remove(BUS)


func _play(amplitude: float, seconds: float) -> AudioStreamPlayer:
	var samples := PackedFloat32Array()
	samples.resize(int(seconds * 22050))
	for i in samples.size():
		samples[i] = sin(TAU * 440.0 * i / 22050) * amplitude
	var player := AudioStreamPlayer.new()
	player.stream = WimiSynth.to_wav(samples, 22050)
	player.bus = BUS
	add_node(player)
	player.play()
	return player


func test_it_hears_what_plays_and_says_where_it_was_loud() -> void:
	var recorder := WimiSoundRecorder.new()
	add_node(recorder)
	check(recorder.start(BUS), "it starts")
	check(recorder.is_recording(), "and is on")
	recorder.note("soft")
	var soft := _play(0.1, 0.4)
	await soft.finished
	await tree.create_timer(0.9).timeout
	recorder.note("loud")
	var loud := _play(0.5, 0.4)
	await loud.finished
	await tree.create_timer(0.2).timeout
	var effects := AudioServer.get_bus_effect_count(AudioServer.get_bus_index(BUS))
	recorder.stop()
	check_eq(AudioServer.get_bus_effect_count(AudioServer.get_bus_index(BUS)), effects - 1, "it takes its effect off the bus")
	var length := recorder.seconds()
	check(length > 1.5, "%.2f s of it" % length)
	check_eq(recorder.lost_frames(), 0, "nothing lost")
	check_near(recorder.level()["peak_db"], -6.0, 0.6, "as loud as it was played")
	var moments := recorder.loudest(2, 0.3)
	check_eq(moments[0]["notes"], PackedStringArray(["loud"]), "the loudest, and what began there: %s" % [moments])
	var quiet := recorder.level(0.0, float(moments[0]["at"]) - 0.6)
	check_near(quiet["peak_db"], -20.0, 1.0, "the soft one before it")
	check(float(quiet["rms_db"]) < float(quiet["peak_db"]) - 2.5, "its RMS under its peak")
	var path := temp_dir().path_join("heard/match.wav")
	check_eq(recorder.save_wav(path), OK, "written, folder and all")
	var again := AudioStreamWAV.load_from_file(path)
	check(again.stereo and absf(again.get_length() - length) < 0.01, "%.2f s in both ears" % again.get_length())
	# Stopped, it hears no more; started again, it starts anew.
	_play(0.5, 0.1)
	await frames(5)
	check_eq(recorder.seconds(), length, "stopped is stopped")
	recorder.start(BUS)
	check(recorder.seconds() < length and recorder.notes.is_empty(), "and a new one starts from nothing")
	recorder.get_parent().remove_child(recorder)
	check_eq(AudioServer.get_bus_effect_count(AudioServer.get_bus_index(BUS)), effects - 1, "leaving the tree ends it")
	recorder.free()


func test_no_such_bus() -> void:
	var recorder := WimiSoundRecorder.new()
	add_node(recorder)
	check(not recorder.start(&"NoSuchBus"), "it says no")
	check_eq(recorder.loudest(), [] as Array[Dictionary], "with nothing heard")
	check_eq(recorder.level()["peak_db"], linear_to_db(0.000001), "silence")
