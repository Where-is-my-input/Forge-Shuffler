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


func test_voice_cap_holds_when_a_voice_outlives_its_estimated_end() -> void:
	# A late mixer (a loaded machine) leaves a voice sounding after its estimated end. It still
	# counts against the cap: freeing it started a new voice beside it, above the cap.
	var sfx := _make()
	sfx.add_event(&"filler", {"streams": [_long], "fixed": true})
	sfx.add_event(&"hit", {"streams": [_long], "voices": 2, "fixed": true})
	sfx.play(&"filler")
	sfx.play(&"hit")
	sfx.play(&"hit")
	sfx.stop(&"filler") # an idle voice now sits ahead of the two hits in the pool
	for player: Node in sfx.voices():
		if sfx._voices.has(player): sfx._voices[player]["ends"] = 0 # the estimate has lapsed
	check_eq(sfx.playing_count(&"hit"), 2, "voices past their estimate still count")
	for i in 3:
		sfx.play(&"hit")
		var sounding := 0
		for player: Node in sfx.voices():
			if bool(player.get("playing")): sounding += 1
		check(sounding <= 2, "never more than the cap of 2 sound (%d)" % sounding)
	sfx.stop(&"hit")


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


func test_a_following_voice_rides_its_node() -> void:
	var sfx := _make()
	sfx.add_event(&"hum", {"streams": [_long]})
	var cart := Node3D.new()
	cart.position = Vector3(5.0, 0.0, 0.0)
	add_node(cart)
	var voice := sfx.play_following(&"hum", cart, Vector3(6.0, 1.0, 0.0)) as AudioStreamPlayer3D
	check(voice != null and voice.global_position.is_equal_approx(Vector3(6.0, 1.0, 0.0)), "it starts where it was asked")
	check(voice != null and voice.get_parent() == sfx, "from the 3D pool")
	check(sfx.followed_node(voice) == cart and sfx.is_physics_processing(), "following the cart")
	cart.position = Vector3(20.0, 0.0, -3.0)
	await physics_frames(2)
	check_near(voice.global_position, Vector3(21.0, 1.0, -3.0), 0.001, "it moved with the cart")
	cart.rotation = Vector3(0.0, PI * 0.5, 0.0)
	await physics_frames(2)
	check_near(voice.global_position, cart.global_transform * Vector3(1.0, 1.0, 0.0), 0.001,
		"and turned with it, keeping its place on the cart")
	var centred := sfx.play_following(&"hum", cart) as AudioStreamPlayer3D
	check(centred != null and centred.global_position.is_equal_approx(cart.global_position),
		"with no position it plays at the node's origin")
	# The cart leaves: the voice plays on where it last was, following nothing.
	var last := voice.global_position
	cart.get_parent().remove_child(cart)
	await physics_frames(2)
	check(voice.playing and voice.global_position.is_equal_approx(last), "a node gone from the tree leaves its sound where it was")
	check(sfx.followed_node(voice) == null and sfx.followed_node(centred) == null, "following it no more")
	check(not sfx.is_physics_processing(), "and the physics tick stops with nothing left to follow")
	cart.free()


func test_a_following_voice_in_2d_and_freed_nodes() -> void:
	var sfx := _make()
	sfx.add_event(&"hum", {"streams": [_long]})
	var kart := Node2D.new()
	kart.position = Vector2(100.0, 50.0)
	add_node(kart)
	var voice := sfx.play_following(&"hum", kart, Vector2(110.0, 50.0)) as AudioStreamPlayer2D
	check(voice != null and voice.global_position.is_equal_approx(Vector2(110.0, 50.0)), "a 2D voice starts on its node")
	kart.position = Vector2(300.0, 80.0)
	await physics_frames(2)
	check_near(voice.global_position, Vector2(310.0, 80.0), 0.001, "and rides it")
	kart.queue_free()
	await physics_frames(2)
	check(voice.playing and sfx.followed_node(voice) == null, "a freed node leaves its sound playing, following nothing")
	# Nothing to follow: the sound plays where it is told, or flat.
	check(sfx.play_following(&"hum", null, Vector3(1.0, 2.0, 3.0)) is AudioStreamPlayer3D, "no node and a Vector3: placed in 3D")
	check(sfx.play_following(&"hum", null, Vector2(4.0, 5.0)) is AudioStreamPlayer2D,
		"no node and a Vector2: placed in 2D")
	var loose := Node3D.new()
	check(sfx.play_following(&"hum", loose) is AudioStreamPlayer, "a node outside the tree and no position: flat")
	loose.free()


