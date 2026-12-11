extends Control
## On a Label or icon with a tooltip_text: its hover text wraps at a readable
## width on a solid dark panel. Godot's own tooltip is one long line on a
## see-through panel, which can't be read over the text under it.

## The hover text's width, in the game's 1152×648 view.
const WIDTH: float = 300.0
const BACKGROUND: Color = Color(0.06, 0.04, 0.04, 0.96)


func _make_custom_tooltip(for_text: String) -> Object:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = BACKGROUND
	style.set_corner_radius_all(4)
	style.set_content_margin_all(6.0)
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", style)
	var label: Label = Label.new()
	label.text = for_text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(WIDTH, 0.0)
	panel.add_child(label)
	return panel
