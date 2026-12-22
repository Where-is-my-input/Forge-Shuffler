extends "res://addons/wimi_ui/tests/_ui_case.gd"
## The controller-first menu framework: stack, screens, text rows, held
## repeat, confirm, footer, stick scroll, hold button, icons (the generic
## parts of UnsTRUCK tests/menu_navigation_test.gd).

## A host that owns launch in _input, before unrelated game autoloads.
class LaunchHost extends Control:
	var launches: int = 0
	var other_presses: int = 0

	func _input(event: InputEvent) -> void:
		if WimiMenuKeys.is_launch(event):
			launches += 1
			get_viewport().set_input_as_handled()
		elif WimiMenuKeys.is_secondary(event) or WimiMenuKeys.page_step(event) != 0:
			other_presses += 1
			get_viewport().set_input_as_handled()


func _menu() -> Dictionary:
	var menu := page()
	menu.theme = WimiThemeBuilder.build()
	var column := VBoxContainer.new()
	column.name = "Column"
	column.position = Vector2(64, 56)
	column.size = Vector2(528, 600)
	menu.add_child(column)
	var stack := WimiMenuStack.new()
	stack.name = "Screens"
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(stack)
	var footer := WimiMenuFooter.new()
	footer.name = "Footer"
	column.add_child(footer)
	return {"menu": menu, "stack": stack, "footer": footer}


## A screen on `stack`, in a ScrollContainer page when `scroll`.
func _screen(stack: WimiMenuStack, id: String, title: String, scroll: bool) -> WimiMenuScreen:
	var screen := WimiMenuScreen.new()
	screen.name = id.capitalize().replace(" ", "")
	screen.screen_id = id
	screen.title = title
	var holder: Container = ScrollContainer.new() if scroll else MarginContainer.new()
	holder.name = screen.name + "Page"
	if scroll:
		(holder as ScrollContainer).follow_focus = true
		(holder as ScrollContainer).horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		screen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.add_child(screen)
	stack.add_child(holder)
	return screen


func _row(parent: Control, control: Control, row_name: String, text: String = "") -> Control:
	control.name = row_name
	if control is Button:
		(control as Button).text = text
	control.focus_mode = Control.FOCUS_ALL
	parent.add_child(control)
	return control


