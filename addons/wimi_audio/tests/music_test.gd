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
