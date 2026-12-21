extends "res://addons/wimi_ui/tests/_ui_case.gd"
## The settings rows driven like a player drives them: arrow keys, d-pad,
## stick, Accept, typed digits and clicks (ported from MountainBall
## tests/menu_navigation.gd).


## A column: cycler, number row, toggle, and a button under them, wired.
func _column() -> Dictionary:
	var root := page()
	var cycler := put(root, WimiUiFactory.cycler("Game mode", ["Classic", "Survival", "Endless"]), Rect2(40, 40, 420, 46)) as WimiCycler
	var number := put(root, WimiUiFactory.number("Team slots", 1, 32, 4), Rect2(40, 100, 420, 46)) as WimiNumberRow
	var toggle := put(root, WimiUiFactory.toggle("Party modifiers"), Rect2(40, 160, 420, 46)) as WimiToggleRow
	var done := put(root, WimiUiFactory.button("Done"), Rect2(40, 220, 420, 46)) as Button
	cycler.name = "Cycler"
	number.name = "Number"
	toggle.name = "Toggle"
	done.name = "Done"
	await frames(2)
	WimiFocus.wire_controls(WimiFocus.collect(root))
	return {"root": root, "cycler": cycler, "number": number, "toggle": toggle, "done": done}


func test_cycler_left_right_steps_in_place() -> void:
	var rows := await _column()
	var cycler: WimiCycler = rows["cycler"]
	var picked: Array = []
	cycler.item_selected.connect(func(index: int) -> void: picked.append(index))
	cycler.grab_focus()
	await press(&"ui_right")
	check_eq(cycler.selected, 1, "right picks the next item")
	check(cycler.has_focus(), "the focus stays on the row")
	await pad(JOY_BUTTON_DPAD_LEFT)
	check_eq(cycler.selected, 0, "the d-pad's left picks the previous one")
	await press(&"ui_left")
	check_eq(cycler.selected, 2, "left from the first item wraps to the last")
	check_eq(picked, [1, 0, 2], "each step emits item_selected like a pick from the list")
	cycler.wrap_around = false
	await press(&"ui_right")
	check_eq(cycler.selected, 2, "without wrap_around the last item stays")
	cycler.select(0)
	cycler.set_item_disabled(1, true)
	await press(&"ui_right")
	check_eq(cycler.selected, 2, "a disabled item is skipped")
	await press(&"ui_down")
	check_eq(focused_name(), "Number", "down leaves the row for the one below")


func test_cycler_accept_opens_list_and_cancel_closes_it() -> void:
	var rows := await _column()
	var cycler: WimiCycler = rows["cycler"]
	cycler.grab_focus()
	await pad(JOY_BUTTON_A)
	check(cycler.get_popup().visible, "A opens the row's full list")
	await pad(JOY_BUTTON_B)
	check(not cycler.get_popup().visible, "B closes the list")
	cycler.get_popup().hide()


func test_cycler_click_on_arrows_steps() -> void:
	var rows := await _column()
	var cycler: WimiCycler = rows["cycler"]
	var rect := cycler.get_global_rect()
	await click(Vector2(rect.end.x - 14.0, rect.get_center().y))
	check_eq(cycler.selected, 1, "a click on › steps forward")
	check(not cycler.get_popup().visible, "and does not open the list")
	check(cycler.has_focus(), "and focuses the row")
	var left := cycler._left_arrow_x(cycler.get_theme_font(&"font")) + 4.0
	await click(Vector2(rect.position.x + left, rect.get_center().y))
	check_eq(cycler.selected, 0, "a click on ‹ steps back")


func test_stick_steps_once_per_push() -> void:
	var rows := await _column()
	var cycler: WimiCycler = rows["cycler"]
	cycler.grab_focus()
	await stick(JOY_AXIS_LEFT_X, 1.0)
	check_eq(cycler.selected, 1, "pushing the stick right steps")
	await stick(JOY_AXIS_LEFT_X, 0.9)
	await stick(JOY_AXIS_LEFT_X, 1.0)
	check_eq(cycler.selected, 1, "holding it does not step again")
	check(cycler.has_focus(), "nor move the focus")
	await stick(JOY_AXIS_LEFT_X, 0.0)
	await stick(JOY_AXIS_LEFT_X, 1.0)
	check_eq(cycler.selected, 2, "a fresh push steps again")
	await stick(JOY_AXIS_LEFT_X, 0.0)


