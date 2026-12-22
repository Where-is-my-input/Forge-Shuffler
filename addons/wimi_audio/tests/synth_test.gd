extends WimiTestCase

const RATE := WimiSynth.DEFAULT_RATE


func after_each() -> void:
	WimiSynth.disk_cache_dir = ""
	WimiSynth.clear_cache()


func test_oscillator_waves() -> void:
	for wave: WimiSynth.Wave in [WimiSynth.Wave.SINE, WimiSynth.Wave.SQUARE, WimiSynth.Wave.TRIANGLE, WimiSynth.Wave.SAW]:
		var buffer := WimiSynth.oscillator(1.0, 440.0, -1.0, wave)
		check_eq(buffer.size(), RATE, "wave %d lasts one second" % wave)
		check_near(WimiSynth.peak(buffer), 1.0, 0.15, "wave %d peaks near 1" % wave)
		check_near(_crossings(buffer), 880, 6, "wave %d crosses zero twice per cycle at 440 Hz" % wave)
		if wave != WimiSynth.Wave.SQUARE:
			check(absf(buffer[0]) < 0.01, "wave %d starts at 0, so it needs no attack" % wave)
	var plain := WimiSynth.oscillator(0.5, 300.0)
	var rich := WimiSynth.oscillator(0.5, 300.0, -1.0, WimiSynth.Wave.SINE, RATE, PackedFloat32Array([0.5, 0.25]))
	check(WimiSynth.peak(rich) > WimiSynth.peak(plain) * 1.2, "harmonics add partials")
	var above := WimiSynth.oscillator(0.1, 10000.0, -1.0, WimiSynth.Wave.SINE, RATE, PackedFloat32Array([1.0]))
	check_near(WimiSynth.peak(above), 1.0, 0.01, "a partial past 0.45 x rate is left out")


func test_band_limited_square_has_less_aliasing_steps() -> void:
	# A naive square jumps by 2 in one sample; PolyBLEP spreads each edge.
	var square := WimiSynth.oscillator(0.2, 3000.0, -1.0, WimiSynth.Wave.SQUARE)
	var biggest := 0.0
	for i in range(1, square.size()):
		biggest = maxf(biggest, absf(square[i] - square[i - 1]))
	check(biggest < 1.9, "PolyBLEP softens the square's edges (largest step %.2f)" % biggest)


func test_pitch_glide() -> void:
	var glide := WimiSynth.oscillator(1.0, 200.0, 800.0)
	var tenth := RATE >> 3
	var start := _crossings(glide.slice(0, tenth))
	var finish := _crossings(glide.slice(glide.size() - tenth))
	check(finish > start * 3, "it rises (%d crossings early, %d late)" % [start, finish])
	var biggest := 0.0
	for i in range(1, glide.size()):
		biggest = maxf(biggest, absf(glide[i] - glide[i - 1]))
	check(biggest < TAU * 800.0 / RATE * 1.05, "phase accumulation never jumps (largest step %.3f)" % biggest)
	var linear := WimiSynth.oscillator(1.0, 200.0, 800.0, WimiSynth.Wave.SINE, RATE, PackedFloat32Array(), false)
	var middle := _crossings(linear.slice((RATE >> 1) - (tenth >> 1), (RATE >> 1) + (tenth >> 1)))
	check_near(middle, 125, 6, "a linear glide is at 500 Hz halfway")


func test_noise_is_seeded_and_filtered() -> void:
	var a := WimiSynth.noise(0.2, 42)
	var b := WimiSynth.noise(0.2, 42)
	var c := WimiSynth.noise(0.2, 43)
	check(a == b, "the same seed gives the same noise")
	check(a != c, "another seed gives other noise")
	var dark := WimiSynth.noise(0.2, 42, 500.0)
	check(_roughness(dark) < _roughness(a) * 0.3, "low-passed noise moves far less from sample to sample")
	var thin := WimiSynth.noise(0.5, 42, 0.0, -1.0, 2000.0)
	check(absf(_mean(thin)) < 0.01, "high-passed noise has no offset")
	var bed := WimiSynth.noise_bed(1.0, 7, 200.0, 3000.0)
	check(_seam(bed) <= _largest_step(bed), "a noise bed wraps without a seam (%.4f vs %.4f)" % [_seam(bed), _largest_step(bed)])


