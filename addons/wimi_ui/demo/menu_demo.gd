extends Control
## wimi_ui menu demo: a WimiMenuStack of screens with a header, crumbs, a
## WimiMenuFooter (help + device hints), a WimiMenuConfirm, a WimiHoldButton,
## a credits list the right stick scrolls, and a grid of WimiIconButtons.
## Back pops; Back on Home moves to Quit; Start jumps to a screen's main
## button. Needs no autoloads.

var _stack: WimiMenuStack
var _footer: WimiMenuFooter
var _title: Label
var _crumb: Label
var _quit: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	WimiFocus.ensure_pad_actions()
	var palette := WimiUiPalette.new()
	palette.accent = Color("f2b45c")
	palette.accent_text = Color("1d1406")
	theme = WimiThemeBuilder.build(palette)
	WimiUiFactory.background(self, palette.background)
	var frame := MarginContainer.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "bottom"]:
		frame.add_theme_constant_override("margin_" + side, 64)
	frame.add_theme_constant_override(&"margin_top", 56)
	add_child(frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	frame.add_child(column)
	_crumb = WimiUiFactory.label("", &"HelpLabel")
	column.add_child(_crumb)
	_title = WimiUiFactory.label("", &"TitleLabel")
	column.add_child(_title)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	_stack = WimiMenuStack.new()
	_stack.custom_minimum_size = Vector2(560, 0)
	body.add_child(_stack)
	_footer = WimiMenuFooter.new()
	column.add_child(_footer)
	var home := _build_home()
	_build_options()
	_build_credits()
	_build_icons()
	_stack.changed.connect(_on_changed)
	_footer.follow(_stack, self)
	_stack.push(home)


func _screen(id: String, title: String, scroll: bool = false) -> WimiMenuScreen:
	var screen := WimiMenuScreen.new()
	screen.name = id
	screen.screen_id = id
	screen.title = title
	screen.add_theme_constant_override(&"separation", 10)
	if scroll:
		var page := ScrollContainer.new()
		page.follow_focus = true
		page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		screen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.add_child(screen)
		_stack.add_child(page)
	else:
		_stack.add_child(screen)
	return screen


func _entry(screen: WimiMenuScreen, text: String, help: String, on_pressed: Callable) -> Button:
	var button := WimiUiFactory.button(text, on_pressed)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	WimiMenuNav.set_help(button, help)
	screen.add_child(button)
	return button


func _build_home() -> WimiMenuScreen:
	var home := _screen("home", "Main menu")
	_entry(home, "Options", "Rows changed with Left / Right, a hold-to-confirm button.", func() -> void: _stack.push(_stack.get_node("options") as WimiMenuScreen))
	_entry(home, "Credits", "A long list: the right stick scrolls it, Up / Down too.", func() -> void: _stack.push(_stack.get_node("CreditsPage/credits") as WimiMenuScreen))
	_entry(home, "Icons", "Icons drawn from SVG strings at runtime, in focusable cells.", func() -> void: _stack.push(_stack.get_node("icons") as WimiMenuScreen))
	_quit = _entry(home, "Quit", "Asks first. Inside the gallery it closes this demo.", _ask_quit)
	home.back_requested.connect(func() -> void: WimiMenuNav.focus(_quit))
	return home


func _build_options() -> void:
	var options := _screen("options", "Options")
	options.hint_jobs = PackedStringArray(["select", "back", "launch:apply"])
	options.add_child(WimiUiFactory.cycler("Difficulty", ["Story", "Normal", "Hard"], Callable(), 1))
	options.add_child(WimiUiFactory.toggle("Vibration", Callable(), true))
	options.add_child(WimiUiFactory.number("Text speed", 1, 10, 5))
	var hold := WimiHoldButton.new()
	hold.text = "Hold to reset options"
	hold.theme_type_variation = &"DangerButton"
	hold.confirmed.connect(func() -> void: _footer.set_status("Options reset."))
	WimiMenuNav.set_help(hold, "Hold Accept (or the mouse) until the bar fills.")
	options.add_child(hold)
	var apply := WimiUiFactory.button("Apply", func() -> void: _stack.pop(), &"PrimaryButton")
	options.add_child(apply)
	options.primary = options.get_path_to(apply)
	options.focus_first = true


func _build_credits() -> void:
	var credits := _screen("credits", "Credits", true)
	credits.get_parent().name = "CreditsPage"
	for i in 30:
		var line := Label.new()
		line.text = "Contributor %d  ·  a long list with no rows" % (i + 1)
		line.theme_type_variation = &"MutedLabel"
		credits.add_child(line)
	var done := _entry(credits, "Done", "Back to the main menu.", func() -> void: _stack.pop())
	credits.primary = credits.get_path_to(done)
	var stick := WimiStickScroll.new()
	stick.scroll = credits.get_parent() as ScrollContainer
	stick.scope = self
	add_child(stick)


func _build_icons() -> void:
	var icons := _screen("icons", "Icons")
	icons.hint_jobs = PackedStringArray(["select", "back"])
	var grid := HBoxContainer.new()
	grid.set_meta(WimiMenuNav.ROW_META, true)
	grid.add_theme_constant_override(&"separation", 10)
	icons.add_child(grid)
	var keys := ["play", "heart", "bolt", "lock", "reset", "close"]
	for i in keys.size():
		var cell := WimiIconButton.new()
		cell.custom_minimum_size = Vector2(80, 96)
		cell.configure(keys[i], String(keys[i]).capitalize(), str(i + 1), "")
		if keys[i] == "lock":
			cell.set_state("Locked", true)
		cell.pressed.connect(func() -> void: _footer.set_status("%s pressed" % String(keys[i]).capitalize()))
		grid.add_child(cell)
	_entry(icons, "Done", "Back to the main menu.", func() -> void: _stack.pop())


func _ask_quit() -> void:
	WimiMenuConfirm.ask(self, "Quit?", "Inside the gallery this closes the demo.", "Quit", _quit_now, "Stay").show_hints()


func _quit_now() -> void:
	if get_tree().current_scene == self:
		get_tree().quit()
		return
	# Opened by something else (the gallery): step aside and let its own Back
	# close the demo.
	_stack.visible = false
	var back := InputEventAction.new()
	back.action = &"ui_cancel"
	back.pressed = true
	Input.parse_input_event(back)


func _on_changed(screen: WimiMenuScreen) -> void:
	_title.text = screen.display_title()
	_crumb.text = _stack.crumb()
