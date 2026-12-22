extends "res://addons/wimi_ui/tests/_ui_case.gd"
## Number formatting, the keypad, the theme builder and the factory.


func test_compact_numbers() -> void:
	check_eq(WimiNumberFormat.compact(0), "0", "zero")
	check_eq(WimiNumberFormat.compact(2.5), "2.5", "one decimal under ten")
	check_eq(WimiNumberFormat.compact(3.0), "3", "no trailing .0")
	check_eq(WimiNumberFormat.compact(999.9), "999", "whole numbers under a thousand")
	check_eq(WimiNumberFormat.compact(1234), "1.23K", "thousands")
	check_eq(WimiNumberFormat.compact(12345), "12.3K", "tens of thousands")
	check_eq(WimiNumberFormat.compact(123456), "123K", "hundreds of thousands")
	check_eq(WimiNumberFormat.compact(1234567), "1.23M", "millions")
	check_eq(WimiNumberFormat.compact(-1500), "-1.50K", "negative")
	check_eq(WimiNumberFormat.compact(INF), "∞", "infinity")


func test_clocks() -> void:
	check_eq(WimiNumberFormat.stopwatch(5), "0:05", "seconds")
	check_eq(WimiNumberFormat.stopwatch(185.9), "3:05", "whole seconds only")
	check_eq(WimiNumberFormat.stopwatch(3729), "1:02:09", "hours")
	check_eq(WimiNumberFormat.stopwatch(-4), "0:00", "never negative")
	check_eq(WimiNumberFormat.clock(14, 5), "14:05", "a time of day")
	check_eq(WimiNumberFormat.clock(25, 0), "01:00", "wraps past midnight")
	check_eq(WimiNumberFormat.race_time(65.25), "1:05.25", "hundredths")
	check_eq(WimiNumberFormat.race_time(65.25, 1), "1:05.2", "tenths")


func test_locale_numbers() -> void:
	check_eq(WimiNumberFormat.grouped(12500, "en"), "12,500", "English groups with commas")
	check_eq(WimiNumberFormat.grouped(12500, "de"), "12.500", "German with dots")
	check_eq(WimiNumberFormat.grouped(1500, "es"), "1500", "Spanish leaves four digits whole")
	check_eq(WimiNumberFormat.grouped(12500, "es"), "12.500", "but groups five")
	check_eq(WimiNumberFormat.grouped(12500, "fr"), "12" + WimiNumberFormat.NNBSP + "500", "French with a narrow no-break space")
	check_eq(WimiNumberFormat.grouped(-1234567, "en"), "-1,234,567", "negative, several groups")
	check_eq(WimiNumberFormat.grouped(12500, "de_AT"), "12.500", "a region falls back to its language")
	check_eq(WimiNumberFormat.grouped(12500, "xx"), "12,500", "an unknown language reads as English")
	check_eq(WimiNumberFormat.decimal(1234.5, 1, "en"), "1,234.5", "decimal, English")
	check_eq(WimiNumberFormat.decimal(3.5, 1, "fr"), "3,5", "decimal comma")
	check_eq(WimiNumberFormat.decimal(-0.01, 1, "en"), "0.0", "no negative zero")
	check_eq(WimiNumberFormat.percent(85, "en"), "85%", "percent, English")
	check_eq(WimiNumberFormat.percent(85, "de"), "85" + WimiNumberFormat.NBSP + "%", "percent, German")
	check_eq(WimiNumberFormat.percent(85, "tr"), "%85", "percent, Turkish")
	check_eq(WimiNumberFormat.money(1250, "$", false, "en"), "$1,250", "money before")
	check_eq(WimiNumberFormat.money(1250, "€", false, "de"), "1.250" + WimiNumberFormat.NBSP + "€", "money after")
	check_eq(WimiNumberFormat.money(1250, "R$", false, "pt-BR"), "R$" + WimiNumberFormat.NBSP + "1.250", "money spaced")
	check_eq(WimiNumberFormat.money(-40, "$", false, "en"), "-$40", "owed")
	check_eq(WimiNumberFormat.money(40, "$", true, "en"), "+$40", "a signed gain")
	check_eq(WimiNumberFormat.money(-9223372036854775807 - 1, "$", false, "en"), "-$9,223,372,036,854,775,808",
		"the most negative int, which has no positive of its own")
	check_eq(WimiNumberFormat.money_cents(1.85, "$", "en"), "$1.85", "cents")
	check_eq(WimiNumberFormat.first_capital("itfaiye", "tr"), "İtfaiye", "Turkish dotted capital I")
	check_eq(WimiNumberFormat.first_capital("island", "en"), "Island", "English capital I")


