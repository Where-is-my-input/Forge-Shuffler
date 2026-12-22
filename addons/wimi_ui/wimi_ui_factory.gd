class_name WimiUiFactory
extends RefCounted
## Shortcuts for screens built in code: a background, a padded page column,
## labels, buttons and the settings rows of this module, each in one call.
## Everything it makes takes the focus where it should and is styled by the
## theme (see WimiThemeBuilder); nothing plays sounds or names an autoload.
##
##   var column := WimiUiFactory.page(self)
##   column.add_child(WimiUiFactory.label("Options", &"TitleLabel"))
##   column.add_child(WimiUiFactory.cycler("Quality", ["Low", "High"], _on_quality))
##   column.add_child(WimiUiFactory.button("Back", _close))


## A full-rect ColorRect behind everything in `parent` that ignores the mouse.
static func background(parent: Control, color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.name = "Background"
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(rect)
	parent.move_child(rect, 0)
	return rect


## A full-rect page in `parent`: margins of `margin` all round (plus the
## top cutout on a phone, with `safe_top`), and a VBoxContainer inside,
## returned to fill.
static func page(parent: Control, separation: int = 16, margin: int = 32, safe_top: bool = false) -> VBoxContainer:
	var frame := MarginContainer.new()
	frame.name = "Page"
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_constant_override(&"margin_left", margin)
	frame.add_theme_constant_override(&"margin_right", margin)
	frame.add_theme_constant_override(&"margin_bottom", margin)
	var top := margin
	if safe_top and parent.is_inside_tree():
		top += roundi(WimiSafeArea.safe_top(parent))
	frame.add_theme_constant_override(&"margin_top", top)
	parent.add_child(frame)
	var column := VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override(&"separation", separation)
	frame.add_child(column)
	return column


## A Label: `variation` a theme type variation (TitleLabel, MutedLabel...),
## `wrap` for text that wraps at its width.
static func label(text: String, variation: StringName = &"", wrap: bool = false, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var made := Label.new()
	made.text = text
	made.theme_type_variation = variation
	made.horizontal_alignment = align
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return made


## A WimiFitButton (its caption shrinks to fit) calling `on_pressed`.
static func button(text: String, on_pressed: Callable = Callable(), variation: StringName = &"") -> WimiFitButton:
	var made := WimiFitButton.new()
	made.text = text
	made.theme_type_variation = variation
	made.focus_mode = Control.FOCUS_ALL
	if on_pressed.is_valid():
		made.pressed.connect(on_pressed)
	return made


## A WimiCycler titled `title` with `items`, `selected` first, calling
## `on_selected(index)` when it changes.
static func cycler(title: String, items: Array, on_selected: Callable = Callable(), selected: int = 0) -> WimiCycler:
	var made := WimiCycler.new()
	made.title = title
	for item: Variant in items:
		made.add_item(str(item))
	if items.size() > 0:
		made.select(clampi(selected, 0, items.size() - 1))
	if on_selected.is_valid():
		made.item_selected.connect(on_selected)
	return made


## A WimiToggleRow captioned `title`, calling `on_toggled(on)`.
static func toggle(title: String, on_toggled: Callable = Callable(), on: bool = false) -> WimiToggleRow:
	var made := WimiToggleRow.new()
	made.text = title
	made.button_pressed = on
	if on_toggled.is_valid():
		made.toggled.connect(on_toggled)
	return made


## A WimiNumberRow titled `title` from `low` to `high`, at `value`, calling
## `on_changed(value)`.
static func number(title: String, low: int, high: int, value: int, on_changed: Callable = Callable()) -> WimiNumberRow:
	var made := WimiNumberRow.new()
	made.title = title
	made.min_value = low
	made.max_value = high
	made.step = 1
	made.rounded = true
	made.value = value
	if on_changed.is_valid():
		made.value_changed.connect(on_changed)
	return made


## A WimiNumberRow for decimals: `step` sets the places shown (0.1: "4.0"). With
## `big_step`, Shift moves that many steps.
static func decimal(title: String, low: float, high: float, value: float, step: float, on_changed: Callable = Callable(), big_step: float = 1.0) -> WimiNumberRow:
	var made := WimiNumberRow.new()
	made.title = title
	made.min_value = low
	made.max_value = high
	made.step = step
	made.value = value
	made.big_step_multiplier = big_step
	if on_changed.is_valid():
		made.value_changed.connect(on_changed)
	return made


## A WarningPanel: a warning triangle in the theme's WarningLabel colour, then
## `text` (a WarningLabel). The icon is `icon_size` pixels, redrawn when the
## theme changes.
static func warning(text: String, icon_size: int = 24, icon_key: String = "warning") -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "Warning"
	panel.theme_type_variation = &"WarningPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.name = "Row"
	row.add_theme_constant_override(&"separation", maxi(6, icon_size / 2))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	var mark := TextureRect.new()
	mark.name = "Icon"
	mark.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(mark)
	var words := label(text, &"WarningLabel")
	words.name = "Text"
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(words)
	var paint := func() -> void:
		mark.texture = WimiIconFactory.icon(icon_key, words.get_theme_color(&"font_color"), icon_size)
	paint.call()
	panel.theme_changed.connect(paint)
	return panel


## A WimiStatusBar from `low` to `high` at `value`, with `pips` diamonds
## after it (`lit` of them lit).
static func status_bar(value: float, high: float = 100.0, pips: int = 0, lit: int = 0, low: float = 0.0) -> WimiStatusBar:
	var made := WimiStatusBar.new()
	made.min_value = low
	made.max_value = high
	made.value = value
	made.pips = pips
	made.pips_lit = lit
	return made


## Sets `control`'s anchors and its offsets (left, top, right, bottom) in one
## call.
static func anchor(control: Control, left: float, top: float, right: float, bottom: float, offsets: Vector4 = Vector4.ZERO) -> void:
	control.anchor_left = left
	control.anchor_top = top
	control.anchor_right = right
	control.anchor_bottom = bottom
	control.offset_left = offsets.x
	control.offset_top = offsets.y
	control.offset_right = offsets.z
	control.offset_bottom = offsets.w
