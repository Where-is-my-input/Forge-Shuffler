extends "res://addons/wimi_ui/tests/_ui_case.gd"
## The 1.7 theme options: leaning buttons and tabs (WimiShapeBox), chamfered
## corners, focus in corner brackets (WimiBracketFrame), the striped primary,
## SecondaryButton, TabButton, WarningPanel, the StatusBar and WimiStatusBar,
## bundled body and title fonts, and the new line icons; and the 1.14 ones (a
## shadow, outlined labels, button states, corners and room per kind, an even
## focus outline), with a default palette building what it always did.

const NEW_ICONS := ["crosshair", "shield", "crate", "gear", "hanger", "power", "warning", "film"]
const ThemeText := preload("res://addons/wimi_ui/tests/_theme_text.gd")
## The default palette's theme, item by item. After changing the default look on purpose,
## write it again and read its diff:
##   THEME_TEXT_OUT=res://addons/wimi_ui/tests/_default_theme.txt bash addons/wimi_test/run_tests.sh --test=ui_theme::theme_it_always
const DEFAULT_THEME := "res://addons/wimi_ui/tests/_default_theme.txt"


## A palette with every 1.7 shape option on.
func _slanted() -> WimiUiPalette:
	var p := WimiUiPalette.new()
	p.accent = Color("ff2e9b")
	p.accent_text = Color("0a0614")
	p.warn = Color("ffb02e")
	p.skew = 0.3
	p.max_slant = 12.0
	p.chamfer = 8
	p.chamfer_corners = WimiThemeBuilder.CORNER_TOP_LEFT | WimiThemeBuilder.CORNER_BOTTOM_RIGHT
	p.row_border_width = 1
	p.hatch = true
	p.filled_tabs = true
	p.focus = Color("00e5ff")
	p.focus_brackets = true
	p.status_from = Color("1de9b6")
	p.status_to = Color("00e5ff")
	return p


func test_default_palette_keeps_the_old_look() -> void:
	var theme := WimiThemeBuilder.build()
	var normal := theme.get_stylebox(&"normal", &"Button")
	check(normal is StyleBoxFlat, "an upright palette keeps flat button boxes")
	check_eq((normal as StyleBoxFlat).corner_radius_top_right, 8, "with round corners")
	check_eq((normal as StyleBoxFlat).border_width_left, 0, "and no edge")
	var focus := theme.get_stylebox(&"focus", &"Button")
	check(focus is StyleBoxFlat and (focus as StyleBoxFlat).border_color == WimiUiPalette.new().accent, "focus is the accent ring")
	check_eq(theme.get_color(&"font_selected_color", &"TabBar"), WimiUiPalette.new().accent, "a selected tab keeps accent text")
	check(theme.get_font(&"font", &"PrimaryButton") != null, "the primary button is bold")
	check(not theme.has_font(&"font", &"OptionButton"), "rows take no font of their own without a title font")


