extends WimiTestCase
## Layers of one length as one track: which are in at what intensity, how they
## ease, and that they really sound together in the mixer.

const BUS := &"WimiTestLayers"


func after_each() -> void:
	WimiAudioBus.remove(BUS)


func _tone(hz: float) -> AudioStreamWAV:
	return WimiSynth.to_wav(WimiSynth.scale(WimiSynth.oscillator(0.5, hz, -1.0, WimiSynth.Wave.SINE, 16000), 0.4), 16000, true)


func _volumes(layers: WimiMusicLayers) -> Array[float]:
	var out: Array[float] = []
	for i in layers.stream.stream_count:
		out.append(layers.stream.get_sync_stream_volume(i))
	return out


func test_layers_come_in_one_after_the_other() -> void:
	var layers := WimiMusicLayers.new([_tone(100.0), _tone(200.0), _tone(400.0)], [-6.0, -3.0])
	check_eq(_volumes(layers), [-6.0, WimiMusicLayers.SILENT_DB, WimiMusicLayers.SILENT_DB] as Array[float], "the bed alone")
	layers.snap(0.5)
	check_near(_volumes(layers)[1], -3.0, 0.01, "halfway the second is all in")
	check_near(layers.share_of(2), 0.0, 0.001, "and the third still out")
	layers.snap(1.0)
	check_near(_volumes(layers)[2], 0.0, 0.01, "then the third, at its own level")
	check_near(_volumes(layers)[0], -6.0, 0.01, "the bed never moves")


func test_it_eases_in_fast_and_out_slowly() -> void:
	var layers := WimiMusicLayers.new([_tone(100.0), _tone(200.0)])
	layers.rise_seconds = 1.0
	layers.fall_seconds = 4.0
	layers.intensity = 3.0
	layers.advance(0.5)
	check_near(layers.current(), 0.5, 0.001, "half a second, half in (and never past all of it)")
	layers.advance(5.0)
	check_eq(layers.current(), 1.0, "in")
	layers.intensity = 0.0
	layers.advance(1.0)
	check_near(layers.current(), 0.75, 0.001, "out in its own time")


func test_the_mixer_plays_them_together() -> void:
	var index := WimiAudioBus.ensure(BUS)
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 2.0
	AudioServer.add_bus_effect(index, capture)
	var layers := WimiMusicLayers.new([_tone(200.0), _tone(1000.0)])
	var music := WimiMusic.new()
	music.bus = BUS
	music.crossfade_seconds = 0.0
	music.register_track("battle", layers.stream)
	add_node(music)
	music.play_track("battle")
	check(await _heard(capture, 200.0) > 0.2, "the bed sounds")
	check(await _heard(capture, 1000.0) < 0.02, "the layer that is out doesn't")
	layers.snap(1.0)
	check(await _heard(capture, 1000.0) > 0.2, "until it comes in")
	check(await _heard(capture, 200.0) > 0.2, "over the bed")
	music.stop()


## How much of `hz` there is in the next quarter of a second (its amplitude), past what
## the mixer had already made. It has gone round the loop's end by the last call.
func _heard(capture: AudioEffectCapture, hz: float) -> float:
	await tree.create_timer(0.15, true, false, true).timeout
	capture.clear_buffer()
	var rate := AudioServer.get_mix_rate()
	var want := int(rate * 0.25)
	await wait_until(func() -> bool: return capture.get_frames_available() >= want, 10.0)
	var sum := Vector2.ZERO
	var buffer := capture.get_buffer(want)
	for i in buffer.size():
		sum += Vector2.from_angle(TAU * hz * i / rate) * buffer[i].x
	return sum.length() * 2.0 / maxi(buffer.size(), 1)
