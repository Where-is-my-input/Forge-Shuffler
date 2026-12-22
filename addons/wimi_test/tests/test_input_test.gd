extends WimiTestCase
## WimiTestInput: what it sends arrives as a player's own does, and nothing stays down
## after the test that pressed it.

const ACTION := &"wimi_test_input_go"

var _seen: Array[InputEvent] = []


## Hears what no control took, as a game's own _unhandled_input would.
class Ears:
	extends Node
	signal heard(event: InputEvent)
	var physics_saw: int = 0

	func _unhandled_input(event: InputEvent) -> void:
		heard.emit(event)

	func _physics_process(_delta: float) -> void:
		if Input.is_action_just_pressed(ACTION):
			physics_saw += 1


func before_each() -> void:
	InputMap.add_action(ACTION, 0.5)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_G
	InputMap.action_add_event(ACTION, key)
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_X
	InputMap.action_add_event(ACTION, button)


func after_each() -> void:
	InputMap.erase_action(ACTION)


func _ears() -> Ears:
	var ears := Ears.new()
	add_node(ears)
	ears.heard.connect(func(event: InputEvent) -> void: _seen.append(event))
	return ears


func _button(at: Vector2, called: String) -> Button:
	var button := Button.new()
	button.text = called
	button.position = at
	button.size = Vector2(120, 40)
	add_node(button)
	return button


func test_a_key_and_a_pad_press_the_same_action() -> void:
	var ears := _ears()
	WimiTestInput.key(KEY_G, true)
	check(Input.is_action_pressed(ACTION) and Input.is_physical_key_pressed(KEY_G), "down at once")
	WimiTestInput.key(KEY_G, false)
	check(not Input.is_action_pressed(ACTION), "and up")
	await frames(2)
	ears.physics_saw = 0
	await WimiTestInput.tap_key(KEY_G)
	await WimiTestInput.tap_pad(JOY_BUTTON_X)
	check_eq(ears.physics_saw, 2, "a tap lasts long enough for a game that reads it in physics")
	check(not WimiTestInput.is_anything_held(), "and is over")
	check(_seen.any(func(event: InputEvent) -> bool: return event is InputEventJoypadButton and event.device == 0), "from pad 0")


func test_sticks_and_triggers() -> void:
	WimiTestInput.stick(Vector2(-1, 0.5))
	WimiTestInput.stick(Vector2(0, 1), true)
	WimiTestInput.pad_axis(JOY_AXIS_TRIGGER_RIGHT, 0.75)
	check_eq([Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)], [-1.0, 0.5], "the left one")
	check_eq(Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y), 1.0, "the right one")
	check_eq(Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT), 0.75, "a trigger")
	WimiTestInput.release_all()
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_Y, JOY_AXIS_TRIGGER_RIGHT]:
		check_eq(Input.get_joy_axis(0, axis), 0.0, "all let back")


func test_the_mouse_and_a_finger_reach_a_button() -> void:
	var first := _button(Vector2(20, 20), "First")
	var second := _button(Vector2(20, 90), "Second")
	await settle()
	watch_signals(first)
	watch_signals(second)
	await WimiTestInput.click_on(second)
	check_signal_count(second, &"pressed", 1, "a click on the second")
	check_no_signal(first, &"pressed", "not on the first")
	var had := Input.emulate_mouse_from_touch
	Input.emulate_mouse_from_touch = true
	await WimiTestInput.touch_on(first)
	Input.emulate_mouse_from_touch = had
	check_signal_count(first, &"pressed", 1, "a finger on the first")
	await WimiTestInput.click_on(first, Vector2(10, 85))
	check_signal_count(second, &"pressed", 2, "at a place of an item, here outside it")


func test_text_is_typed() -> void:
	var field := LineEdit.new()
	add_node(field)
	field.grab_focus()
	await settle()
	await WimiTestInput.type_text("Ana 3é")
	check_eq(field.text, "Ana 3é", "letter by letter")
	await WimiTestInput.tap_key(KEY_BACKSPACE)
	check_eq(field.text, "Ana 3", "and a key that is no letter")


func test_the_mouse_moves() -> void:
	_ears()
	await frames(1)
	_seen.clear()
	WimiTestInput.mouse_move(Vector2(12, -5))
	await frames(1)
	var moved := _seen.filter(func(event: InputEvent) -> bool: return event is InputEventMouseMotion)
	check_eq(moved.size(), 1, "one event")
	if not moved.is_empty():
		check_eq((moved[0] as InputEventMouseMotion).screen_relative, Vector2(12, -5), "as far as told")


## The next two run in this order: the first leaves everything down, on purpose.
func test_one_that_lets_go_of_nothing() -> void:
	WimiTestInput.key(KEY_G, true)
	WimiTestInput.pad_button(JOY_BUTTON_X, true)
	WimiTestInput.stick(Vector2(1, 1))
	WimiTestInput.mouse_button(true)
	WimiTestInput.touch(true, Vector2(5, 5), 2)
	check(WimiTestInput.is_anything_held() and Input.is_action_pressed(ACTION), "all of it down")


func test_one_that_lets_go_of_nothing_and_the_next() -> void:
	check(not WimiTestInput.is_anything_held(), "nothing of the test before")
	check(not Input.is_physical_key_pressed(KEY_G) and not Input.is_joy_button_pressed(0, JOY_BUTTON_X), "no key, no button")
	check_eq(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), 0.0, "no stick")
	check(not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT), "no mouse")
