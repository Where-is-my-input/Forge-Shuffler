extends WimiTestCase
## WimiPadStepper: the D-pad and the left stick as steps that repeat while
## held, trigger edges, the sticks' values, and everything let go when the
## window loses its focus.

var _device: WimiInputDevice
var _stepper: WimiPadStepper


func before_each() -> void:
	_device = WimiInputDevice.new()
	_device.focus_override = 1
	_stepper = WimiPadStepper.new(_device)


func _dpad(button: JoyButton, pressed: bool = true) -> InputEventJoypadButton:
	var event := WimiInputEvents.pad_button(button)
	event.pressed = pressed
	return event


func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	return event


func test_the_dpad_steps_once_then_repeats_while_held() -> void:
	check_eq(_stepper.feed(_dpad(JOY_BUTTON_DPAD_DOWN)), Vector2i(0, 1), "pressed: a step down")
	check_eq(_stepper.held(), Vector2i(0, 1), "held")
	check_eq(_stepper.tick(0.2), Vector2i.ZERO, "0.2 s later: not yet")
	check_eq(_stepper.tick(0.1), Vector2i.ZERO, "0.3 s: not yet")
	check_eq(_stepper.tick(0.06), Vector2i(0, 1), "past 0.35 s: it repeats")
	check_eq(_stepper.tick(0.05), Vector2i.ZERO, "then every 0.09 s: not yet")
	check_eq(_stepper.tick(0.05), Vector2i(0, 1), "0.10 s after: again")
	check_eq(_stepper.feed(_dpad(JOY_BUTTON_DPAD_DOWN, false)), Vector2i.ZERO, "released: no step")
	check_eq(_stepper.held(), Vector2i.ZERO, "nothing held")
	check_eq(_stepper.tick(1.0), Vector2i.ZERO, "and nothing repeats")


func test_each_dpad_button_is_its_own_direction() -> void:
	check_eq(_stepper.feed(_dpad(JOY_BUTTON_DPAD_UP)), Vector2i(0, -1), "up")
	check_eq(_stepper.feed(_dpad(JOY_BUTTON_DPAD_LEFT)), Vector2i(-1, 0), "left while up is held: the last pressed")
	check_eq(_stepper.feed(_dpad(JOY_BUTTON_DPAD_LEFT, false)), Vector2i(0, -1), "left let go: up again")
	check_eq(_stepper.feed(_dpad(JOY_BUTTON_DPAD_UP, false)), Vector2i.ZERO, "up let go: none")
	check_eq(_stepper.feed(_dpad(JOY_BUTTON_DPAD_RIGHT)), Vector2i(1, 0), "right")
	check_eq(_stepper.feed(_dpad(JOY_BUTTON_A)), Vector2i.ZERO, "another button is no step")
	check_eq(_stepper.held(), Vector2i(1, 0), "and changes nothing")


func test_the_repeat_delay_and_interval_can_be_set() -> void:
	_stepper.repeat_delay = 1.0
	_stepper.repeat_interval = 0.5
	_stepper.feed(_dpad(JOY_BUTTON_DPAD_UP))
	check_eq(_stepper.tick(0.9), Vector2i.ZERO, "inside a delay of 1 s")
	check_eq(_stepper.tick(0.2), Vector2i(0, -1), "past it")
	check_eq(_stepper.tick(0.3), Vector2i.ZERO, "inside an interval of 0.5 s")
	check_eq(_stepper.tick(0.3), Vector2i(0, -1), "past it")
	var fresh := WimiPadStepper.new()
	check_eq(fresh.repeat_delay, 0.35, "the default delay")
	check_eq(fresh.repeat_interval, 0.09, "the default interval")