func test_stack_and_screens() -> void:
	var built := _menu()
	var stack: WimiMenuStack = built["stack"]
	var home := _screen(stack, "home", "", false)
	var play_entry := _row(home, Button.new(), "PlayEntry", "PLAY")
	var name_edit := _row(home, LineEdit.new(), "NameEdit") as LineEdit
	var quit_button := _row(home, Button.new(), "QuitButton", "QUIT")
	var play := _screen(stack, "play", "Play", true)
	var join_entry := _row(play, Button.new(), "JoinEntry", "JOIN")
	var host_entry := _row(play, Button.new(), "HostEntry", "HOST")
	var hidden := _row(play, Button.new(), "HiddenEntry", "HIDDEN")
	hidden.visible = false
	(_row(play, Button.new(), "DisabledEntry", "OFF") as Button).disabled = true
	var pair := HBoxContainer.new()
	pair.name = "Pair"
	pair.set_meta(WimiMenuNav.ROW_META, true)
	play.add_child(pair)
	var left := _row(pair, Button.new(), "LeftOfPair", "START")
	var right := _row(pair, Button.new(), "RightOfPair", "LEAVE")
	var plain := Label.new()
	plain.text = "not a row"
	play.add_child(plain)
	var join := _screen(stack, "join", "Join", false)
	var address := _row(join, LineEdit.new(), "AddressEdit") as LineEdit
	var join_button := _row(join, Button.new(), "JoinButton", "JOIN")
	join.primary = join.get_path_to(join_button)
	var events: Array = []
	stack.changed.connect(func(screen: WimiMenuScreen) -> void: events.append("changed " + screen.screen_id))
	stack.popped.connect(func(screen: WimiMenuScreen) -> void: events.append("popped " + screen.screen_id))
	var sounds: Array = []
	stack.sound_requested.connect(func(event: StringName) -> void: sounds.append(event))
	var home_backs := {"count": 0}
	home.back_requested.connect(func() -> void: home_backs["count"] = int(home_backs["count"]) + 1)
	await frames(2)

	stack.push(home)
	await frames(2)
	check(stack.top() == home and focused() == play_entry, "pushed, the root focuses its first row that is not a text field")
	check(not (stack.get_node("PlayPage") as Control).visible and (stack.get_node("HomePage") as Control).visible,
		"only the top screen's page is shown")
	await key(KEY_UP)
	check(focused() == play_entry, "Up on the first row stays there: no wrap")
	await key(KEY_DOWN)
	check(focused() == name_edit and not name_edit.is_editing(), "Down onto a text field focuses it without editing it")
	await key(KEY_DOWN)
	await key(KEY_DOWN)
	check(focused() == quit_button, "Down at the last row stays there")
	await key(KEY_ESCAPE)
	check(stack.depth() == 1 and home_backs["count"] == 1, "Back on the root asks the screen, never pops it")

	WimiMenuNav.focus(play_entry)
	stack.push(play)
	await frames(2)
	check(stack.top() == play and focused() == join_entry and stack.path() == PackedStringArray(["home", "play"]),
		"pushing focuses the first row; the path is home, play")
	check(play.rows() == [join_entry, host_entry, left], "rows skip the hidden, the disabled and a label; a pair counts once")
	await key(KEY_DOWN)
	await key(KEY_DOWN)
	check(focused() == left, "Down enters a row group at its first control")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	check(focused() == right, "Right moves along it")
	await key(KEY_RIGHT)
	check(focused() == right, "and stops at its end")
	await key(KEY_UP)
	check(focused() == host_entry, "Up leaves it for the row above")
	hidden.visible = true
	await frames(2)
	WimiMenuNav.focus(host_entry)
	await key(KEY_DOWN)
	check(focused() == hidden, "a row shown later joins the column by itself")
	hidden.visible = false
	await frames(2)
	check(focused() == null or not focused().is_visible_in_tree(), "hiding the focused row loses the focus")
	await key(KEY_DOWN)
	check(focused() == join_entry, "and the next move brings it back to the screen's default")

	await pad(JOY_BUTTON_B)
	check(stack.top() == home and focused() == play_entry, "a pad's B pops and focuses the row that opened the screen")
	check(events.has("popped play") and events[-1] == "changed home", "popped and changed are said (%s)" % str(events))
	check(sounds.has(&"ui_back"), "a pop asks for the back sound")

	WimiMenuNav.focus(quit_button)
	stack.push(join, {"title": "Join a friend", "path_id": "join:friend"})
	await frames(2)
	check(focused() == join_button and join.display_title() == "Join a friend" and stack.path()[-1] == "join:friend",
		"a screen with a primary button focuses it; args give the title and path")
	WimiMenuNav.focus(address)
	await pad(JOY_BUTTON_START)
	check(focused() == join_button, "a pad's Start jumps to the primary button")
	var join_backs := {"count": 0}
	join.back_requested.connect(func() -> void: join_backs["count"] = int(join_backs["count"]) + 1)
	stack.locked = true
	await key(KEY_ESCAPE)
	check(stack.top() == join and join_backs["count"] == 1, "locked, Back stays and asks the screen")
	stack.locked = false
	join.can_back = func() -> bool: return false
	await press(&"ui_cancel")
	check(stack.top() == join and join_backs["count"] == 2, "can_back saying no does the same")
	join.can_back = Callable()
	var back_click := InputEventMouseButton.new()
	back_click.button_index = MOUSE_BUTTON_XBUTTON1
	back_click.pressed = true
	var back_release := back_click.duplicate() as InputEventMouseButton
	back_release.pressed = false
	await _send_pair(back_click, back_release)
	check(stack.top() == home and focused() == quit_button, "the mouse's back button pops too")

	stack.push(play)
	stack.push(join)
	stack.pop_to(home)
	await frames(2)
	check(stack.top() == home and focused() == quit_button, "pop_to goes back several screens to the row that opened the first")
	WimiMenuNav.focus(play_entry)
	stack.push(play)
	stack.replace(join)
	await frames(2)
	check(stack.path() == PackedStringArray(["home", "join"]) and focused() == join_button, "replace swaps the top screen")
	stack.pop()
	await frames(2)
	check(focused() == play_entry, "and Back from it leads where Back from the old one did")
	check(stack.crumb() == "" and not stack.pop(), "the root alone: no crumb, and pop() refuses")
	play.remember_focus = true
	stack.push(play)
	WimiMenuNav.focus(host_entry)
	stack.pop()
	stack.push(play)
	await frames(2)
	check(focused() == host_entry, "a screen that remembers its focus comes back to the row left on")
	stack.push(join)
	check_eq(stack.crumb(), "Play", "the crumb lists the screens between the root and the top")


