extends "res://addons/wimi_ui/tests/_ui_case.gd"
## WimiTextScroll: a text longer than its screen, with Back pinned under it.


## A menu stack 640x400 with one screen: `lines` lines of text over Back, and
## with `with_row` a button above the text.
func _screen_with(lines: int, with_row: bool = false) -> WimiTextScroll:
	var root := page()
	var stack := put(root, WimiMenuStack.new(), Rect2(20, 20, 640, 400)) as WimiMenuStack
	var home := WimiMenuScreen.new()
	stack.add_child(home)
	home.add_child(_button("Open"))
	var screen := WimiMenuScreen.new()
	screen.name = "Long"
	stack.add_child(screen)
	if with_row:
		screen.add_child(_button("First"))
	var text := WimiTextScroll.new()
	var all := PackedStringArray()
	for i in lines:
		all.append("Line %d of the rules." % (i + 1))
	text.text = "\n".join(all)
	screen.add_child(text)
	screen.add_child(_button("Back"))
	stack.push(home)
	stack.push(screen)
	await frames(3)
	return text


func _button(called: String) -> Button:
	var button := Button.new()
	button.name = called
	button.text = called
	return button


func _bottom(text: WimiTextScroll) -> int:
	var bar := text.get_v_scroll_bar()
	return int(ceilf(bar.max_value - bar.page))


func test_back_stays_on_screen_and_the_whole_text_is_reached() -> void:
	var text := await _screen_with(60)
	var screen := text.get_parent() as WimiMenuScreen
	var stack := screen.get_parent() as Control
	var back := screen.get_node("Back") as Button
	check(text.overflows(), "sixty lines don't fit")
	check(stack.get_global_rect().encloses(back.get_global_rect()), "Back is on screen: %s" % back.get_global_rect())
	check(text.get_global_rect().end.y <= back.get_global_rect().position.y, "under the text, not over it")
	check_eq(focused_name(), "Back", "with the focus on it")
	check_eq(screen.rows().size(), 1, "the text is no row")
	check(text.label.get_global_rect().end.x <= text.get_v_scroll_bar().get_global_rect().position.x + 0.5, "the words keep clear of the scroll bar")
	await pad(JOY_BUTTON_DPAD_DOWN)
	check_eq(text.scroll_vertical, int(text.step), "the d-pad scrolls a step")
	check_eq(focused_name(), "Back", "and the focus stays on Back")
	await key(KEY_DOWN)
	check_eq(text.scroll_vertical, int(text.step) * 2, "so does the Down key")
	await stick(JOY_AXIS_LEFT_Y, 1.0)
	await stick(JOY_AXIS_LEFT_Y, 0.9)
	await stick(JOY_AXIS_LEFT_Y, 0.0)
	check_eq(text.scroll_vertical, int(text.step) * 3, "and the left stick, once a push")
	await key(KEY_UP)
	check_eq(text.scroll_vertical, int(text.step) * 2, "Up scrolls back")
	await key(KEY_END)
	check_eq(text.scroll_vertical, _bottom(text), "End goes to the last line")
	check(text.get_global_rect().grow(1).encloses(Rect2(text.label.get_global_rect().end, Vector2.ZERO)), "which is on screen")
	await key(KEY_PAGEUP)
	check(text.scroll_vertical < _bottom(text) - 100, "Page Up goes back a page")
	await key(KEY_HOME)
	check_eq(text.scroll_vertical, 0, "Home to the first")
	await key(KEY_PAGEDOWN)
	check(text.scroll_vertical > 100, "Page Down goes on a page")


func test_held_directions_and_the_right_stick_scroll_on() -> void:
	var text := await _screen_with(120)
	var down := InputEventJoypadButton.new()
	down.device = PAD_DEVICE
	down.button_index = JOY_BUTTON_DPAD_DOWN
	down.pressed = true
	send(down)
	check(await wait_until(func() -> bool: return text.scroll_vertical > int(text.step) * 3), "a held d-pad scrolls on")
	var up := down.duplicate() as InputEventJoypadButton
	up.pressed = false
	send(up)
	await frames(2)
	var let_go := text.scroll_vertical
	await frames(5)
	check_eq(text.scroll_vertical, let_go, "until it is let go")
	await stick(JOY_AXIS_RIGHT_Y, 1.0)
	check(await wait_until(func() -> bool: return text.scroll_vertical > let_go + 40), "the right stick scrolls it too")
	await stick(JOY_AXIS_RIGHT_Y, 0.0)


func test_the_wheel_scrolls_it() -> void:
	var text := await _screen_with(60)
	var at := text.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	send(move)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.position = at
	wheel.global_position = at
	wheel.factor = 1.0
	wheel.pressed = true
	send(wheel)
	await frames(2)
	check(text.scroll_vertical > 0, "the mouse wheel over the words scrolls them (%d)" % text.scroll_vertical)


## Up and Down still move the focus where there is somewhere to go; the text
## takes only the presses that lead nowhere.
func test_the_focus_moves_first() -> void:
	var text := await _screen_with(60, true)
	check_eq(focused_name(), "First", "the row over the text has the focus")
	await pad(JOY_BUTTON_DPAD_DOWN)
	check_eq(focused_name(), "Back", "Down goes to Back")
	check_eq(text.scroll_vertical, 0, "without scrolling")
	await pad(JOY_BUTTON_DPAD_DOWN)
	check_eq(text.scroll_vertical, int(text.step), "Down again scrolls")
	await pad(JOY_BUTTON_DPAD_UP)
	check_eq(focused_name(), "First", "Up goes back to the first row")
	check_eq(text.scroll_vertical, int(text.step), "without scrolling")
	var elsewhere := put(text.get_tree().root.get_node("Page"), Button.new(), Rect2(900, 20, 100, 40)) as Button
	elsewhere.focus_neighbor_bottom = NodePath(".")
	elsewhere.grab_focus()
	await key(KEY_DOWN)
	await key(KEY_END)
	check_eq(text.scroll_vertical, int(text.step), "nor for a focus outside its screen")


func test_a_short_text_is_left_alone_and_a_shown_one_starts_at_the_top() -> void:
	var short := await _screen_with(2)
	check(not short.overflows(), "two lines fit")
	await pad(JOY_BUTTON_DPAD_DOWN)
	check_eq(short.scroll_vertical, 0, "nothing to scroll")
	check_eq(focused_name(), "Back", "and the focus stays")
	short.get_tree().root.get_node("Page").free()
	var text := await _screen_with(60)
	var stack := text.get_parent().get_parent() as WimiMenuStack
	var screen := text.get_parent() as WimiMenuScreen
	await key(KEY_END)
	check(text.scroll_vertical > 0, "read to the end")
	stack.pop()
	stack.push(screen)
	await frames(2)
	check_eq(text.scroll_vertical, 0, "opened again, it starts at the top")
