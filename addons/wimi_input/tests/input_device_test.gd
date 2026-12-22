extends WimiTestCase
## WimiInputDevice: the last device used, from each kind of event, with the
## stick's noise, the mouse's nudge in screen pixels, the hush after a cursor
## change, the pad ignored without the window's focus, device_changed, an
## action's prompt (each device, pad style, rebinding, fallbacks) and
## reset().

var _device: WimiInputDevice
var _mouse_mode_was := Input.MOUSE_MODE_VISIBLE


func before_each() -> void:
	_device = WimiInputDevice.new()
	_device.focus_override = 1
	_mouse_mode_was = Input.mouse_mode


func after_each() -> void:
	Input.mouse_mode = _mouse_mode_was
	if InputMap.has_action(&"_wimi_prompt_test"):
		InputMap.erase_action(&"_wimi_prompt_test")


func _key(pressed: bool = true, echo: bool = false) -> InputEventKey:
	var event := WimiInputEvents.key(KEY_E)
	event.pressed = pressed
	event.echo = echo
	return event


func _button(pressed: bool = true) -> InputEventJoypadButton:
	var event := WimiInputEvents.pad_button(JOY_BUTTON_A)
	event.pressed = pressed
	return event


func _motion(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	return event


func _mouse(relative: Vector2, screen: Vector2 = Vector2.ZERO) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.relative = relative
	event.screen_relative = screen
	return event


func test_it_starts_on_the_keyboard_and_follows_what_is_pressed() -> void:
	check(not _device.pad, "the keyboard and mouse at the start")
	check(_device.note(_button()), "a pad's button: changed")
	check(_device.pad, "the pad is in use")
	check(not _device.note(_button()), "the same device again: no change")
	check(_device.note(_key()), "a key: back to the keyboard")
	check(not _device.pad, "the keyboard is in use")
	var click := InputEventMouseButton.new()
	click.pressed = true
	check(not _device.note(click), "a click while on the keyboard and mouse: nothing changed")
	_device.note(_button())
	check(_device.note(click), "a click takes the pad back to the mouse")


func test_releases_repeats_and_other_events_say_nothing() -> void:
	_device.use_pad(true)
	check_eq(_device.kind_of(_key(false)), WimiInputDevice.Kind.NONE, "a key released")
	check_eq(_device.kind_of(_key(true, true)), WimiInputDevice.Kind.NONE, "a key repeating")
	var released := InputEventMouseButton.new()
	check_eq(_device.kind_of(released), WimiInputDevice.Kind.NONE, "a mouse button released")
	check_eq(_device.kind_of(_button(false)), WimiInputDevice.Kind.NONE, "a pad's button released")
	check_eq(_device.kind_of(InputEventScreenTouch.new()), WimiInputDevice.Kind.NONE, "a touch")
	check(not _device.note(_key(false)), "a release does not change the device")
	check(_device.pad, "still the pad")


func test_a_stick_counts_only_past_its_noise() -> void:
	check_eq(_device.kind_of(_motion(JOY_AXIS_LEFT_X, 0.2)), WimiInputDevice.Kind.NONE, "a resting stick's drift")
	check_eq(_device.kind_of(_motion(JOY_AXIS_RIGHT_Y, -0.3)), WimiInputDevice.Kind.NONE, "drift the other way")
	check_eq(_device.kind_of(_motion(JOY_AXIS_LEFT_X, _device.stick_noise + 0.05)), WimiInputDevice.Kind.PAD, "pushed past it")
	check_eq(_device.kind_of(_motion(JOY_AXIS_LEFT_X, -(_device.stick_noise + 0.05))), WimiInputDevice.Kind.PAD, "the other way")
	check_eq(_device.kind_of(_motion(JOY_AXIS_TRIGGER_RIGHT, 0.9)), WimiInputDevice.Kind.PAD, "a trigger pulled")
	_device.stick_noise = 0.6
	check_eq(_device.kind_of(_motion(JOY_AXIS_LEFT_X, 0.5)), WimiInputDevice.Kind.NONE, "a higher noise threshold lets 0.5 go")
	check_eq(WimiInputDevice.new().stick_noise, WimiInputDevice.DEFAULT_STICK_NOISE, "the default")


func test_the_mouse_counts_past_a_nudge_in_screen_pixels() -> void:
	check_eq(_device.kind_of(_mouse(Vector2(1, 1), Vector2(1, 1))), WimiInputDevice.Kind.NONE, "a jitter")
	check_eq(_device.kind_of(_mouse(Vector2(12, 4), Vector2(12, 4))), WimiInputDevice.Kind.KEYS, "a real move")
	# The stretch scales `relative`: the screen's pixels are what the hand did.
	check_eq(_device.kind_of(_mouse(Vector2(10, 0), Vector2(2, 0))), WimiInputDevice.Kind.NONE,
		"a big relative on a stretched window, but 2 screen pixels: a jitter")
	check_eq(_device.kind_of(_mouse(Vector2(1, 0), Vector2(5, 0))), WimiInputDevice.Kind.KEYS,
		"a small relative but 5 screen pixels: a move")
	check_eq(_device.kind_of(_mouse(Vector2(5, 0))), WimiInputDevice.Kind.KEYS, "an event with only `relative` is measured by it")
	check_eq(_device.kind_of(_mouse(Vector2(1, 0))), WimiInputDevice.Kind.NONE, "and a small one is a jitter")
	_device.mouse_nudge = 10.0
	check_eq(_device.kind_of(_mouse(Vector2(5, 0), Vector2(5, 0))), WimiInputDevice.Kind.NONE, "a higher nudge threshold lets 5 go")


func test_a_pad_is_ignored_while_the_window_has_no_focus() -> void:
	_device.focus_override = 0
	check(not _device.window_focused(), "no focus")
	check(not _device.note(_button()), "its button says nothing")
	check(not _device.note(_motion(JOY_AXIS_LEFT_X, 1.0)), "nor its stick")
	check(not _device.pad, "the keyboard stays")
	check(_device.note(_key()) == false and not _device.pad, "a key is the keyboard already")
	_device.focus_override = 1
	check(_device.window_focused(), "the focus is back")
	check(_device.note(_button()), "the pad counts again")
	_device.focus_override = -1
	check_eq(_device.window_focused(), WimiInputDevice.window_has_focus(), "-1 asks the window")


func test_the_mouse_is_hushed_after_the_cursor_changes() -> void:
	var move := _mouse(Vector2(20, 0), Vector2(20, 0))
	_device.use_pad(true)
	_device.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	check(not _device.note(move), "a move right after the cursor was hidden is the system's")
	check(_device.pad, "still the pad")
	check(_device.note(_key()), "a key still counts while hushed")
	_device.use_pad(true)
	await frames(_device.hush_frames + 1)
	check(_device.note(move), "frames later a move is the player's")
	_device.use_pad(true)
	_device.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	await frames(_device.hush_frames + 1)
	check(_device.note(move), "asking for the mode it already has hushes nothing")
	_device.use_pad(true)
	_device.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	check_eq(Input.mouse_mode, Input.MOUSE_MODE_VISIBLE, "the mode is set")
	check(not _device.note(move), "a new mode hushes again")
	_device.hush_frames = 0
	await frames(1)
	_device.use_pad(true)
	_device.hush_mouse()
	await frames(1)
	check(_device.note(move), "hush_frames is how long it lasts")


func test_device_changed_is_emitted_once_per_change() -> void:
	watch_signals(_device)
	_device.note(_key())
	check_signal_count(_device, &"device_changed", 0, "the keyboard to the keyboard: nothing")
	_device.note(_button())
	check_signal_count(_device, &"device_changed", 1, "to the pad")
	check_signal_args(_device, &"device_changed", [true], -1, "with true for the pad")
	_device.note(_button())
	_device.use_pad(true)
	check_signal_count(_device, &"device_changed", 1, "no second one while on the pad")
	_device.note(_key())
	check_signal_count(_device, &"device_changed", 2, "back to the keyboard")
	check_signal_args(_device, &"device_changed", [false], -1, "with false")


func test_reset_goes_back_to_the_start() -> void:
	_device.use_pad(true)
	_device.focus_override = 0
	_device.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	_device.stick_noise = 0.5
	watch_signals(_device)
	_device.reset()
	check(not _device.pad, "the keyboard")
	check_eq(_device.focus_override, -1, "the window's own focus")
	check_signal_count(_device, &"device_changed", 0, "a reset says nothing")
	_device.focus_override = 1
	check(_device.note(_motion(JOY_AXIS_LEFT_X, 0.6)), "a pad's stick past the noise counts")
	var move := _mouse(Vector2(20, 0), Vector2(20, 0))
	check(_device.note(move), "and the mouse isn't hushed")
	check_eq(_device.stick_noise, 0.5, "the thresholds stay")
	_device.use_pad(true)
	_device.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	_device.reset()
	_device.use_pad(true)
	_device.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	check(not _device.note(move), "the mode asked for last is forgotten: asking again is a change")


func test_the_mouse_is_told_from_the_keys() -> void:
	var said: Array = []
	_device.mouse_changed.connect(func(on: bool) -> void: said.append([on, _device.pad, _device.mouse]))
	var move := _mouse(Vector2(20, 0), Vector2(20, 0))
	check(not _device.mouse, "the keys at the start")
	check(not _device.note(move), "the mouse moved: still the keyboard and mouse, no change of device")
	check(_device.mouse and not _device.pad, "but the mouse is the last thing used")
	_device.note(_mouse(Vector2(20, 0), Vector2(1, 0)))
	check_eq(said, [[true, false, true]], "said once, and a jitter says nothing")
	_device.note(_key())
	check(not _device.mouse, "a key takes it back")
	_device.note(_mouse(Vector2(1, 0), Vector2(1, 0)))
	check(not _device.mouse, "a jitter is not the mouse taken up")
	var click := InputEventMouseButton.new()
	click.pressed = true
	_device.note(click)
	check(_device.mouse, "a click is")
	_device.note(_key(false))
	check(_device.mouse, "a key let go says nothing")
	watch_signals(_device)
	check(_device.note(_button()), "to the pad")
	check(_device.pad and not _device.mouse, "never both")
	check_signal_args(_device, &"mouse_changed", [false], -1, "the pad leaves the mouse too")
	said.clear()
	check(_device.note(click), "from the pad to the mouse at once")
	check_eq(said, [[true, false, true]], "both are set by the time it is said")
	check_signal_count(_device, &"device_changed", 2, "with device_changed as ever")
	_device.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	_device.note(_key())
	_device.note(move)
	check(not _device.mouse, "hushed: a move after the cursor changed is not the player's")


func test_use_mouse_sets_it() -> void:
	_device.use_pad(true)
	check(_device.use_mouse(true), "changed")
	check(_device.mouse and not _device.pad, "the mouse, not the pad")
	check(not _device.use_mouse(true), "already")
	check(_device.use_mouse(false) and not _device.pad, "to the keys")
	_device.use_pad(true)
	check(not _device.use_mouse(false) and _device.pad, "off while on the pad: nothing changes")
	_device.use_mouse(true)
	_device.use_pad(false)
	check(_device.mouse, "already on the keyboard and mouse: the mouse stays")
	_device.reset()
	check(not _device.mouse, "reset: the keys")


## An action with `events`, gone after the test.
func _action(events: Array[InputEvent]) -> StringName:
	var action := &"_wimi_prompt_test"
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action)
	for event in events:
		InputMap.action_add_event(action, event)
	return action


