extends "res://addons/wimi_ui/tests/_ui_case.gd"
## WimiKeypadDialog (a number pad over the screen: opens, types within its
## rules, finishes or cancels, keeps the focus inside and gives it back),
## the keypad's action keys, WimiNumberRow.activated, and WimiFocus putting
## the focus back after an overlay (from MountainBall's M2.5).


## A page with an opener field, another button, and a dialog (not yet open).
func _setup(max_length: int = 7, max_value: int = -1) -> Dictionary:
	var root := page()
	var field := LineEdit.new()
	field.name = "Field"
	put(root, field, Rect2(40, 40, 300, 44))
	var other := Button.new()
	other.name = "Other"
	put(root, other, Rect2(40, 100, 300, 44))
	var dialog := WimiKeypadDialog.new()
	dialog.max_length = max_length
	dialog.max_value = max_value
	root.add_child(dialog)
	await frames(2)
	var results := {"submitted": [], "canceled": 0}
	dialog.submitted.connect(func(text: String) -> void: (results["submitted"] as Array).append(text))
	dialog.canceled.connect(func() -> void: results["canceled"] = int(results["canceled"]) + 1)
	return {"root": root, "field": field, "other": other, "dialog": dialog, "results": results}


func test_opens_focused_and_takes_only_its_own_input() -> void:
	var s := await _setup()
	var dialog: WimiKeypadDialog = s["dialog"]
	var field: LineEdit = s["field"]
	check(not dialog.is_open() and not dialog.visible, "hidden until opened")
	field.grab_focus()
	dialog.open("42", field, "Seed")
	await frames(2)
	check(dialog.is_open() and dialog.visible, "open() shows it")
	check_eq(focused_name(), "Key4", "the focus starts on the middle key (5)")
	check_eq(dialog.display.text, "42", "the display starts with the given text")
	check_eq(dialog.display.caret_column, 2, "the caret starts at the end")
	check(dialog.is_in_group(WimiBackNavigation.DISMISSABLE_GROUP), "while open it is dismissable by Back")


func test_pad_types_deletes_and_finishes() -> void:
	var s := await _setup()
	var dialog: WimiKeypadDialog = s["dialog"]
	var field: LineEdit = s["field"]
	var results: Dictionary = s["results"]
	field.grab_focus()
	dialog.open("", field)
	await frames(2)
	await pad(JOY_BUTTON_A)
	check_eq(dialog.display.text, "5", "A on the focused key types it")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_A)
	check_eq(dialog.display.text, "56", "the d-pad moves over the keys and A types")
	await pad(JOY_BUTTON_DPAD_UP)
	await pad(JOY_BUTTON_A)
	check_eq(dialog.display.text, "569", "up reaches the row above")
	await pad(JOY_BUTTON_X)
	check_eq(dialog.display.text, "56", "X deletes the digit before the caret")
	dialog.display.caret_column = 1
	await pad(JOY_BUTTON_A)
	check_eq(dialog.display.text, "596", "digits go in at the caret")
	check_eq(dialog.display.caret_column, 2, "and the caret moves past them")
	dialog.paste("7x8")
	check_eq(dialog.display.text, "59786", "paste types the digits of the text and skips the rest")
	await pad(JOY_BUTTON_START)
	check(not dialog.visible and not dialog.is_open(), "Start finishes")
	check_eq(results["submitted"], ["59786"], "submitted carries the number")
	check_eq(int(results["canceled"]), 0, "and nothing was cancelled")
	check(focused() == field, "the focus is back on what opened it (%s)" % focused_name())
	check(not dialog.is_in_group(WimiBackNavigation.DISMISSABLE_GROUP), "no longer dismissable once closed")


func test_cancel_keeps_the_old_value_and_the_focus_returns() -> void:
	var s := await _setup()
	var dialog: WimiKeypadDialog = s["dialog"]
	var other: Button = s["other"]
	var results: Dictionary = s["results"]
	other.grab_focus()
	dialog.open("12", other)
	await frames(2)
	await pad(JOY_BUTTON_A)
	check_eq(dialog.display.text, "125", "something was typed")
	await pad(JOY_BUTTON_B)
	check(not dialog.visible, "B closes the dialog")
	check_eq(results["submitted"], [], "nothing is submitted")
	check_eq(int(results["canceled"]), 1, "canceled fired once")
	check(focused() == other, "the focus returns to the opener (%s)" % focused_name())
	dialog.open("9", other)
	await frames(2)
	await key(KEY_ESCAPE)
	check(not dialog.visible and int(results["canceled"]) == 2, "Esc cancels too")
	check(focused() == other, "and returns the focus")