func test_envelopes() -> void:
	var adsr := WimiSynth.apply_adsr(_ones(1.0), 0.1, 0.1, 0.5, 0.2)
	check_near(adsr[0], 0.0, 0.001, "adsr starts silent")
	check_near(adsr[_at(0.1)], 1.0, 0.01, "adsr reaches 1 after the attack")
	check_near(adsr[_at(0.5)], 0.5, 0.01, "adsr holds the sustain level")
	check_near(adsr[adsr.size() - 1], 0.0, 0.001, "adsr releases to 0")
	var decayed := WimiSynth.apply_attack_decay(_ones(1.0), 0.01, 10.0)
	check_near(decayed[0], 0.0, 0.001, "the attack starts at 0")
	check_near(decayed[_at(0.5)], exp(-5.0), 0.01, "the decay is exponential")
	var faded := WimiSynth.apply_fades(_ones(0.5), 0.05, 0.05)
	check(absf(faded[0]) < 0.001 and absf(faded[faded.size() - 1]) < 0.001, "fades start and end at 0")
	check_near(faded[_at(0.25)], 1.0, 0.0001, "fades leave the middle alone")
	var trem := WimiSynth.apply_tremolo(_ones(1.0), 2.0, 0.5)
	check_near(trem[0], 1.0, 0.0001, "tremolo starts at full level")
	check_near(trem[_at(0.25)], 0.5, 0.01, "tremolo dips by its depth")


func test_filters() -> void:
	var low_tone := WimiSynth.oscillator(0.5, 200.0)
	var high_tone := WimiSynth.oscillator(0.5, 6000.0)
	var lp_low := WimiSynth.biquad(low_tone.duplicate(), WimiSynth.Filter.LOWPASS, 1000.0)
	var lp_high := WimiSynth.biquad(high_tone.duplicate(), WimiSynth.Filter.LOWPASS, 1000.0)
	check(_tail_peak(lp_low) > 0.9 and _tail_peak(lp_high) < 0.1, "biquad low-pass keeps 200 Hz, cuts 6 kHz")
	var hp_low := WimiSynth.biquad(low_tone.duplicate(), WimiSynth.Filter.HIGHPASS, 2000.0)
	var hp_high := WimiSynth.biquad(high_tone.duplicate(), WimiSynth.Filter.HIGHPASS, 2000.0)
	check(_tail_peak(hp_low) < 0.05 and _tail_peak(hp_high) > 0.9, "biquad high-pass cuts 200 Hz, keeps 6 kHz")
	var centre := WimiSynth.oscillator(0.5, 1000.0)
	var bp := WimiSynth.biquad(centre.duplicate(), WimiSynth.Filter.BANDPASS, 1000.0, 4.0)
	check_near(_tail_peak(bp), 1.0, 0.05, "biquad band-pass is 0 dB at its centre")
	var svf_band := WimiSynth.svf(centre.duplicate(), WimiSynth.Filter.BANDPASS, 1000.0, -1.0, 4.0)
	var svf_off := WimiSynth.svf(low_tone.duplicate(), WimiSynth.Filter.BANDPASS, 1000.0, -1.0, 4.0)
	check(_tail_peak(svf_band) > 0.9 and _tail_peak(svf_off) < 0.2, "SVF band-pass passes its centre only")
	var svf_low := WimiSynth.svf(high_tone.duplicate(), WimiSynth.Filter.LOWPASS, 800.0)
	var svf_high := WimiSynth.svf(low_tone.duplicate(), WimiSynth.Filter.HIGHPASS, 3000.0)
	check(_tail_peak(svf_low) < 0.05 and _tail_peak(svf_high) < 0.05, "SVF low- and high-pass cut the far side")
	var one_pole := WimiSynth.lowpass(high_tone.duplicate(), 500.0, RATE, 2)
	check(_tail_peak(one_pole) < 0.02, "two one-pole passes take the edge off")
	var hp1 := WimiSynth.highpass(_ones(0.5), 50.0)
	check(absf(hp1[hp1.size() - 1]) < 0.01, "one-pole high-pass removes a DC offset")


func test_soft_limiter() -> void:
	var loud := WimiSynth.scale(WimiSynth.oscillator(0.2, 300.0), 3.0)
	var quiet_sample := 0.3
	loud[10] = quiet_sample
	WimiSynth.soft_limit(loud, 0.6, 0.9)
	check(WimiSynth.peak(loud) <= 0.9, "nothing passes the ceiling (%.3f)" % WimiSynth.peak(loud))
	check_near(loud[10], quiet_sample, 0.000001, "below the knee the signal is untouched")


