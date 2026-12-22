extends WimiTestCase
## WimiLookInput: deadzone and curve shaping, the strongest pad, and keys read
## for their keys alone.

const ACTIONS: Array[String] = ["wimi_t_look_left", "wimi_t_look_right", "wimi_t_look_up", "wimi_t_look_down"]

var _before: Dictionary


func before_each() -> void:
	_before = WimiInputActions.snapshot(ACTIONS)
	WimiInputActions.register({
		"wimi_t_look_left": [KEY_J, WimiInputEvents.pad_axis(JOY_AXIS_LEFT_X, -1.0)],
		"wimi_t_look_right": [KEY_L],
		"wimi_t_look_up": [KEY_I],
		"wimi_t_look_down": [KEY_K],
	}, true)


func after_each() -> void:
	for key: Key in [KEY_J, KEY_L, KEY_I, KEY_K]:
		_send_key(key, false)
	WimiInputActions.restore(_before)


func _send_key(physical: Key, down: bool) -> void:
	var event := WimiInputEvents.key(physical)
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func test_the_deadzone_swallows_a_resting_stick() -> void:
	check_eq(WimiLookInput.shape(Vector2(0.1, 0.1), 0.2, 2.0), Vector2.ZERO, "inside the deadzone")
	check_eq(WimiLookInput.shape(Vector2.ZERO, 0.0, 1.0), Vector2.ZERO, "no push at all")


func test_past_the_deadzone_the_push_is_rescaled_and_curved() -> void:
	check_near(WimiLookInput.shape(Vector2(1, 0), 0.2, 2.0), Vector2(1, 0), 0.0001, "a full push is full")
	check_near(WimiLookInput.shape(Vector2(0.6, 0), 0.2, 1.0), Vector2(0.5, 0), 0.0001, "linear: half way past the deadzone is half")
	check_near(WimiLookInput.shape(Vector2(0.6, 0), 0.2, 2.0), Vector2(0.25, 0), 0.0001, "squared: a small push looks slowly")
	var diagonal := WimiLookInput.shape(Vector2(0.5, 0.5), 0.2, 2.0)
	check_near(diagonal.angle(), Vector2(1, 1).angle(), 0.0001, "the direction is kept")
	check(WimiLookInput.shape(Vector2(2, 0), 0.2, 2.0).length() <= 1.0001, "never past 1")


func test_the_pad_pushed_furthest_wins() -> void:
	var raws: Array[Vector2] = [Vector2(0.3, 0), Vector2(0, -0.9), Vector2(0.5, 0)]
	var push := WimiLookInput.strongest(raws, 0.2, 1.0)
	check(push.y < -0.8 and absf(push.x) < 0.0001, "the stick pushed up hardest")
	check_eq(WimiLookInput.strongest([] as Array[Vector2], 0.2, 1.0), Vector2.ZERO, "no pads, no look")


func test_keys_look_and_their_pad_events_do_not() -> void:
	var look := WimiLookInput.new()
	look.devices = [99] # a pad that is not plugged in reads zero
	look.key_actions = [&"wimi_t_look_left", &"wimi_t_look_right", &"wimi_t_look_up", &"wimi_t_look_down"]
	check_eq(look.get_vector(), Vector2.ZERO, "nothing held")
	_send_key(KEY_L, true)
	_send_key(KEY_I, true)
	check_eq(look.keys(), Vector2(1, -1), "right and up")
	check_near(look.get_vector().length(), 1.0, 0.0001, "capped at length 1")
	look.invert_y = true
	look.sensitivity = 2.0
	check(look.get_vector().y > 0.0, "inverted")
	check_near(look.get_vector().length(), 2.0, 0.0001, "scaled by sensitivity")
	_send_key(KEY_L, false)
	_send_key(KEY_I, false)
	check_eq(look.keys(), Vector2.ZERO, "released")
	look.key_actions = [&"wimi_t_look_left"]
	check_eq(look.keys(), Vector2.ZERO, "fewer than four actions: no keys")


## A made-up pad's stick or button, through Input as a real one's.
func _send_pad(event: InputEvent, device: int) -> void:
	event.device = device
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	return event


func _button(button: JoyButton, down: bool) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = down
	return event


func test_the_pads_look_can_be_rebound_through_actions() -> void:
	const PAD := 6
	WimiInputActions.register({
		"wimi_t_look_left": [KEY_J, WimiInputEvents.pad_axis(JOY_AXIS_LEFT_X, -1.0)],
		"wimi_t_look_right": [KEY_L, WimiInputEvents.pad_axis(JOY_AXIS_LEFT_X, 1.0)],
		"wimi_t_look_up": [KEY_I, WimiInputEvents.pad_button(JOY_BUTTON_Y)],
		"wimi_t_look_down": [KEY_K],
	}, true)
	var look := WimiLookInput.new()
	look.devices = [PAD]
	look.curve = 1.0
	look.pad_actions = [&"wimi_t_look_left", &"wimi_t_look_right", &"wimi_t_look_up", &"wimi_t_look_down"]
	_send_pad(_axis(JOY_AXIS_RIGHT_X, 1.0), PAD)
	check_eq(look.stick(), Vector2.ZERO, "the right stick is no longer read")
	_send_pad(_axis(JOY_AXIS_LEFT_X, 0.6), PAD)
	check_near(look.stick(), Vector2(0.5, 0), 0.001, "the left one is, shaped the same way")
	_send_pad(_axis(JOY_AXIS_LEFT_X, -0.6), PAD)
	check_near(look.stick(), Vector2(-0.5, 0), 0.001, "both ways")
	_send_pad(_axis(JOY_AXIS_LEFT_X, 0.0), PAD)
	_send_pad(_button(JOY_BUTTON_Y, true), PAD)
	check_near(look.stick(), Vector2(0, -1), 0.001, "a button looks fully")
	check_eq(look.keys(), Vector2.ZERO, "and is no key")
	_send_pad(_button(JOY_BUTTON_Y, false), PAD)
	_send_key(KEY_L, true)
	check_eq(look.stick(), Vector2.ZERO, "a key is no stick")
	_send_key(KEY_L, false)
	look.pad_actions = []
	check_near(look.stick(), Vector2(1, 0), 0.001, "without actions, the right stick again")
	_send_pad(_axis(JOY_AXIS_RIGHT_X, 0.0), PAD)