func test_a_prompt_names_the_button_on_the_device_used_last() -> void:
	_device.style_override = WimiInputEvents.PadStyle.XBOX
	var action := _action([WimiInputEvents.key(KEY_E), WimiInputEvents.pad_button(JOY_BUTTON_X), WimiInputEvents.key(KEY_F)])
	check_eq(_device.prompt(action), "E", "the first key on the keyboard")
	_device.note(_button())
	check_eq(_device.prompt(action), "X", "the button on a pad")
	_device.note(_motion(JOY_AXIS_LEFT_X, 0.1))
	_device.note(_mouse(Vector2(1, 1), Vector2(1, 1)))
	check_eq(_device.prompt(action), "X", "a resting stick and a nudged mouse leave it")
	_device.style_override = WimiInputEvents.PadStyle.PLAYSTATION
	check_eq(_device.prompt(action), "Square", "a PlayStation pad's own name")
	_device.style_override = WimiInputEvents.PadStyle.BOTH
	check_eq(_device.prompt(action), "X / Square", "both names for a pad of unknown kind")
	_device.note(_key())
	check_eq(_device.prompt(action), "E", "back on the keyboard")
	action = _action([WimiInputEvents.pad_axis(JOY_AXIS_TRIGGER_RIGHT), WimiInputEvents.mouse_button(MOUSE_BUTTON_LEFT)])
	check_eq(_device.prompt(action), "Left mouse", "a mouse button is the keyboard's side")
	_device.style_override = WimiInputEvents.PadStyle.XBOX
	_device.use_pad(true)
	check_eq(_device.prompt(action), "RT", "a trigger is the pad's")