func test_shape_options() -> void:
	var p := _slanted()
	var theme := WimiThemeBuilder.build(p)
	var button := theme.get_stylebox(&"normal", &"Button") as WimiShapeBox
	check(button != null, "buttons lean (a WimiShapeBox)")
	check_near(button.skew, 0.3, 0.0001, "by the palette's skew")
	check_eq(button.max_slant, 12.0, "capped by max_slant")
	check_eq(button.base.corner_detail, 1, "with straight chamfers")
	check_eq([button.base.corner_radius_top_left, button.base.corner_radius_top_right, button.base.corner_radius_bottom_right, button.base.corner_radius_bottom_left], [8, 0, 8, 0], "cut at the chosen corners only")
	check_eq(button.base.border_width_left, 1, "with the row edge")
	check_eq(button.get_margin(SIDE_LEFT), p.padding.x, "and the row's content margins")
	var row := theme.get_stylebox(&"normal", &"OptionButton")
	check(row is StyleBoxFlat and (row as StyleBoxFlat).corner_detail == 1, "settings rows stay upright, chamfered")
	check(theme.get_stylebox(&"row", WimiThemeBuilder.ROW_TYPE) is StyleBoxFlat, "the number row's box is the upright row")
	var hover := theme.get_stylebox(&"hover", &"Button") as WimiShapeBox
	check(hover != null and hover.base.border_color == p.accent, "a hovered button's edge is the accent")
	var focus := theme.get_stylebox(&"focus", &"Button") as WimiBracketFrame
	check(focus != null and focus.color == p.focus, "focus is corner brackets in the focus colour")
	check(theme.get_stylebox(&"focus", &"LineEdit") is WimiBracketFrame and theme.get_stylebox(&"focus", &"PrimaryButton") is WimiBracketFrame, "on fields and the primary button too")
	check_eq(theme.get_color(&"arrow_focus_color", WimiThemeBuilder.ROW_TYPE), p.focus, "a focused row's arrows take the focus colour")
	var primary := theme.get_stylebox(&"normal", &"PrimaryButton") as WimiShapeBox
	check(primary != null and primary.hatch_color.a > 0.0, "the primary button is striped")
	check(primary.base.bg_color == p.accent and primary.get_margin(SIDE_RIGHT) > primary.get_margin(SIDE_LEFT), "filled with the accent, its caption clear of the stripes")
	var secondary := theme.get_stylebox(&"normal", &"SecondaryButton") as WimiShapeBox
	check_eq(theme.get_type_variation_base(&"SecondaryButton"), &"Button", "SecondaryButton is a Button variation")
	check(secondary != null and secondary.base.border_color == p.accent and secondary.base.border_width_top >= 1, "outlined in the accent")
	var tab_on := theme.get_stylebox(&"pressed", &"TabButton") as WimiShapeBox
	check(tab_on != null and tab_on.base.bg_color == p.accent, "a pressed TabButton is filled with the accent")
	check_eq(theme.get_color(&"font_pressed_color", &"TabButton"), p.accent_text, "its caption in accent_text")
	var selected := theme.get_stylebox(&"tab_selected", &"TabBar") as WimiShapeBox
	check(selected != null and selected.base.bg_color == p.accent, "filled_tabs fills the selected tab")
	check_eq(theme.get_color(&"font_selected_color", &"TabBar"), p.accent_text, "and its text takes accent_text")
	var warning := theme.get_stylebox(&"panel", &"WarningPanel") as StyleBoxFlat
	check(warning != null and warning.border_color == p.warn and warning.corner_detail == 1, "WarningPanel: a warn edge, chamfered")
	var panel := theme.get_stylebox(&"panel", &"PanelContainer") as StyleBoxFlat
	check(panel.corner_detail == 1 and panel.corner_radius_top_left > 0 and panel.corner_radius_top_right == 0, "panels are chamfered")
	check_eq(theme.get_type_variation_base(WimiThemeBuilder.STATUS_TYPE), &"ProgressBar", "StatusBar is a ProgressBar variation")
	var fill := theme.get_stylebox(&"fill", WimiThemeBuilder.STATUS_TYPE) as WimiShapeBox
	check(fill != null and fill.fill_from == p.status_from and fill.fill_to == p.status_to, "the status fill runs status_from to status_to")
	check_eq(theme.get_color(&"pip_color", WimiThemeBuilder.STATUS_TYPE), p.status_to, "its pips are the fill's end colour")


