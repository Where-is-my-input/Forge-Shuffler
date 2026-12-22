extends "res://addons/wimi_ui/tests/_ui_case.gd"
## WimiFocus: spatial wiring, page cycling with the shoulders, tab switching,
## list exits (ported from MountainBall scripts/game_ui.gd's wiring and the
## shoulder checks of its tests/menu_navigation.gd).


## Two columns of three buttons, and a wide button under them.
func _grid(with_focus: bool = true) -> Dictionary:
	var root := page()
	var buttons := {}
	for row in 3:
		for column in 2:
			var button := Button.new()
			button.name = "B%d%d" % [row, column]
			button.text = button.name
			put(root, button, Rect2(100 + column * 260, 100 + row * 70, 240, 50))
			buttons[button.name] = button
	var wide := Button.new()
	wide.name = "Wide"
	wide.text = "Wide"
	put(root, wide, Rect2(100, 340, 500, 60))
	buttons["Wide"] = wide
	var focus: WimiFocus = null
	if with_focus:
		focus = WimiFocus.new()
		root.add_child(focus)
	await frames(3)
	return {"root": root, "buttons": buttons, "focus": focus}


func _neighbor(control: Control, side: Side) -> String:
	var target := control.get_node_or_null(control.get_focus_neighbor(side))
	return String(target.name) if target != null else "<none>"


func test_spatial_neighbours() -> void:
	var grid := await _grid()
	var b: Dictionary = grid["buttons"]
	var top_left: Button = b["B00"]
	check_eq(_neighbor(top_left, SIDE_BOTTOM), "B10", "down goes to the button below")
	check_eq(_neighbor(top_left, SIDE_RIGHT), "B01", "right goes to the button beside")
	check_eq(_neighbor(top_left, SIDE_LEFT), "B00", "nothing to the left: the focus stays")
	check_eq(_neighbor(top_left, SIDE_TOP), "B00", "nothing above: the focus stays")
	check_eq(_neighbor(b["B21"], SIDE_BOTTOM), "Wide", "the last row leads down into the wide button")
	check_eq(_neighbor(b["Wide"], SIDE_TOP), "B20", "up from the wide button reaches the nearest above")
	check_eq(_neighbor(b["Wide"], SIDE_RIGHT), "Wide", "left/right never jump rows")


func test_focus_moves_with_keys_and_pad() -> void:
	var grid := await _grid()
	var b: Dictionary = grid["buttons"]
	check(focused() == b["B00"], "the page focuses its first control by itself (%s)" % focused_name())
	await press(&"ui_down")
	check_eq(focused_name(), "B10", "the arrow key moves down")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	check_eq(focused_name(), "B11", "the d-pad moves right")
	await stick(JOY_AXIS_LEFT_Y, 1.0)
	await stick(JOY_AXIS_LEFT_Y, 0.0)
	check_eq(focused_name(), "B21", "the stick moves down")
	await press(&"ui_down")
	check_eq(focused_name(), "Wide", "and into the wide button")
	await press(&"ui_down")
	check_eq(focused_name(), "Wide", "the bottom edge holds the focus")


func test_hidden_and_disabled_controls_are_skipped() -> void:
	var grid := await _grid()
	var b: Dictionary = grid["buttons"]
	var focus: WimiFocus = grid["focus"]
	(b["B10"] as Button).visible = false
	(b["B11"] as Button).disabled = true
	focus.wire()
	check(not focus.controls.has(b["B10"]), "a hidden control leaves the page")
	check(not focus.controls.has(b["B11"]), "a disabled control leaves the page")
	check_eq(_neighbor(b["B00"], SIDE_BOTTOM), "B20", "down skips the hidden row")
	(b["B10"] as Button).visible = true
	await frames(3)
	check(focus.controls.has(b["B10"]), "showing it again rewires by itself")
	check_eq(_neighbor(b["B00"], SIDE_BOTTOM), "B10", "and it is reachable again")
	var extra := Button.new()
	extra.name = "Extra"
	put(grid["root"], extra, Rect2(100, 430, 240, 50))
	await frames(3)
	check(focus.controls.has(extra), "a control added to the page is wired")
	check_eq(_neighbor(b["Wide"], SIDE_BOTTOM), "Extra", "and linked to its neighbours")