func test_loudness_normalisation() -> void:
	var tone := WimiSynth.oscillator(0.5, 440.0)
	WimiSynth.normalize_loudness(tone, -20.0)
	check_near(WimiSynth.loudness_db(tone), -20.0, 0.05, "a tone lands on its loudness target")
	var click := WimiSynth.silence(0.5)
	click[100] = 1.0
	WimiSynth.normalize_loudness(click, -6.0)
	check_near(WimiSynth.peak(click), WimiSynth.PEAK_LIMIT, 0.0001, "a spike is held at the peak limit instead")
	var peaked := WimiSynth.oscillator(0.1, 440.0)
	WimiSynth.normalize_peak(peaked, 0.5)
	check_near(WimiSynth.peak(peaked), 0.5, 0.0001, "peak normalisation")


func test_seamless_loops() -> void:
	# LineAndDine's winch test: the jump across the loop point is no bigger
	# than the steps inside the loop (a click is a step larger than anything
	# the signal does by itself).
	var material := WimiSynth.lowpass(WimiSynth.noise(1.05, 5), 2000.0)
	var loop := WimiSynth.make_loop(material, WimiSynth.samples_for(1.0), -1, true)
	check_eq(loop.size(), RATE, "the loop is cut to its length")
	check(_seam(loop) <= _largest_step(loop), "a crossfaded loop is seamless (seam %.5f, largest step %.5f)" % [_seam(loop), _largest_step(loop)])
	var notes := WimiSynth.mix([
		WimiSynth.apply_attack_decay(WimiSynth.oscillator(0.8, 440.0), 0.004, 6.0),
		WimiSynth.delay(WimiSynth.apply_attack_decay(WimiSynth.oscillator(0.8, 660.0), 0.004, 6.0), 0.7),
	])
	var wrapped := WimiSynth.wrap_tail(notes, WimiSynth.samples_for(1.0))
	check_eq(wrapped.size(), RATE, "wrap_tail cuts to the loop")
	check(_seam(wrapped) <= _largest_step(wrapped), "a tail wrapped round its start is seamless")
	check(absf(wrapped[100]) > absf(notes[100]) * 0.99 + 0.001, "the tail past the end lands on the start")


func test_wav_round_trip_and_wrap_guard() -> void:
	var samples := WimiSynth.oscillator(0.25, 330.0)
	WimiSynth.scale(samples, 0.5)
	var once := WimiSynth.to_wav(samples)
	check_eq(once.format, AudioStreamWAV.FORMAT_16_BITS, "16-bit")
	check_eq(once.loop_mode, AudioStreamWAV.LOOP_DISABLED, "a one-shot does not loop")
	var decoded := WimiSynth.decode_wav(once)
	check_eq(decoded.size(), samples.size(), "every sample comes back")
	var worst := 0.0
	for i in samples.size():
		worst = maxf(worst, absf(decoded[i] - samples[i]))
	check(worst <= 1.0 / 32767.0 + 0.00001, "within one 16-bit step (%.6f)" % worst)
	var looped := WimiSynth.to_wav(samples, RATE, true)
	check_eq(looped.loop_mode, AudioStreamWAV.LOOP_FORWARD, "a loop loops forward")
	check_eq(looped.loop_end, samples.size(), "over all of it")
	check_eq(looped.data.size(), (samples.size() + WimiSynth.WRAP_GUARD) * 2, "with the guard frames after loop_end")
	check(looped.data.slice(samples.size() * 2) == looped.data.slice(0, WimiSynth.WRAP_GUARD * 2), "the guard repeats the loop's start")
	check_eq(WimiSynth.decode_wav(looped).size(), samples.size(), "decoding a loop stops at loop_end")
	var stereo := WimiSynth.to_wav(PackedFloat32Array([0.1, -0.1, 0.2, -0.2]), RATE, true, true)
	check(stereo.stereo and stereo.loop_end == 2, "stereo loops count frames")
	var info := WimiSynth.analyze(once)
	check_near(float(info["seconds"]), 0.25, 0.001, "analyze reports the length")
	check_eq(info["clipped"], 0, "and no clipping")


