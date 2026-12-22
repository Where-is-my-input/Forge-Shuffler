class_name WimiHoverTip
extends Control
## A tooltip that wraps at a readable width on a solid panel. Godot's own is one
## line as long as its text, on a see-through panel. Attach this script to a Label,
## a TextureRect or any control without a script, and set its tooltip_text; a control
## with a script of its own returns panel() from its _make_custom_tooltip:
##
##   func _make_custom_tooltip(for_text: String) -> Object:
##       return WimiHoverTip.panel(for_text, self)
##
## (Its mouse_filter must not be IGNORE, a Label's default, for the mouse to find it.)
## WimiFocusTip shows the same panel for the control a keyboard or a pad focused.
##
## The look comes from the control's theme, type `WimiTip`: the stylebox `panel`, the
## color `font_color`, the font size `font_size`, and the constants `width` (where the
## text wraps) and `min_width` (a short text's panel is as narrow as the text, but never
## narrower than this). WimiThemeBuilder sets the panel and the colour; without them it
## is a near-black panel with white text.

## The theme type the look is read from.
const TYPE := &"WimiTip"
const DEFAULT_WIDTH := 300
const DEFAULT_BACKGROUND := Color(0.06, 0.04, 0.04, 0.96)
const DEFAULT_TEXT := Color.WHITE
const DEFAULT_RADIUS := 4
const DEFAULT_MARGIN := 6.0


func _make_custom_tooltip(for_text: String) -> Object:
	return panel(for_text, self)


## A new panel with `for_text`, wrapped, in the look `from`'s theme gives. The caller
## adds it to the tree, or frees it (Godot does both for a tooltip).
static func panel(for_text: String, from: Control = null) -> PanelContainer:
	var shown := PanelContainer.new()
	shown.add_theme_stylebox_override(&"panel", _box(from))
	var label := Label.new()
	label.name = "Text"
	label.text = for_text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override(&"font_color", _color(from))
	if from != null and from.has_theme_font_size(&"font_size", TYPE):
		label.add_theme_font_size_override(&"font_size", from.get_theme_font_size(&"font_size", TYPE))
	label.custom_minimum_size = Vector2(_text_width(for_text, from), 0.0)
	# A wrapped label's height goes by its width: it has it from the start.
	label.size = label.custom_minimum_size
	shown.add_child(label)
	return shown


static func _box(from: Control) -> StyleBox:
	if from != null and from.has_theme_stylebox(&"panel", TYPE):
		return from.get_theme_stylebox(&"panel", TYPE)
	var margin := Vector2(DEFAULT_MARGIN, DEFAULT_MARGIN)
	return WimiThemeBuilder.box(DEFAULT_BACKGROUND, DEFAULT_RADIUS, Color(0, 0, 0, 0), 0, margin)


static func _color(from: Control) -> Color:
	if from != null and from.has_theme_color(&"font_color", TYPE):
		return from.get_theme_color(&"font_color", TYPE)
	return DEFAULT_TEXT


## How wide the text is: its longest line, between `min_width` and `width`.
static func _text_width(for_text: String, from: Control) -> float:
	var widest := _constant(from, &"width", DEFAULT_WIDTH)
	var font := ThemeDB.fallback_font
	var font_size := ThemeDB.fallback_font_size
	if from != null:
		font = from.get_theme_font(&"font", &"Label")
		font_size = from.get_theme_font_size(&"font_size", TYPE if from.has_theme_font_size(&"font_size", TYPE) else &"Label")
	var own := font.get_multiline_string_size(for_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	return clampf(ceilf(own) + 1.0, minf(_constant(from, &"min_width", 0), widest), widest)


static func _constant(from: Control, item: StringName, fallback: int) -> float:
	if from != null and from.has_theme_constant(item, TYPE):
		return from.get_theme_constant(item, TYPE)
	return fallback