func test_shoulders_reach_every_control() -> void:
	var grid := await _grid()
	var focus: WimiFocus = grid["focus"]
	var expected: Array[Control] = focus.controls.duplicate()
	var visited: Array[Control] = []
	for i in expected.size():
		visited.append(focused())
		await pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(expected.all(func(control: Control) -> bool: return visited.has(control)), "RB reaches every enabled control")
	check(focused() == expected[0], "and wraps round to the first")
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	check(focused() == expected[expected.size() - 1], "LB walks back, wrapping to the last")


func test_page_actions_walk_like_shoulders() -> void:
	InputMap.add_action(&"wimi_test_next")
	var e_key := InputEventKey.new()
	e_key.keycode = KEY_E
	InputMap.action_add_event(&"wimi_test_next", e_key)
	var grid := await _grid()
	var focus: WimiFocus = grid["focus"]
	focus.next_action = &"wimi_test_next"
	var first := focused()
	await key(KEY_E)
	check(focused() != first and focused() == focus.controls[1], "the page action moves to the next control")
	InputMap.erase_action(&"wimi_test_next")


func test_shoulders_switch_tabs() -> void:
	var root := page()
	var tabs := TabContainer.new()
	tabs.name = "Tabs"
	put(root, tabs, Rect2(40, 40, 700, 400))
	for t in 3:
		var column := VBoxContainer.new()
		column.name = "Tab%d" % t
		tabs.add_child(column)
		for i in 2:
			var button := Button.new()
			button.name = "T%dB%d" % [t, i]
			button.text = button.name
			column.add_child(button)
	var focus := WimiFocus.new()
	focus.tabs = tabs
	root.add_child(focus)
	var switched: Array = []
	focus.tab_switched.connect(func(index: int) -> void: switched.append(index))
	await frames(3)
	check_eq(focused_name(), "T0B0", "the first tab's first control has the focus")
	check(not focus.controls.has(tabs.get_child(1).get_child(0)), "a hidden tab's controls are not on the page")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	check_eq(tabs.current_tab, 1, "RB switches to the next tab")
	check_eq(focused_name(), "T1B0", "focusing its first control")
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	check_eq(tabs.current_tab, 2, "LB from the first tab wraps to the last")
	check_eq(focused_name(), "T2B0", "focusing its first control")
	check_eq(switched, [1, 0, 2], "tab_switched names each tab")


func test_focus_is_not_stolen_from_outside_the_page() -> void:
	var outside := Button.new()
	outside.name = "Outside"
	var holder := page()
	put(holder, outside, Rect2(900, 600, 100, 40))
	await frames(1)
	outside.grab_focus()
	var grid := await _grid()
	check_eq(focused_name(), "Outside", "a control outside the page keeps the focus")
	var focus: WimiFocus = grid["focus"]
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	check_eq(focused_name(), "Outside", "the shoulders do nothing while the focus is elsewhere")
	outside.release_focus()
	await press(&"ui_down")
	check(focus.controls.has(focused()), "with nothing focused, a direction focuses the page")


func test_item_list_exits_at_its_ends() -> void:
	var root := page()
	var above := put(root, Button.new(), Rect2(100, 40, 300, 40))
	above.name = "Above"
	var list := put(root, ItemList.new(), Rect2(100, 100, 300, 200)) as ItemList
	list.name = "List"
	for item: String in ["one", "two", "three"]:
		list.add_item(item)
	var below := put(root, Button.new(), Rect2(100, 320, 300, 40))
	below.name = "Below"
	var focus := WimiFocus.new()
	focus.preferred = list
	root.add_child(focus)
	await frames(3)
	check_eq(focused_name(), "List", "the preferred control is focused first")
	list.select(1)
	await press(&"ui_down")
	check_eq(focused_name(), "List", "down inside the list stays in it")
	list.select(2)
	await press(&"ui_down")
	check_eq(focused_name(), "Below", "down from the last item leaves the list")
	list.grab_focus()
	list.select(0)
	await press(&"ui_up")
	check_eq(focused_name(), "Above", "up from the first item leaves the list")


