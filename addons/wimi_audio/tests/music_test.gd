extends WimiTestCase
## Ported from MyKanjiCollection's music checks (tests/assets/test_asset_pipeline.gd),
## with synthesized tracks instead of fixture files.

const BUS := &"WimiTestMusic"
const FADE := 0.3
const MARGIN := 0.25

var _menu: AudioStreamWAV
var _town: AudioStreamWAV
var _sting: AudioStreamWAV


func before_each() -> void:
	_menu = _tone(220.0, 1.0)
	_town = _tone(330.0, 1.0)
	_sting = _tone(440.0, 0.6)


func after_each() -> void:
	tree.paused = false
	WimiAudioBus.remove(BUS)


func _make() -> WimiMusic:
	var music := WimiMusic.new()
	music.bus = BUS
	music.crossfade_seconds = FADE
	music.duck_seconds = 0.1
	music.sting_tail_seconds = 0.2
	music.register_track("menu", _menu)
	music.register_track("town", _town)
	music.register_track("victory", _sting)
	music.fallbacks = {"shop": "town", "championship": "tournament", "tournament": "menu", "a": "b", "b": "a"}
	add_node(music)
	return music


func test_resolve_and_fallbacks() -> void:
	var music := _make()
	check(WimiAudioBus.exists(BUS), "the music bus is created")
	check_eq(music.resolve("menu"), WimiMusic.TRACK_PREFIX + "menu", "a registered track resolves to itself")
	check_eq(music.resolve("shop"), music.resolve("town"), "shop falls back to town")
	check_eq(music.resolve("championship"), music.resolve("menu"), "fallbacks chain")
	check_eq(music.resolve("nothing"), "", "no source and no fallback is silence")
	check_eq(music.resolve("a"), "", "a fallback loop ends in silence, not a hang")
	# A folder of files (raw user:// files here; res:// ones go through the importer).
	var dir := temp_dir()
	_tone(262.0, 0.5).save_to_wav(dir.path_join("forest.wav"))
	music.music_dir = dir
	music.extension = ".wav"
	check_eq(music.resolve("forest"), dir.path_join("forest.wav"), "a file in music_dir resolves to its path")
	music.play_track("forest")
	var player := music.active_player()
	check(player.playing and player.stream is AudioStreamWAV, "and plays")
	check((player.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "looping")


func test_crossfade_is_equal_power() -> void:
	var music := _make()
	music.play_track("menu")
	var menu_player := music.active_player()
	check(menu_player.playing and menu_player.stream == _menu and menu_player.volume_db < music.full_db - 1.0,
		"menu starts on its own player, fading in from quiet")
	check(await wait_until(func() -> bool: return is_equal_approx(menu_player.volume_db, music.full_db), FADE + 2.0),
		"menu reaches full volume")
	music.play_track("town")
	var town_player := music.active_player()
	check(town_player != menu_player and town_player.playing and menu_player.playing and town_player.stream == _town,
		"town comes in on the other player while menu fades out")
	# Both fades are stepped to their halfway point by hand: on a busy PC one
	# long frame would end the 0.3 s fade before a timer could look at it.
	var fades: Array[Tween] = []
	for t: Tween in music._tweens.values():
		if not t.is_valid():
			continue
		t.pause()
		fades.append(t)
	check_eq(fades.size(), 2, "one fade per player")
	OS.delay_msec(int(FADE * 1000.0))
	await tree.process_frame
	for t in fades:
		t.custom_step(FADE * 0.5)
	var power := pow(db_to_linear(menu_player.volume_db), 2.0) + pow(db_to_linear(town_player.volume_db), 2.0)
	check(power > 0.85 and power < 1.15 and town_player.volume_db > music.silent_db + 20.0 and menu_player.volume_db > music.silent_db + 20.0,
		"halfway through, the two keep their combined power (%.2f: menu %.1f dB, town %.1f dB)" % [power, menu_player.volume_db, town_player.volume_db])
	for t in fades:
		t.play()
	check(await wait_until(func() -> bool: return not menu_player.playing, FADE + 2.0), "menu stops")
	check(town_player.playing and is_equal_approx(town_player.volume_db, music.full_db), "town plays at full volume")
	music.play_track("shop")
	check(music.active_player() == town_player and music.current_track() == "shop" and town_player.playing,
		"a track resolving to what already plays keeps it on the same player")
	music.play_track("nothing")
	check(await wait_until(func() -> bool: return not town_player.playing, FADE + 2.0) and music.current_source() == "",
		"a track with no source fades to silence")


func test_sting_ducks_and_hands_back() -> void:
	var music := _make()
	var ended: Array = []
	music.sting_ended.connect(func(key: String) -> void: ended.append(key))
	music.play_track("menu")
	await wait_until(func() -> bool: return is_equal_approx(music.active_player().volume_db, music.full_db), FADE + 2.0)
	var loop := music.active_player()
	check(music.play_sting("victory"), "a sting with a source plays")
	check(music.is_sting_playing() and music.sting_player().stream == _sting, "victory plays on the sting player")
	check((music.sting_player().stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_DISABLED, "a sting never loops")
	check(await wait_until(func() -> bool: return loop.stream_paused, 2.0) and loop.volume_db <= music.silent_db + 1.0,
		"the loop ducks to silence and pauses under it")
	music.play_track("town")
	check(music.active_player() == loop and music.current_source() == WimiMusic.TRACK_PREFIX + "town",
		"a track change waits while the sting plays")
	check(await wait_until(func() -> bool: return not music.is_sting_playing(), 3.0), "the sting hands back")
	check_eq(ended, ["victory"], "sting_ended fires once")
	check(music.active_player() != loop and music.active_player().stream == _town, "and the waiting track comes in")
	check(not music.play_sting("no_such_sting") and not music.is_sting_playing(), "a sting with no source is a no-op")


func test_sting_resumes_the_same_loop() -> void:
	var music := _make()
	music.play_track("menu")
	await wait_until(func() -> bool: return is_equal_approx(music.active_player().volume_db, music.full_db), FADE + 2.0)
	var loop := music.active_player()
	music.play_sting("victory")
	await wait_until(func() -> bool: return loop.stream_paused, 2.0)
	check(await wait_until(func() -> bool: return not loop.stream_paused, 3.0), "the loop comes back")
	check(music.sting_player().playing or not music.is_sting_playing(),
		"under the sting's tail rather than after it")
	check(music.active_player() == loop and loop.playing, "on the same player, where it paused")
	check(await wait_until(func() -> bool: return is_equal_approx(loop.volume_db, music.full_db), FADE + 2.0),
		"and fades back to full volume")


func test_fades_run_while_paused() -> void:
	var music := _make()
	tree.paused = true
	music.play_track("menu")
	check(await wait_until(func() -> bool: return is_equal_approx(music.active_player().volume_db, music.full_db), FADE + 2.0),
		"a crossfade finishes while the tree is paused")
	check(music.active_player().playing, "and the music keeps playing")
	tree.paused = false


func test_equal_power_curve_and_stop() -> void:
	var rising := WimiMusic.equal_power(0.5, 0.0, 1.0)
	var falling := WimiMusic.equal_power(0.5, 1.0, 0.0)
	check_near(rising * rising + falling * falling, 1.0, 0.0001, "halfway, power sums to 1")
	check_eq(WimiMusic.equal_power(1.0, 0.3, 0.7), 0.7, "a fade lands on its target")
	var music := _make()
	music.play_track("menu")
	music.play_ambience("town")
	check(music.ambient_player().playing and music.ambient_player().stream == _town, "an ambience plays under the track")
	music.stop()
	check(not music.active_player().playing and not music.ambient_player().playing and music.current_track() == "",
		"stop() silences everything at once")


func _tone(hz: float, seconds: float) -> AudioStreamWAV:
	var samples := WimiSynth.scale(WimiSynth.oscillator(seconds, hz, -1.0, WimiSynth.Wave.SINE, 8000), 0.1)
	return WimiSynth.to_wav(samples, 8000)


## A WimiMusic that asks a game's own lookup instead of the disk.
class HookedMusic extends WimiMusic:
	var track: AudioStream
	var asked: Array[String] = []
	var loaded: Array[String] = []

	func file_exists(path: String) -> bool:
		asked.append(path)
		return path.ends_with("hooked.ogg")

	func load_file(path: String) -> AudioStream:
		loaded.append(path)
		return track if path.ends_with("hooked.ogg") else null


func test_file_lookups_can_be_overridden() -> void:
	var music := HookedMusic.new()
	music.bus = BUS
	music.crossfade_seconds = FADE
	music.track = _menu
	music.music_dir = "res://nowhere"
	music.fallbacks = {"shop": "hooked"}
	add_node(music)
	check_eq(music.resolve("hooked"), "res://nowhere/hooked.ogg", "a file the override says exists resolves")
	check_eq(music.resolve("shop"), "res://nowhere/hooked.ogg", "so does its fallback")
	check_eq(music.resolve("other"), "", "one it says is missing is silence")
	check(music.asked.has("res://nowhere/other.ogg"), "the override was asked, not the disk")
	music.play_track("shop")
	check(music.active_player().stream == _menu and music.loaded == ["res://nowhere/hooked.ogg"],
		"the stream comes from the override's load_file()")


func test_track_gains_even_out_tracks() -> void:
	var music := _make()
	music.track_gains = {"menu": -6.0, "town": 2.0}
	check_eq(music.gain_for("menu"), -6.0, "a key's gain")
	check_eq(music.gain_for("shop"), 2.0, "a fallback uses the gain of the key that has the file")
	check_eq(music.gain_for("nothing"), 0.0, "silence has none")
	check_eq(music.gain_for("victory"), 0.0, "a track with no entry has none")
	music.play_track("menu")
	var menu_player := music.active_player()
	check(await wait_until(func() -> bool: return is_equal_approx(menu_player.volume_db, music.full_db - 6.0), FADE + 2.0),
		"menu fades in to full_db plus its gain")
	music.play_track("shop")
	var town_player := music.active_player()
	check(await wait_until(func() -> bool: return is_equal_approx(town_player.volume_db, music.full_db + 2.0), FADE + 2.0),
		"and the next track to its own")
	music.play_sting("victory")
	await wait_until(func() -> bool: return town_player.stream_paused, 2.0)
	check(await wait_until(func() -> bool: return not town_player.stream_paused, 3.0), "the loop comes back after a sting")
	check(await wait_until(func() -> bool: return is_equal_approx(town_player.volume_db, music.full_db + 2.0), FADE + 2.0),
		"at its own gain, not full_db")


func test_play_random_never_repeats() -> void:
	var music := _make()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var keys := ["menu", "town", "victory"]
	var previous := ""
	var repeats := 0
	var seen: Dictionary = {}
	for i in 80:
		var key := music.play_random(keys, rng)
		if key == previous:
			repeats += 1
		previous = key
		seen[key] = true
		check_eq(music.last_pick(), key, "last_pick is the key picked")
	check_eq(repeats, 0, "80 picks never repeat the one before")
	check_eq(seen.size(), 3, "and every key comes up")
	check_eq(music.current_track(), previous, "the pick is the track playing")
	check_eq(music.play_random([], rng), "", "an empty list picks nothing")
	var solo := _make()
	check_eq(solo.play_random(["menu"], rng), "menu", "one key is always that key")
	check_eq(solo.play_random(["menu"], rng), "menu", "even twice running")
	# The caller's generator draws; the global random numbers are not touched.
	seed(11)
	var expected := randi()
	seed(11)
	music.play_random(keys, rng)
	music.play_random(keys)
	check_eq(randi(), expected, "picking leaves the global random numbers alone")
	var rng_a := RandomNumberGenerator.new()
	var rng_b := RandomNumberGenerator.new()
	rng_a.seed = 99
	rng_b.seed = 99
	var a := _make()
	var b := _make()
	var picks_a: Array[String] = []
	var picks_b: Array[String] = []
	for i in 10:
		picks_a.append(a.play_random(keys, rng_a))
		picks_b.append(b.play_random(keys, rng_b))
	check_eq(picks_a, picks_b, "the same seed picks the same tracks")


func test_duck_lowers_and_muffles_the_bus() -> void:
	var music := _make()
	music.play_track("menu")
	var player := music.active_player()
	await wait_until(func() -> bool: return is_equal_approx(player.volume_db, music.full_db), FADE + 2.0)
	check_eq(music.current_duck_db(), 0.0, "nothing is ducked at first")
	music.duck(-12.0, 0.0, 900.0)
	var index := AudioServer.get_bus_index(BUS)
	var amplify: AudioEffectAmplify = null
	var lowpass: AudioEffectLowPassFilter = null
	for slot in AudioServer.get_bus_effect_count(index):
		var effect := AudioServer.get_bus_effect(index, slot)
		if effect is AudioEffectAmplify:
			amplify = effect
		elif effect is AudioEffectLowPassFilter:
			lowpass = effect
			check(AudioServer.is_bus_effect_enabled(index, slot), "the muffle is on")
	check(amplify != null and lowpass != null, "the bus gets an amplify and a low-pass")
	check_eq(music.duck_db(), -12.0, "duck_db is what was asked")
	check_near(amplify.volume_db, -12.0, 0.001, "the bus is down 12 dB at once")
	check_near(lowpass.cutoff_hz, 900.0, 0.001, "muffled at 900 Hz")
	check_near(player.volume_db, music.full_db, 0.001, "the track's own volume is untouched")
	music.duck(-4.0, 0.0)
	var enabled := false
	for slot in AudioServer.get_bus_effect_count(index):
		if AudioServer.get_bus_effect(index, slot) is AudioEffectLowPassFilter:
			enabled = AudioServer.is_bus_effect_enabled(index, slot)
	check(not enabled and is_equal_approx(amplify.volume_db, -4.0), "ducking again moves to the new level and drops the muffle")
	music.duck(-12.0, 0.0, 900.0)
	music.clear_duck(0.2)
	check(await wait_until(func() -> bool: return is_equal_approx(amplify.volume_db, 0.0), 2.0), "clear_duck fades the bus back")
	check_near(music.duck_db(), 0.0, 0.001, "duck_db is 0 again")
	# The level can be back a frame before the fade reports its end.
	var muffled := func() -> bool:
		for slot in AudioServer.get_bus_effect_count(index):
			if AudioServer.get_bus_effect(index, slot) is AudioEffectLowPassFilter:
				return AudioServer.is_bus_effect_enabled(index, slot)
		return true
	check(await wait_until(func() -> bool: return not muffled.call(), 2.0), "the muffle is off again")
	# A fade is gradual.
	music.duck(-20.0, 0.5)
	await tree.process_frame
	await tree.process_frame
	check(amplify.volume_db < 0.0 and amplify.volume_db > -20.0 or is_equal_approx(amplify.volume_db, -20.0), "a ducking fade is under way or done")
	check(await wait_until(func() -> bool: return is_equal_approx(amplify.volume_db, -20.0), 3.0), "and lands on its level")
	check(AudioServer.get_bus_effect_count(index) == 2, "two effects, however often it ducks")


func test_a_silent_node_does_everything_but_the_sound() -> void:
	var music := WimiMusic.new()
	music.bus = BUS
	music.audible = false
	music.crossfade_seconds = FADE
	music.duck_seconds = 0.1
	music.sting_tail_seconds = 0.2
	music.track_gains = {"menu": -6.0}
	music.register_track("menu", _menu)
	music.register_track("town", _town)
	music.register_track("victory", _sting)
	add_node(music)
	music.play_track("menu")
	var menu_player := music.active_player()
	check(not menu_player.playing and menu_player.stream == _menu and music.current_source() == WimiMusic.TRACK_PREFIX + "menu",
		"the track is chosen and loaded, and not started")
	check(await wait_until(func() -> bool: return is_equal_approx(menu_player.volume_db, music.full_db - 6.0), FADE + 2.0),
		"its fade still runs, to its gain")
	music.play_track("town")
	var town_player := music.active_player()
	check(town_player != menu_player and town_player.stream == _town and not town_player.playing, "a crossfade takes the other player")
	check(await wait_until(func() -> bool: return menu_player.stream == null, FADE + 2.0), "and lets the outgoing one go")
	check(await wait_until(func() -> bool: return is_equal_approx(town_player.volume_db, music.full_db), FADE + 2.0), "town reaches full volume")
	var ended: Array = []
	music.sting_ended.connect(func(key: String) -> void: ended.append(key))
	check(music.play_sting("victory") and music.is_sting_playing(), "a sting is taken")
	check(await wait_until(func() -> bool: return not music.is_sting_playing(), 3.0), "and ends by its own clock")
	check_eq(ended, ["victory"], "with sting_ended")
	check(town_player.stream == _town and not town_player.stream_paused, "the loop is handed back")
	music.duck(-9.0, 0.0)
	check_near(music.current_duck_db(), -9.0, 0.001, "ducking works")
	music.stop()
	check(music.current_track() == "" and town_player.stream == null, "stop() clears it")
