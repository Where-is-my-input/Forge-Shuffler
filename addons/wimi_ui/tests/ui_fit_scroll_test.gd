extends WimiTestCase
## WimiFitScroll: a menu's column whole while its panel fits on the screen, scrolled when it
## doesn't.

var _column: VBoxContainer
var _panel: PanelContainer


func _scroll(rows: int, tall: float) -> WimiFitScroll:
	_panel = PanelContainer.new()
	var all := VBoxContainer.new()
	_panel.add_child(all)
	var title := Label.new()
	title.custom_minimum_size.y = 50.0
	all.add_child(title)
	_column = VBoxContainer.new()
	_column.name = "Options"
	all.add_child(_column)
	var close := Button.new()
	close.custom_minimum_size.y = 40.0
	all.add_child(close)
	for i in rows:
		var row := Button.new()
		row.custom_minimum_size.y = tall
		_column.add_child(row)
	var scroll := WimiFitScroll.around(_column, _panel)
	add_node(_panel)
	return scroll


func test_it_stands_where_the_column_was() -> void:
	var scroll := _scroll(2, 30.0)
	check_eq(scroll.get_index(), 1, "between the title and the button")
	check_eq([String(scroll.name), _column.get_parent()], ["Options", scroll], "by the column's name, with it inside")


func test_whole_while_there_is_room() -> void:
	var scroll := _scroll(3, 30.0)
	await settle()
	check_ge(scroll.size.y, _column.get_combined_minimum_size().y, "all of it shows")
	check_le(_panel.size.y, scroll.get_viewport_rect().size.y, "on the screen")


func test_scrolled_when_there_is_not_and_following_the_focus() -> void:
	var scroll := _scroll(40, 60.0)
	await settle()
	var screen := scroll.get_viewport_rect().size.y
	check_le(_panel.size.y, screen, "the panel still fits")
	check_gt(_panel.size.y, screen - 3.0 * scroll.margin, "and uses the room there is")
	var last := _column.get_child(-1) as Button
	last.grab_focus()
	await settle()
	check(scroll.get_global_rect().grow(1.0).encloses(last.get_global_rect()), "the row in focus is in sight")


func test_it_follows_its_contents() -> void:
	var scroll := _scroll(2, 30.0)
	await settle()
	var before := scroll.size.y
	for i in 3:
		var row := Button.new()
		row.custom_minimum_size.y = 30.0
		_column.add_child(row)
	await settle()
	check_gt(scroll.size.y, before + 80.0, "three rows more, that much taller")


func test_a_screen_with_no_room_leaves_the_least() -> void:
	var scroll := _scroll(10, 60.0)
	scroll.margin = 5000.0
	scroll.least = 90.0
	await settle()
	check_near(scroll.custom_minimum_size.y, 90.0, 0.5, "never less")
