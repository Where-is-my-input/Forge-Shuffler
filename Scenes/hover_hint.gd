class_name HoverHint
extends Control
## On a Label or icon with a tooltip_text: its hover text wraps at a readable
## width on a solid dark panel. Godot's own tooltip is one long line on a
## see-through panel, which can't be read over the text under it. A control
## with a script of its own returns HoverHint.panel() from its
## _make_custom_tooltip instead.

## The hover text's width, in the game's 1152×648 view.
const WIDTH: float = 300.0
const BACKGROUND: Color = Color(0.06, 0.04, 0.04, 0.96)


func _make_custom_tooltip(for_text: String) -> Object:
	return panel(for_text)


## The panel with the wrapped text.
static func panel(for_text: String) -> PanelContainer:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = BACKGROUND
	style.set_corner_radius_all(4)
	style.set_content_margin_all(6.0)
	var shown: PanelContainer = PanelContainer.new()
	shown.add_theme_stylebox_override("panel", style)
	var label: Label = Label.new()
	label.text = for_text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(WIDTH, 0.0)
	shown.add_child(label)
	return shown