func test_shape_box_geometry() -> void:
	var flat := WimiThemeBuilder.box(Color.MAGENTA, 0, Color.WHITE, 1, Vector2(12, 4))
	var style := WimiShapeBox.wrap(flat, 0.35, 14.0)
	check_eq(style.get_margin(SIDE_LEFT), 12.0, "wrap() keeps the flat box's margins")
	check_near(style.slant(20.0), 7.0, 0.001, "a short box leans skew x height")
	check_near(style.slant(100.0), 14.0, 0.001, "a tall one at most max_slant")
	var points := style.outline(Rect2(0, 0, 100, 20))
	check_eq(points, PackedVector2Array([Vector2(7, 0), Vector2(100, 0), Vector2(93, 20), Vector2(0, 20)]), "the shape stays inside its rect, touching two corners")
	check_eq(style._get_draw_rect(Rect2(0, 0, 100, 20)), Rect2(0, 0, 100, 20), "and draws nowhere else")
	style.hatch_color = Color.WHITE
	style.fill_from = Color.RED
	style.fill_to = Color.BLUE
	var canvas := RenderingServer.canvas_item_create()
	for rect: Rect2 in [Rect2(0, 0, 200, 40), Rect2(0, 0, 4, 40), Rect2(0, 0, 0, 0), Rect2(0, 0, 300, 240)]:
		style.draw(canvas, rect)
	RenderingServer.free_rid(canvas)
	check(true, "it draws thin, empty and tall boxes without an error")
	var upright := WimiShapeBox.wrap(flat)
	check_eq(upright.slant(50.0), 0.0, "no skew: upright")


func test_bracket_frame() -> void:
	var frame := WimiBracketFrame.make(Color.CYAN, 3.0, 12.0, 4.0)
	var rect := Rect2(10, 10, 100, 40)
	check_eq(frame._get_draw_rect(rect), rect.grow(4.0), "the frame sits outside the control")
	var pieces := frame.bracket_rects(rect)
	check_eq(pieces.size(), 8, "two arms per corner")
	var outer := rect.grow(4.0)
	var corners := 0
	for piece in pieces:
		check(outer.encloses(piece), "every arm is inside the frame's rect")
		for corner: Vector2 in [outer.position, Vector2(outer.end.x, outer.position.y), outer.end, Vector2(outer.position.x, outer.end.y)]:
			if piece.grow(0.01).has_point(corner): corners += 1
	check_eq(corners, 8, "and each touches its corner")
	check_eq(pieces[0].size, Vector2(12, 3), "arms are arm long and width thick")
	var small := frame.bracket_rects(Rect2(0, 0, 10, 10))
	check(small[0].size.x <= 18.0 * 0.4 + 0.01, "a small control gets shorter arms")
	var canvas := RenderingServer.canvas_item_create()
	frame.fill = Color(0, 1, 1, 0.1)
	frame.edge = Color(0, 1, 1, 0.3)
	frame.draw(canvas, rect)
	RenderingServer.free_rid(canvas)


func test_status_bar() -> void:
	var root := page()
	root.theme = WimiThemeBuilder.build(_slanted())
	var bar := WimiUiFactory.status_bar(50, 100, 3, 1)
	put(root, bar, Rect2(20, 20, 300, 24))
	await frames(1)
	check_eq(bar.theme_type_variation, WimiStatusBar.TYPE, "the bar draws from StatusBar")
	var pip := float(bar.get_theme_constant(&"pip_size"))
	var gap := float(bar.get_theme_constant(&"pip_gap"))
	check(pip > 0.0 and gap > 0.0, "with pip sizes")
	check_near(bar.track_rect().size.x, 300.0 - 3 * (pip + gap), 0.01, "the pips take the right end")
	var fill := bar.get_theme_stylebox(&"fill") as WimiShapeBox
	var lean := fill.slant(24.0)
	check_near(bar.fill_rect().size.x, lean + (bar.track_rect().size.x - lean) * 0.5, 0.01, "half full fills half the track's travel")
	bar.value = 0
	check_eq(bar.ratio(), 0.0, "an empty bar has no fill")
	bar.value = 100
	check_near(bar.fill_rect().size.x, bar.track_rect().size.x, 0.01, "a full bar fills the track")
	var last := bar.pip_center(2)
	check(last.x + pip * 0.5 <= 300.0 + 0.01 and last.x > bar.track_rect().end.x, "the last pip is inside the bar, after the track")
	check(bar.get_combined_minimum_size().x >= 3 * (pip + gap), "the minimum size holds the pips")
	bar.pips = 0
	check_eq(bar.track_rect().size.x, 300.0, "no pips: the track takes it all")
	await frames(1)