func test_ping_pong_loop() -> void:
	# Plain low-passed noise, never made into a loop: played forward, then
	# back, then forward again, it turns at each end without a seam.
	var bed := WimiSynth.noise(0.5, 11, 3000.0)
	var n := bed.size()
	var wav := WimiSynth.to_wav(bed, RATE, true, false, true, AudioStreamWAV.LOOP_PINGPONG)
	check_eq(wav.loop_mode, AudioStreamWAV.LOOP_PINGPONG, "a ping-pong loop")
	check(wav.loop_begin == 0 and wav.loop_end == n, "over all of it")
	check_eq(wav.data.size(), (n + WimiSynth.WRAP_GUARD) * 2, "with the guard frames after loop_end")
	var mirrored := true
	for k in WimiSynth.WRAP_GUARD:
		mirrored = mirrored and wav.data.decode_s16((n + k) * 2) == wav.data.decode_s16((n - 1 - k) * 2)
	check(mirrored, "the guard mirrors the loop's last frames, where playback turns")
	var inside := WimiSynth.decode_wav(wav)
	check_eq(inside.size(), n, "decoding stops at loop_end")
	var heard := _ping_pong(WimiSynth.decode_wav(wav, false), n, 3)
	check(heard.size() > 5 * n, "three times there and back (%d frames)" % heard.size())
	check(_largest_step(heard) <= _largest_step(inside),
		"no step at the turns larger than inside the loop (%.5f vs %.5f)" % [_largest_step(heard), _largest_step(inside)])
	check_eq(WimiSynth.to_wav(bed, RATE, true, false, false, AudioStreamWAV.LOOP_PINGPONG).data.size(), n * 2,
		"without the guard, just the loop")
	check_eq(WimiSynth.to_wav(bed, RATE, true).loop_mode, AudioStreamWAV.LOOP_FORWARD, "a loop still loops forward unless told")
	check_eq(WimiSynth.to_wav(bed, RATE, false, false, true, AudioStreamWAV.LOOP_PINGPONG).loop_mode,
		AudioStreamWAV.LOOP_DISABLED, "a one-shot ignores the loop mode")
	var stereo := WimiSynth.to_wav(PackedFloat32Array([0.1, -0.1, 0.2, -0.2, 0.3, -0.3]), RATE, true, true, true,
		AudioStreamWAV.LOOP_PINGPONG)
	check(stereo.loop_end == 3 and stereo.data.slice(12, 16) == stereo.data.slice(8, 12),
		"a stereo ping-pong mirrors whole frames")


func test_full_scale() -> void:
	var four := PackedFloat32Array([0.5, -0.5, 1.0, -2.0])
	check_eq(_shorts(WimiSynth.to_wav(four)), [16383, -16383, 32767, -32767], "1 is written as 32767 unless told")
	var own := WimiSynth.to_wav(four, RATE, false, false, true, AudioStreamWAV.LOOP_FORWARD, 32000.0)
	check_eq(_shorts(own), [16000, -16000, 32000, -32000], "a bank's own scale, clipped at it")


func test_example_recipes() -> void:
	# Ported from LineAndDine's test_autoload: every sound renders, none clips,
	# each is generated at its loudness target, and the loop is seamless.
	var worst_peak := -200.0
	var off_target: Array[String] = []
	for sound: StringName in WimiSfxRecipes.all():
		var recipe: Dictionary = WimiSfxRecipes.all()[sound]
		var wav := WimiSynth.stream(recipe, sound)
		var samples := WimiSynth.decode_wav(wav)
		var seconds := float(samples.size()) / wav.mix_rate
		check(seconds > 0.03 and seconds < 3.0, "%s has a sane length (%.2f s)" % [sound, seconds])
		worst_peak = maxf(worst_peak, linear_to_db(maxf(WimiSynth.peak(samples), 0.000001)))
		var loudness := WimiSynth.loudness_db(samples, wav.mix_rate)
		if absf(loudness - float(recipe["loudness_db"])) > 0.5:
			off_target.append("%s %.1f" % [sound, loudness])
		check_eq(wav.loop_mode != AudioStreamWAV.LOOP_DISABLED, WimiSynth.is_loop(recipe), "%s loops only if its recipe does" % sound)
		if WimiSynth.is_loop(recipe):
			check(_seam(samples) <= _largest_step(samples), "%s is seamless (seam %.5f, largest step %.5f)" % [sound, _seam(samples), _largest_step(samples)])
		else:
			check(absf(samples[samples.size() - 1]) < 0.001, "%s ends at silence" % sound)
	check(worst_peak <= -0.9, "no sound clips (highest peak %.1f dBFS)" % worst_peak)
	check(off_target.is_empty(), "every sound is generated at its loudness target %s" % [off_target])


func test_recipes_are_deterministic_and_cached() -> void:
	var recipe := WimiSfxRecipes.HIT
	check(WimiSynth.render(recipe) == WimiSynth.render(recipe), "a recipe renders the same samples every time")
	var first := WimiSynth.stream(recipe)
	check(WimiSynth.stream(recipe) == first, "stream() hands back the cached render")
	var other := recipe.duplicate(true)
	other["seed"] = 99
	check(WimiSynth.stream(other) != first, "another recipe is another render")
	check(WimiSynth.render(other) != WimiSynth.render(recipe), "the seed changes the noise")
	var resource := WimiSynthRecipe.from_dict(recipe)
	check(WimiSynth.render(resource) == WimiSynth.render(recipe), "a WimiSynthRecipe renders like its Dictionary")
	check_eq(resource.to_dict()["seed"], 7, "to_dict keeps the seed")


