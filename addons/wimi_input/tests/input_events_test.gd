extends WimiTestCase
## WimiInputEvents: plain-data round trips, labels, slots and pad kinds.


func test_every_kind_of_input_survives_the_round_trip_through_plain_data() -> void:
	var keycode_only := InputEventKey.new()
	keycode_only.keycode = KEY_ENTER
	var label_only := InputEventKey.new()
	label_only.key_label = KEY_Q
	var events: Array[InputEvent] = [
		WimiInputEvents.key(KEY_W), keycode_only, label_only,
		WimiInputEvents.mouse_button(MOUSE_BUTTON_WHEEL_DOWN),
		WimiInputEvents.pad_button(JOY_BUTTON_Y),
		WimiInputEvents.pad_axis(JOY_AXIS_LEFT_Y, -1.0),
		WimiInputEvents.pad_axis(JOY_AXIS_TRIGGER_RIGHT),
	]
	for event in events:
		var data := WimiInputEvents.to_dict(event)
		check(not data.is_empty(), "%s has a plain-data form" % event.as_text())
		var back := WimiInputEvents.from_dict(data)
		check(back != null, "%s comes back" % event.as_text())
		if back != null:
			check_eq(WimiInputEvents.to_dict(back), data, "%s as the same input" % event.as_text())
			check_eq(back.device, -1, "for any device")


func test_unbindable_inputs_have_no_plain_data() -> void:
	check(WimiInputEvents.to_dict(null).is_empty(), "null")
	check(WimiInputEvents.to_dict(InputEventMouseMotion.new()).is_empty(), "mouse motion")
	check(WimiInputEvents.to_dict(InputEventKey.new()).is_empty(), "a key with no key")
	var resting := InputEventJoypadMotion.new()
	resting.axis = JOY_AXIS_LEFT_X
	check(WimiInputEvents.to_dict(resting).is_empty(), "a stick at rest")


func test_malformed_file_entries_come_back_as_nothing() -> void:
	check(WimiInputEvents.from_dict("W") == null, "not a dictionary")
	check(WimiInputEvents.from_dict({"type": "key"}) == null, "a key with no key")
	check(WimiInputEvents.from_dict({"type": "key", "physical": -4}) == null, "a negative key")
	check(WimiInputEvents.from_dict({"type": "key", "physical": "W"}) == null, "a key named in text")
	check(WimiInputEvents.from_dict({"type": "joy_button", "button": 999}) == null, "a button no pad has")
	check(WimiInputEvents.from_dict({"type": "joy_button", "button": 1.5}) == null, "half a button")
	check(WimiInputEvents.from_dict({"type": "joy_axis", "axis": 0, "dir": 0}) == null, "an axis with no direction")
	check(WimiInputEvents.from_dict({"type": "mouse_button", "button": 0}) == null, "no mouse button")
	check(WimiInputEvents.from_dict({"type": "gesture"}) == null, "an unknown type")
	check(WimiInputEvents.from_dict({"type": "joy_button", "button": 2.0}) != null, "JSON's whole floats are fine")


func test_the_same_input_whatever_device_or_state_it_came_with() -> void:
	var pressed := WimiInputEvents.key(KEY_SPACE)
	pressed.pressed = true
	pressed.device = 3
	pressed.shift_pressed = true
	check(WimiInputEvents.same(pressed, WimiInputEvents.key(KEY_SPACE)), "device, press and modifiers are ignored")
	check(not WimiInputEvents.same(WimiInputEvents.key(KEY_SPACE), WimiInputEvents.key(KEY_ENTER)), "different keys differ")
	var stick := WimiInputEvents.pad_axis(JOY_AXIS_LEFT_X, 0.7)
	check(WimiInputEvents.same(stick, WimiInputEvents.pad_axis(JOY_AXIS_LEFT_X, 1.0)), "a push counts by its direction")
	check(not WimiInputEvents.same(stick, WimiInputEvents.pad_axis(JOY_AXIS_LEFT_X, -1.0)), "the other way is another input")
	check(not WimiInputEvents.same(null, null), "nothing is not an input")


func test_slots() -> void:
	check_eq(WimiInputEvents.slot_of(WimiInputEvents.key(KEY_A)), WimiInputEvents.Slot.KEYBOARD, "keys")
	check_eq(WimiInputEvents.slot_of(WimiInputEvents.mouse_button(MOUSE_BUTTON_LEFT)), WimiInputEvents.Slot.KEYBOARD, "mouse buttons share the keyboard's")
	check_eq(WimiInputEvents.slot_of(WimiInputEvents.pad_button(JOY_BUTTON_A)), WimiInputEvents.Slot.PAD, "pad buttons")
	check_eq(WimiInputEvents.slot_of(WimiInputEvents.pad_axis(JOY_AXIS_LEFT_X)), WimiInputEvents.Slot.PAD, "sticks")
	check_eq(WimiInputEvents.slot_of(InputEventMouseMotion.new()), WimiInputEvents.Slot.NONE, "mouse motion")