func test_text_rows() -> void:
	var built := _menu()
	var stack: WimiMenuStack = built["stack"]
	var home := _screen(stack, "home", "", false)
	_row(home, Button.new(), "Entry", "ENTRY")
	var join := _screen(stack, "join", "Join", false)
	var address := _row(join, LineEdit.new(), "AddressEdit") as LineEdit
	var port := _row(join, LineEdit.new(), "PortEdit") as LineEdit
	_row(join, Button.new(), "JoinButton", "JOIN")
	WimiMenuNav.text_row(address)
	WimiMenuNav.text_row(port)
	var submitted: Array = []
	address.text_submitted.connect(func(text: String) -> void: submitted.append(text))
	stack.push(home)
	stack.push(join)
	await frames(2)
	WimiMenuNav.focus(address)
	check(focused() == address and not address.is_editing(), "WimiMenuNav.focus() on a text field does not start editing")
	await press(&"ui_accept")
	check(address.is_editing(), "Accept on a text field starts editing")
	await key(KEY_DOWN)
	check(not address.is_editing() and focused() == port, "Down while editing stops editing and moves on")
	await key(KEY_SPACE)
	check(port.is_editing(), "Space starts editing")
	await key(KEY_ESCAPE)
	check(not port.is_editing() and stack.top() == join, "Esc while editing stops editing; the screen stays")
	await key(KEY_ESCAPE)
	check(stack.top() == home, "Esc again, not editing, leaves the screen")
	stack.push(join)
	await frames(2)
	WimiMenuNav.focus(address)
	await key(KEY_ENTER)
	check(address.is_editing(), "Enter starts editing")
	address.insert_text_at_caret("localhost")
	await key(KEY_ENTER)
	check(not address.is_editing() and submitted == ["localhost"] and focused() == address,
		"Enter while editing submits and stays on the row")


func test_letters_a_menu_uses_can_be_typed() -> void:
	var typed: Array[InputEventKey] = []
	for code: Key in [KEY_X, KEY_BACKSPACE, KEY_W, KEY_S]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		typed.append(event)
	InputMap.action_add_event(&"ui_cancel", typed[0])
	InputMap.action_add_event(&"ui_cancel", typed[1])
	InputMap.action_add_event(&"ui_up", typed[2])
	InputMap.action_add_event(&"ui_down", typed[3])
	var stack: WimiMenuStack = _menu()["stack"]
	var join := _screen(stack, "join", "Join", false)
	var address := _row(join, LineEdit.new(), "AddressEdit") as LineEdit
	_row(join, Button.new(), "JoinButton", "JOIN")
	WimiMenuNav.text_row(address)
	stack.push(join)
	await frames(2)
	WimiMenuNav.focus(address)
	await press(&"ui_accept")
	for letter: String in ["w", "s", "x", "x"]:
		await _press_letter(letter)
	check_eq(address.text, "wsxx", "letters that are also menu keys are typed")
	await _press_letter("")
	check_eq(address.text, "wsx", "Backspace deletes one")
	check(address.is_editing() and focused() == address, "and the field is still being written in")
	address.select_all()
	await _press_letter("")
	check_eq(address.text, "", "or what is selected")
	await key(KEY_ESCAPE)
	check(not address.is_editing(), "Esc still ends it")
	InputMap.action_erase_event(&"ui_cancel", typed[0])
	InputMap.action_erase_event(&"ui_cancel", typed[1])
	InputMap.action_erase_event(&"ui_up", typed[2])
	InputMap.action_erase_event(&"ui_down", typed[3])