func test_recipe_layers() -> void:
	var notes := WimiSynth.render({"loudness_db": -20.0, "layers": [
		{"wave": "triangle", "notes": [440.0, 660.0, 880.0], "step": 0.1, "length": 0.2, "decay": 10.0}]})
	check_near(float(notes.size()) / RATE, 0.4, 0.002, "notes play one step apart (0.2 + 2 x 0.1 s)")
	var echoed := WimiSynth.render({"echo": {"delay": 0.1, "feedback": 0.3, "taps": 2}, "layers": [
		{"wave": "sine", "freq": 500.0, "length": 0.1}]})
	check_near(float(echoed.size()) / RATE, 0.3, 0.002, "an echo adds its taps")
	var looped := WimiSynth.render({"loop": 0.5, "loop_mode": "wrap", "layers": [
		{"wave": "sine", "notes": [400.0, 500.0], "step": 0.25, "length": 0.4, "decay": 8.0}]})
	check_eq(looped.size(), WimiSynth.samples_for(0.5), "a wrapped loop is its loop length")
	check(_seam(looped) <= _largest_step(looped), "and seamless")
	var peaked := WimiSynth.render({"peak": 0.5, "layers": [{"wave": "saw", "freq": 220.0}]})
	check_near(WimiSynth.peak(peaked), 0.5, 0.001, "a recipe with only a peak is peak-normalised")
	var flat := {"normalize": false, "layers": [{"wave": "square", "freq": 100.0, "length": 0.1, "attack": 0.0, "volume": 0.5}]}
	check(absf(WimiSynth.render(flat)[-1]) < 0.001, "a one-shot fades out at its very end")
	check_near(absf(WimiSynth.render(flat.merged({"end_fade": 0.0}))[-20]), 0.5, 0.01, "end_fade 0 lets it end dry")


func test_disk_cache_is_versioned() -> void:
	var dir := temp_dir().path_join("synth_cache")
	WimiSynth.disk_cache_dir = dir
	var recipe := {"loudness_db": -20.0, "layers": [{"wave": "sine", "freq": 500.0, "length": 0.1}]}
	var made := WimiSynth.stream(recipe, "beep")
	var files := DirAccess.get_files_at(dir)
	check_eq(files.size(), 1, "the render is kept on disk")
	check(files.size() == 1 and files[0].begins_with("beep__") and files[0].ends_with("_v%d.res" % WimiSynth.ENGINE_VERSION),
		"named by key, contents and engine version (%s)" % [files])
	WimiSynth.clear_cache()
	var loaded := WimiSynth.stream(recipe, "beep")
	check(loaded != made and loaded.data == made.data, "a later run loads it instead of rendering")
	var changed := recipe.duplicate(true)
	changed["loudness_db"] = -30.0
	WimiSynth.stream(changed, "beep")
	files = DirAccess.get_files_at(dir)
	check_eq(files.size(), 1, "a changed recipe replaces its key's old render")
	WimiSynth.clear_disk_cache()
	check_eq(DirAccess.get_files_at(dir).size(), 0, "clear_disk_cache empties the folder")


func test_export_wavs() -> void:
	var dir := temp_dir().path_join("export")
	var rows := WimiSynth.export_wavs({&"wind_loop": WimiSfxRecipes.WIND_LOOP, &"ui_click": WimiSfxRecipes.UI_CLICK}, dir)
	check_eq(rows.size(), 2, "one row per sound")
	for row in rows:
		check_eq(row["error"], OK, "%s written" % row["name"])
		check(FileAccess.file_exists(str(row["path"])), "%s exists" % row["path"])
		check_eq(row["clipped"], 0, "%s does not clip" % row["name"])
	check(bool(rows[1]["loops"]) and not bool(rows[0]["loops"]), "rows are sorted by name and say which loop")