func test_keypad_types_into_its_target() -> void:
	var root := page()
	var field := put(root, LineEdit.new(), Rect2(40, 40, 300, 44)) as LineEdit
	field.name = "Field"
	field.max_length = 3
	var keypad := WimiNumericKeypad.new()
	keypad.name = "Keypad"
	put(root, keypad, Rect2(40, 100, 300, 300))
	keypad.target = keypad.get_path_to(field)
	var typed: Array = []
	var backs := {"count": 0}
	var changes := {"count": 0}
	keypad.key_pressed.connect(func(text: String) -> void: typed.append(text))
	keypad.backspace_pressed.connect(func() -> void: backs["count"] = int(backs["count"]) + 1)
	field.text_changed.connect(func(_text: String) -> void: changes["count"] = int(changes["count"]) + 1)
	await frames(2)
	check_eq(keypad.get_child_count(), 12, "one button per key")
	keypad.key_button("7").grab_focus()
	await pad(JOY_BUTTON_A)
	check_eq(field.text, "7", "A on a key types it")
	await press(&"ui_right")
	check_eq(focused_name(), String(keypad.key_button("8").name), "the d-pad moves over the grid")
	await press(&"ui_accept")
	check_eq(field.text, "78", "Accept types the focused key")
	keypad.press("9")
	keypad.press("1")
	check_eq(field.text, "789", "max_length is kept")
	keypad.press("⌫")
	check_eq(field.text, "78", "the backspace key deletes before the caret")
	check_eq(typed, ["7", "8", "9", "1"], "key_pressed names each key")
	check_eq(backs["count"], 1, "backspace_pressed fired")
	check_eq(changes["count"], 4, "the field's text_changed fired per change")
	keypad.focusable = false
	keypad.keys = PackedStringArray(["x", "^", "(", ")"])
	await frames(1)
	check_eq(keypad.get_child_count(), 4, "new keys rebuild the pad")
	check_eq((keypad.get_child(0) as Button).focus_mode, Control.FOCUS_NONE, "a touch-only pad never takes the focus")


## A game that lets the pad onto the keys and keeps a tapped key from taking the focus.
func test_keypad_focusable_changes_while_it_is_up() -> void:
	var keypad := put(page(), WimiNumericKeypad.new(), Rect2(40, 100, 300, 300)) as WimiNumericKeypad
	await frames(1)
	var seven := keypad.key_button("7")
	seven.grab_focus()
	keypad.focusable = false
	check(focused() == null, "the key lets go of the focus")
	check_eq(seven.focus_mode, Control.FOCUS_NONE, "and takes it no more")
	keypad.focusable = true
	check(keypad.key_button("7") == seven, "the keys are the same buttons")
	seven.grab_focus()
	await pad(JOY_BUTTON_DPAD_RIGHT)
	check(focused() == keypad.key_button("8"), "back on, the d-pad moves over them")


func test_theme_builder() -> void:
	var theme := WimiThemeBuilder.build()
	check(theme.has_stylebox(&"focus", &"Button"), "buttons get a focus ring")
	check(theme.has_stylebox(&"normal", &"OptionButton"), "rows get the row look")
	check_eq(theme.get_type_variation_base(&"PrimaryButton"), &"Button", "PrimaryButton is a Button variation")
	check_eq(theme.get_type_variation_base(&"TitleLabel"), &"Label", "TitleLabel is a Label variation")
	check_eq(theme.get_type_variation_base(&"ToastPanel"), &"PanelContainer", "ToastPanel is a panel variation")
	check(theme.default_font == null, "the default palette keeps the engine font")
	var palette := WimiUiPalette.new()
	palette.accent = Color.ORANGE
	palette.font_size = 26
	palette.row_height = 60
	palette.font_names = PackedStringArray(["Segoe UI", "sans-serif"])
	var custom := WimiThemeBuilder.build(palette)
	var ring := custom.get_stylebox(&"focus", &"Button") as StyleBoxFlat
	check(ring != null and ring.border_color == Color.ORANGE, "the focus ring takes the accent")
	check(ring.border_width_left > ring.border_width_top, "with a thicker bar down the left")
	check_eq(custom.default_font_size, 26, "the palette's font size")
	check(custom.default_font is SystemFont, "font_names make a SystemFont")
	var row := custom.get_stylebox(&"normal", &"Button")
	check(row.get_minimum_size().y + 26 * 1.4 >= 59.0, "rows are at least row_height tall")
	check_eq(custom.get_color(&"arrow_focus_color", WimiThemeBuilder.ROW_TYPE), Color.ORANGE, "the rows' arrows take the accent")
	var switch := custom.get_icon(&"checked", &"CheckButton")
	check(switch != null and switch.get_width() > switch.get_height(), "switch icons are drawn")
	var root := page()
	root.theme = custom
	var cycler := put(root, WimiCycler.new(), Rect2(10, 10, 300, 50)) as WimiCycler
	check_eq(WimiThemeBuilder.row_color(cycler, &"arrow_focus_color", Color.RED), Color.ORANGE, "a row reads its colours from the theme")
	var bare := WimiCycler.new()
	add_node(bare)
	check_eq(WimiThemeBuilder.row_color(bare, &"arrow_focus_color", Color.RED), Color.RED, "and falls back without one")