## The key of `letter` as a keyboard sends it; "" is Backspace.
func _press_letter(letter: String) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = OS.find_keycode_from_string(letter.to_upper()) if letter else KEY_BACKSPACE
		event.physical_keycode = event.keycode
		event.unicode = letter.unicode_at(0) if letter else 0
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await frames(1)


func test_held_directions_repeat() -> void:
	var built := _menu()
	var stack: WimiMenuStack = built["stack"]
	var list := _screen(stack, "list", "List", true)
	var rows: Array[Control] = []
	for i in 12:
		rows.append(_row(list, Button.new(), "Row%d" % i, "ROW %d" % i))
	var picker := OptionButton.new()
	for i in 8:
		picker.add_item("%d" % i)
	list.add_child(picker)
	WimiMenuNav.cycle_keys(picker)
	stack.push(list)
	await frames(2)
	var moves := {"count": 0}
	var count := func(_control: Control) -> void: moves["count"] = int(moves["count"]) + 1
	tree.root.gui_focus_changed.connect(count)
	WimiMenuNav.focus(rows[0])
	moves["count"] = 0
	var down := InputEventJoypadButton.new()
	down.device = PAD_DEVICE
	down.button_index = JOY_BUTTON_DPAD_DOWN
	down.pressed = true
	send(down)
	await tree.create_timer(0.2).timeout
	var early: int = moves["count"]
	await tree.create_timer(0.6).timeout
	var held: int = moves["count"]
	var up := down.duplicate() as InputEventJoypadButton
	up.pressed = false
	send(up)
	await frames(2)
	await tree.create_timer(0.3).timeout
	check_eq(early, 1, "a held d-pad moves once at first")
	check(held >= 4, "then repeats after %.1f s, every %.2f s (%d moves)" % [stack.repeat_delay, stack.repeat_interval, held])
	check_eq(moves["count"], held, "and stops when let go")
	WimiMenuNav.focus(picker)
	picker.select(0)
	var right := InputEventJoypadButton.new()
	right.device = PAD_DEVICE
	right.button_index = JOY_BUTTON_DPAD_RIGHT
	right.pressed = true
	send(right)
	await tree.create_timer(0.7).timeout
	var let_go := right.duplicate() as InputEventJoypadButton
	let_go.pressed = false
	send(let_go)
	await frames(2)
	check(picker.selected >= 3 and focused() == picker, "a held Right keeps stepping a cycle row (%d)" % picker.selected)
	tree.root.gui_focus_changed.disconnect(count)


func test_confirm() -> void:
	var built := _menu()
	var menu: Control = built["menu"]
	var stack: WimiMenuStack = built["stack"]
	var home := _screen(stack, "home", "", false)
	_row(home, Button.new(), "Entry", "ENTRY")
	var slots := _screen(stack, "slots", "Saves", false)
	var drive := _row(slots, Button.new(), "ContinueButton", "CONTINUE")
	var delete := _row(slots, Button.new(), "DeleteButton", "Delete save...")
	slots.primary = slots.get_path_to(drive)
	stack.push(home)
	stack.push(slots)
	await frames(2)
	var acted := {"count": 0}
	var kept := {"count": 0}
	WimiMenuNav.focus(delete)
	var overlay := WimiMenuConfirm.ask(menu, "Delete \"Slot 1\"?", "It is removed for good.", "Delete",
		func() -> void: acted["count"] = int(acted["count"]) + 1, "Keep it", true,
		func() -> void: kept["count"] = int(kept["count"]) + 1)
	await frames(2)
	check(focused() == overlay.safe_button and overlay.safe_button.text == "Keep it", "asking focuses the safe button")
	await key(KEY_RIGHT)
	check(focused() == overlay.act_button, "Right moves to the act button")
	await key(KEY_DOWN)
	check(focused() == overlay.act_button, "Down goes nowhere")
	await pad(JOY_BUTTON_START)
	check(focused() == overlay.act_button, "the launch button does nothing under it")
	await key(KEY_ESCAPE)
	check(kept["count"] == 1 and acted["count"] == 0 and stack.top() == slots and focused() == delete
		and not is_instance_valid(overlay), "Back is the safe choice: it closes, nothing happens, the focus goes back")
	overlay = WimiMenuConfirm.ask(menu, "Delete?", "", "Delete", func() -> void:
		acted["count"] = int(acted["count"]) + 1
		stack.pop())
	await frames(2)
	overlay.show_hints()
	await pad(JOY_BUTTON_DPAD_RIGHT)
	check_has((overlay.get_node("Center/Card").get_child(0).get_node("Hints") as Label).text, "A select", "its hints follow the pad")
	await pad(JOY_BUTTON_A)
	check(acted["count"] == 1 and stack.top() == home, "A on the act button acts, and the callback may pop")