func test_struck_bodies_ring_by_their_modes() -> void:
	var bell := WimiSynth.struck(1.0, 300.0, -1.0, [[1.0, 1.0, 2.0], [2.5, 0.5, 30.0]])
	check_eq(bell.size(), RATE, "as long as asked")
	check_near(bell[0], 0.0, 0.0001, "it starts at 0")
	var low := WimiSynth.biquad(bell.duplicate(), WimiSynth.Filter.BANDPASS, 300.0, 6.0)
	var high := WimiSynth.biquad(bell.duplicate(), WimiSynth.Filter.BANDPASS, 750.0, 6.0)
	var late := _at(0.4)
	check(WimiSynth.short_term_rms(high.slice(0, late)) > 0.02, "the high mode is there")
	check(WimiSynth.short_term_rms(high.slice(late)) < WimiSynth.short_term_rms(low.slice(late)) * 0.1, "and dies first")
	check_near(_crossings(bell.slice(late, late + (RATE >> 2))), 150, 3, "what is left rings at the pitch")
	var slid := WimiSynth.struck(1.0, 400.0, 100.0, [[1.0, 1.0, 0.5]])
	check(_crossings(slid.slice(0, 4000)) > _crossings(slid.slice(RATE - 4000)) * 3, "a pitch that slides down")
	check_near(WimiSynth.peak(WimiSynth.struck(0.1, 9000.0, -1.0, [[2.0, 1.0, 5.0]])), 0.0, 0.0001, "a mode too high for the rate is left out")


func test_grains_come_as_often_as_asked() -> void:
	var even := WimiSynth.grains(1.0, Vector2(10.0, 10.0), 1000.0, 1000.0, 400.0, 1.0, 1.0, 3)
	check_near(_bursts(even), 10, 1, "ten a second, like a clock")
	check(even == WimiSynth.grains(1.0, Vector2(10.0, 10.0), 1000.0, 1000.0, 400.0, 1.0, 1.0, 3), "the same seed gives the same ones")
	check(WimiSynth.grains(1.0, Vector2(10.0, 10.0), 500.0, 2000.0, 400.0, 1.0, 0.0, 3) != WimiSynth.grains(1.0, Vector2(10.0, 10.0), 500.0, 2000.0, 400.0, 1.0, 0.0, 4),
		"another seed others")
	var slowing := WimiSynth.grains(2.0, Vector2(30.0, 4.0), 1000.0, 1000.0, 600.0, 1.0, 1.0, 3)
	check(_bursts(slowing.slice(0, RATE)) > _bursts(slowing.slice(RATE)) * 1.5, "they thin out")
	var pops := WimiSynth.grains(0.2, Vector2(1.0, 1.0), 300.0, 300.0, 30.0, 2.0, 1.0, 1)
	check(_crossings(pops.slice(3200, 6400)) > _crossings(pops.slice(0, 3200)), "a bubble's pitch climbs")


func test_noise_has_colours() -> void:
	var white := WimiSynth.noise(1.0, 5)
	var pink := WimiSynth.tint_noise(white.duplicate(), "pink")
	var brown := WimiSynth.tint_noise(white.duplicate(), "brown")
	var tilt := func(b: PackedFloat32Array) -> float:
		return WimiSynth.loudness_db(WimiSynth.biquad(b.duplicate(), WimiSynth.Filter.BANDPASS, 4000.0, 1.4)) \
			- WimiSynth.loudness_db(WimiSynth.biquad(b.duplicate(), WimiSynth.Filter.BANDPASS, 250.0, 1.4))
	# A band as wide as its pitch holds 3 dB more of white noise each octave up, and four octaves lie between.
	check_near(tilt.call(white) - tilt.call(pink), 12.0, 3.5, "pink falls 3 dB an octave")
	check_near(tilt.call(white) - tilt.call(brown), 24.0, 5.0, "brown 6 dB")
	for made: PackedFloat32Array in [pink, brown]:
		check(absf(_mean(made)) < WimiSynth.short_term_rms(made) * 0.2, "next to no offset")
		check(WimiSynth.short_term_rms(made) > 0.1 and WimiSynth.peak(made) < 2.0, "and a usable level (%.2f)" % WimiSynth.short_term_rms(made))


func test_a_room_adds_a_dark_tail_and_leaves_the_sound_alone() -> void:
	var hit := WimiSynth.struck(0.05, 500.0, -1.0, [[1.0, 1.0, 90.0], [8.0, 1.0, 90.0]])
	var here := WimiSynth.room(hit, 0.8, 0.3, 1500.0, 0.02)
	check_eq(here.size(), hit.size() + _at(0.82), "longer by the tail and the way to the wall")
	check(here.slice(0, _at(0.02)) == hit.slice(0, _at(0.02)), "until the first wall answers it is the sound itself")
	var early := WimiSynth.short_term_rms(here.slice(_at(0.1), _at(0.2)))
	var late := WimiSynth.short_term_rms(here.slice(_at(0.6), _at(0.7)))
	check(early > 0.001 and early < WimiSynth.short_term_rms(hit) * 0.4, "a tail under the sound (%.4f)" % early)
	check_near(linear_to_db(early / late), 37.5, 8.0, "that falls 60 dB in its seconds")
	check(WimiSynth.peak(here.slice(here.size() - 100)) < 0.0005, "down to nothing")
	var bright := WimiSynth.room(hit, 0.8, 0.3, 9000.0, 0.02)
	check(_roughness(here.slice(_at(0.2))) / early < _roughness(bright.slice(_at(0.2))) / WimiSynth.short_term_rms(bright.slice(_at(0.1), _at(0.2))),
		"a dark room gives back less of the top")
	check(WimiSynth.room(hit, 0.8, 0.3, 1500.0, 0.02, 1.0, 1) != here, "the right side isn't the left's")


