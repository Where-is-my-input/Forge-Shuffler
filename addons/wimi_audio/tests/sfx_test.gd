extends WimiTestCase

const BUS := &"WimiTestSfx"
const OTHER_BUS := &"WimiTestSfxLayout"

var _long: AudioStreamWAV
var _short: AudioStreamWAV


func before_each() -> void:
	_long = WimiSynth.to_wav(WimiSynth.silence(3.0, 8000), 8000)
	_short = WimiSynth.to_wav(WimiSynth.silence(0.5, 8000), 8000)


func after_each() -> void:
	WimiAudioBus.remove(BUS)
	WimiAudioBus.remove(OTHER_BUS)
	WimiSynth.clear_cache()


func _make(setup: Callable = Callable()) -> WimiSfx:
	var sfx := WimiSfx.new()
	sfx.bus = BUS
	sfx.rng_seed = 1234
	sfx.max_per_frame = 0
	sfx.auto_click_buttons = false
	if setup.is_valid():
		setup.call(sfx)
	add_node(sfx)
	return sfx


func test_creates_its_bus_with_a_limiter() -> void:
	_make(func(sfx: WimiSfx) -> void: sfx.reverb_wet = 0.1)
	check(WimiAudioBus.exists(BUS), "the SFX bus is created")
	check(WimiAudioBus.has_effect(BUS, "AudioEffectHardLimiter"), "with a limiter")
	check(WimiAudioBus.has_effect(BUS, "AudioEffectReverb"), "and the reverb asked for")
	WimiAudioBus.remove(BUS)
	# A bus the layout already has is left exactly as it is.
	var index := WimiAudioBus.ensure(OTHER_BUS, &"Master", -5.0)
	_make(func(sfx: WimiSfx) -> void: sfx.bus = OTHER_BUS)
	check_eq(AudioServer.get_bus_effect_count(index), 0, "an existing bus gets no effects")
	check_near(AudioServer.get_bus_volume_db(index), -5.0, 0.001, "and keeps its volume")


func test_flat_pool_and_bus_fallback() -> void:
	var sfx := _make()
	check_eq(sfx.voices().size(), sfx.flat_voices, "the flat pool is made up front")
	sfx.add_event(&"beep", {"streams": [_short], "bus": "NoSuchBus"})
	var player := sfx.play(&"beep")
	check(player != null and player.stream == _short, "a registered stream plays")
	check_eq(player.bus if player != null else &"", BUS, "a bus the layout lacks falls back to the SFX bus")
	var bused := sfx.create_player(&"beep")
	check(bused is AudioStreamPlayer and (bused as AudioStreamPlayer).stream == _short, "create_player sets up a player of its own")
	bused.free()


func test_variants_fixed_and_jitter() -> void:
	var sfx := _make()
	var a := WimiSynth.to_wav(WimiSynth.silence(0.1, 8000), 8000)
	var b := WimiSynth.to_wav(WimiSynth.silence(0.1, 8000), 8000)
	var c := WimiSynth.to_wav(WimiSynth.silence(0.1, 8000), 8000)
	sfx.add_event(&"step", {"streams": [a, b, c], "jitter": 0.1})
	var seen: Dictionary = {}
	var previous: AudioStream = null
	var repeated := false
	for i in 40:
		var picked := sfx.pick(&"step")
		seen[picked] = true
		repeated = repeated or picked == previous
		previous = picked
	check_eq(seen.size(), 3, "every variant gets picked")
	check(not repeated, "never the same variant twice running")
	sfx.add_event(&"button", {"streams": [a, b, c], "fixed": true, "pitch": 1.25})
	var all_first := true
	for i in 10:
		var player := sfx.play(&"button")
		all_first = all_first and player != null and player.stream == a and is_equal_approx(player.pitch_scale, 1.25)
	check(all_first, "a fixed event always plays its first variant at its own pitch")
	var pitches: Dictionary = {}
	var in_range := true
	for i in 10:
		var player := sfx.play(&"step")
		if player != null:
			pitches[snappedf(player.pitch_scale, 0.0001)] = true
			in_range = in_range and player.pitch_scale >= 0.9 - 0.0001 and player.pitch_scale <= 1.1 + 0.0001
	check(pitches.size() > 5 and in_range, "jitter varies the pitch within its share (%d pitches)" % pitches.size())


func test_voice_cap_steals_the_oldest() -> void:
	var sfx := _make()
	sfx.add_event(&"hit", {"streams": [_long], "voices": 2, "fixed": true})
	var first := sfx.play(&"hit")
	var second := sfx.play(&"hit")
	check(first != null and second != null and first != second, "two voices play at once")
	check_eq(sfx.playing_count(&"hit"), 2, "both are counted")
	var third := sfx.play(&"hit")
	check(third == first, "the third steals the oldest of its own")
	check_eq(sfx.playing_count(&"hit"), 2, "the cap holds")
	var fourth := sfx.play(&"hit")
	check(fourth == second, "and the next steals the next oldest")
	sfx.stop(&"hit")
	check_eq(sfx.playing_count(), 0, "stop() frees them")


func test_full_pool_protects_important_cues() -> void:
	var sfx := _make(func(s: WimiSfx) -> void: s.flat_voices = 3)
	sfx.add_event(&"goal", {"streams": [_long], "important": true})
	sfx.add_event(&"bounce", {"streams": [_long]})
	var goal_a := sfx.play(&"goal")
	var bounce := sfx.play(&"bounce")
	var goal_b := sfx.play(&"goal")
	check(goal_a != null and bounce != null and goal_b != null, "three voices fill the pool")
	var next := sfx.play(&"bounce")
	check(next == bounce, "a full pool gives up its oldest minor sound")
	var important := sfx.play(&"goal")
	check(important == bounce, "an important cue takes a minor voice too")
	check(sfx.play(&"bounce") == null, "with every voice important, a new sound is dropped")
	check(goal_a.playing and goal_b.playing and goal_a.stream == _long, "the important cues play on")


