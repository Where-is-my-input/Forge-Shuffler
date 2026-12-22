extends WimiTestCase
## WimiColorSwatches: a colour chosen with a pad, round and round, or with a click.

var _picked: Array[Color] = []


func _row() -> WimiColorSwatches:
	_picked.clear()
	var row := WimiColorSwatches.new()
	row.colors = [Color.RED, Color.GREEN, Color.BLUE] as Array[Color]
	row.color_picked.connect(func(color: Color) -> void: _picked.append(color))
	add_node(row)
	row.grab_focus()
	return row


func test_left_and_right_go_round() -> void:
	var row := _row()
	row.value = Color.RED
	await WimiTestInput.tap_pad(JOY_BUTTON_DPAD_LEFT)
	check_eq(row.value, Color.BLUE, "left of the first is the last")
	await WimiTestInput.tap_pad(JOY_BUTTON_DPAD_RIGHT)
	await WimiTestInput.tap_key(KEY_RIGHT)
	check_eq(row.value, Color.GREEN, "and on, by pad or key")
	await WimiTestInput.tap_key(KEY_ENTER)
	check_eq(_picked, [Color.BLUE, Color.RED, Color.GREEN, Color.BLUE] as Array[Color], "each told, the accept button's too")


func test_a_colour_of_the_players_own_is_none_of_them() -> void:
	var row := _row()
	row.value = Color.PINK
	check_eq([row.index(), _picked.size()], [-1, 0], "none in use, and nothing picked by setting it")
	await WimiTestInput.tap_key(KEY_RIGHT)
	check_eq(row.value, Color.RED, "right of it is the first")
	row.value = Color.PINK
	await WimiTestInput.tap_key(KEY_LEFT)
	check_eq(row.value, Color.BLUE, "left of it the last")


func test_a_click_picks_the_one_under_it() -> void:
	var row := _row()
	await settle()
	for i in 3:
		await WimiTestInput.click_on(row, row.place_of(i).get_center())
		check_eq(row.index(), i, "swatch %d" % i)


func test_it_is_as_wide_as_its_colours() -> void:
	var row := _row()
	check_ge(row.custom_minimum_size.x, row.place_of(2).end.x, "room for all three")
	var wide := row.custom_minimum_size.x
	row.colors = WimiColorSwatches.COLORS
	check_gt(row.custom_minimum_size.x, wide, "and for more")
	row.colors = [] as Array[Color]
	await WimiTestInput.tap_key(KEY_RIGHT)
	check_eq(_picked.size(), 0, "none at all: nothing to pick")