func test_a_prompt_follows_a_rebinding_and_falls_back() -> void:
	_device.style_override = WimiInputEvents.PadStyle.XBOX
	var action := _action([WimiInputEvents.key(KEY_E), WimiInputEvents.pad_button(JOY_BUTTON_X)])
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, WimiInputEvents.key(KEY_T))
	check_eq(_device.prompt(action), "T", "the new key")
	_device.use_pad(true)
	check_eq(_device.prompt(action, "?"), "T", "nothing on the pad: the key")
	action = _action([InputEventKey.new(), WimiInputEvents.pad_button(JOY_BUTTON_Y)])
	_device.use_pad(false)
	check_eq(_device.prompt(action, "?"), "Y", "an empty key: the pad's button")
	action = _action([])
	check_eq(_device.prompt(action, "?"), "?", "nothing bound: the text given")
	check_eq(_device.prompt(action), "", "or nothing")
	InputMap.erase_action(action)
	check_eq(_device.prompt(action, "?"), "?", "no such action: the text given")


func test_the_pad_in_hand_is_the_one_named() -> void:
	check_eq(_device.pad_id, -1, "no pad yet")
	var second := _button()
	second.device = 3
	_device.note(second)
	check_eq(_device.pad_id, 3, "the pad whose button was pressed")
	var drift := _motion(JOY_AXIS_LEFT_X, 0.1)
	drift.device = 1
	_device.note(drift)
	_device.note(_key())
	check_eq(_device.pad_id, 3, "another pad's drift and a key leave it")
	_device.style_override = WimiInputEvents.PadStyle.PLAYSTATION
	check_eq(_device.pad_style(), WimiInputEvents.PadStyle.PLAYSTATION, "the style asked for")
	_device.reset()
	check_eq(_device.pad_id, -1, "reset: no pad")
	check_eq(_device.style_override, -1, "and the pads' own names")
	check_eq(_device.pad_style(), WimiInputEvents.connected_pad_style(), "with none in hand, the first one connected")


