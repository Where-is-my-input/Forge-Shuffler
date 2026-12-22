extends "res://addons/wimi_ui/tests/_ui_case.gd"
## WimiHoverTip (a tooltip that wraps on a solid panel) and WimiFocusTip (the same tip
## for the control a keyboard or a pad focused).

const LONG := "Each hit uses one. A hit no bigger than your block does almost nothing; a bigger one is halved."
const ROOM := Vector2(1280, 720)


func _tipped_label(parent: Node, rect: Rect2, tip: String) -> Label:
	var label := Label.new()
	label.set_script(load("res://addons/wimi_ui/wimi_hover_tip.gd"))
	label.text = "Block 1/3"
	label.tooltip_text = tip
	label.focus_mode = Control.FOCUS_ALL
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	put(parent, label, rect)
	return label


func _words(shown: Control) -> Label:
	return shown.get_node("Text") as Label


func _focus_tip(delay: float = 0.0) -> WimiFocusTip:
	var tip := WimiFocusTip.new()
	tip.delay = delay
	add_node(tip)
	return tip


func test_the_panel_wraps_and_is_solid() -> void:
	var label := _tipped_label(page(), Rect2(20, 20, 100, 30), LONG)
	var shown := label.call("_make_custom_tooltip", LONG) as PanelContainer
	add_node(shown)
	await settle()
	check_eq(_words(shown).text, LONG, "it says the text")
	check_gt(_words(shown).get_line_count(), 1, "on several lines")
	check_eq(_words(shown).size.x, float(WimiHoverTip.DEFAULT_WIDTH), "wrapped at the width")
	check_eq(_words(shown).get_visible_line_count(), _words(shown).get_line_count(), "all of them shown")
	var box := shown.get_theme_stylebox(&"panel") as StyleBoxFlat
	check_gt(box.bg_color.a, 0.9, "on a solid panel")
	var short := WimiHoverTip.panel("Mute", label)
	add_node(short)
	await settle()
	check_lt(short.size.x, 100.0, "a short text has a small panel")
	check_eq(_words(short).get_line_count(), 1, "on one line")


func test_the_theme_sets_the_look() -> void:
	var host := page()
	var label := _tipped_label(host, Rect2(20, 20, 100, 30), LONG)
	var look := Theme.new()
	var box := StyleBoxFlat.new()
	look.set_stylebox(&"panel", WimiHoverTip.TYPE, box)
	look.set_color(&"font_color", WimiHoverTip.TYPE, Color.RED)
	look.set_font_size(&"font_size", WimiHoverTip.TYPE, 21)
	look.set_constant(&"width", WimiHoverTip.TYPE, 200)
	look.set_constant(&"min_width", WimiHoverTip.TYPE, 150)
	host.theme = look
	for entry: Array in [[LONG, 200.0], ["Mute", 150.0]]:
		var shown := WimiHoverTip.panel(entry[0], label)
		check_eq(shown.get_theme_stylebox(&"panel"), box, "the theme's box")
		check_eq(_words(shown).get_theme_color(&"font_color"), Color.RED, "its colour")
		check_eq(_words(shown).get_theme_font_size(&"font_size"), 21, "its size")
		check_eq(_words(shown).custom_minimum_size.x, entry[1], "its widths")
		shown.free()
	var palette := WimiUiPalette.new()
	var built := WimiThemeBuilder.build(palette)
	check_eq(built.get_color(&"font_color", WimiHoverTip.TYPE), palette.text, "a built theme colours it")
	check_eq((built.get_stylebox(&"panel", WimiHoverTip.TYPE) as StyleBoxFlat).bg_color, Color(palette.background, 0.96), "and its panel")