func test_confirm_launch_passthrough() -> void:
	var menu := page()
	var host := LaunchHost.new()
	menu.add_child(host)
	await frames(2)
	var answers: Array[bool] = []
	var overlay := WimiMenuConfirm.ask(host, "Leave?", "", "Leave", Callable())
	overlay.decided.connect(func(acted: bool) -> void: answers.append(acted))
	await pad(JOY_BUTTON_START)
	check(overlay.block_launch and host.launches == 0 and focused() == overlay.safe_button,
		"launch is blocked by default: the host does not receive it")
	overlay.block_launch = false
	await pad(JOY_BUTTON_START)
	check(host.launches == 1 and overlay.is_visible_in_tree() and answers.is_empty(),
		"opted in, launch reaches the host without answering or dismissing the question")
	overlay.safe_button.grab_focus()
	await key(KEY_DELETE)
	await key(KEY_PAGEDOWN)
	check(focused() == overlay.safe_button and host.other_presses == 0 and answers.is_empty(),
		"clear and page remain blocked when launch passes through")
	await key(KEY_ESCAPE)
	check(answers == [false] and not is_instance_valid(overlay), "Back still answers safe")


func test_footer() -> void:
	var built := _menu()
	var menu: Control = built["menu"]
	var stack: WimiMenuStack = built["stack"]
	var footer: WimiMenuFooter = built["footer"]
	var home := _screen(stack, "home", "", false)
	var entry := _row(home, Button.new(), "Entry", "PLAY")
	var other := _row(home, Button.new(), "Other", "QUIT")
	entry.tooltip_text = "Start a match with friends."
	var settings := _screen(stack, "settings", "Settings", false)
	settings.hint_jobs = PackedStringArray(["select", "back", "page:category", "secondary"])
	_row(settings, Button.new(), "Bind", "W")
	WimiMenuNav.adopt_tooltips(menu)
	footer.follow(stack, menu)
	stack.push(home)
	await frames(2)
	check(entry.tooltip_text.is_empty() and WimiMenuNav.help_of(entry) == "Start a match with friends.", "adopt_tooltips moves a tooltip into the help")
	check_eq(footer.help_label.text, "Start a match with friends.", "the focused row's help is in the footer")
	WimiMenuNav.focus(other)
	await frames(2)
	check(footer.help_label.text.is_empty(), "a row without help clears it")
	await key(KEY_DOWN)
	check_eq(footer.hints_label.text, "Enter select · Esc back", "keyboard hints")
	await pad(JOY_BUTTON_X)
	check_eq(footer.hints_label.text, "A select · B back · Start: launch", "a pad's button: pad hints")
	await key(KEY_SHIFT)
	footer.set_status("Could not reach that address.")
	stack.push(settings)
	await frames(2)
	check(footer.status_label.text.is_empty(), "the status clears when the screen changes")
	check_eq(footer.hints_label.text, "Enter select · Esc back · PgUp / PgDn: category · Del: clear", "a screen's own hint jobs")
	stack.pop()
	footer.set_status("No controller found.", true)
	stack.push(settings)
	await frames(2)
	check_eq(footer.status_label.text, "No controller found.", "a held status survives the changes of its frame")
	stack.pop()
	await frames(2)
	check(footer.status_label.text.is_empty(), "and clears with the next one")
	check_eq(WimiMenuKeys.hint_text(WimiMenuKeys.Kind.MOUSE, PackedStringArray(["select", "back", "launch"])), "Enter select · Esc back",
		"the mouse gets the keyboard's hints, without a launch key")


