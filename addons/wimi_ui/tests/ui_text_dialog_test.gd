extends "res://addons/wimi_ui/tests/_ui_case.gd"
## WimiTextDialog: typed on the keyboard and on a pad's letters, held to its
## rules without losing what was there, finished or cancelled, the focus kept
## inside and given back, and a platform keyboard answering instead.


func _setup(max_length: int = 0, max_lines: int = 1) -> Dictionary:
	var root := page()
	var opener := Button.new()
	opener.name = "Opener"
	put(root, opener, Rect2(40, 40, 300, 44))
	var dialog := WimiTextDialog.new()
	dialog.max_length = max_length
	dialog.max_lines = max_lines
	root.add_child(dialog)
	await frames(2)
	var results := {"submitted": [], "canceled": 0}
	dialog.submitted.connect(func(text: String) -> void: (results["submitted"] as Array).append(text))
	dialog.canceled.connect(func() -> void: results["canceled"] = int(results["canceled"]) + 1)
	opener.grab_focus()
	return {"opener": opener, "dialog": dialog, "results": results}


func _type(text: String) -> void:
	for i in text.length():
		var code := text.unicode_at(i)
		for pressed: bool in [true, false]:
			var event := InputEventKey.new()
			event.keycode = OS.find_keycode_from_string(text[i].to_upper())
			event.unicode = code if pressed else 0
			event.pressed = pressed
			Input.parse_input_event(event)
			Input.flush_buffered_events()
	await frames(2)


func _key(code: Key, ctrl: bool = false) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.ctrl_pressed = ctrl
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await frames(2)


func test_keyboard_types_one_line_and_enter_finishes() -> void:
	var s := await _setup(12)
	var dialog: WimiTextDialog = s["dialog"]
	check(not dialog.is_open(), "hidden until opened")
	dialog.open("Casa", null, "Name")
	await frames(3)
	check(dialog.field.has_focus(), "the field has the focus (%s)" % focused_name())
	check(not dialog.keys.is_visible_in_tree(), "no letters on the keyboard")
	await _type(" açaí")
	check_eq(dialog.field.text, "Casa açaí", "typed after the text, accents included")
	await _type("12345")
	check_eq(dialog.field.text, "Casa açaí123", "held to max_length")
	await _key(KEY_ENTER)
	check_eq((s["results"] as Dictionary)["submitted"], ["Casa açaí123"], "Enter finishes")
	check(not dialog.visible and focused() == s["opener"], "closed, the focus back on what opened it")


func test_keyboard_lines_and_cancel() -> void:
	var s := await _setup(0, 3)
	var dialog: WimiTextDialog = s["dialog"]
	dialog.open("um\ndois")
	await frames(3)
	await _key(KEY_ENTER)
	await _type("x")
	check_eq(dialog.field.text, "um\ndois\nx", "Enter breaks the line")
	dialog._caret_to(0)
	await _key(KEY_ENTER)
	check_eq(dialog.field.text, "um\ndois\nx", "a line too many does not go in, and the last one is not lost")
	await _key(KEY_ENTER, true)
	check_eq((s["results"] as Dictionary)["submitted"], ["um\ndois\nx"], "Ctrl+Enter finishes")
	dialog.open("fica")
	await frames(3)
	await _type("z")
	await _key(KEY_ESCAPE)
	check_eq(int((s["results"] as Dictionary)["canceled"]), 1, "Esc cancels")
	check_eq((s["results"] as Dictionary)["submitted"], ["um\ndois\nx"], "and submits nothing")
	check(not dialog.visible, "closed")