func test_a_stolen_or_stopped_voice_follows_no_more() -> void:
	var sfx := _make(func(s: WimiSfx) -> void: s.voices_3d = 1)
	sfx.add_event(&"hum", {"streams": [_long]})
	sfx.add_event(&"bang", {"streams": [_long]})
	var cart := Node3D.new()
	add_node(cart)
	var voice := sfx.play_following(&"hum", cart, Vector3(0.0, 1.0, 0.0))
	var bang := sfx.play_3d(&"bang", Vector3(9.0, 9.0, 9.0)) as AudioStreamPlayer3D
	check(bang == voice, "the only 3D voice is taken by the next sound")
	check(sfx.followed_node(bang) == null, "which no longer follows the cart")
	cart.position = Vector3(50.0, 0.0, 0.0)
	await physics_frames(2)
	check(bang.global_position.is_equal_approx(Vector3(9.0, 9.0, 9.0)), "and stays where it was played")
	sfx.play_following(&"hum", cart)
	check(sfx.followed_node(voice) == cart, "following again")
	sfx.stop(&"hum")
	check(sfx.followed_node(voice) == null, "stop() ends the follow too")


func test_placed_voices_stay_put_and_carry_their_distance() -> void:
	var sfx := _make(func(s: WimiSfx) -> void: s.voices_3d = 2)
	sfx.add_event(&"boom", {"streams": [_long]})
	sfx.add_event(&"roar", {"streams": [_long], "max_distance": 80.0})
	var cart := Node3D.new()
	cart.position = Vector3(2.0, 0.0, 0.0)
	add_node(cart)
	var placed := sfx.play_at(&"boom", cart) as AudioStreamPlayer3D
	var fixed := sfx.play_3d(&"boom", Vector3(1.0, 2.0, 3.0))
	cart.position = Vector3(50.0, 0.0, 0.0)
	await physics_frames(2)
	check(placed.global_position.is_equal_approx(Vector3(2.0, 0.0, 0.0)), "play_at places a sound where its node was, once")
	check(fixed.global_position.is_equal_approx(Vector3(1.0, 2.0, 3.0)), "play_3d too")
	check(sfx.followed_node(placed) == null and not sfx.is_physics_processing(), "neither follows anything")
	check_eq(placed.max_distance, sfx.max_distance_3d, "an entry without max_distance carries max_distance_3d")
	check_eq(placed.max_db, 0.0, "3D voices still never boost a sound near the listener by default")
	sfx.stop()
	var roar := sfx.play_3d(&"roar", Vector3.ZERO)
	check(roar == placed, "the same pooled voice")
	check_eq(roar.max_distance, 80.0, "an entry's max_distance carries it further")
	sfx.stop()
	sfx.play_3d(&"boom", Vector3.ZERO)
	var next := sfx.play_3d(&"boom", Vector3.ZERO)
	check(next == roar and next.max_distance == sfx.max_distance_3d, "and the next sound on that voice is back to the default")
	var two_d := sfx.play_2d(&"roar", Vector2.ZERO)
	check_eq(two_d.max_distance, 80.0, "2D voices read it too")
	var loud := _make(func(s: WimiSfx) -> void: s.max_db_3d = 3.0)
	loud.add_event(&"boom", {"streams": [_long]})
	check_eq(loud.play_3d(&"boom", Vector3.ZERO).max_db, 3.0, "max_db_3d sets how far a near sound is raised")
	var own := sfx.create_player(&"roar", WimiSfx.Space.SPACE_3D) as AudioStreamPlayer3D
	check_eq(own.max_distance, 80.0, "create_player reads max_distance as well")
	own.free()


