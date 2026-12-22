extends WimiTestCase
## WimiSoundMeter: numbers for sounds nobody is listening to, each checked on a sound
## made so that its number is known.

const RATE := 22050


func _tone(hz: float, seconds: float, amplitude: float = 0.5, fade: float = 0.01) -> PackedFloat32Array:
	var buffer := _sine(hz, seconds, amplitude)
	return WimiSynth.apply_fades(buffer, fade, fade, RATE) if fade > 0.0 else buffer


func _sine(hz: float, seconds: float, amplitude: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * RATE))
	for i in out.size():
		out[i] = sin(TAU * hz * i / RATE) * amplitude
	return out


func _wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	return WimiSynth.to_wav(samples, RATE, loop)


func test_loudness_and_where_the_energy_is() -> void:
	var low := WimiSoundMeter.measure(_wav(_tone(100.0, 0.5)))
	var clear := WimiSoundMeter.measure(_wav(_tone(2000.0, 0.5)))
	for row: Dictionary in [low, clear]:
		check_near(row["seconds"], 0.5, 0.001, "its length")
		check_near(row["peak_db"], -6.02, 0.1, "half of full scale")
		check_near(row["loudness_db"], -9.03, 0.2, "a sine is 3 dB under its peak")
		check_eq(row["clipped"], 0, "nothing clipped")
		check(not row["loops"], "no loop")
	check_near(low["centroid"], 100.0, 15.0, "its middle is at 100 Hz")
	check_near(clear["centroid"], 2000.0, 20.0, "and at 2000")
	check(float(clear["clear_db"]) > float(clear["loudness_db"]) - 1.5, "2 kHz is where the ear is sharp: %.1f" % clear["clear_db"])
	check(float(low["clear_db"]) < -60.0, "100 Hz isn't: %.1f" % low["clear_db"])
	check(float(low["small_db"]) < float(low["loudness_db"]) - 9.0, "and small speakers lose it: %.1f" % low["small_db"])
	check(float(clear["small_db"]) > float(clear["loudness_db"]) - 0.5, "2 kHz they keep")


func test_ends_offset_and_clipping() -> void:
	var good := WimiSoundMeter.measure(_wav(_tone(440.0, 0.3)))
	# The last millisecond of a 10 ms fade: at most 0.5 * sin(9 degrees).
	check(good["start"] < 0.001 and good["end"] < 0.079, "a faded sound starts at nothing and ends near it: %.4f, %.4f" % [good["start"], good["end"]])
	var cut := _sine(440.0, 0.3, 0.5)
	cut.resize(cut.size() - 12)
	cut.append(0.5)
	check(float(WimiSoundMeter.measure(_wav(cut))["end"]) > 0.4, "one cut off clicks")
	var lifted := _tone(440.0, 0.3, 0.3)
	for i in lifted.size():
		lifted[i] += 0.1
	check_near(WimiSoundMeter.measure(_wav(lifted))["dc"], 0.1, 0.005, "an offset")
	check_gt(WimiSoundMeter.measure(_wav(_sine(440.0, 0.3, 1.5)))["clipped"], 100, "too loud")
	var row := WimiSoundMeter.table({"good": good}).split("\n")
	check(row.size() == 2 and row[1].begins_with("good") and row[1].contains("440"), "as a row to read: %s" % row[row.size() - 1])


func test_a_loops_seam() -> void:
	# 100 whole waves, and 100 and a quarter.
	var whole := WimiSoundMeter.measure(_wav(_sine(441.0, 100.0 / 441.0, 0.5), true))
	var broken := WimiSoundMeter.measure(_wav(_sine(441.0, 100.25 / 441.0, 0.5), true))
	check(whole["loops"] and float(whole["seam"]) < 2.0, "goes round without a jump: %.1f" % whole["seam"])
	check(float(broken["seam"]) > 5.0, "and one that jumps: %.1f" % broken["seam"])


func test_whether_a_call_is_heard_over_another_sound() -> void:
	var call: PackedFloat32Array = WimiSoundMeter.measure(_wav(_tone(2000.0, 0.4)))["clear"]
	var thud: PackedFloat32Array = WimiSoundMeter.measure(_wav(_tone(100.0, 0.4, 0.9)))["clear"]
	var hiss: PackedFloat32Array = WimiSoundMeter.measure(_wav(_tone(2000.0, 0.4, 0.25)))["clear"]
	check(WimiSoundMeter.over(call, thud) > 30.0, "a low thud doesn't hide it, however loud")
	check_near(WimiSoundMeter.over(call, hiss), 6.0, 0.3, "one half as strong in the same band: 6 dB")
	check_near(WimiSoundMeter.over(call, hiss, 6.0), 0.0, 0.3, "played 6 dB louder: level")
	check(WimiSoundMeter.over(call, hiss, 0.0, 0.2) > 40.0, "coming 0.2 s later it leaves the start clear")
	check(WimiSoundMeter.over(call, hiss, 0.0, -0.2) > 40.0, "having come before it, the end")
	check_near(WimiSoundMeter.over(call, hiss, 0.0, 0.0), 6.0, 0.3, "together: 6 dB again")
	check_near(WimiSoundMeter.over(call, thud, 0.0, WimiSoundMeter.ANY, WimiSoundMeter.top(hiss)), 6.0, 0.3, "over what always plays")


func test_the_parts_of_one_cue_stand_apart() -> void:
	var loud := WimiSoundMeter.levels(_tone(500.0, 0.3), RATE)
	var soft := WimiSoundMeter.levels(_tone(500.0, 0.3, 0.05), RATE)
	var together := WimiSoundMeter.apart([["loud", 0.0, loud], ["soft", 0.0, soft]] as Array[Array])
	check(together["loud"] > 15.0 and together["soft"] < -15.0, "at once the soft one is lost: %s" % together)
	var after := WimiSoundMeter.apart([["loud", 0.0, loud], ["soft", 0.4, soft]] as Array[Array])
	check(after["soft"] > 40.0, "after it, heard: %s" % after)
	# Two equal ones are two, not one.
	var twins := WimiSoundMeter.apart([["a", 0.0, loud], ["b", 0.0, loud]] as Array[Array])
	check_near(twins["a"], 0.0, 0.1, "each other's match")


func test_many_at_once_are_the_same_as_one_by_one() -> void:
	var streams := {}
	for i in 6:
		streams["s%d" % i] = _wav(_tone(200.0 + i * 300.0, 0.2))
	var all := WimiSoundMeter.measure_all(streams)
	check_eq(all.keys(), streams.keys(), "each by its name")
	for key: String in streams:
		check_eq(all[key], WimiSoundMeter.measure(streams[key] as AudioStreamWAV), key)