func test_bundled_fonts() -> void:
	var p := WimiUiPalette.new()
	var body: Font = ThemeDB.fallback_font
	var title := FontVariation.new()
	title.base_font = ThemeDB.fallback_font
	p.font = body
	p.title_font = title
	var theme := WimiThemeBuilder.build(p)
	check(theme.default_font == body, "a bundled body font is used as it is")
	var button_font := theme.get_font(&"font", &"Button") as FontVariation
	check(button_font != null and button_font.base_font == title, "buttons take the title font")
	check(button_font.fallbacks.size() == 1 and button_font.fallbacks[0] == body, "which falls back to the body font")
	check(button_font.variation_embolden > 0.0 or not button_font.variation_opentype.is_empty(), "the title face is set to title_weight")
	check(theme.get_font(&"font", &"TitleLabel") is FontVariation and theme.get_font(&"font", &"TabBar") is FontVariation, "titles and tabs take it too")
	check(theme.get_font(&"font", &"OptionButton") == body, "settings rows keep the body font")
	var weighted := WimiThemeBuilder.weighted(body, 400)
	check_eq(weighted.variation_embolden, 0.0, "a regular weight is left as it is")
	p.cjk_fallbacks = true
	var with_cjk := WimiThemeBuilder.default_font(p)
	check(with_cjk != body and with_cjk.fallbacks.size() == 5, "asking for CJK fallbacks wraps the bundled font with them")


func test_new_icons() -> void:
	for key: String in NEW_ICONS:
		check(WimiIconFactory.has_icon(key), "the %s icon is built in" % key)
		var texture := WimiIconFactory.icon(key, Color.WHITE, 32)
		check(texture != null and texture.get_size() == Vector2(32, 32), "%s draws at the size asked" % key)
		var image := texture.get_image()
		var inked := 0
		for y in 32:
			for x in 32:
				if image.get_pixel(x, y).a > 0.5: inked += 1
		check(inked > 20, "%s has visible strokes (%d px)" % [key, inked])


func test_warning_factory() -> void:
	var root := page()
	var p := _slanted()
	root.theme = WimiThemeBuilder.build(p)
	var warning := WimiUiFactory.warning("Incoming", 20)
	put(root, warning, Rect2(20, 20, 300, 40))
	await frames(1)
	check_eq(warning.theme_type_variation, &"WarningPanel", "a WarningPanel")
	var icon := warning.get_node("Row/Icon") as TextureRect
	var words := warning.get_node("Row/Text") as Label
	check(icon.texture != null and icon.texture.get_size() == Vector2(20, 20), "with a warning triangle")
	check(words.text == "Incoming" and words.theme_type_variation == &"WarningLabel", "and its words in the warning colour")
	check_eq(words.get_theme_color(&"font_color"), p.warn, "the theme's warn colour")


func test_number_row_stays_upright() -> void:
	var root := page()
	root.theme = WimiThemeBuilder.build(_slanted())
	var number := WimiUiFactory.number("Players", 1, 8, 2)
	put(root, number, Rect2(20, 20, 300, 44))
	await frames(1)
	var box := number.get_line_edit().get_theme_stylebox(&"normal")
	check(box is StyleBoxFlat and not (box is WimiShapeBox), "a number row uses the upright row box, not the leaning button")


## The options are off by default: whatever they are, a palette that sets none of them
## builds the theme it built before (written with 1.13.0), so no other game changes.
func test_a_default_palette_builds_the_theme_it_always_did() -> void:
	var now := ThemeText.lines(WimiThemeBuilder.build())
	var out := OS.get_environment("THEME_TEXT_OUT")
	if not out.is_empty():
		var file := FileAccess.open(out, FileAccess.WRITE)
		file.store_string("\n".join(now) + "\n")
		file.close()
		print("the default theme is written to ", out)
		return
	var then := FileAccess.get_file_as_string(DEFAULT_THEME).replace("\r", "").strip_edges().split("\n")
	for line in now:
		if not then.has(line):
			fail("new or changed: %s" % line)
	for line in then:
		if not now.has(line):
			fail("gone or changed: %s" % line)
	check_eq(now.size(), then.size(), "as many items")