func test_2d_voice_settings_and_clear_cooldowns() -> void:
	var plain := _make()
	plain.add_event(&"boom", {"streams": [_short]})
	var default_voice := plain.play_2d(&"boom", Vector2.ZERO)
	check_eq(default_voice.attenuation, 1.0, "2D voices keep Godot's attenuation by default")
	check_eq(default_voice.panning_strength, 1.0, "and its panning strength")
	var own := _make(func(s: WimiSfx) -> void:
		s.attenuation_2d = 0.0
		s.panning_strength_2d = 0.65
		s.max_distance_2d = 2500.0
		s.voices_2d = 12)
	own.add_event(&"boom", {"streams": [_short], "cooldown": 5.0})
	var voice := own.play_2d(&"boom", Vector2(5, 6))
	check_eq(voice.attenuation, 0.0, "attenuation_2d sets every 2D voice's fall-off")
	check(is_equal_approx(voice.panning_strength, 0.65), "panning_strength_2d sets how far it pans")
	check_eq(voice.max_distance, 2500.0, "max_distance_2d is its range")
	check_eq(own.voices(WimiSfx.Space.SPACE_2D).size(), 12, "voices_2d is the pool size")
	for pooled in own.voices(WimiSfx.Space.SPACE_2D):
		check_eq((pooled as AudioStreamPlayer2D).attenuation, 0.0, "every pooled voice has it")
	check(own.play_2d(&"boom", Vector2.ZERO) == null, "a second play inside the cooldown is dropped")
	own.clear_cooldowns()
	check(own.play_2d(&"boom", Vector2.ZERO) != null, "clear_cooldowns lets the event play again at once")


func test_inaudible_plays_everything_but_the_sound() -> void:
	var sfx := _make(func(s: WimiSfx) -> void: s.audible = false)
	sfx.add_event(&"boom", {"streams": [_long], "cooldown": 5.0})
	var heard: Array = []
	sfx.played.connect(func(event: StringName, _player: Node) -> void: heard.append(event))
	var voice := sfx.play_2d(&"boom", Vector2(3, 4), -6.0, 1.5)
	check(voice != null and voice.stream == _long and voice.global_position.is_equal_approx(Vector2(3, 4)), "the voice is taken and set up")
	check(not voice.playing and not sfx.is_busy(voice) and sfx.playing_count() == 0, "but nothing sounds")
	check_eq(heard, [&"boom"], "played() still reports it")
	check(sfx.play_2d(&"boom", Vector2.ZERO) == null, "and its cooldown still holds")
	sfx.audible = true
	sfx.clear_cooldowns()
	check(sfx.play_2d(&"boom", Vector2.ZERO).playing, "audible again, it sounds")


func test_the_sfx_bus_limiter_can_be_soft_or_hard() -> void:
	WimiAudioBus.ensure_sfx_bus(BUS, -2.0)
	check(WimiAudioBus.has_effect(BUS, "AudioEffectHardLimiter") and not WimiAudioBus.has_effect(BUS, "AudioEffectLimiter"), "a hard limiter by default")
	check_near(AudioServer.get_bus_effect(AudioServer.get_bus_index(BUS), 0).ceiling_db, -2.0, 0.001, "at the ceiling asked for")
	WimiAudioBus.remove(BUS)
	WimiAudioBus.ensure_sfx_bus(BUS, -1.0, 0.0, &"Master", -7.0, true)
	check(WimiAudioBus.has_effect(BUS, "AudioEffectLimiter") and not WimiAudioBus.has_effect(BUS, "AudioEffectHardLimiter"), "a soft-clip limiter when asked")
	var index := AudioServer.get_bus_index(BUS)
	check_near(AudioServer.get_bus_effect(index, 0).ceiling_db, -1.0, 0.001, "at its ceiling")
	check_near(AudioServer.get_bus_volume_db(index), -7.0, 0.001, "and the volume given")


func test_stop_stops_a_voice_past_its_estimated_end() -> void:
	var sfx := _make()
	sfx.add_event(&"long", {"streams": [_long]})
	var voice := sfx.play(&"long")
	check(voice != null and voice.playing, "it sounds")
	# The end is only an estimate; a voice that sounds past it is still busy, and stops all the same.
	sfx._voices[voice]["ends"] = 0
	check_eq(sfx.playing_count(), 1, "past its estimated end it still counts as busy while it sounds")
	check(voice.playing, "it still sounds")
	sfx.stop()
	check(not voice.playing, "stop() stops it all the same")
	var again := sfx.play(&"long")
	sfx._voices[again]["ends"] = 0
	sfx.is_busy(again)
	sfx.stop(&"long")
	check(not again.playing, "stop(event) finds it too")