func test_the_left_stick_steps_along_its_stronger_axis_past_the_threshold() -> void:
	check_eq(_stepper.feed(_axis(JOY_AXIS_LEFT_X, 0.4)), Vector2i.ZERO, "leaned a little: no step")
	check_eq(_stepper.feed(_axis(JOY_AXIS_LEFT_X, 0.8)), Vector2i(1, 0), "past the threshold: right")
	check_eq(_stepper.feed(_axis(JOY_AXIS_LEFT_X, 0.9)), Vector2i.ZERO, "pushed further the same way: no new step")
	check_eq(_stepper.feed(_axis(JOY_AXIS_LEFT_Y, -0.95)), Vector2i(0, -1), "the stronger axis wins: up")
	check_eq(_stepper.feed(_axis(JOY_AXIS_LEFT_Y, 0.0)), Vector2i(1, 0), "up let go: right is the stronger again")
	check_eq(_stepper.feed(_axis(JOY_AXIS_LEFT_X, 0.0)), Vector2i.ZERO, "the stick back: none")
	check_eq(_stepper.tick(1.0), Vector2i.ZERO, "and nothing repeats")
	_stepper.stick_threshold = 0.9
	check_eq(_stepper.feed(_axis(JOY_AXIS_LEFT_X, 0.8)), Vector2i.ZERO, "a higher threshold lets 0.8 go")
	check_eq(_stepper.feed(_axis(JOY_AXIS_LEFT_X, -0.95)), Vector2i(-1, 0), "and takes 0.95 the other way")


func test_a_stick_that_does_not_step_is_still_read() -> void:
	_stepper.stick_steps = false
	check_eq(_stepper.feed(_axis(JOY_AXIS_LEFT_X, 1.0)), Vector2i.ZERO, "no step from the stick")
	check_eq(_stepper.left_stick(), Vector2(1.0, 0.0), "but its value is read")
	check_eq(_stepper.feed(_dpad(JOY_BUTTON_DPAD_LEFT)), Vector2i(-1, 0), "the D-pad still steps")


func test_the_dpad_wins_over_the_stick() -> void:
	_stepper.feed(_axis(JOY_AXIS_LEFT_X, 1.0))
	check_eq(_stepper.feed(_dpad(JOY_BUTTON_DPAD_DOWN)), Vector2i(0, 1), "the D-pad pressed over a leaned stick")
	check_eq(_stepper.feed(_dpad(JOY_BUTTON_DPAD_DOWN, false)), Vector2i(1, 0), "let go: the stick's step")


func test_the_sticks_values_and_the_trigger_edges() -> void:
	_stepper.feed(_axis(JOY_AXIS_LEFT_X, -0.3))
	_stepper.feed(_axis(JOY_AXIS_LEFT_Y, 0.25))
	_stepper.feed(_axis(JOY_AXIS_RIGHT_X, 0.6))
	_stepper.feed(_axis(JOY_AXIS_RIGHT_Y, -0.7))
	check_eq(_stepper.left_stick(), Vector2(-0.3, 0.25), "the left stick")
	check_eq(_stepper.right_stick(), Vector2(0.6, -0.7), "the right stick")
	check_eq(_stepper.feed(_axis(JOY_AXIS_RIGHT_X, 0.0)), Vector2i.ZERO, "the right stick steps nothing")

	var pull := _axis(JOY_AXIS_TRIGGER_RIGHT, 0.4)
	check_eq(_stepper.trigger_pulled(pull), 0, "a trigger half pulled: not yet")
	_stepper.feed(pull)
	pull = _axis(JOY_AXIS_TRIGGER_RIGHT, 0.8)
	check_eq(_stepper.trigger_pulled(pull), 1, "past the threshold: the right one is pulled")
	_stepper.feed(pull)
	check_eq(_stepper.trigger_pulled(_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)), 0, "held further: no new edge")
	check_eq(_stepper.triggers(), Vector2(0.0, 0.8), "the triggers' values")
	_stepper.feed(_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0))
	check_eq(_stepper.trigger_pulled(_axis(JOY_AXIS_TRIGGER_RIGHT, 0.9)), 1, "let go and pulled again: an edge")
	check_eq(_stepper.trigger_pulled(_axis(JOY_AXIS_TRIGGER_LEFT, 0.9)), -1, "the left one: -1")
	check_eq(_stepper.trigger_pulled(_dpad(JOY_BUTTON_DPAD_UP)), 0, "a button is no trigger")
	check_eq(_stepper.feed(_axis(JOY_AXIS_TRIGGER_LEFT, 0.9)), Vector2i.ZERO, "a trigger steps nothing")
	_stepper.trigger_threshold = 0.95
	check_eq(_stepper.trigger_pulled(_axis(JOY_AXIS_TRIGGER_RIGHT, 0.9)), 0, "a higher threshold lets 0.9 go")