func test_number_row_steps_and_navigates() -> void:
	var rows := await _column()
	var number: WimiNumberRow = rows["number"]
	number.grab_focus()
	check(number.has_focus(), "the row itself takes the focus, never its text field")
	await press(&"ui_right")
	check_eq(number.value, 5.0, "right increments once")
	check(number.has_focus(), "and keeps the focus")
	await pad(JOY_BUTTON_DPAD_LEFT)
	check_eq(number.value, 4.0, "the d-pad's left decrements")
	await press(&"ui_down")
	check_eq(focused_name(), "Toggle", "down leaves number editing for the row below")
	await press(&"ui_up")
	check_eq(focused_name(), "Number", "up comes back")
	await press(&"ui_up")
	check_eq(focused_name(), "Cycler", "up leaves for the row above")
	check_eq(number.value, 4.0, "up and down never change the value")


func test_number_row_typed_digits_and_limits() -> void:
	var rows := await _column()
	var number: WimiNumberRow = rows["number"]
	number.grab_focus()
	await key(KEY_1, "1".unicode_at(0))
	await key(KEY_2, "2".unicode_at(0))
	check_eq(number.value, 12.0, "typed digits replace the value")
	await key(KEY_BACKSPACE)
	check_eq(number.value, 1.0, "Backspace corrects the last digit")
	await key(KEY_9, "9".unicode_at(0))
	check_eq(number.value, 19.0, "typing goes on")
	await key(KEY_9, "9".unicode_at(0))
	check_eq(number.value, 19.0, "a digit past max_value is refused")
	number.value = 32
	await pad(JOY_BUTTON_A)
	check_eq(number.value, 32.0, "Accept at the maximum never wraps to the minimum")
	number.value = 1
	await press(&"ui_left")
	check_eq(number.value, 1.0, "left at the minimum stays")
	var rect := number.get_global_rect()
	await click(Vector2(rect.end.x - 12.0, rect.get_center().y))
	check_eq(number.value, 2.0, "a click on › steps up")
	check(number.has_focus(), "and focuses the row")


func test_long_seed_typed_whole() -> void:
	var root := page()
	var seed_row := put(root, WimiUiFactory.number("World seed", 0, 9999999, 0), Rect2(40, 40, 500, 46)) as WimiNumberRow
	await frames(1)
	seed_row.grab_focus()
	for digit in "7654321":
		await key(KEY_0, digit.unicode_at(0))
	check_eq(seed_row.value, 7654321.0, "the keyboard can replace a long seed directly")


func test_toggle_row_left_off_right_on() -> void:
	var rows := await _column()
	var toggle: WimiToggleRow = rows["toggle"]
	var flips: Array = []
	toggle.toggled.connect(func(on: bool) -> void: flips.append(on))
	toggle.grab_focus()
	await press(&"ui_right")
	check(toggle.button_pressed, "right switches it on")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	check(toggle.button_pressed, "right leaves a switch that is on alone")
	await press(&"ui_left")
	check(not toggle.button_pressed, "left switches it off")
	check(toggle.has_focus(), "and keeps the focus")
	await pad(JOY_BUTTON_A)
	check(toggle.button_pressed, "A flips it")
	check_eq(flips, [true, false, true], "toggled fires once per change")


func test_disabled_rows_ignore_input() -> void:
	var rows := await _column()
	var cycler: WimiCycler = rows["cycler"]
	var toggle: WimiToggleRow = rows["toggle"]
	cycler.grab_focus()
	cycler.disabled = true
	await press(&"ui_right")
	check_eq(cycler.selected, 0, "a disabled cycler does not step")
	toggle.disabled = true
	check(not WimiFocus.collect(rows["root"]).has(toggle), "a disabled row leaves the focus chain")