func test_static_helpers() -> void:
	var grid := await _grid(false)
	var root: Control = grid["root"]
	var list := WimiFocus.collect(root)
	check_eq(list.size(), 7, "collect finds the seven buttons")
	WimiFocus.wire_controls(list, false)
	check(list[6].get_node(list[6].focus_next) == list[6], "without wrapping the last control's next is itself")
	var plain := InputEventJoypadButton.new()
	plain.button_index = JOY_BUTTON_RIGHT_SHOULDER
	plain.pressed = true
	check_eq(WimiFocus.page_step(plain), 1, "RB is the next page")
	check_eq(WimiFocus.page_step(plain, false), 0, "unless shoulders are off")
	var added := WimiFocus.ensure_pad_actions()
	check(added.is_empty(), "ensure_pad_actions adds nothing twice")
	var pad_events := 0
	for event in InputMap.action_get_events(&"ui_accept"):
		if event is InputEventJoypadButton:
			pad_events += 1
	check_eq(pad_events, 1, "ui_accept has exactly one joypad button")


func test_game_can_own_the_input_order() -> void:
	var grid := await _grid()
	var b: Dictionary = grid["buttons"]
	var focus: WimiFocus = grid["focus"]
	focus.handles_input = false
	(b["B00"] as Button).grab_focus()
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	check_eq(focused_name(), "B00", "with handles_input off the node reads no input")
	var shoulder := InputEventJoypadButton.new()
	shoulder.device = PAD_DEVICE
	shoulder.button_index = JOY_BUTTON_RIGHT_SHOULDER
	shoulder.pressed = true
	check(focus.handle_input(shoulder), "handle_input takes a shoulder")
	check_eq(focused_name(), "B01", "and steps the page like the node would")
	shoulder.pressed = false
	check(not focus.handle_input(shoulder), "a release is never taken")
	var other := InputEventJoypadButton.new()
	other.button_index = JOY_BUTTON_X
	other.pressed = true
	check(not focus.handle_input(other), "nor a button the node has no use for")
	focus.handles_input = true
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	check_eq(focused_name(), "B10", "turned back on, it reads input again")


## A game also played by touch: the focus is there but not drawn until the
## player navigates.
func test_focus_hidden_until_the_player_navigates() -> void:
	var grid := await _grid(false)
	var b: Dictionary = grid["buttons"]
	var first := b["B00"] as Button
	var presses := {"count": 0}
	first.pressed.connect(func() -> void: presses["count"] = int(presses["count"]) + 1)
	var navigates := {"now": false}
	var focus := WimiFocus.new()
	focus.shows_focus = func() -> bool: return navigates["now"]
	(grid["root"] as Control).add_child(focus)
	await frames(3)
	check(first.has_focus() and not first.has_focus(true), "the page opens with its first control focused, not drawn so")
	await pad(JOY_BUTTON_A)
	check(first.has_focus(true), "the first Accept shows where the focus is")
	check_eq(presses["count"], 0, "and presses nothing unseen")
	await pad(JOY_BUTTON_A)
	check_eq(presses["count"], 1, "the next one presses")
	first.grab_focus(true)
	await press(&"ui_down")
	check(first.has_focus(true), "a direction shows the focus where it is, too")
	await press(&"ui_down")
	check_eq(focused_name(), "B10", "and the next one moves it")
	first.release_focus()
	tree.root.gui_release_focus()
	await stick(JOY_AXIS_LEFT_Y, 1.0)
	await stick(JOY_AXIS_LEFT_Y, 0.0)
	check(focused() != null and focused().has_focus(true), "a direction with nothing focused shows the focus")
	navigates["now"] = true
	tree.root.gui_release_focus()
	focus.wire()
	check(focused() != null and focused().has_focus(true), "while the player navigates the focus is drawn at once")