func test_cancel_and_done_buttons_work_with_a_click_or_accept() -> void:
	var s := await _setup()
	var dialog: WimiKeypadDialog = s["dialog"]
	var field: LineEdit = s["field"]
	var results: Dictionary = s["results"]
	field.grab_focus()
	dialog.open("1", field)
	await frames(3)
	await click(dialog.done_button.get_global_rect().get_center())
	check_eq(results["submitted"], ["1"], "a click on Done submits")
	check(focused() == field, "the focus returns")
	dialog.open("2", field)
	await frames(3)
	await click(dialog.cancel_button.get_global_rect().get_center())
	check_eq(int(results["canceled"]), 1, "a click on Cancel cancels")
	dialog.open("3", field)
	await frames(3)
	await click(dialog.key_button("9").get_global_rect().get_center())
	check_eq(dialog.display.text, "39", "a click on a key types it")
	dialog.cancel()


func test_rules_length_range_and_sanitising() -> void:
	var s := await _setup(7, 9999999)
	var dialog: WimiKeypadDialog = s["dialog"]
	var field: LineEdit = s["field"]
	field.grab_focus()
	dialog.open("", field)
	await frames(2)
	check_eq(dialog.type_text("12345678"), 7, "no more than max_length digits go in")
	check_eq(dialog.display.text, "1234567", "the eighth is refused")
	dialog.clear()
	check_eq(dialog.display.text, "", "clear empties it")
	dialog.cancel()
	var ranged := await _setup(7, 5000)
	var capped: WimiKeypadDialog = ranged["dialog"]
	(ranged["field"] as LineEdit).grab_focus()
	capped.open("", ranged["field"] as Control)
	await frames(2)
	check_eq(capped.type_text("500"), 3, "digits under the largest number go in")
	check_eq(capped.type_text("1"), 0, "a digit that would pass max_value is refused")
	check_eq(capped.display.text, "500", "the number is as it was")
	check_eq(capped.type_text("0"), 1, "a digit that keeps it in range goes in")
	check_eq(capped.display.text, "5000", "5000 is the largest")
	check_eq(capped.type_text("0"), 0, "and 50000 is not")
	check_eq(capped.sanitize("abc 99999"), "5000", "text from elsewhere is cut to the range")
	check_eq(capped.sanitize("0042"), "0042", "leading zeros stay (the owner decides)")
	check_eq(capped.sanitize("12-34"), "1234", "only digits are kept")
	check_eq(capped.sanitize(""), "", "empty stays empty")
	capped.cancel()
	var open_ended := WimiKeypadDialog.new()
	check_eq(open_ended.sanitize("00123456789012345678901234567890"), "00123456789012345678901234567890", "no limits: all digits kept")
	open_ended.free()


func test_keyboard_types_and_enter_finishes() -> void:
	var s := await _setup()
	var dialog: WimiKeypadDialog = s["dialog"]
	var field: LineEdit = s["field"]
	var results: Dictionary = s["results"]
	field.grab_focus()
	dialog.open("", field)
	await frames(2)
	await key(KEY_4, 52)
	await key(KEY_2, 50)
	await key(KEY_A, 97)
	check_eq(dialog.display.text, "42", "digits type, letters do not")
	await key(KEY_BACKSPACE)
	check_eq(dialog.display.text, "4", "Backspace deletes")
	await key(KEY_7, 55)
	await key(KEY_DELETE)
	check_eq(dialog.display.text, "", "Delete clears")
	await key(KEY_9, 57)
	check_eq(focused_name(), "DoneButton", "typing moves the focus to Done")
	await key(KEY_ENTER)
	check(not dialog.visible, "so Enter finishes")
	check_eq(results["submitted"], ["9"], "with what was typed")


func test_the_focus_stays_inside() -> void:
	var s := await _setup()
	var dialog: WimiKeypadDialog = s["dialog"]
	var field: LineEdit = s["field"]
	var other: Button = s["other"]
	field.grab_focus()
	dialog.open("", field)
	await frames(3)
	for i in 6:
		await pad(JOY_BUTTON_DPAD_UP)
	check_eq(focused_name(), "Key1", "up stops at the top row")
	for i in 8:
		await pad(JOY_BUTTON_DPAD_DOWN)
	check(focused() == dialog.done_button or focused() == dialog.paste_button or focused() == dialog.cancel_button, "down stops at the buttons (%s)" % focused_name())
	for i in 6:
		await pad(JOY_BUTTON_DPAD_LEFT)
	check_eq(focused_name(), "CancelButton", "left stops at the first button")
	await pad(JOY_BUTTON_DPAD_UP)
	check_eq(focused_name(), "Key9", "up from Cancel reaches the key above it")
	for i in 14:
		await key(KEY_TAB)
	check(dialog.is_ancestor_of(focused()), "Tab never leaves it")
	other.grab_focus()
	await frames(2)
	check(dialog.is_ancestor_of(focused()), "a focus that strays out is pulled back (%s)" % focused_name())
	tree.root.gui_release_focus()
	await frames(1)
	await pad(JOY_BUTTON_DPAD_DOWN)
	check(dialog.is_ancestor_of(focused()), "a lost focus comes back on the next direction")
	dialog.cancel()
	check(focused() == field, "and closing still returns it to the opener")


