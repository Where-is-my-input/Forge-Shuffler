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