func test_pad_types_on_the_letters() -> void:
	var s := await _setup(20, 2)
	var dialog: WimiTextDialog = s["dialog"]
	dialog.keys_on_open = true
	dialog.open("")
	await frames(5)
	check(dialog.keys.is_visible_in_tree(), "the letters are up")
	check_eq((focused() as Button).text, "q", "the focus starts on the first letter")
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	check_eq(dialog.field.text, "qws", "A types, the d-pad moves over the letters")
	await pad(JOY_BUTTON_X)
	await pad(JOY_BUTTON_Y)
	check_eq(dialog.field.text, "qw ", "X deletes, Y is a space")
	dialog.shift_button.grab_focus()
	await pad(JOY_BUTTON_A)
	check(dialog.key_button("Ç") != null and dialog.key_button("a") == null, "shift shows capitals")
	dialog.key_button("Ç").grab_focus()
	await pad(JOY_BUTTON_A)
	check_eq(dialog.field.text, "qw Ç", "and types one")
	check(dialog.key_button("a") != null, "then goes back")
	dialog.page_button.grab_focus()
	await pad(JOY_BUTTON_A)
	check(focused() == dialog.page_button, "changing page keeps the focus")
	dialog.key_button("ã").grab_focus()
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	dialog.line_button.grab_focus()
	await pad(JOY_BUTTON_A)
	check_eq(dialog.field.text, "qw \nÇã", "accents, and a line break where LB took the caret")
	await pad(JOY_BUTTON_START)
	check_eq((s["results"] as Dictionary)["submitted"], ["qw \nÇã"], "Start finishes")
	dialog.open("fica")
	await frames(3)
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_B)
	check_eq(int((s["results"] as Dictionary)["canceled"]), 1, "B cancels")
	check(focused() == s["opener"], "the focus is back")


## A game adds the Russian page beside the others: every letter of the alphabet is
## on it once, small and capital, and the page button names the page it goes to.
func test_russian_letters() -> void:
	var letters := "".join(PackedStringArray(WimiTextDialog.CYRILLIC))
	for row in WimiTextDialog.CYRILLIC:
		check_eq(row.length(), WimiTextDialog.LETTERS[0].length(), "rows as long as the other pages' (%s)" % row)
	for letter in "абвгдеёжзийклмнопрстуфхцчшщъыьэюя":
		check_eq(letters.count(letter), 1, "%s is there once" % letter)
	var s := await _setup(20)
	var dialog: WimiTextDialog = s["dialog"]
	dialog.pages = [WimiTextDialog.LETTERS, WimiTextDialog.CYRILLIC, WimiTextDialog.SYMBOLS]
	dialog.page_names = PackedStringArray(["abc", "абв", "#+="])
	dialog.keys_on_open = true
	dialog.open("")
	await frames(5)
	check_eq(dialog.page_button.text, "абв", "the button says the page it goes to")
	dialog.page_button.grab_focus()
	await pad(JOY_BUTTON_A)
	check_eq(dialog.page_button.text, "#+=", "and then the next")
	for letter: String in ["Ё", "ж", "Ъ", "ъ", "ё"]:
		if letter != letter.to_lower():
			dialog.shift_button.grab_focus()
			await pad(JOY_BUTTON_A)
		dialog.key_button(letter).grab_focus()
		await pad(JOY_BUTTON_A)
	check_eq(dialog.field.text, "ЁжЪъё", "typed, capitals too")
	await pad(JOY_BUTTON_START)
	check_eq((s["results"] as Dictionary)["submitted"], ["ЁжЪъё"], "and given")


## Every letter and button is reached with the d-pad alone, and the focus never
## leaves the dialog.
func test_everything_within_reach() -> void:
	var s := await _setup(20, 2)
	var dialog: WimiTextDialog = s["dialog"]
	dialog.keys_on_open = true
	dialog.open("")
	await frames(6)
	var all := WimiFocus.collect(dialog)
	var seen := {focused(): true}
	var queue: Array[Control] = [focused()]
	while not queue.is_empty():
		var at: Control = queue.pop_front()
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			var next := at.get_node_or_null(at.get_focus_neighbor(side)) as Control
			if next != null and not seen.has(next):
				seen[next] = true
				queue.append(next)
	check_eq(seen.size(), all.size(), "reached every control")
	for control: Control in seen:
		check(dialog.is_ancestor_of(control), "%s is in the dialog" % control.name)
	(s["opener"] as Control).grab_focus()
	await frames(2)
	check(dialog.is_ancestor_of(focused()), "a focus that strays comes back (%s)" % focused_name())


## A pad picked up half-way brings the letters; a keyboard types into the field
## wherever the focus was.
func test_changing_device() -> void:
	var s := await _setup(20)
	var dialog: WimiTextDialog = s["dialog"]
	dialog.open("a")
	await frames(3)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await frames(3)
	check(dialog.keys.is_visible_in_tree() and dialog.keys.is_ancestor_of(focused()), "the pad's first press brings the letters")
	check_eq(dialog.field.text, "a", "and types nothing")
	await _type("b")
	check_eq(dialog.field.text, "ab", "a key pressed with the focus on a letter goes into the field")
	check(dialog.field.has_focus(), "which has the focus")