func test_cjk_fallbacks() -> void:
	check_eq(WimiThemeBuilder.cjk_script("ja_JP"), "ja", "Japanese")
	check_eq(WimiThemeBuilder.cjk_script("zh_Hant_TW"), "zh_TW", "Traditional Chinese")
	check_eq(WimiThemeBuilder.cjk_script("zh-CN"), "zh_CN", "Simplified Chinese")
	check_eq(WimiThemeBuilder.cjk_script("ko"), "ko", "Korean")
	var fonts := WimiThemeBuilder.cjk_fallbacks("ko")
	check_eq(fonts.size(), 5, "four CJK scripts and a general family")
	check(fonts[0] is SystemFont and (fonts[0] as SystemFont).font_names.has("Malgun Gothic"), "the locale's script comes first")
	check(WimiThemeBuilder.cjk_fallbacks("ko")[0] == fonts[0], "system fonts are shared, not made again")
	var palette := WimiUiPalette.new()
	palette.cjk_fallbacks = true
	palette.cjk_locale = "ja"
	var font := WimiThemeBuilder.default_font(palette)
	check(font != null and font.fallbacks.size() == 5, "CJK fallbacks hang off the default font")


func test_factory() -> void:
	var root := page()
	var column := WimiUiFactory.page(root, 12, 24)
	check(column.get_parent() is MarginContainer, "page() makes a padded column")
	var bg := WimiUiFactory.background(root, Color.BLACK)
	check_eq(bg.get_index(), 0, "the background goes behind everything")
	var picked: Array = []
	var cycler := WimiUiFactory.cycler("Quality", ["Low", "Medium", "High"], func(index: int) -> void: picked.append(index), 2)
	column.add_child(cycler)
	check_eq(cycler.item_count, 3, "the cycler has its items")
	check_eq(cycler.selected, 2, "and starts at the one asked for")
	var toggle := WimiUiFactory.toggle("Subtitles", Callable(), true)
	column.add_child(toggle)
	check(toggle.button_pressed, "the toggle starts on")
	var number := WimiUiFactory.number("Players", 1, 8, 2)
	column.add_child(number)
	check_eq(number.value, 2.0, "the number row starts at its value")
	var clicks := {"count": 0}
	var button := WimiUiFactory.button("Play", func() -> void: clicks["count"] = 1, &"PrimaryButton")
	column.add_child(button)
	button.pressed.emit()
	check_eq(clicks["count"], 1, "the button calls back")
	check_eq(button.theme_type_variation, &"PrimaryButton", "with its variation")
	var title := WimiUiFactory.label("Options", &"TitleLabel")
	check_eq(title.theme_type_variation, &"TitleLabel", "labels take a variation")
	column.add_child(title) # freed with the page
	await frames(2)
	cycler.grab_focus()
	await press(&"ui_left")
	check_eq(picked, [1], "the cycler calls back on a step")
	var box := Control.new()
	WimiUiFactory.anchor(box, 0.5, 0.0, 1.0, 1.0, Vector4(10, 20, -30, -40))
	check_eq(box.anchor_left, 0.5, "anchor() sets anchors")
	check_eq(box.offset_bottom, -40.0, "and offsets")
	box.free()
