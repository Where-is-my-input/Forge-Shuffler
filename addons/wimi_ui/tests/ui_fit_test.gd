extends "res://addons/wimi_ui/tests/_ui_case.gd"
## Long translations fit their boxes (ported from the layout checks of
## MountainBall tests/localization.gd): labels, buttons, rows.

const LONG := "Einstellungen zurücksetzen und zum Hauptmenü zurückkehren"
const TEST_LOCALE := "eo"

## The host project's language when the test began: put back after it, since a
## game's own suites run after these in its project and read their texts in it.
var _locale := ""


func before_each() -> void:
	super()
	_locale = TranslationServer.get_locale()


func after_each() -> void:
	TranslationServer.set_locale(_locale)
	super()


func _width(control: Control, text: String, font_size: int) -> float:
	return control.get_theme_font(&"font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func test_fit_label_shrinks_and_grows_back() -> void:
	var root := page()
	var label := put(root, WimiFitLabel.new(), Rect2(20, 20, 220, 30)) as WimiFitLabel
	label.preferred_font_size = 20
	label.text = LONG
	await frames(3)
	check(label.fitted_size() < 20, "a long line shrinks (%d)" % label.fitted_size())
	check(label.fitted_size() >= label.min_font_size, "never below min_font_size")
	label.min_font_size = 4
	label.text = "Zurück zum Hauptmenü"
	await frames(3)
	check(_width(label, label.text, label.fitted_size()) <= 221.0, "the line fits its width")
	label.text = "Back"
	await frames(3)
	check_eq(label.fitted_size(), 20, "a short line grows back to the preferred size")


func test_fit_label_wrapped_box() -> void:
	var root := page()
	var label := put(root, WimiFitLabel.new(), Rect2(20, 20, 300, 60)) as WimiFitLabel
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.preferred_font_size = 24
	label.fit_size = Vector2(300, 60)
	label.text = "Missing players become bots. Up to thirty-two slots on each team. Survival uses the first team only."
	await frames(3)
	var font := label.get_theme_font(&"font")
	var extent := font.get_multiline_string_size(label.text, label.horizontal_alignment, 300, label.fitted_size())
	check(label.fitted_size() < 24, "a long paragraph shrinks (%d)" % label.fitted_size())
	check(extent.y <= 63.0, "it fits the box's height (%.0f)" % extent.y)


func test_fit_label_follows_translation() -> void:
	var catalog := Translation.new()
	catalog.locale = TEST_LOCALE
	catalog.add_message("Save", LONG)
	TranslationServer.add_translation(catalog)
	var root := page()
	var label := WimiFitLabel.new()
	# A host project may turn auto-translation off at its root and translate in
	# code only (Babelteca does): this label translates itself either way.
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_ALWAYS
	put(root, label, Rect2(20, 20, 200, 30))
	label.preferred_font_size = 20
	label.text = "Save"
	await frames(3)
	check_eq(label.fitted_size(), 20, "the English word fits")
	TranslationServer.set_locale(TEST_LOCALE)
	await frames(3)
	check(label.fitted_size() < 20, "its long translation shrinks (%d)" % label.fitted_size())
	TranslationServer.set_locale(_locale)
	await frames(3)
	check_eq(label.fitted_size(), 20, "switching back grows it again")
	TranslationServer.remove_translation(catalog)


func test_fit_label_keeps_scene_font_size() -> void:
	var root := page()
	var label := WimiFitLabel.new()
	label.add_theme_font_size_override(&"font_size", 30)
	label.text = "Short"
	put(root, label, Rect2(20, 20, 400, 40))
	await frames(3)
	check_eq(label.fitted_size(), 30, "a font size set before it entered the tree is its preferred size")
	label.text = LONG
	await frames(3)
	check(label.fitted_size() < 30, "and it still shrinks from there")
	var settled := label.fitted_size()
	await frames(3)
	check_eq(label.fitted_size(), settled, "and settles (its own override is not a theme change)")


func test_fit_button_keeps_caption_whole() -> void:
	var root := page()
	var button := put(root, WimiFitButton.new(), Rect2(20, 20, 200, 44)) as WimiFitButton
	button.preferred_font_size = 18
	button.text = LONG
	button.min_font_size = 4
	await frames(3)
	check(button.fitted_size() < 18, "a long caption shrinks (%d)" % button.fitted_size())
	check(_width(button, button.text, button.fitted_size()) <= button.room() + 1.0, "the caption fits beside the padding")
	button.text = "OK"
	await frames(3)
	check_eq(button.fitted_size(), 18, "a short caption is drawn at the preferred size")


## A button with a name and what it does under it: each line has the whole width.
func test_a_two_line_caption_is_measured_line_by_line() -> void:
	var root := page()
	var button := put(root, WimiFitButton.new(), Rect2(20, 20, 260, 60)) as WimiFitButton
	button.preferred_font_size = 18
	button.min_font_size = 4
	var line := "Twenty-five balls each"
	button.text = "%s\n%s" % [line, line]
	await frames(3)
	check(_width(button, line, 18) <= button.room(), "a line fits")
	check(_width(button, line + " " + line, 18) > button.room(), "both side by side wouldn't")
	check_eq(button.fitted_size(), 18, "so two lines that fit stay at the preferred size")
	for text: String in ["Short\n" + LONG, LONG + "\nShort"]:
		button.text = text
		await frames(3)
		check(button.fitted_size() < 18, "the longest line decides, wherever it is (%d)" % button.fitted_size())
		check(_width(button, LONG, button.fitted_size()) <= button.room() + 1.0, "and fits")


func test_cycler_shrinks_title_then_value() -> void:
	var root := page()
	var cycler := put(root, WimiUiFactory.cycler("Geschwindigkeit des Balls skalieren", ["Ausgeschaltet bis zum Ende"]), Rect2(20, 20, 380, 44)) as WimiCycler
	cycler.add_item("An")
	cycler.preferred_font_size = 18
	await frames(3)
	var room := cycler._content_width() - cycler._arrow_width(cycler.get_theme_font(&"font")) - 24.0
	var used := _width(cycler, cycler.title, cycler.title_size) + _width(cycler, cycler.text, cycler.get_theme_font_size(&"font_size"))
	check(cycler.title_size < 18, "the long title shrinks first (%d)" % cycler.title_size)
	check(used <= room + 1.0 or cycler.title_size == cycler.min_font_size, "title and value fit side by side")
	cycler.title = "Speed"
	cycler.select(1)
	await frames(3)
	check_eq(cycler.title_size, 18, "short words are drawn at full size")


func test_toggle_caption_fits_beside_switch() -> void:
	var root := page()
	var toggle := put(root, WimiUiFactory.toggle(LONG), Rect2(20, 20, 300, 44)) as WimiToggleRow
	toggle.preferred_font_size = 18
	toggle.min_font_size = 4
	await frames(3)
	check(_width(toggle, toggle.text, toggle.get_theme_font_size(&"font_size")) <= toggle.room() + 1.0, "the caption fits beside the switch")
	check(toggle.room() <= 300.0 - toggle.get_theme_icon(&"checked").get_width(), "the switch's room is kept (room %.0f, width %.0f, icon %d)" % [toggle.room(), toggle.size.x, toggle.get_theme_icon(&"checked").get_width()])


func test_size_set_after_ready_becomes_the_preferred_size() -> void:
	var root := page()
	var button := WimiFitButton.new()
	button.text = "Play"
	button.add_theme_font_size_override(&"font_size", 20)
	put(root, button, Rect2(20, 20, 300, 52))
	button.add_theme_font_size_override(&"font_size", 15)
	await frames(2)
	check_eq(button.fitted_size(), 15, "a size set once it is in the tree wins over the one set before")
	button.text = LONG
	await frames(2)
	check(button.fitted_size() < 15, "a long caption still shrinks (%d)" % button.fitted_size())
	var theme := Theme.new()
	theme.default_font_size = 30
	root.theme = theme
	button.text = "Play"
	await frames(2)
	check_eq(button.fitted_size(), 15, "a theme change does not take the shrunk size for the preferred one")
	button.remove_theme_font_size_override(&"font_size")
	await frames(2)
	check_eq(button.fitted_size(), 30, "taking the override away goes back to the theme's size")


func test_fit_button_room_margin() -> void:
	var root := page()
	var button := put(root, WimiFitButton.new(), Rect2(20, 20, 200, 52)) as WimiFitButton
	var style := button.get_theme_stylebox(&"normal")
	var padding := style.get_margin(SIDE_LEFT) + style.get_margin(SIDE_RIGHT)
	check_eq(button.room(), 200.0 - padding - 2.0, "2 px are kept free by default")
	button.room_margin = 0.0
	check_eq(button.room(), 200.0 - padding, "room_margin 0 lets the caption reach the padding")


func test_toggle_switch_room() -> void:
	var root := page()
	var toggle := put(root, WimiToggleRow.new(), Rect2(20, 20, 300, 46)) as WimiToggleRow
	var style := toggle.get_theme_stylebox(&"normal")
	var padding := style.get_margin(SIDE_LEFT) + style.get_margin(SIDE_RIGHT)
	var switch := toggle.get_theme_icon(&"checked")
	check_eq(toggle.room(), 300.0 - padding - switch.get_width() - toggle.get_theme_constant(&"h_separation") - 2.0, "the switch's own width is kept by default")
	toggle.switch_room = 62.0
	check_eq(toggle.room(), 300.0 - padding - 62.0 - 2.0, "switch_room sets the room kept for it")


func test_fit_label_keep_box() -> void:
	var root := page()
	var label := put(root, WimiFitLabel.new(), Rect2(20, 20, 120, 30)) as WimiFitLabel
	label.fit_size = Vector2(120, 30)
	label.min_font_size = 16
	label.preferred_font_size = 16
	label.keep_box = true
	# Grown, not trimmed: the overflow keep_box has to undo.
	label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	label.text = LONG
	await frames(3)
	check(label.size.x > 120.0, "a line too long even at min_font_size widens the label (%.0f)" % label.size.x)
	label.text = "Back"
	await frames(3)
	check_eq(label.size, Vector2(120, 30), "a short line puts it back in its box")


func test_fit_label_keep_box_after_a_larger_font() -> void:
	# A HUD text size grows the font and the box together; a line that fits the new box
	# only once shrunk must end in that box, not as wide as it was at the larger font.
	var root := page()
	var label := put(root, WimiFitLabel.new(), Rect2(20, 20, 164, 20)) as WimiFitLabel
	label.fit_size = Vector2(164, 20)
	label.preferred_font_size = 11
	label.add_theme_font_size_override(&"font_size", 11)
	label.keep_box = true
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	label.text = "CONNECTION STALLED"
	await frames(3)
	check_eq(label.size, Vector2(164, 20), "it starts in its box")
	var font := label.get_theme_font(&"font")
	var wide := 11
	while font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, wide).x <= 170.0: wide += 1
	label.preferred_font_size = wide
	label.add_theme_font_size_override(&"font_size", wide)
	label.fit_size = Vector2(164, 26)
	label.size = Vector2(164, 26)
	await frames(4)
	check(label.fitted_size() < wide, "the line is shrunk to fit (%d px, asked %d px)" % [label.fitted_size(), wide])
	check_eq(label.size, Vector2(164, 26), "and the label is back in its box, so a right-aligned line keeps its right edge")