func test_rules_cut_only_what_came_in() -> void:
	var s := await _setup(10, 2)
	var dialog: WimiTextDialog = s["dialog"]
	dialog.open("abcdefgh")
	await frames(3)
	dialog._caret_to(4)
	dialog.type_text("12345")
	check_eq(dialog.field.text, "abcd12efgh", "a paste is cut, the text around it stays")
	check_eq(dialog._caret_index(), 6, "the caret after it")
	dialog.cancel()
	dialog.open("1\r\n2\n3 and more than ten")
	check_eq(dialog.field.text, "1\n2", "the text it opens with is held to the rules")
	dialog.cancel()
	dialog.max_lines = 1
	dialog.open("a\nb\tc")
	check_eq(dialog.field.text, "a b c", "one line: breaks become spaces")
	dialog.cancel()


func test_platform_keyboard() -> void:
	var s := await _setup(10)
	var dialog: WimiTextDialog = s["dialog"]
	var asked: Array = []
	dialog.external_entry = func(text: String, heading: String, most: int, done: Callable) -> bool:
		asked.append([text, heading, most, done])
		return true
	dialog.open("Casa", null, "Name")
	check(dialog.is_open() and not dialog.visible, "the platform's keyboard answers")
	check_eq((asked[0] as Array).slice(0, 3), ["Casa", "Name", 10], "with the text, the heading and the limit")
	((asked[0] as Array)[3] as Callable).call(true, "Casa nova maior")
	check_eq((s["results"] as Dictionary)["submitted"], ["Casa nova "], "what it gives is held to the rules")
	check(not dialog.is_open(), "closed")
	dialog.max_lines = 4
	dialog.open("Casa")
	check(dialog.visible and asked.size() == 1, "it types one line only: with several the dialog opens")
	dialog.cancel()


## A long paste is cut to the room left at once: 100,000 characters, of any kind,
## take no longer than a moment, and only what fits goes in.
func test_a_long_paste_is_quick() -> void:
	var s := await _setup(280, 8)
	var dialog: WimiTextDialog = s["dialog"]
	for case: Array in [["x".repeat(100000), "ab" + "x".repeat(276) + "cd"], ["\r\n".repeat(50000), "ab" + "\n".repeat(7) + "cd"],
			["é\n".repeat(50000), "ab" + "é\n".repeat(7) + "écd"], ["\t".repeat(100000), "ab" + " ".repeat(276) + "cd"]]:
		dialog.open("abcd")
		await frames(2)
		dialog._caret_to(2)
		var from := Time.get_ticks_msec()
		dialog.type_text(case[0])
		var took := Time.get_ticks_msec() - from
		check_eq(dialog.field.text, case[1], "what fits goes in, the text around it stays")
		check(took < 1000, "in a moment (%d ms)" % took)
		dialog.throw_away()
	# As a player does, with Ctrl+V, over what is selected.
	dialog.open("abcd")
	await frames(2)
	dialog._clipboard = func() -> String: return "x".repeat(100000)
	dialog.field.select(0, 1, 0, 3)
	var pasted := Time.get_ticks_msec()
	await _key(KEY_V, true)
	check(Time.get_ticks_msec() - pasted < 1000, "Ctrl+V too (%d ms)" % (Time.get_ticks_msec() - pasted))
	check_eq(dialog.field.text, "a" + "x".repeat(278) + "d", "in place of the selection")
	dialog.throw_away()
	dialog.max_length = 0
	dialog.open("abcd")
	var began := Time.get_ticks_msec()
	dialog.type_text("y\n".repeat(50000))
	check(Time.get_ticks_msec() - began < 1000, "with no limit but the lines too")
	check_eq(dialog.field.text, "abcd" + "y\n".repeat(7) + "y", "eight lines")
	dialog.throw_away()