func test_depth_options() -> void:
	var p := WimiUiPalette.new()
	p.shadow_size = 6
	p.shadow_color = Color(0, 0, 0, 0.5)
	p.shadow_offset = Vector2(1, 4)
	p.label_outline = 2
	p.label_outline_color = Color.NAVY_BLUE
	var theme := WimiThemeBuilder.build(p)
	for case: Array in [[&"normal", &"Button"], [&"hover", &"OptionButton"], [&"pressed", &"Button"], [&"disabled", &"CheckButton"],
			[&"normal", &"PrimaryButton"], [&"panel", &"Panel"], [&"panel", &"PanelContainer"], [&"panel", &"CardPanel"]]:
		var box := theme.get_stylebox(case[0] as StringName, case[1] as StringName) as StyleBoxFlat
		check_eq([box.shadow_size, box.shadow_color, box.shadow_offset], [6, p.shadow_color, p.shadow_offset], "%s %s has the shadow" % [case[1], case[0]])
	for case: Array in [[&"focus", &"Button"], [&"normal", &"LineEdit"], [&"slider", &"HSlider"], [&"panel", &"PopupMenu"], [&"normal", &"FlatButton"]]:
		check_eq((theme.get_stylebox(case[0] as StringName, case[1] as StringName) as StyleBoxFlat).shadow_size, 0, "%s %s has none" % [case[1], case[0]])
	check_eq(theme.get_constant(&"outline_size", &"Label"), 2, "labels are outlined")
	check_eq(theme.get_color(&"font_outline_color", &"Label"), Color.NAVY_BLUE, "in the palette's colour")
	var root := page()
	root.theme = theme
	var title := WimiUiFactory.label("Title", &"TitleLabel")
	put(root, title, Rect2(0, 0, 200, 40))
	check_eq(title.get_theme_constant(&"outline_size"), 2, "a title too: it is a Label")


func test_button_state_options() -> void:
	var p := WimiUiPalette.new()
	p.row_border_width = 1
	p.hover_border = 2
	p.text_hover = Color.WHITE
	p.row_pressed = Color.DARK_ORANGE
	p.row_pressed_border = Color.GOLD
	p.row_disabled = Color.DIM_GRAY
	var theme := WimiThemeBuilder.build(p)
	for type: StringName in [&"Button", &"OptionButton"]:
		var normal := theme.get_stylebox(&"normal", type) as StyleBoxFlat
		var hover := theme.get_stylebox(&"hover", type) as StyleBoxFlat
		var pressed := theme.get_stylebox(&"pressed", type) as StyleBoxFlat
		var disabled := theme.get_stylebox(&"disabled", type) as StyleBoxFlat
		check_eq([normal.border_width_top, normal.border_color], [1, p.border], "%s: the row's thin edge" % type)
		check_eq([hover.border_width_top, hover.border_color], [2, p.accent], "%s: a wider one in the accent when hovered" % type)
		check_eq([pressed.border_width_top, pressed.border_color, pressed.bg_color], [2, Color.GOLD, Color.DARK_ORANGE], "%s: its own fill and edge when pressed" % type)
		check_eq([disabled.border_width_top, disabled.border_color, disabled.bg_color], [1, p.border, Color.DIM_GRAY], "%s: and when disabled" % type)
		check_eq(hover.get_margin(SIDE_LEFT), normal.get_margin(SIDE_LEFT), "%s: the caption stays where it is" % type)
		check_eq([theme.get_color(&"font_color", type), theme.get_color(&"font_hover_color", type), theme.get_color(&"font_pressed_color", type)], [p.text, Color.WHITE, Color.WHITE], "%s: a brighter caption" % type)
	check_eq(theme.get_stylebox(&"pressed", &"CheckButton"), theme.get_stylebox(&"normal", &"CheckButton"), "a switch that is on is no pressed button")
	check_eq(theme.get_color(&"font_hover_color", &"DangerButton"), p.danger, "a DangerButton stays red")
	p.row_border_width = 0
	theme = WimiThemeBuilder.build(p)
	check_eq((theme.get_stylebox(&"normal", &"Button") as StyleBoxFlat).border_width_top, 0, "an edge on hover alone: none at rest")
	check_eq((theme.get_stylebox(&"hover", &"Button") as StyleBoxFlat).border_width_top, 2, "and there when hovered")