func test_repeats_can_be_allowed() -> void:
	var a := WimiSynth.to_wav(WimiSynth.silence(0.1, 8000), 8000)
	var b := WimiSynth.to_wav(WimiSynth.silence(0.1, 8000), 8000)
	var sfx := _make(func(s: WimiSfx) -> void: s.avoid_repeats = false)
	sfx.add_event(&"step", {"streams": [a, b]})
	var seen: Dictionary = {}
	var previous: AudioStream = null
	var repeated := false
	for i in 60:
		var picked := sfx.pick(&"step")
		seen[picked] = true
		repeated = repeated or picked == previous
		previous = picked
	check_eq(seen.size(), 2, "with avoid_repeats off every variant still gets picked")
	check(repeated, "and the same one may come twice running")
	sfx.add_event(&"button", {"streams": [a, b], "fixed": true})
	check(sfx.pick(&"button") == a, "a fixed event still plays its first variant")


func test_popups_sound_only_when_asked() -> void:
	var early := PopupPanel.new()
	add_node(early)
	var quiet := _make()
	var heard: Array = []
	quiet.played.connect(func(event: StringName, _player: Node) -> void: heard.append(event))
	quiet.add_event(&"open", {"streams": [_short]})
	quiet.add_event(&"close", {"streams": [_short]})
	early.about_to_popup.emit()
	early.popup_hide.emit()
	check(heard.is_empty(), "no popup event set: a popup makes no sound")
	quiet.get_parent().remove_child(quiet)
	quiet.queue_free()

	var sfx := _make(func(s: WimiSfx) -> void:
		s.popup_open_event = &"open"
		s.popup_close_event = &"close")
	sfx.add_event(&"open", {"streams": [_short]})
	sfx.add_event(&"close", {"streams": [_short]})
	sfx.played.connect(func(event: StringName, _player: Node) -> void: heard.append(event))
	var late := PopupPanel.new()
	add_node(late)
	var button := Button.new()
	add_node(button)
	for popup: PopupPanel in [early, late]:
		popup.about_to_popup.emit()
		popup.popup_hide.emit()
	button.pressed.emit()
	check_eq(heard, [&"open", &"close", &"open", &"close"],
		"a PopupPanel plays the open and close events (one already in the tree too), and a button stays quiet when auto-clicking is off")
	sfx.wire_popup(late)
	late.about_to_popup.emit()
	check_eq(heard.size(), 5, "wiring a popup twice does not double its sound")


func test_preload_variants_loads_every_event() -> void:
	var sfx := _make()
	sfx.add_event(&"one", {"streams": [_short]})
	sfx.add_event(&"two", {"synth": WimiSfxRecipes.UI_CLICK})
	check(not sfx._streams.has(&"one") and not sfx._streams.has(&"two"), "variants are loaded on first use")
	sfx.preload_variants()
	check(sfx._streams.has(&"one") and sfx._streams.has(&"two"), "preload_variants() loads every event up front")


func test_each_3d_event_carries_its_own_unit_size_and_filter() -> void:
	var sfx := _make(func(s: WimiSfx) -> void:
		s.voices_3d = 1
		s.unit_size_3d = 3.0
		s.filter_cutoff_hz_3d = 9000.0)
	sfx.add_event(&"step", {"streams": [_long]})
	sfx.add_event(&"cannon", {"streams": [_long], "unit_size": 14.0, "filter_cutoff_hz": 7000.0})
	var voice := sfx.play_3d(&"cannon", Vector3.ZERO)
	check_eq(voice.unit_size, 14.0, "an entry's unit_size carries it further at full volume")
	check_eq(voice.attenuation_filter_cutoff_hz, 7000.0, "and its filter_cutoff_hz sets where distance muffles it")
	var next := sfx.play_3d(&"step", Vector3.ZERO)
	check(next == voice, "the next sound takes the same pooled voice")
	check_eq(next.unit_size, 3.0, "and is back to unit_size_3d")
	check_eq(next.attenuation_filter_cutoff_hz, 9000.0, "and to filter_cutoff_hz_3d")
	var own := sfx.create_player(&"cannon", WimiSfx.Space.SPACE_3D) as AudioStreamPlayer3D
	check(own.unit_size == 14.0 and own.attenuation_filter_cutoff_hz == 7000.0, "create_player reads both as well")
	own.free()
	var plain := _make()
	plain.add_event(&"step", {"streams": [_long]})
	var usual := plain.play_3d(&"step", Vector3.ZERO)
	check_eq(usual.unit_size, 8.0, "a game that sets neither keeps the 8 m")
	check_eq(usual.attenuation_filter_cutoff_hz, 5000.0, "and Godot's own filter")