func test_a_sentence_with_its_buttons_filled_in() -> void:
	_device.style_override = WimiInputEvents.PadStyle.XBOX
	var action := _action([WimiInputEvents.mouse_button(MOUSE_BUTTON_LEFT), WimiInputEvents.pad_button(JOY_BUTTON_DPAD_LEFT)])
	var sentence := "[{%s}] Open, {way} to go; {nobody} and { stay" % action
	check_eq(_device.fill(sentence, {"way": "WASD"}), "[Left mouse] Open, WASD to go; {nobody} and { stay", "on the keyboard")
	check_eq(_device.fill(sentence, {"way": "WASD"}, true), "[LMB] Open, WASD to go; {nobody} and { stay", "in short")
	_device.note(_button())
	check_eq(_device.fill("{%s}" % action, {}, true), "◄", "on the pad")
	check_eq(_device.fill("{%s}{%s}" % [action, action], {String(action): "x"}), "xx", "a name of the game's own comes first")
	InputMap.action_erase_events(action)
	check_eq(_device.fill("{%s}" % action), WimiInputEvents.NONE_LABEL, "one bound to nothing")


func test_short_names_for_a_key_cap() -> void:
	var pad := WimiInputEvents.PadStyle.PLAYSTATION
	for pair: Array in [[WimiInputEvents.key(KEY_ESCAPE), "Esc"], [WimiInputEvents.key(KEY_E), "E"], [WimiInputEvents.key(KEY_UP), "▲"],
			[WimiInputEvents.mouse_button(MOUSE_BUTTON_RIGHT), "RMB"], [WimiInputEvents.pad_button(JOY_BUTTON_A), "✕"],
			[WimiInputEvents.pad_axis(JOY_AXIS_LEFT_Y, -1.0), "LS"], [WimiInputEvents.pad_axis(JOY_AXIS_TRIGGER_RIGHT), "R2"]]:
		check_eq(WimiInputEvents.short_label(pair[0], pad), pair[1], "on a cap: %s" % pair[1])
	check_eq(WimiInputEvents.short_label(WimiInputEvents.pad_button(JOY_BUTTON_A)), "A", "a pad of unknown kind has one name there")