## A screen that is a long text has the room of the footer's empty lines, and what the
## footer has to say still shows.
func test_a_compact_footer_gives_its_room_away() -> void:
	var built := _menu()
	var stack: WimiMenuStack = built["stack"]
	var footer: WimiMenuFooter = built["footer"]
	var home := _screen(stack, "home", "", false)
	_row(home, Button.new(), "Entry", "PLAY")
	var rules := _screen(stack, "rules", "Rules", false)
	rules.compact_footer = true
	_row(rules, Button.new(), "Back", "BACK")
	footer.follow(stack, built["menu"] as Node)
	stack.push(home)
	await frames(2)
	var usual := footer.get_combined_minimum_size().y
	stack.push(rules)
	await frames(2)
	var compact := footer.get_combined_minimum_size().y
	check(compact < usual * 0.5, "no room kept for lines with nothing in them (%d of %d)" % [compact, usual])
	check(footer.hints_label.is_visible_in_tree(), "the hints stay")
	footer.set_status("The host left.")
	await frames(2)
	check(footer.status_label.is_visible_in_tree() and footer.get_combined_minimum_size().y > compact, "a status makes its room")
	footer.clear_status()
	stack.pop()
	await frames(2)
	check_eq(footer.get_combined_minimum_size().y, usual, "back on the others, room for all of it")
	check(footer.status_label.visible and footer.help_label.visible, "whatever they say")

func test_menu_keys() -> void:
	var page_down := InputEventKey.new()
	page_down.keycode = KEY_PAGEDOWN
	page_down.pressed = true
	check_eq(WimiMenuKeys.page_step(page_down), 1, "PgDn is the next page")
	var lb := InputEventJoypadButton.new()
	lb.button_index = JOY_BUTTON_LEFT_SHOULDER
	lb.pressed = true
	check_eq(WimiMenuKeys.page_step(lb), -1, "LB is the previous page")
	var start := InputEventJoypadButton.new()
	start.button_index = JOY_BUTTON_START
	start.pressed = true
	check(WimiMenuKeys.is_launch(start), "Start launches")
	var x := InputEventJoypadButton.new()
	x.button_index = JOY_BUTTON_X
	x.pressed = true
	check(WimiMenuKeys.is_secondary(x), "X clears")
	var rest := InputEventJoypadMotion.new()
	rest.axis_value = 0.1
	check_eq(WimiMenuKeys.device_kind(rest), WimiMenuKeys.Kind.NONE, "a resting stick says nothing")
	var root := page()
	var edit := put(root, LineEdit.new(), Rect2(10, 10, 200, 40)) as LineEdit
	await frames(1)
	edit.grab_focus()
	edit.edit()
	var q := InputEventKey.new()
	q.keycode = KEY_Q
	q.pressed = true
	check_eq(WimiMenuKeys.page_step(q), 0, "Q types while a field is edited")
	edit.unedit()
	check_eq(WimiMenuKeys.page_step(q), -1, "and turns a page otherwise")


func test_stick_scroll() -> void:
	var root := page()
	var scroll := put(root, ScrollContainer.new(), Rect2(10, 10, 300, 200)) as ScrollContainer
	var content := VBoxContainer.new()
	scroll.add_child(content)
	for i in 40:
		var line := Label.new()
		line.text = "Player %d" % i
		content.add_child(line)
	var scroller := WimiStickScroll.new()
	scroller.scroll = scroll
	scroller.scope = root
	root.add_child(scroller)
	await frames(2)
	check(scroller.overflows(), "a long list overflows")
	await stick(JOY_AXIS_RIGHT_Y, 1.0)
	await tree.create_timer(0.3).timeout
	await stick(JOY_AXIS_RIGHT_Y, 0.0)
	var scrolled := scroll.scroll_vertical
	check(scrolled > 50, "the right stick scrolls it (%d)" % scrolled)
	await frames(3)
	check_eq(scroll.scroll_vertical, scrolled, "and stops back in its dead zone")