func test_play_from_the_middle_of_a_sound() -> void:
	var sfx := _make()
	sfx.add_event(&"cue", {"streams": [_long]})
	var voice := sfx.play_from(&"cue", 1.25, -3.0)
	check_near(voice.get_playback_position(), 1.25, 0.3, "it starts that many seconds in")
	check_near(voice.volume_db, -3.0, 0.001, "at the volume asked for")
	check(sfx.play(&"cue").get_playback_position() < 0.3, "without it, from the start")


func test_a_free_voice_is_the_one_that_rested_longest() -> void:
	# A caller may keep the player of a sound that has ended and stop it later: a pool that always
	# reused its first free voice had given that player to a newer sound, which was cut.
	var sfx := _make(func(s: WimiSfx) -> void: s.flat_voices = 4)
	sfx.add_event(&"whoosh", {"streams": [_long]})
	sfx.add_event(&"bang", {"streams": [_long]})
	var held := sfx.play(&"whoosh")
	held.stop()
	for i in 3:
		check(sfx.play(&"bang") != held, "a voice just freed waits its turn (%d)" % i)
	held.stop()
	check_eq(sfx.playing_count(&"bang"), 3, "so stopping the old player cuts nothing new")
	check(sfx.play(&"bang") == held, "until every other voice is busy")


func test_delay_of_the_limiters_on_a_bus() -> void:
	# A game may have a limiter on its Master already.
	var master := WimiAudioBus.delay_s(&"Master")
	WimiAudioBus.ensure(BUS)
	check_eq(WimiAudioBus.delay_s(BUS), master, "a bus with no limiter adds nothing")
	WimiAudioBus.ensure_sfx_bus(OTHER_BUS, -1.0, 0.1)
	check_near(WimiAudioBus.delay_s(OTHER_BUS), master + WimiAudioBus.HARD_LIMITER_DELAY, 0.000001, "a hard limiter, its look-ahead")
	var index := AudioServer.get_bus_index(OTHER_BUS)
	AudioServer.set_bus_effect_enabled(index, 1, false)
	check_near(WimiAudioBus.delay_s(OTHER_BUS), master, 0.000001, "none while it is off")
	AudioServer.set_bus_effect_enabled(index, 1, true)
	AudioServer.set_bus_bypass_effects(index, true)
	check_near(WimiAudioBus.delay_s(OTHER_BUS), master, 0.000001, "nor while the bus skips its effects")
	WimiAudioBus.remove(OTHER_BUS)
	# A bus that sends to another goes through both limiters.
	WimiAudioBus.remove(BUS)
	WimiAudioBus.ensure_sfx_bus(BUS)
	WimiAudioBus.ensure_sfx_bus(OTHER_BUS, -1.0, 0.0, BUS)
	check_near(WimiAudioBus.delay_s(OTHER_BUS), master + 2.0 * WimiAudioBus.HARD_LIMITER_DELAY, 0.000001, "the limiters add up on the way to Master")
	check_eq(WimiAudioBus.delay_s(&"NoSuchBus"), 0.0, "a missing bus adds nothing")