func test_drive_formants_flutter_and_wander() -> void:
	var soft := WimiSynth.scale(WimiSynth.oscillator(0.2, 200.0), 0.5)
	var hot := WimiSynth.drive(soft.duplicate(), 5.0)
	check(WimiSynth.peak(hot) <= 1.0 and WimiSynth.short_term_rms(hot) > WimiSynth.short_term_rms(soft) * 1.4, "drive fills it up and never passes 1")
	var saw := WimiSynth.oscillator(0.5, 100.0, -1.0, WimiSynth.Wave.SAW)
	var ah := WimiSynth.formants(saw, [[700.0, 8.0, 1.0]])
	var there := WimiSynth.loudness_db(WimiSynth.biquad(ah.duplicate(), WimiSynth.Filter.BANDPASS, 700.0, 4.0))
	var apart := WimiSynth.loudness_db(WimiSynth.biquad(ah.duplicate(), WimiSynth.Filter.BANDPASS, 2000.0, 4.0))
	check(there > apart + 15.0, "a formant keeps what is round it (%.0f against %.0f dB)" % [there, apart])
	check(WimiSynth.formants(saw, [[700.0, 8.0, 1.0]], 5.0, 0.4, 3) != ah, "and may stray")
	var held := _ones(2.0)
	WimiSynth.apply_flutter(held, 6.0, 0.8, 9)
	var least := 1.0
	for v in held:
		least = minf(least, v)
	check(WimiSynth.peak(held) <= 1.0 and least >= 0.199 and least < 0.6, "flutter comes and goes within its depth (down to %.2f)" % least)
	check(_largest_step(held) < 0.01, "without a step")
	var steady := WimiSynth.oscillator(1.0, 300.0)
	var stray := WimiSynth.oscillator(1.0, 300.0, -1.0, WimiSynth.Wave.SINE, RATE, PackedFloat32Array(), true, 0.5, 6.0, 0.1, 4)
	check(stray != steady and absi(_crossings(stray) - 600) < 60, "a pitch that wanders stays round its note")
	check(_largest_step(stray) < TAU * 330.0 / RATE * 1.05, "and never jumps")


func test_a_stereo_recipe() -> void:
	var recipe := {"stereo": true, "loudness_db": -20.0, "room": {"seconds": 0.2, "wet": 0.4}, "layers": [
		{"wave": "struck", "freq": 400.0, "modes": [[1.0, 1.0, 20.0]], "length": 0.2},
		{"wave": "noise", "color": "pink", "length": 0.2, "wide": true, "volume": 0.1},
		{"wave": "sine", "freq": 900.0, "length": 0.2, "pan": 1.0, "decay": 5.0, "volume": 0.3}]}
	var wav := WimiSynth.render_wav(recipe)
	check(wav.stereo, "two channels")
	check_near(wav.get_length(), 0.2 + 0.2 + 0.012, 0.002, "as long as the layers and the room")
	var both := WimiSynth.decode_wav(wav)
	var sides: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
	for i in both.size():
		sides[i & 1].append(both[i])
	check(sides[0] != sides[1], "each its own")
	var only := func(side: int) -> float: return WimiSynth.short_term_rms(WimiSynth.biquad(sides[side].duplicate(), WimiSynth.Filter.BANDPASS, 900.0, 12.0))
	check(only.call(1) > only.call(0) * 3.0, "a layer panned right is on the right")
	check_near(WimiSynth.analyze(wav)["loudness_db"], -20.0, 0.3, "at the loudness asked")
	check(WimiSynth.render(recipe) == WimiSynth.render(recipe), "the same every time")
	var loop := recipe.duplicate(true)
	loop.merge({"loop": 0.3, "length": 0.5, "loop_fade": 0.2, "loop_equal_power": true})
	var round_and_round := WimiSynth.render_wav(loop)
	check_eq([round_and_round.loop_end, round_and_round.data.size()], [_at(0.3), (_at(0.3) + WimiSynth.WRAP_GUARD) * 4], "a stereo loop and its guard, in frames")
	var made := WimiSynth.render_wavs([recipe, loop, WimiSfxRecipes.UI_CLICK])
	check(made.size() == 3 and made[0].data == wav.data and made[1].data == round_and_round.data and not made[2].stereo,
		"many at once on worker threads come out the same, in order")