## A device reads_device leaves out (a wheel, whose axes rest anywhere) never
## scrolls; the pad still does. A node is_question names between the focus
## and the scope (a game's own confirm) stops it, as a WimiMenuConfirm does.
func test_stick_scroll_device_filter_and_questions() -> void:
	var root := page()
	var scroll := put(root, ScrollContainer.new(), Rect2(10, 10, 300, 200)) as ScrollContainer
	var content := VBoxContainer.new()
	scroll.add_child(content)
	for i in 40:
		var line := Label.new()
		line.text = "Player %d" % i
		content.add_child(line)
	var scroller := WimiStickScroll.new()
	scroller.scroll = scroll
	scroller.scope = root
	var wheel := PAD_DEVICE + 1
	scroller.reads_device = func(device: int) -> bool: return device != wheel
	scroller.is_question = func(node: Node) -> bool: return node.name == &"GameQuestion"
	root.add_child(scroller)
	await frames(2)
	var turned := InputEventJoypadMotion.new()
	turned.device = wheel
	turned.axis = JOY_AXIS_RIGHT_Y
	turned.axis_value = 1.0
	send(turned)
	await tree.create_timer(0.3).timeout
	check_eq(scroll.scroll_vertical, 0, "the wheel's axis left out never scrolls")
	check_eq(scroller.push, 0.0, "nor pushes")
	var rest := turned.duplicate() as InputEventJoypadMotion
	rest.axis_value = 0.0
	send(rest)
	await stick(JOY_AXIS_RIGHT_Y, 1.0)
	await tree.create_timer(0.2).timeout
	await stick(JOY_AXIS_RIGHT_Y, 0.0)
	check(scroll.scroll_vertical > 20, "the pad still scrolls (%d)" % scroll.scroll_vertical)
	# A question of the game's own over the list, the focus in it.
	var question := put(root, Panel.new(), Rect2(400, 10, 200, 100)) as Panel
	question.name = &"GameQuestion"
	var answer := put(question, Button.new(), Rect2(10, 10, 100, 40)) as Button
	answer.text = "Leave?"
	await frames(1)
	answer.grab_focus()
	scroll.scroll_vertical = 0
	await stick(JOY_AXIS_RIGHT_Y, 1.0)
	await tree.create_timer(0.2).timeout
	await stick(JOY_AXIS_RIGHT_Y, 0.0)
	check_eq(scroll.scroll_vertical, 0, "not under a question is_question names")
	question.name = &"JustAPanel"
	await stick(JOY_AXIS_RIGHT_Y, 1.0)
	await tree.create_timer(0.2).timeout
	await stick(JOY_AXIS_RIGHT_Y, 0.0)
	check(scroll.scroll_vertical > 20, "but under any other panel, it scrolls (%d)" % scroll.scroll_vertical)


func test_hold_button() -> void:
	var root := page()
	var button := put(root, WimiHoldButton.new(), Rect2(10, 10, 300, 50)) as WimiHoldButton
	button.text = "Hold to delete"
	button.hold_seconds = 0.3
	var confirmed := {"count": 0}
	button.confirmed.connect(func() -> void: confirmed["count"] = 1)
	await frames(1)
	button.grab_focus()
	send(_action_event(&"ui_accept", true))
	await tree.create_timer(0.1).timeout
	send(_action_event(&"ui_accept", false))
	await frames(2)
	check_eq(confirmed["count"], 0, "a short press does not confirm")
	check_eq(button.progress(), 0.0, "and letting go starts afresh")
	send(_action_event(&"ui_accept", true))
	check(await wait_until(func() -> bool: return confirmed["count"] == 1, 2.0), "holding it long enough confirms")
	send(_action_event(&"ui_accept", false))
	await frames(1)


