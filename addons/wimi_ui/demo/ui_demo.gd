extends Control
## wimi_ui demo: the settings rows, fitted text, spatial focus, the keypad,
## toasts, the waiting cue, number formats and a fitted dialog, all under one
## code-built theme. Keyboard, mouse and pad all work: arrows / d-pad / stick
## move, Left / Right change a row, LB / RB walk the page, A / Enter select.
## Needs no autoloads.

var _toasts: WimiToastLog
var _dialog: AcceptDialog
var _formats: Label
var _cue: WimiWaitingCue


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	WimiFocus.ensure_pad_actions()
	var palette := WimiUiPalette.new()
	theme = WimiThemeBuilder.build(palette)
	WimiUiFactory.background(self, palette.background)
	var column := WimiUiFactory.page(self, 14, 40)
	(column.get_parent() as MarginContainer).add_theme_constant_override(&"margin_top", 56)
	var heading := WimiUiFactory.label("Controller-first UI kit", &"TitleLabel")
	column.add_child(heading)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override(&"separation", 20)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(columns)
	columns.add_child(_settings_card())
	columns.add_child(_keypad_card())
	columns.add_child(_status_card())
	var help := WimiFitLabel.new()
	help.text = "Arrows / d-pad / stick move  ·  Left / Right change a row  ·  LB / RB walk the page  ·  A / Enter select"
	help.theme_type_variation = &"HelpLabel"
	column.add_child(help)
	_toasts = WimiToastLog.new()
	_toasts.max_visible = 3
	WimiUiFactory.anchor(_toasts, 1.0, 1.0, 1.0, 1.0, Vector4(-400, -300, -60, -96))
	add_child(_toasts)
	var focus := WimiFocus.new()
	add_child(focus)
	_toasts.push("Welcome! Try LB / RB to walk the page.")


func _process(_delta: float) -> void:
	if _formats != null and _cue != null:
		var seconds := _cue.elapsed_seconds()
		_formats.text = "%s coins  ·  %s  ·  %s  ·  %s" % [
			WimiNumberFormat.compact(1234567.0 + seconds * 4321.0),
			WimiNumberFormat.grouped(12500, "de"),
			WimiNumberFormat.percent(85, "fr"),
			WimiNumberFormat.money(1250, "€", false, "de"),
		]


func _card(title: String, ratio: float) -> VBoxContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = &"CardPanel"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = ratio
	var inside := VBoxContainer.new()
	inside.add_theme_constant_override(&"separation", 10)
	card.add_child(inside)
	inside.add_child(WimiUiFactory.label(title, &"HeadingLabel"))
	return inside


func _settings_card() -> Control:
	var inside := _card("Settings rows", 1.35)
	var languages := ["English", "Deutsch", "Español", "Français"]
	inside.add_child(WimiUiFactory.cycler("Language", languages, func(index: int) -> void: _toasts.push("Language: %s" % languages[index])))
	inside.add_child(WimiUiFactory.cycler("Window mode", ["Windowed", "Borderless fullscreen", "Exclusive fullscreen"]))
	inside.add_child(WimiUiFactory.number("Players", 1, 8, 2))
	inside.add_child(WimiUiFactory.number("World seed", 0, 9999999, 4242))
	inside.add_child(WimiUiFactory.toggle("Subtitles", func(on: bool) -> void: _toasts.push("Subtitles %s" % ("on" if on else "off")), true))
	inside.add_child(WimiUiFactory.toggle("Reduce camera shake and screen flashes in every mode"))
	inside.add_child(WimiUiFactory.button("Einstellungen zurücksetzen und zum Hauptmenü zurückkehren", func() -> void: _toasts.push("Reset (fitted caption)")))
	return inside.get_parent() as Control


func _keypad_card() -> Control:
	var inside := _card("Keypad", 0.8)
	var field := LineEdit.new()
	field.placeholder_text = "Code"
	field.max_length = 8
	field.focus_mode = Control.FOCUS_CLICK
	inside.add_child(field)
	var keypad := WimiNumericKeypad.new()
	keypad.key_min_size = Vector2(64, 52)
	inside.add_child(keypad)
	keypad.target = keypad.get_path_to(field)
	var on_submit := func() -> void:
		_toasts.push("Code %s" % (field.text if field.text != "" else "(empty)"))
		field.text = ""
	inside.add_child(WimiUiFactory.button("Submit", on_submit, &"PrimaryButton"))
	var pad_dialog := WimiKeypadDialog.new()
	pad_dialog.max_length = 8
	pad_dialog.title = "Code"
	pad_dialog.note = "Up to 8 digits"
	add_child(pad_dialog)
	pad_dialog.submitted.connect(func(text: String) -> void:
		field.text = text
		_toasts.push("Code %s" % (text if text != "" else "(empty)")))
	inside.add_child(WimiUiFactory.button("Number pad…", func() -> void: pad_dialog.open(field.text, null), &""))
	return inside.get_parent() as Control


func _status_card() -> Control:
	var inside := _card("Status", 1.0)
	_cue = WimiWaitingCue.new()
	_cue.custom_minimum_size = Vector2(0, 120)
	inside.add_child(_cue)
	_formats = WimiFitLabel.new()
	_formats.theme_type_variation = &"MutedLabel"
	inside.add_child(_formats)
	var stopwatch := Label.new()
	stopwatch.theme_type_variation = &"HelpLabel"
	stopwatch.text = "stopwatch(3729) = %s  ·  race_time(65.25) = %s" % [WimiNumberFormat.stopwatch(3729), WimiNumberFormat.race_time(65.25)]
	stopwatch.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inside.add_child(stopwatch)
	inside.add_child(WimiUiFactory.button("Show a toast", func() -> void: _toasts.push("Saved at %s" % WimiNumberFormat.clock(14, 5))))
	inside.add_child(WimiUiFactory.button("Open a long dialog", _open_dialog))
	return inside.get_parent() as Control


func _open_dialog() -> void:
	if _dialog == null:
		_dialog = AcceptDialog.new()
		_dialog.title = "Credits"
		var body := WimiDialogFit.body(_dialog, 420.0)
		for i in 40:
			var line := Label.new()
			line.text = "Line %d - the body scrolls; the buttons stay on screen." % (i + 1)
			body.add_child(line)
		add_child(_dialog)
	WimiDialogFit.popup(_dialog)