func test_asks_before_losing_a_changed_text() -> void:
	var s := await _setup(20)
	var dialog: WimiTextDialog = s["dialog"]
	var results: Dictionary = s["results"]
	dialog.ask_before_losing = true
	dialog.open("Casa")
	await frames(3)
	await _key(KEY_ESCAPE)
	check_eq([dialog.visible, int(results["canceled"])], [false, 1], "nothing changed: Esc closes")
	dialog.open("Casa")
	await frames(3)
	await _type("s")
	await _key(KEY_ESCAPE)
	check(dialog.visible and dialog.is_asking() and int(results["canceled"]) == 1, "changed: Esc asks")
	check(focused() == dialog.keep_button, "starting on the answer that loses nothing (%s)" % focused_name())
	await _type("z")
	check_eq(dialog.field.text, "Casas", "keys type nothing while it asks")
	await _key(KEY_ESCAPE)
	check(dialog.visible and not dialog.is_asking() and dialog.field.text == "Casas", "Esc again goes back to the text")
	check(dialog.field.has_focus(), "which has the focus")
	await _key(KEY_ESCAPE)
	await _key(KEY_ENTER)
	check(dialog.visible and not dialog.is_asking(), "Enter on the first answer goes on typing")
	await _key(KEY_ESCAPE)
	await _key(KEY_DOWN)
	check(focused() == dialog.throw_button, "the other answer is below (%s)" % focused_name())
	await _key(KEY_ENTER)
	check_eq([dialog.visible, int(results["canceled"])], [false, 2], "and it closes without the text")
	check(focused() == s["opener"], "the focus is back")
	# The same with a pad, whose B is right beside the letters' A.
	dialog.keys_on_open = true
	dialog.open("")
	await frames(4)
	await pad(JOY_BUTTON_DPAD_RIGHT)
	var letter := focused()
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_B)
	check(dialog.is_asking() and int(results["canceled"]) == 2, "B asks")
	await pad(JOY_BUTTON_START)
	await pad(JOY_BUTTON_X)
	check(dialog.is_asking() and dialog.field.text == "w", "Start and X do nothing while it asks")
	await pad(JOY_BUTTON_B)
	check(not dialog.is_asking() and dialog.field.text == "w" and focused() == letter, "B again: back on the same letter")
	await pad(JOY_BUTTON_B)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	check_eq([dialog.visible, int(results["canceled"])], [false, 3], "thrown away")
	# Finishing (the window closing, say) while it asks keeps the text.
	dialog.open("")
	await frames(4)
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_B)
	dialog.finish()
	check_eq(results["submitted"], ["q"], "finish() while it asks gives the text")
	check(not dialog.visible, "closed")
	dialog.open("")
	check(not dialog.is_asking(), "opened again, it isn't asking")
	dialog.throw_away()


func test_a_held_delete_goes_on() -> void:
	var s := await _setup(0)
	var dialog: WimiTextDialog = s["dialog"]
	dialog.keys_on_open = true
	dialog.open("0123456789012345678901234567890123456789")
	await frames(4)
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_X
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await frames(2)
	check_eq(dialog.field.text.length(), 39, "one at the press")
	var end := Time.get_ticks_msec() + 5000
	while dialog.field.text.length() > 30 and Time.get_ticks_msec() < end:
		await frames(1)
	check(dialog.field.text.length() <= 30, "held, it goes on (%d left)" % dialog.field.text.length())
	event = event.duplicate() as InputEventJoypadButton
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await frames(2)
	var left := dialog.field.text.length()
	end = Time.get_ticks_msec() + 400
	while Time.get_ticks_msec() < end:
		await frames(1)
	check_eq(dialog.field.text.length(), left, "let go, it stops")
	dialog.throw_away()


func test_the_hint_names_the_pad_in_hand() -> void:
	var s := await _setup(20)
	var dialog: WimiTextDialog = s["dialog"]
	dialog.keys_on_open = true
	dialog.pad_button_name = func(button: JoyButton) -> String: return "<%d>" % button
	dialog.open("")
	await frames(3)
	var line: String = (dialog.find_child("Hints", true, false) as Label).text
	for button: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_START, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		check(line.contains("<%d>" % button), "button %d by the game's name (%s)" % [button, line])
	dialog.pad_button_name = Callable()
	dialog.refresh_hints()
	line = (dialog.find_child("Hints", true, false) as Label).text
	if ResourceLoader.exists(WimiTextDialog.INPUT_EVENTS):
		check(line.contains("Square") and line.contains("L1"), "a pad of unknown kind: both names (%s)" % line)
	else:
		check(line.contains("X") and line.contains("LB"), "without wimi_input, Xbox's (%s)" % line)
	dialog.throw_away()