func test_inputs_are_named_for_players() -> void:
	check_eq(WimiInputEvents.label(null), "-", "nothing")
	check_eq(WimiInputEvents.label(WimiInputEvents.mouse_button(MOUSE_BUTTON_LEFT)), "Left mouse", "mouse")
	check_eq(WimiInputEvents.label(WimiInputEvents.mouse_button(MOUSE_BUTTON_XBUTTON2)), "Mouse 5", "side button")
	var a := WimiInputEvents.pad_button(JOY_BUTTON_A)
	check_eq(WimiInputEvents.label(a), "A / Cross", "Xbox first, PlayStation second")
	check_eq(WimiInputEvents.label(a, WimiInputEvents.PadStyle.XBOX), "A", "Xbox only")
	check_eq(WimiInputEvents.label(a, WimiInputEvents.PadStyle.PLAYSTATION), "Cross", "PlayStation only")
	check_eq(WimiInputEvents.label(WimiInputEvents.pad_button(JOY_BUTTON_DPAD_UP)), "D-pad up", "a name both share is said once")
	check_eq(WimiInputEvents.label(WimiInputEvents.pad_button(JOY_BUTTON_START)), "Start / Options", "start")
	check_eq(WimiInputEvents.label(WimiInputEvents.pad_axis(JOY_AXIS_LEFT_Y, -1.0)), "Left stick up", "stick up")
	check_eq(WimiInputEvents.label(WimiInputEvents.pad_axis(JOY_AXIS_RIGHT_X, 1.0)), "Right stick right", "stick right")
	check_eq(WimiInputEvents.label(WimiInputEvents.pad_axis(JOY_AXIS_TRIGGER_LEFT)), "LT / L2", "trigger")
	check_eq(WimiInputEvents.label(WimiInputEvents.pad_axis(JOY_AXIS_TRIGGER_RIGHT), WimiInputEvents.PadStyle.PLAYSTATION), "R2", "PlayStation trigger")
	check_eq(WimiInputEvents.button_name(JOY_BUTTON_SDL_MAX + 3), "Button %d" % (JOY_BUTTON_SDL_MAX + 3), "an unnamed button")


func test_keys_are_named_by_their_key() -> void:
	# A headless run has no keyboard layout to ask, so physical names show.
	var w := WimiInputEvents.label(WimiInputEvents.key(KEY_W))
	if DisplayServer.get_name() == "headless":
		check_eq(w, "W", "physical W")
	else:
		check(not w.is_empty() and w != "-", "W has some name on this layout")
	check_eq(WimiInputEvents.label(WimiInputEvents.key(KEY_KP_0)), "Kp 0", "keypad keys keep their own names")
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	check_eq(WimiInputEvents.label(enter), "Enter", "a keycode-only key")


func test_pad_kind_from_name_and_guid() -> void:
	check_eq(WimiInputEvents.pad_style_of("PS5 Controller"), WimiInputEvents.PadStyle.PLAYSTATION, "PS5 by name")
	check_eq(WimiInputEvents.pad_style_of("Wireless Controller (DualShock 4)"), WimiInputEvents.PadStyle.PLAYSTATION, "DualShock")
	check_eq(WimiInputEvents.pad_style_of("Xbox Series Controller"), WimiInputEvents.PadStyle.XBOX, "Xbox")
	check_eq(WimiInputEvents.pad_style_of("Steam Deck"), WimiInputEvents.PadStyle.XBOX, "anything else is laid out like an Xbox pad")
	check_eq(WimiInputEvents.pad_style_of("Wireless Controller", "030000004c050000e60c000000000000"), WimiInputEvents.PadStyle.PLAYSTATION, "Sony's vendor id in the GUID")
	check_eq(WimiInputEvents.pad_style(1234), WimiInputEvents.PadStyle.BOTH, "a device that is not connected")


func test_find_pad_by_guid_then_name() -> void:
	var pads: Array[Dictionary] = [
		{"device": 0, "name": "Pad A", "guid": "g1"},
		{"device": 1, "name": "Pad B", "guid": "g1"},
		{"device": 2, "name": "Wheel", "guid": "g2"},
	]
	check_eq(WimiInputEvents.find_pad(pads, "g1", "Pad B"), 1, "GUID with the name settling two of a kind")
	check_eq(WimiInputEvents.find_pad(pads, "g1", ""), 0, "GUID alone takes the first")
	check_eq(WimiInputEvents.find_pad(pads, "g1", "Renamed"), 0, "a GUID match beats a missing name")
	check_eq(WimiInputEvents.find_pad(pads, "changed", "Wheel"), 2, "the name when the GUID changed")
	check_eq(WimiInputEvents.find_pad(pads, "g1", "Pad A", 0), 1, "never the skipped device")
	check_eq(WimiInputEvents.find_pad(pads, "none", "none"), -1, "nothing matches")
	check(WimiInputEvents.connected_pads() is Array, "connected_pads() lists whatever is plugged in")
