extends "res://addons/wimi_ui/tests/_ui_case.gd"
## The 1.7 theme options: leaning buttons and tabs (WimiShapeBox), chamfered
## corners, focus in corner brackets (WimiBracketFrame), the striped primary,
## SecondaryButton, TabButton, WarningPanel, the StatusBar and WimiStatusBar,
## bundled body and title fonts, and the new line icons.

const NEW_ICONS := ["crosshair", "shield", "crate", "gear", "hanger", "power", "warning", "film"]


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