func test_the_page_under_it_gets_nothing() -> void:
	var s := await _setup()
	var dialog: WimiKeypadDialog = s["dialog"]
	var field: LineEdit = s["field"]
	var seen: Array = []
	var catcher := WimiBackCatcher.new()
	catcher.seen = seen
	(s["root"] as Control).add_child(catcher)
	field.grab_focus()
	dialog.open("", field)
	await frames(2)
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	check(dialog.visible, "the shoulders do not close it")
	await pad(JOY_BUTTON_START)
	check(not dialog.visible, "Start finishes it")
	check_eq(seen.size(), 0, "Start and the shoulders never reach the page")
	dialog.open("", field)
	await frames(2)
	await pad(JOY_BUTTON_B)
	check_eq(seen.size(), 0, "nor does the B that cancels it")
	check(not dialog.visible, "B closed it")


## Counts the Start, shoulder and B presses that reach _unhandled_input.
class WimiBackCatcher extends Node:
	var seen: Array = []

	func _unhandled_input(event: InputEvent) -> void:
		var button := event as InputEventJoypadButton
		if button != null and button.pressed:
			seen.append(button.button_index)


func test_back_navigation_dismisses_it() -> void:
	var s := await _setup()
	var dialog: WimiKeypadDialog = s["dialog"]
	var field: LineEdit = s["field"]
	var results: Dictionary = s["results"]
	var back := WimiBackNavigation.new()
	back.screen = s["root"] as Node
	back.auto_quit = false
	(s["root"] as Node).add_child(back)
	field.grab_focus()
	dialog.open("5", field)
	await frames(2)
	check_eq(back.handle_back(), &"dismissed", "Back dismisses the open dialog")
	check(not dialog.visible and int(results["canceled"]) == 1, "as a cancel")
	check(focused() == field, "with the focus back")
	check_eq(back.handle_back(), &"", "and nothing is left to go back from")


func test_external_keyboard_answers_instead() -> void:
	var s := await _setup(7, 9999999)
	var dialog: WimiKeypadDialog = s["dialog"]
	var field: LineEdit = s["field"]
	var results: Dictionary = s["results"]
	var asked: Array = []
	var pending: Array = []
	dialog.external_entry = func(text: String, heading: String, length: int, done: Callable) -> bool:
		asked.append([text, heading, length])
		pending.append(done)
		return true
	field.grab_focus()
	dialog.open("12", field, "Seed")
	await frames(2)
	check(not dialog.visible and dialog.is_open(), "the dialog stays hidden while the platform keyboard answers")
	check_eq(asked, [["12", "Seed", 7]], "it is asked with the text, the heading and the limit")
	dialog.open("99", field)
	check_eq(asked.size(), 1, "and not asked twice meanwhile")
	pending[0].call(true, "abc4567890123")
	await frames(1)
	check(not dialog.is_open(), "the answer ends the entry")
	check_eq(results["submitted"], ["4567890"], "the entered text is cut to the rules")
	check(focused() == field, "the focus is where it was")
	dialog.open("1", field)
	pending[1].call(false, "")
	check_eq(int(results["canceled"]), 1, "a dismissed platform keyboard is a cancel")
	dialog.external_entry = func(_text: String, _heading: String, _length: int, _done: Callable) -> bool:
		return false
	dialog.open("7", field)
	await frames(2)
	check(dialog.visible and dialog.display.text == "7", "a keyboard that is not there leaves the dialog to open")
	dialog.cancel()