func test_a_stick_push_steps_once() -> void:
	var row := put(page(), Button.new(), Rect2(100, 100, 200, 50)) as Button
	var steps: Array[int] = []
	row.gui_input.connect(func(event: InputEvent) -> void:
		var step := WimiFocus.horizontal_step(event)
		if step != 0:
			steps.append(step))
	row.grab_focus()
	for value: float in [0.3, 0.6, 0.8, 1.0]:
		var motion := InputEventJoypadMotion.new()
		motion.device = PAD_DEVICE
		motion.axis = JOY_AXIS_LEFT_X
		motion.axis_value = value
		send(motion)
	await stick(JOY_AXIS_LEFT_X, 0.9)
	await stick(JOY_AXIS_LEFT_X, 0.0)
	check_eq(steps, [1], "one push is one step, however many events a frame brings")


## A bar over a TabContainer of two tabs, with a button above it and one below.
func test_tab_bar_in_page() -> void:
	var root := page()
	var above := put(root, Button.new(), Rect2(40, 20, 200, 40)) as Button
	above.name = "Above"
	var tabs := TabContainer.new()
	put(root, tabs, Rect2(40, 80, 700, 300))
	for t in 2:
		var column := VBoxContainer.new()
		column.name = "Tab%d" % t
		tabs.add_child(column)
		for i in 2:
			var button := Button.new()
			button.name = "T%dB%d" % [t, i]
			button.text = button.name
			column.add_child(button)
	var below := put(root, Button.new(), Rect2(40, 400, 200, 40)) as Button
	below.name = "Below"
	var focus := WimiFocus.new()
	focus.tabs = tabs
	root.add_child(focus)
	await frames(3)
	var bar := tabs.get_tab_bar()
	check(not focus.controls.has(bar), "the bar is left out unless asked for")
	focus.tab_bar_in_page = true
	focus.wire()
	check_eq(focus.controls.find(bar), 1, "asked for, it comes between the control above it and the tab's first")
	above.grab_focus()
	await pad(JOY_BUTTON_DPAD_DOWN)
	check(focused() == bar, "down from above reaches the bar (%s)" % focused_name())
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await frames(2)
	check_eq(tabs.current_tab, 1, "right on it switches the tab")
	check(focused() == bar, "and stays on the bar (%s)" % focused_name())
	await pad(JOY_BUTTON_DPAD_RIGHT)
	check(focused() == bar and tabs.current_tab == 1, "so does right on the last tab")
	await pad(JOY_BUTTON_DPAD_DOWN)
	check_eq(focused_name(), "T1B0", "down enters the tab shown")
	await pad(JOY_BUTTON_DPAD_UP)
	check(focused() == bar, "up leaves it for the bar")
	var row := HBoxContainer.new()
	var first := tabs.get_child(1).get_child(0) as Button
	first.add_sibling(row)
	row.get_parent().move_child(row, 0)
	for side: String in ["West", "East"]:
		var button := Button.new()
		button.name = side
		button.text = side
		row.add_child(button)
	await frames(4)
	check_eq(_neighbor(row.get_child(0), SIDE_RIGHT), "East", "in a row right under the bar, right goes along the row")
	check_ne(_neighbor(row.get_child(1), SIDE_RIGHT), String(bar.name), "and never up onto the bar")
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	check_eq(focused_name(), "T0B0", "LB focuses the tab's first control, not the first of the page")
	await frames(2)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_DPAD_DOWN)
	check_eq(focused_name(), "Below", "and the tab leads on down out of it")


## Ten rows in a list that shows three, a button above and below.
func test_scrolled_list_is_walked_row_by_row() -> void:
	var root := page()
	var above := put(root, Button.new(), Rect2(40, 20, 200, 40)) as Button
	above.name = "Above"
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	put(root, scroll, Rect2(40, 80, 300, 150))
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	for i in 10:
		var row := Button.new()
		row.name = "Row%d" % i
		row.custom_minimum_size = Vector2(0, 46)
		column.add_child(row)
	var below := put(root, Button.new(), Rect2(40, 250, 200, 40)) as Button
	below.name = "Below"
	root.add_child(WimiFocus.new())
	await frames(4)
	above.grab_focus()
	var walked: Array[String] = []
	for i in 11:
		await pad(JOY_BUTTON_DPAD_DOWN)
		walked.append(focused_name())
	check_eq(walked, ["Row0", "Row1", "Row2", "Row3", "Row4", "Row5", "Row6", "Row7", "Row8", "Row9", "Below"],
		"down goes through every row, those out of sight too, before it leaves the list")
	check_gt(scroll.scroll_vertical, 0, "the list scrolled along (follow_focus)")
	await pad(JOY_BUTTON_DPAD_UP)
	check_eq(focused_name(), "Row9", "up from below enters it at its last row")
	for i in 10:
		await pad(JOY_BUTTON_DPAD_UP)
	check_eq(focused_name(), "Above", "and up walks back out at the top")
	scroll.scroll_vertical = 300
	(root.get_child(-1) as WimiFocus).wire()
	check_eq(_neighbor(above, SIDE_BOTTOM), "Row0", "scrolled down, it is still entered at its first row from above")
	check_eq(_neighbor(below, SIDE_TOP), "Row9", "and at its last from below")