func test_options_of_one_kind() -> void:
	var p := WimiUiPalette.new()
	p.corner_radius = 12
	p.field_radius = 10
	p.slider_radius = 6
	p.bar_radius = 0
	p.field_padding = Vector2(12, 7)
	p.panel_padding = 14
	p.panel_padding_side = 18
	p.slider_height = 10
	p.slider_plain = true
	var theme := WimiThemeBuilder.build(p)
	var radius := func(item: StringName, type: StringName) -> int: return (theme.get_stylebox(item, type) as StyleBoxFlat).corner_radius_top_left
	check_eq([radius.call(&"normal", &"Button"), radius.call(&"panel", &"Panel")], [12, 16], "buttons and panels keep the palette's corners")
	check_eq([radius.call(&"normal", &"LineEdit"), radius.call(&"read_only", &"TextEdit"), radius.call(&"focus", &"LineEdit")], [10, 10, 10], "fields have theirs, focused too")
	check_eq([radius.call(&"slider", &"HSlider"), radius.call(&"grabber_area", &"VSlider"), radius.call(&"grabber_area_highlight", &"HSlider")], [6, 6, 6], "sliders theirs")
	check_eq([radius.call(&"background", &"ProgressBar"), radius.call(&"fill", &"ProgressBar")], [0, 0], "progress bars theirs, square too")
	var field := theme.get_stylebox(&"normal", &"LineEdit")
	check_eq([field.get_margin(SIDE_LEFT), field.get_margin(SIDE_TOP)], [12.0, 7.0], "a field's own room")
	var panel := theme.get_stylebox(&"panel", &"PanelContainer")
	check_eq([panel.get_margin(SIDE_LEFT), panel.get_margin(SIDE_TOP)], [18.0, 14.0], "a panel's own room at the sides")
	var track := theme.get_stylebox(&"slider", &"HSlider") as StyleBoxFlat
	check_eq(track.get_minimum_size().y, 10.0, "as thick as asked")
	check_eq(track.border_width_top, 0, "plain: no edge")
	check_eq(theme.get_stylebox(&"grabber_area_highlight", &"HSlider"), theme.get_stylebox(&"grabber_area", &"HSlider"), "and one fill")
	p.chamfer = 8
	check_eq((WimiThemeBuilder.build(p).get_stylebox(&"normal", &"LineEdit") as StyleBoxFlat).corner_radius_top_left, 8, "cut corners win")


func test_focus_options() -> void:
	var p := WimiUiPalette.new()
	p.focus = Color.YELLOW
	p.focus_width = 2
	p.focus_even = true
	var theme := WimiThemeBuilder.build(p)
	for type: StringName in [&"Button", &"CheckButton", &"LineEdit", &"HSlider"]:
		var ring := theme.get_stylebox(&"focus", type) as StyleBoxFlat
		check_eq([ring.border_width_left, ring.border_width_top, ring.border_width_right, ring.border_width_bottom], [2, 2, 2, 2], "%s: as wide all round" % type)
		check_eq([ring.border_color, ring.bg_color.a], [Color.YELLOW, 0.0], "%s: with nothing over the control" % type)
	p.field_focus = Color.ORANGE
	theme = WimiThemeBuilder.build(p)
	var field := theme.get_stylebox(&"focus", &"LineEdit") as StyleBoxFlat
	check_eq([field.border_color, field.border_width_left, field.bg_color], [Color.ORANGE, 2, p.field], "a focused field is its box, edged in its own colour")
	check_eq((theme.get_stylebox(&"focus", &"Button") as StyleBoxFlat).border_color, Color.YELLOW, "the rest keep the focus colour")
	p.focus_brackets = true
	p.field_focus = Color(0, 0, 0, 0)
	check(WimiThemeBuilder.build(p).get_stylebox(&"focus", &"LineEdit") is WimiBracketFrame, "and brackets stay brackets")