## How many separate bursts `buffer` has (silence between them).
func _bursts(buffer: PackedFloat32Array) -> int:
	var count := 0
	var quiet := RATE
	for v in buffer:
		if absf(v) > 0.01:
			if quiet > 200:
				count += 1
			quiet = 0
		else:
			quiet += 1
	return count


# --- helpers -------------------------------------------------------------------

func _crossings(buffer: PackedFloat32Array) -> int:
	var count := 0
	for i in range(1, buffer.size()):
		if (buffer[i - 1] < 0.0) != (buffer[i] < 0.0):
			count += 1
	return count


func _roughness(buffer: PackedFloat32Array) -> float:
	var sum := 0.0
	for i in range(1, buffer.size()):
		sum += absf(buffer[i] - buffer[i - 1])
	return sum / buffer.size()


func _mean(buffer: PackedFloat32Array) -> float:
	var sum := 0.0
	for v in buffer:
		sum += v
	return sum / buffer.size()


func _largest_step(buffer: PackedFloat32Array) -> float:
	var biggest := 0.0
	for i in range(1, buffer.size()):
		biggest = maxf(biggest, absf(buffer[i] - buffer[i - 1]))
	return biggest


func _seam(buffer: PackedFloat32Array) -> float:
	return absf(buffer[0] - buffer[buffer.size() - 1])


## The frames a ping-pong loop over the first `n` of `frames` plays, one per
## step at its own rate, as AudioStreamPlaybackWAV walks it: up to loop_end
## itself (the first guard frame), then back down to 0, `passes` times.
func _ping_pong(frames: PackedFloat32Array, n: int, passes: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var offset := 0
	for _pass in passes:
		while offset <= n:
			out.append(frames[offset])
			offset += 1
		offset = n - (offset - n)
		while offset >= 0:
			out.append(frames[offset])
			offset -= 1
		offset = -offset
	return out


func _shorts(wav: AudioStreamWAV) -> Array[int]:
	var out: Array[int] = []
	for i in wav.data.size() >> 1:
		out.append(wav.data.decode_s16(i * 2))
	return out


func _ones(seconds: float) -> PackedFloat32Array:
	var out := WimiSynth.silence(seconds)
	out.fill(1.0)
	return out


func _at(seconds: float) -> int:
	return WimiSynth.samples_for(seconds)


## Peak of the second half (past any filter's settling).
func _tail_peak(buffer: PackedFloat32Array) -> float:
	return WimiSynth.peak(buffer.slice(buffer.size() >> 1))


func test_bake_ships_recipes_as_files_that_know_their_recipe() -> void:
	var dir := temp_dir().path_join("bake")
	var recipes := {&"click": WimiSfxRecipes.UI_CLICK, &"wind": WimiSfxRecipes.WIND_LOOP}
	check_eq(WimiSynth.stale_bakes(recipes, dir), PackedStringArray(["click", "wind"]), "nothing baked yet")
	var rows := WimiSynth.bake(recipes, dir)
	check(rows.all(func(row: Dictionary) -> bool: return int(row["error"]) == OK), "every file is written")
	check(WimiSynth.stale_bakes(recipes, dir).is_empty(), "and none is out of date")
	var changed := WimiSfxRecipes.UI_CLICK.duplicate(true)
	changed["loudness_db"] = -20.0
	check_eq(WimiSynth.stale_bakes({&"click": changed, &"wind": WimiSfxRecipes.WIND_LOOP}, dir), PackedStringArray(["click"]), "until a recipe changes")
	check_eq(WimiSynth.stale_bakes({&"click": WimiSfxRecipes.UI_CLICK}, dir), PackedStringArray(["wind"]), "or goes")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dir.path_join("click.wav")))
	check_eq(WimiSynth.stale_bakes(recipes, dir), PackedStringArray(["click"]), "or its file does")
	# The loop in the file goes round exactly as the one in memory.
	var made := WimiSynth.stream(WimiSfxRecipes.WIND_LOOP)
	var baked := WimiSynth.loop_baked(AudioStreamWAV.load_from_file(dir.path_join("wind.wav")))
	check_eq([baked.loop_mode, baked.loop_begin, baked.loop_end], [made.loop_mode, made.loop_begin, made.loop_end], "the same loop")
	check(baked.data == made.data, "the same samples, the guard past its end included")
