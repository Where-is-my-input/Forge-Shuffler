extends WimiTestCase
## WimiHudPaint: a HUD painted every frame with the same look draws nothing
## again, and a change shows.

var _panel: PanelContainer
var _label: Label
var _style: StyleBoxFlat


func before_each() -> void:
	_panel = PanelContainer.new()
	_style = StyleBoxFlat.new()
	_panel.add_theme_stylebox_override(&"panel", _style)
	_label = Label.new()
	_label.text = "100"
	_panel.add_child(_label)
	add_node(_panel)
	_paint(false)
	await frames(3)


func _paint(low: bool) -> void:
	WimiHudPaint.color(_label, Color.RED if low else Color.WHITE)
	WimiHudPaint.font_size(_label, 30 if low else 20)
	WimiHudPaint.border(_style, Color.RED if low else Color.GRAY, 4 if low else 2)


func test_the_same_look_again_draws_nothing() -> void:
	var paint := func() -> void: _paint(false)
	tree.process_frame.connect(paint)
	var drew := await who_draws(_panel, 10)
	tree.process_frame.disconnect(paint)
	check_eq(drew, PackedStringArray(), "painted every frame, drawn never")


func test_setting_it_plainly_draws_every_time() -> void:
	# What the helper is for, and that the test hears it.
	var paint := func() -> void: _label.add_theme_font_size_override(&"font_size", 20)
	tree.process_frame.connect(paint)
	var drew := await who_draws(_panel, 10)
	tree.process_frame.disconnect(paint)
	check_gt(drew.size(), 0, "the same size again, and it draws")


func test_a_change_shows() -> void:
	_paint(true)
	check_eq(_label.get_theme_color(&"font_color"), Color.RED)
	check_eq(_label.get_theme_font_size(&"font_size"), 30)
	check_eq([_style.border_color, _style.border_width_left, _style.border_width_bottom], [Color.RED, 4, 4], "the border")
	_style.border_width_top = 1
	WimiHudPaint.border(_style, Color.RED, 4)
	check_eq(_style.border_width_top, 4, "every side counts")


func test_the_themes_own_look_is_still_made_an_override() -> void:
	var plain := Label.new()
	_panel.add_child(plain)
	WimiHudPaint.color(plain, plain.get_theme_color(&"font_color"))
	check(plain.has_theme_color_override(&"font_color"), "a theme change later doesn't take it")


func test_a_long_name_gives_way_to_the_line() -> void:
	var font := ThemeDB.fallback_font
	check_eq(WimiHudPaint.with_name("{who} is out!", "Ana", font, 20, 400.0), "Ana is out!", "a short one is left alone")
	var cut := WimiHudPaint.with_name("{who} is out! +500", "W".repeat(24), font, 20, 300.0)
	check(cut.ends_with("… is out! +500"), "cut, with the rest whole: %s" % cut)
	check(font.get_string_size(cut, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x <= 300.0, "and it fits")