## A list whose rows are replaced (the old ones queue_free'd as the new come in), as
## a refreshed list of lobbies does: the page is still moving when it is wired.
func test_rows_replaced_in_one_go_are_wired_where_they_end_up() -> void:
	var root := page()
	var column := put(root, VBoxContainer.new(), Rect2(40, 20, 300, 600)) as VBoxContainer
	var list := VBoxContainer.new()
	column.add_child(list)
	var after := Button.new()
	after.name = "After"
	after.text = "After"
	column.add_child(after)
	root.add_child(WimiFocus.new())
	for count: int in [3, 6]:
		for old in list.get_children():
			old.queue_free()
		for i in count:
			var row := Button.new()
			row.text = "Row"
			row.set_meta("row", i)
			list.add_child(row)
		await frames(6)
		check_eq(list.get_child_count(), count, "%d rows" % count)
		for i in count:
			var below := list.get_child(i).get_node((list.get_child(i) as Control).get_focus_neighbor(SIDE_BOTTOM))
			check_eq(below, list.get_child(i + 1) if i < count - 1 else after, "row %d of %d leads down to the next" % [i, count])


## A menu shut the moment it opened (a question answered at once, a screen that changes),
## by something that waited for the same frame its wiring waits for: nothing of it is left
## to run in that frame, and nothing is said in the log.
func test_a_page_freed_right_after_it_opens_leaves_no_error() -> void:
	var errors := WimiErrorLog.new()
	errors.include_engine_errors = true
	OS.add_logger(errors)
	for after_frames: int in [1, 2, 3]: # before it is wired, and while it looks whether the page still moves
		var root := page()
		put(root, Button.new(), Rect2(40, 20, 200, 40))
		_free_after(root, after_frames)
		root.add_child(WimiFocus.new())
		await frames(6)
		check(not is_instance_valid(root), "gone")
		check_eq(errors.take(), PackedStringArray(), "freed %d frames after it opened" % after_frames)
	# The two others that wait a frame: an overlay that closes, a window that is back.
	for told: Callable in [
			func(focus: WimiFocus) -> void: focus.overlay_toggled(false),
			func(focus: WimiFocus) -> void: focus.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)]:
		var grid := await _grid()
		var focus := grid["focus"] as WimiFocus
		await frames(5)
		_free_after(grid["root"] as Node, 1)
		told.call(focus)
		await frames(5)
		check_eq(errors.take(), PackedStringArray(), "freed as it waited to put the focus back")
	OS.remove_logger(errors)


func _free_after(root: Node, count: int) -> void:
	for i in count:
		await tree.process_frame
	root.free()


## Taken out of the tree before it was wired, a page is wired once it is back.
func test_a_page_out_of_the_tree_for_a_while_is_wired_when_it_is_back() -> void:
	var root := page()
	var first := put(root, Button.new(), Rect2(40, 20, 200, 40)) as Button
	var focus := WimiFocus.new()
	root.add_child(focus)
	var home := root.get_parent()
	home.remove_child(root)
	await frames(3)
	check(focus.controls.is_empty(), "nothing is wired out of the tree")
	home.add_child(root)
	focus.wire_later()
	await frames(4)
	check_eq(focus.controls, [first] as Array[Control], "and it is once it is back")