func test_icons() -> void:
	var close := WimiIconFactory.icon("close", Color.WHITE, 32)
	check(close != null and close.get_width() == 32, "an icon is drawn at its size")
	check(WimiIconFactory.icon("close", Color.WHITE, 32) == close, "and shared once made")
	check(WimiIconFactory.icon("close", Color.RED, 32) != close, "another colour is another texture")
	var image := WimiIconFactory.icon("check", Color.WHITE, 64).get_image()
	var opaque := 0
	for y in range(0, 64, 4):
		for x in range(0, 64, 4):
			if image.get_pixel(x, y).a > 0.5:
				opaque += 1
	check(opaque > 0, "the drawing has pixels")
	WimiIconFactory.register("coin", '<circle cx="32" cy="32" r="20" fill="$ACCENT"/>')
	check(WimiIconFactory.has_icon("coin"), "a registered drawing is known")
	var coin := WimiIconFactory.icon("coin", Color.GOLD, 16).get_image()
	check_near(coin.get_pixel(8, 8), Color.GOLD, 0.05, "\"$ACCENT\" fills with the icon's colour")
	check(WimiIconFactory.icon("no-such-icon", Color.WHITE, 16) != null, "an unknown key draws a placeholder")
	var root := page()
	var cell := put(root, WimiIconButton.new(), Rect2(10, 10, 96, 96)) as WimiIconButton
	cell.configure("play", "Start", "A", "Ready")
	await frames(2)
	check(cell.icon_view.texture != null, "the cell shows its icon")
	check(cell.focus_mode == Control.FOCUS_ALL, "and takes the focus")
	cell.set_state("No energy", true)
	check_eq(cell.caption_label.text, "No energy", "a status replaces the caption")
	check(cell.is_unavailable() and cell.modulate.a < 1.0, "unavailable dims it")
	check_has(cell._get_tooltip(Vector2.ZERO), "Start [A]", "the tooltip names it and its key")


func test_number_keys_on_a_plain_spin_box() -> void:
	var root := page()
	var spin := put(root, SpinBox.new(), Rect2(100, 100, 160, 40)) as SpinBox
	spin.name = "Rate"
	spin.max_value = 5.0
	spin.step = 0.05
	spin.value = 0.35
	var next := put(root, Button.new(), Rect2(100, 180, 160, 40)) as Button
	next.name = "Next"
	WimiMenuNav.number_keys(spin)
	WimiMenuNav.number_keys(spin)
	root.add_child(WimiFocus.new())
	await frames(3)
	var field := spin.get_line_edit()
	check(focused() == spin, "the box takes the focus, not its text (%s)" % focused_name())
	await pad(JOY_BUTTON_DPAD_RIGHT)
	check_near(spin.value, 0.40, 0.0001, "right on the d-pad steps up, by the box's own step")
	check(focused() == spin, "and stays on the row")
	await stick(JOY_AXIS_LEFT_X, -1.0)
	await stick(JOY_AXIS_LEFT_X, -0.9)
	await stick(JOY_AXIS_LEFT_X, 0.0)
	check_near(spin.value, 0.35, 0.0001, "a push of the stick steps down once")
	await pad(JOY_BUTTON_A)
	check_near(spin.value, 0.40, 0.0001, "A steps up")
	check(not field.is_editing(), "and starts no typing a pad can't do")
	var down := InputEventJoypadButton.new()
	down.device = PAD_DEVICE
	down.button_index = JOY_BUTTON_DPAD_RIGHT
	down.pressed = true
	send(down)
	check(await wait_until(func() -> bool: return spin.value > 0.6, 3.0), "held on a pad it goes on stepping")
	var up := down.duplicate() as InputEventJoypadButton
	up.pressed = false
	send(up)
	await frames(2)
	var stopped := spin.value
	await frames(20)
	check_near(spin.value, stopped, 0.0001, "until it is let go")
	await key(KEY_1, "1".unicode_at(0))
	check(field.is_editing(), "a digit starts typing")
	await key(KEY_PERIOD, ".".unicode_at(0))
	await key(KEY_5, "5".unicode_at(0))
	await key(KEY_ENTER)
	await frames(1)
	check_near(spin.value, 1.5, 0.0001, "what was typed is the value, decimals too")
	check(focused() == spin and not field.is_editing(), "and Enter goes back to the row (%s)" % focused_name())
	await key(KEY_ENTER)
	check(field.is_editing(), "Enter types over the number")
	await key(KEY_ESCAPE)
	await frames(1)
	check(focused() == spin, "Esc goes back to the row")
	await pad(JOY_BUTTON_DPAD_DOWN)
	check_eq(focused_name(), "Next", "down goes on to the next control")
	spin.editable = false
	spin.grab_focus()
	await pad(JOY_BUTTON_DPAD_RIGHT)
	check_near(spin.value, 1.5, 0.0001, "a read-only box isn't stepped")