func test_keypad_action_keys_type_nothing() -> void:
	var root := page()
	var field := put(root, LineEdit.new(), Rect2(40, 40, 300, 44)) as LineEdit
	field.name = "Field"
	var keypad := WimiNumericKeypad.new()
	keypad.name = "Keypad"
	keypad.keys = PackedStringArray(["1", "2", "C", "✓"])
	keypad.action_keys = PackedStringArray(["C", "✓"])
	put(root, keypad, Rect2(40, 100, 300, 200))
	keypad.target = keypad.get_path_to(field)
	var actions: Array = []
	var typed: Array = []
	keypad.action_pressed.connect(func(key: String) -> void: actions.append(key))
	keypad.key_pressed.connect(func(key: String) -> void: typed.append(key))
	await frames(2)
	keypad.press("1")
	keypad.press("C")
	keypad.press("✓")
	check_eq(field.text, "1", "an action key types nothing into the target")
	check_eq(actions, ["C", "✓"], "action_pressed names each")
	check_eq(typed, ["1"], "key_pressed is for typing keys only")


func test_number_row_activated_replaces_accept_stepping() -> void:
	var root := page()
	var row := put(root, WimiNumberRow.new(), Rect2(40, 40, 400, 44)) as WimiNumberRow
	row.min_value = 0
	row.max_value = 9999
	row.value = 5
	await frames(2)
	row.grab_focus()
	await pad(JOY_BUTTON_A)
	check_eq(int(row.value), 6, "Accept steps up by default")
	row.accept_steps = false
	await pad(JOY_BUTTON_A)
	check_eq(int(row.value), 6, "with accept_steps off it steps nothing")
	var activations := {"count": 0}
	row.activated.connect(func() -> void: activations["count"] = int(activations["count"]) + 1)
	await pad(JOY_BUTTON_A)
	check_eq(int(activations["count"]), 1, "and activated fires")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	check_eq(int(row.value), 7, "left and right still step")
	check_eq(int(activations["count"]), 1, "without activating")


func test_focus_returns_after_an_overlay() -> void:
	var root := page()
	var first := put(root, Button.new(), Rect2(40, 40, 200, 44)) as Button
	first.name = "First"
	var second := put(root, Button.new(), Rect2(40, 100, 200, 44)) as Button
	second.name = "Second"
	var focus := WimiFocus.new()
	focus.grab_focus = false
	root.add_child(focus)
	await frames(3)
	second.grab_focus()
	focus.overlay_toggled(true)
	tree.root.gui_release_focus()
	await frames(1)
	check(focused() == null, "an overlay can take the focus away")
	check(focus.is_overlay_open(), "the node knows an overlay is open")
	focus.overlay_toggled(false)
	await frames(2)
	check(focused() == second, "closing it puts the focus back on the control that had it (%s)" % focused_name())
	check(not focus.is_overlay_open(), "and that it closed")
	focus.overlay_toggled(true)
	first.grab_focus()
	focus.overlay_toggled(false)
	await frames(2)
	check(focused() == first, "a focus that is somewhere by then stays put")
	second.grab_focus()
	focus.overlay_toggled(true)
	second.visible = false
	first.grab_focus()
	tree.root.gui_release_focus()
	focus.overlay_toggled(false)
	await frames(2)
	check(focused() == first, "a control that has gone is replaced by the last one focused (%s)" % focused_name())


func test_restore_helper_and_the_window_coming_back() -> void:
	var root := page()
	var button := put(root, Button.new(), Rect2(40, 40, 200, 44)) as Button
	button.name = "Opener"
	var spare := put(root, Button.new(), Rect2(40, 100, 200, 44)) as Button
	spare.name = "Spare"
	var edit := put(root, LineEdit.new(), Rect2(40, 160, 200, 44)) as LineEdit
	edit.name = "Edit"
	var focus := WimiFocus.new()
	focus.grab_focus = false
	root.add_child(focus)
	await frames(2)
	check(WimiFocus.restore(button), "restore focuses a control that can take it")
	check(focused() == button, "it has the focus")
	button.disabled = true
	check(not WimiFocus.can_focus(button), "a disabled control cannot")
	check(WimiFocus.restore(button, spare), "the fallback takes it when the control cannot")
	check(focused() == spare, "the fallback has the focus")
	check(not WimiFocus.restore(null, null), "nothing to focus: false")
	var gone := Button.new()
	root.add_child(gone)
	gone.free()
	check(not WimiFocus.restore(gone), "a freed control is not focused, and does not error")
	WimiFocus.restore(edit)
	check(focused() == edit and not edit.is_editing(), "a LineEdit takes the focus without starting to edit")
	tree.root.gui_release_focus()
	focus.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await frames(3)
	check(focused() == edit, "the window coming back restores a focus that went missing (%s)" % focused_name())
	focus.restore_lost_focus = false
	tree.root.gui_release_focus()
	focus.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await frames(3)
	check(focused() == null, "unless restore_lost_focus is off")