func test_the_focused_control_shows_its_tip() -> void:
	var host := page()
	var first := _tipped_label(host, Rect2(40, 40, 120, 30), LONG)
	var second := _tipped_label(host, Rect2(1100, 40, 120, 30), "Mute")
	var plain := put(host, Button.new(), Rect2(40, 300, 120, 30)) as Button
	var tip := _focus_tip()
	await frames(2)
	check(not tip.is_showing(), "nothing focused, no tip")
	first.grab_focus()
	await frames(3)
	check_eq(tip.shown_text(), LONG, "the focused control's tip")
	check(Rect2(Vector2.ZERO, ROOM).encloses(tip.shown_rect()), "in the view")
	check(not tip.shown_rect().intersects(first.get_global_rect()), "beside it, not over it")
	check_gt(tip.shown_rect().position.x, first.get_global_rect().end.x, "at its right, where there is room")
	first.tooltip_text = "Something else now."
	await frames(2)
	check_eq(tip.shown_text(), "Something else now.", "a text that changes shows at once")
	second.grab_focus()
	await frames(2)
	check_eq(tip.shown_text(), "Mute", "it follows the focus")
	check_lt(tip.shown_rect().end.x, second.get_global_rect().position.x, "at its left, by the view's edge")
	plain.grab_focus()
	await frames(2)
	check(not tip.is_showing(), "none for a control without a tooltip")
	plain.tooltip_text = "Plain"
	await frames(2)
	check_eq(tip.shown_text(), "Plain", "a control that makes no tip of its own gets one too")
	host.hide()
	await frames(2)
	check(not tip.is_showing(), "gone with the page")


func test_a_focus_that_is_not_drawn_has_no_tip() -> void:
	var label := _tipped_label(page(), Rect2(40, 40, 120, 30), LONG)
	var tip := _focus_tip()
	label.grab_focus(true)
	await frames(3)
	check(not tip.is_showing(), "a hidden focus shows none")
	label.grab_focus()
	await frames(2)
	check(tip.is_showing(), "drawn, it does")
	label.grab_focus(true)
	await frames(2)
	check(not tip.is_showing(), "hidden again, it goes")


func test_it_waits_and_works_in_a_paused_game() -> void:
	var host := page()
	var first := _tipped_label(host, Rect2(40, 40, 120, 30), LONG)
	var second := _tipped_label(host, Rect2(40, 90, 120, 30), "Mute")
	var tip := _focus_tip(0.2)
	Engine.time_scale = 0.0
	first.grab_focus()
	await frames(2)
	check(not tip.is_showing(), "not at once")
	second.grab_focus()
	check(await wait_until(func() -> bool: return tip.is_showing(), 2.0), "after the delay, with the clock stopped")
	check_eq(tip.shown_text(), "Mute", "only the one the focus stayed on")
	Engine.time_scale = 1.0


func test_where_it_goes() -> void:
	var tip := _focus_tip()
	var size := Vector2(300, 80)
	# The control's box, and the side the tip lands on.
	for entry: Array in [
			[Rect2(20, 20, 100, 30), SIDE_RIGHT],
			[Rect2(20, 700, 100, 20), SIDE_RIGHT],
			[Rect2(1150, 20, 100, 30), SIDE_LEFT],
			[Rect2(100, 20, 1080, 30), SIDE_BOTTOM],
			[Rect2(100, 660, 1080, 30), SIDE_TOP]]:
		var area: Rect2 = entry[0]
		var rect := Rect2(tip.place(area, size, ROOM), size)
		check(Rect2(Vector2.ZERO, ROOM).encloses(rect), "%s: in the view: %s" % [area, rect])
		check(not rect.intersects(area), "%s: not over the control" % area)
		var beside: Dictionary[Side, bool] = {
			SIDE_RIGHT: rect.position.x >= area.end.x,
			SIDE_LEFT: rect.end.x <= area.position.x,
			SIDE_BOTTOM: rect.position.y >= area.end.y,
			SIDE_TOP: rect.end.y <= area.position.y,
		}
		check(beside[entry[1]], "%s: on side %d: %s" % [area, entry[1], rect])
	check(Rect2(Vector2.ZERO, ROOM).encloses(Rect2(tip.place(Rect2(Vector2.ZERO, ROOM), size, ROOM), size)), "no room anywhere: still in the view")
	tip.sides = [SIDE_BOTTOM]
	check_eq(tip.place(Rect2(20, 20, 100, 30), size, ROOM), Vector2(20, 58), "`sides` chooses")