func test_cycler_layout_can_follow_a_game() -> void:
	var root := page()
	var cycler := put(root, WimiUiFactory.cycler("Game mode", ["Classic", "Survival"]), Rect2(40, 40, 420, 46)) as WimiCycler
	cycler.title_font_size = 15
	cycler.arrow_font_size = 18
	cycler.left_arrow_offset = 15.0
	cycler.right_arrow_inset = 30.0
	await frames(2)
	var font := cycler.get_theme_font(&"font")
	check_eq(cycler.title_size, 15, "the title starts from its own size")
	check_eq(cycler.get_theme_font_size(&"font_size"), cycler._font.base_size(), "the value keeps the row's size")
	check_eq(cycler._arrow_size(), 18, "the arrows keep their own size")
	check_eq(cycler._left_arrow_x(font), cycler._value_left(font) - 15.0, "‹ starts left_arrow_offset left of the value")
	check_eq(cycler._right_arrow_x(font), 420.0 - 30.0, "› starts right_arrow_inset left of the right edge")
	var right := cycler.get_global_rect()
	await click(Vector2(right.end.x - 26.0, right.get_center().y))
	check_eq(cycler.selected, 1, "a click on the moved › still steps")


func test_cycler_title_gap_decides_when_to_shrink() -> void:
	var root := page()
	var cycler := put(root, WimiUiFactory.cycler("A rather long row title", ["A long value here"]), Rect2(40, 40, 420, 46)) as WimiCycler
	await frames(2)
	var font := cycler.get_theme_font(&"font")
	var base := cycler._font.base_size()
	var both := WimiCycler._width(font, cycler.title, base) + WimiCycler._width(font, cycler.text, base)
	var free_room := cycler._content_width() - cycler._arrow_width(font)
	cycler.title_gap = maxf(0.0, free_room - both + 1.0)
	cycler.fit()
	check(cycler.title_size < base, "a gap leaving 1 px too little shrinks the title (%d)" % cycler.title_size)
	cycler.title_gap = maxf(0.0, free_room - both - 1.0)
	cycler.fit()
	check_eq(cycler.title_size, base, "a gap leaving room keeps it whole")


func test_cycler_title_is_cut_short_of_the_arrow() -> void:
	var root := page()
	var cycler := put(root, WimiUiFactory.cycler("An extremely long title that cannot fit beside its value at any size at all", ["Endless", "Classic"]), Rect2(40, 40, 300, 46)) as WimiCycler
	await frames(2)
	var font := cycler.get_theme_font(&"font")
	var left := cycler.get_theme_stylebox(&"normal").get_margin(SIDE_LEFT)
	check(left + cycler._title_clip(font) <= cycler._left_arrow_x(font), "the title stops before the ‹")
	cycler.disabled = true
	check(left + cycler._title_clip(font) <= cycler._value_left(font), "with no arrows, before the value")


func test_number_row_arrows_and_read_only_margin() -> void:
	var root := page()
	var number := put(root, WimiUiFactory.number("", 0, 99, 12), Rect2(40, 40, 420, 46)) as WimiNumberRow
	number.row_look = false
	number.arrow_room = 24.0
	number.left_arrow_offset = 20.0
	number.right_arrow_inset = 30.0
	number._style_field()
	await frames(2)
	check_eq(number._left_arrow_x(), number._value_left() - 20.0, "‹ starts left_arrow_offset left of the value")
	check_eq(number._right_arrow_x(), 420.0 - 30.0, "› starts right_arrow_inset left of the right edge")
	var field := number.get_line_edit()
	var normal := field.get_theme_stylebox(&"normal").get_margin(SIDE_RIGHT)
	check_eq(field.get_theme_stylebox(&"read_only").get_margin(SIDE_RIGHT), normal, "a read-only row keeps the value where it was")
	number.editable = false
	await frames(1)
	check_eq(field.get_theme_stylebox(&"read_only").get_margin(SIDE_RIGHT), normal, "also once it is read-only")
	number.editable = true
	var rect := number.get_global_rect()
	await click(Vector2(rect.end.x - 26.0, rect.get_center().y))
	check_eq(number.value, 13.0, "a click on the moved › steps up")