func test_everything_is_let_go_when_the_window_loses_its_focus() -> void:
	_stepper.feed(_dpad(JOY_BUTTON_DPAD_DOWN))
	_stepper.feed(_axis(JOY_AXIS_RIGHT_X, 0.8))
	_stepper.feed(_axis(JOY_AXIS_TRIGGER_LEFT, 1.0))
	_device.focus_override = 0
	check(not _stepper.awake(), "no focus: not awake")
	check_eq(_stepper.tick(5.0), Vector2i.ZERO, "nothing repeats")
	check_eq(_stepper.right_stick(), Vector2.ZERO, "the stick is at rest")
	_device.focus_override = 1
	check(_stepper.awake(), "the focus is back")
	check_eq(_stepper.held(), Vector2i.ZERO, "the D-pad that was held is let go: its release never came")
	check_eq(_stepper.tick(5.0), Vector2i.ZERO, "it does not come back")
	check_eq(_stepper.right_stick(), Vector2.ZERO, "nor the stick")
	check_eq(_stepper.triggers(), Vector2.ZERO, "nor the trigger")
	check_eq(_stepper.feed(_dpad(JOY_BUTTON_DPAD_UP)), Vector2i(0, -1), "a fresh press steps")
	_device.focus_override = 0
	check_eq(_stepper.left_stick(), Vector2.ZERO, "values read at rest without the focus")
	check_eq(_stepper.held(), Vector2i.ZERO, "and the step is let go (reading asked the window)")


func test_without_a_device_it_asks_the_main_window() -> void:
	var alone := WimiPadStepper.new()
	check_eq(alone.awake(), WimiInputDevice.window_has_focus(), "the main window's focus")


func test_reset_lets_go_of_everything() -> void:
	_stepper.feed(_dpad(JOY_BUTTON_DPAD_LEFT))
	_stepper.feed(_axis(JOY_AXIS_LEFT_Y, 1.0))
	_stepper.feed(_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0))
	_stepper.reset()
	check_eq(_stepper.held(), Vector2i.ZERO, "nothing held")
	check_eq(_stepper.left_stick(), Vector2.ZERO, "the stick at rest")
	check_eq(_stepper.triggers(), Vector2.ZERO, "the triggers at rest")
	check_eq(_stepper.tick(1.0), Vector2i.ZERO, "no repeat")
	check_eq(_stepper.trigger_pulled(_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)), 1, "the trigger can be pulled anew")


func test_directions_and_presses_are_told_apart() -> void:
	check(WimiPadStepper.is_direction(_dpad(JOY_BUTTON_DPAD_UP)), "the D-pad")
	check(WimiPadStepper.is_direction(_axis(JOY_AXIS_LEFT_X, 0.5)), "the left stick")
	check(WimiPadStepper.is_direction(_axis(JOY_AXIS_LEFT_Y, 0.5)), "its other axis")
	check(not WimiPadStepper.is_direction(_axis(JOY_AXIS_RIGHT_X, 0.5)), "not the right stick")
	check(not WimiPadStepper.is_direction(_dpad(JOY_BUTTON_A)), "not A")
	check(not WimiPadStepper.is_direction(WimiInputEvents.key(KEY_UP)), "not the keyboard's arrows")
	check(WimiPadStepper.pressed(_dpad(JOY_BUTTON_A), JOY_BUTTON_A), "A pressed")
	check(not WimiPadStepper.pressed(_dpad(JOY_BUTTON_A, false), JOY_BUTTON_A), "A released")
	check(not WimiPadStepper.pressed(_dpad(JOY_BUTTON_B), JOY_BUTTON_A), "B is not A")
	check(not WimiPadStepper.pressed(WimiInputEvents.key(KEY_A), JOY_BUTTON_A), "a key is not a button")
