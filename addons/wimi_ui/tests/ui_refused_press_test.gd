extends WimiTestCase
## WimiRefusedPress says when a disabled button is pressed, by mouse and by the
## accept action; WimiShake shakes a Control without moving it in its container
## and leaves everything as it was.

var _row: HBoxContainer
var _button: Button
var _press: WimiRefusedPress
var _heard: Array[String] = []


func before_each() -> void:
	_heard = []
	_row = HBoxContainer.new()
	add_node(_row)
	_button = Button.new()
	_button.text = "Buy"
	_button.custom_minimum_size = Vector2(120, 40)
	_button.pressed.connect(func() -> void: _heard.append("pressed"))
	_row.add_child(_button)
	_press = WimiRefusedPress.new()
	_press.refused.connect(func() -> void: _heard.append("refused"))
	_press.let_go.connect(func() -> void: _heard.append("let go"))
	_button.add_child(_press)
	await frames(2)


func _click(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = _button.get_global_rect().get_center()
	event.global_position = event.position
	_button.get_viewport().push_input(event, true) # the position is the viewport's, whatever the window's stretch


func _accept(down: bool) -> void:
	var event := InputEventAction.new()
	event.action = &"ui_accept"
	event.pressed = down
	_button.get_viewport().push_input(event, true) # the position is the viewport's, whatever the window's stretch


func test_a_disabled_button_says_it_was_pressed() -> void:
	_button.disabled = true
	_click(true)
	_click(false)
	check_eq(_heard, ["refused", "let go"] as Array[String], "by the mouse")
	_heard.clear()
	_button.grab_focus()
	_accept(true)
	_accept(false)
	check_eq(_heard, ["refused", "let go"] as Array[String], "by a key or the pad")


func test_an_enabled_button_is_never_refused() -> void:
	_click(true)
	_click(false)
	check_eq(_heard.count("pressed"), 1, "it works as always")
	check_eq(_heard.count("refused"), 0, "nothing refused")
	check_eq(_heard.count("let go"), 1, "and it says it was let go of")


func test_the_press_that_disables_it_isnt_refused() -> void:
	_button.button_down.connect(func() -> void: _button.disabled = true)
	_click(true)
	check_eq(_heard.count("refused"), 0, "the last coin was there")
	check_eq(_heard.count("let go"), 0, "and it is still held")
	_click(false)
	check_eq(_heard.count("let go"), 1, "now it isn't")
	_click(true)
	check_eq(_heard.count("refused"), 1, "the next press is refused")


func test_a_shake_moves_only_the_drawing_and_ends_as_it_was() -> void:
	var label := Label.new()
	label.self_modulate = Color(0.5, 0.8, 0.9)
	_row.add_child(label)
	await frames(2)
	var place := _button.position
	var sorted: Array[int] = [0]
	_row.sort_children.connect(func() -> void: sorted[0] += 1)
	WimiShake.play(_button, label, WimiShake.COLOR, 9.0, 3.5, 0.3)
	check(label.self_modulate.is_equal_approx(WimiShake.COLOR), "the number is red at once")
	var left := 0.0
	var right := 0.0
	var began := Time.get_ticks_msec()
	while WimiShake.is_playing(_button) and Time.get_ticks_msec() - began < 5000:
		left = minf(left, _button.offset_transform_position.x)
		right = maxf(right, _button.offset_transform_position.x)
		check(absf(_button.offset_transform_position.x) <= 9.0, "never further than its reach")
		await frames(1)
	check(left < 0.0 and right > 0.0, "it went to both sides (%.1f, %.1f)" % [left, right])
	check_eq(_button.position, place, "its place in the row is the same")
	check_eq(sorted[0], 0, "and the row was never laid out again")
	check(not _button.offset_transform_enabled and _button.offset_transform_position == Vector2.ZERO, "at rest")
	check(label.self_modulate.is_equal_approx(Color(0.5, 0.8, 0.9)), "the number has its own colour back")


func test_shaken_again_or_stopped_it_comes_back_to_rest() -> void:
	_button.offset_transform_enabled = true
	_button.offset_transform_position = Vector2(4, 2)
	WimiShake.play(_button, _button)
	await frames(3)
	WimiShake.play(_button, _button)
	await frames(3)
	WimiShake.stop(_button)
	check(not WimiShake.is_playing(_button), "stopped")
	check(_button.offset_transform_enabled and _button.offset_transform_position == Vector2(4, 2), "back at the offset it had")
	check_eq(_button.self_modulate, Color.WHITE, "not left red by the second one")
	WimiShake.stop(_button)
	await frames(3)
	check_eq(_button.offset_transform_position, Vector2(4, 2), "and nothing moves it later")