func test_a_hard_limiter_is_as_late_as_we_say() -> void:
	# Measured in Godot's own mixer, so an engine that changes it fails here.
	var index := WimiAudioBus.ensure(BUS)
	var dry := AudioEffectCapture.new()
	var wet := AudioEffectCapture.new()
	for capture: AudioEffectCapture in [dry, wet]:
		capture.buffer_length = 2.0
	AudioServer.add_bus_effect(index, dry)
	AudioServer.add_bus_effect(index, AudioEffectHardLimiter.new())
	AudioServer.add_bus_effect(index, wet)
	var sfx := _make()
	var click := PackedFloat32Array()
	click.resize(4000)
	click.fill(0.5)
	sfx.add_event(&"click", {"streams": [WimiSynth.to_wav(click, 8000)], "fixed": true})
	sfx.play(&"click")
	await wait_until(func() -> bool: return wet.get_frames_available() > 20000, 10.0)
	var n := mini(dry.get_frames_available(), wet.get_frames_available())
	var late := _onset(wet.get_buffer(n)) - _onset(dry.get_buffer(n))
	check_near(late / AudioServer.get_mix_rate(), WimiAudioBus.HARD_LIMITER_DELAY, 0.0002, "HARD_LIMITER_DELAY is what the mixer does")


func _onset(frames_heard: PackedVector2Array) -> int:
	for i in frames_heard.size():
		if absf(frames_heard[i].x) > 0.1:
			return i
	return -1


func test_exit_wait_quits_without_leaking_the_sounds() -> void:
	var output: Array = []
	var code := OS.execute(OS.get_executable_path(), PackedStringArray(["--headless", "--verbose",
		"--path", ProjectSettings.globalize_path("res://"),
		"--log-file", ProjectSettings.globalize_path(temp_dir().path_join("quit.log")),
		"--script", "res://addons/wimi_audio/tests/_quit_while_playing.gd"]), output, true)
	var text := "\n".join(PackedStringArray(output))
	check_eq(code, 0, "a game quits in the middle of its sounds")
	check_has(text, "PLAYING 1 true", "both were playing")
	check(not text.contains("Leaked instance: AudioStream"), "and Godot reports none of them leaked")


func test_moving_the_focus_ticks() -> void:
	var sfx := _make(func(s: WimiSfx) -> void: s.focus_event = &"tick")
	sfx.add_event(&"tick", {"streams": [_short]})
	var heard := [0]
	sfx.played.connect(func(_event: StringName, _player: Node) -> void: heard[0] += 1)
	var first := VBoxContainer.new()
	var second := VBoxContainer.new()
	var buttons: Array[Button] = []
	for i in 4:
		var button := Button.new()
		(first if i < 3 else second).add_child(button)
		buttons.append(button)
	add_node(first)
	add_node(second)
	buttons[0].grab_focus()
	check_eq(heard[0], 0, "a screen's first control says nothing")
	buttons[1].grab_focus()
	check_eq(heard[0], 1, "going on to the next one does")
	buttons[2].set_meta(WimiSfx.NO_CLICK_META, true)
	buttons[2].grab_focus()
	check_eq(heard[0], 1, "not to a control kept quiet")
	first.visible = false
	buttons[3].grab_focus()
	check_eq(heard[0], 1, "nor where another screen starts")


func test_baked_loops_in_the_bank() -> void:
	var dir := temp_dir().path_join("bank")
	WimiSynth.bake({&"wind": WimiSfxRecipes.WIND_LOOP}, dir)
	var held := AudioStreamWAV.load_from_file(dir.path_join("wind.wav"))
	check_eq(held.loop_mode, AudioStreamWAV.LOOP_DISABLED, "a WAV says nothing of looping")
	check_eq(WimiSynth.loop_baked(held).loop_end, roundi(2.0 * held.mix_rate), "it goes round its two seconds")


func test_the_one_before_is_back_when_the_latest_leaves() -> void:
	# A test, or a screen with sounds of its own, puts a second one beside the game's.
	var had_sfx := WimiSfx.instance
	var had_music := WimiMusic.instance
	var first := _make()
	var second := _make()
	var tune := WimiMusic.new()
	add_node(tune)
	check(WimiSfx.instance == second and WimiMusic.instance == tune, "the latest is the one")
	first.get_parent().remove_child(first)
	check(WimiSfx.instance == second, "whoever else leaves")
	first.free()
	second.get_parent().remove_child(second)
	check(WimiSfx.instance == had_sfx, "and the game's is back after it")
	second.free()
	tune.get_parent().remove_child(tune)
	check(WimiMusic.instance == had_music, "the music's too")
	tune.free()