func test_cooldown_and_frame_cap() -> void:
	var sfx := _make()
	sfx.add_event(&"tick", {"streams": [_short], "cooldown": 0.2})
	check(sfx.play(&"tick") != null, "the first play goes through")
	check(sfx.play(&"tick") == null, "a second inside the cooldown is dropped")
	# The cooldown is real time (Time.get_ticks_usec), and a game-time timer
	# can run ahead of it headless, so wait on the clock itself.
	var until := Time.get_ticks_msec() + 260
	await wait_until(func() -> bool: return Time.get_ticks_msec() >= until, 2.0)
	check(sfx.play(&"tick") != null, "after the cooldown it plays again")
	sfx.add_event(&"ball", {"streams": [_short], "max_per_frame": 2})
	check(sfx.play(&"ball") != null and sfx.play(&"ball") != null, "two in one frame")
	check(sfx.play(&"ball") == null, "a third in the same frame is dropped")
	await frames(1)
	check(sfx.play(&"ball") != null, "the next frame plays again")


func test_missing_files_are_skipped() -> void:
	var sfx := _make()
	sfx.add_event(&"gone", {"files": ["res://no/such/sound.ogg"], "set": ["res://no/such/take_%02d.ogg", 3]})
	check(sfx.variants(&"gone").is_empty(), "missing files load nothing")
	check(sfx.pick(&"gone") == null and sfx.play(&"gone") == null, "and play nothing, quietly")
	sfx.add_event(&"mixed", {"files": ["res://no/such/sound.ogg"], "synth": WimiSfxRecipes.UI_CLICK})
	check_eq(sfx.variants(&"mixed").size(), 1, "a synth recipe still plays beside a missing file")
	check(sfx.play(&"no_such_event") == null, "an unknown event plays nothing")
	sfx.enabled = false
	check(sfx.play(&"mixed") == null, "a disabled WimiSfx plays nothing")


func test_examples_and_takes() -> void:
	var sfx := _make()
	for event: StringName in WimiSfxRecipes.events():
		check(sfx.has_event(event), "the example bank has %s" % event)
	check_eq(sfx.variants(&"hit").size(), 3, "hit renders three takes")
	var takes := sfx.variants(&"hit")
	check((takes[0] as AudioStreamWAV).data != (takes[1] as AudioStreamWAV).data, "takes differ")
	var own := WimiSfx.new()
	own.bus = BUS
	own.auto_click_buttons = false
	own.add_event(&"ui_click", {"streams": [_short]})
	add_node(own)
	check(own.pick(&"ui_click") == _short, "a game's own entry wins over the example")
	var bare := _make(func(s: WimiSfx) -> void: s.include_example_bank = false)
	check(not bare.has_event(&"coin"), "the example bank is optional")


func test_positional_pools() -> void:
	var sfx := _make()
	sfx.add_event(&"boom", {"streams": [_short]})
	check_eq(sfx.get_child_count(), sfx.flat_voices, "no positional players before they are needed")
	var p2 := sfx.play_2d(&"boom", Vector2(10, 20))
	check(p2 != null and p2.global_position.is_equal_approx(Vector2(10, 20)), "play_2d places a 2D player")
	var p3 := sfx.play_3d(&"boom", Vector3(1, 2, 3))
	check(p3 != null and p3.global_position.is_equal_approx(Vector3(1, 2, 3)), "play_3d places a 3D player")
	check(p3 != null and p3.max_db <= 0.0, "3D players never boost a sound near the listener")
	check_eq(sfx.voices(WimiSfx.Space.SPACE_2D).size(), sfx.voices_2d, "the 2D pool is made on first use")
	check(sfx.play_at(&"boom", Vector3.ZERO) is AudioStreamPlayer3D and sfx.play_at(&"boom", null) is AudioStreamPlayer,
		"play_at picks the pool by what it is given")
	var heard: Array = []
	sfx.played.connect(func(event: StringName, _player: Node) -> void: heard.append(event))
	sfx.play(&"boom")
	check_eq(heard, [&"boom"], "played() reports each sound")


func test_buttons_click() -> void:
	var early := Button.new()
	early.name = "EarlyButton"
	add_node(early)
	var sfx := _make(func(s: WimiSfx) -> void: s.auto_click_buttons = true)
	var heard: Array = []
	sfx.played.connect(func(event: StringName, _player: Node) -> void: heard.append(event))
	var plain := Button.new()
	add_node(plain)
	var back := Button.new()
	back.name = "BackButton"
	add_node(back)
	var quiet := Button.new()
	quiet.set_meta(WimiSfx.NO_CLICK_META, true)
	add_node(quiet)
	var special := Button.new()
	special.set_meta(WimiSfx.EVENT_META, "coin")
	add_node(special)
	for button: Button in [early, plain, back, quiet, special]:
		button.pressed.emit()
		await frames(1)
	check_eq(heard, [&"ui_click", &"ui_click", &"ui_back", &"coin"],
		"buttons click (one already in the tree too), back-named ones play back, NO_CLICK_META stays quiet, EVENT_META picks the event")
	sfx.get_parent().remove_child(sfx)
	sfx.queue_free()
	await frames(1)
	plain.pressed.emit()
	check_eq(heard.size(), 4, "a freed WimiSfx leaves its buttons unwired")
