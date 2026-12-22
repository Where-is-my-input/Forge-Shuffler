class_name ForgeButton
extends WimiFitButton
## One of the forge's buttons under a card: its caption and price always fit,
## the ore's icon after them, and its hover text wraps (WimiHoverTip). Greyed out it
## still says when it was pressed or let go, which a disabled Button keeps quiet.

## Pressed while greyed out: once per press.
signal refused
## Let go of, grey or not. Unlike button_up, which also comes the moment the button
## goes grey under the press, as the last ore is spent.
signal letGo


func _ready() -> void:
	super()
	button_up.connect(released)


func released() -> void:
	if !disabled:
		letGo.emit()


## The mouse's left button, or the accept key or pad button with the focus here.
## (Called before the Button's own handling: a press that turns it grey isn't
## refused.)
func _gui_input(event: InputEvent) -> void:
	if !disabled:
		return
	var click: InputEventMouseButton = event as InputEventMouseButton
	var left: bool = click != null && click.button_index == MOUSE_BUTTON_LEFT
	if (left && click.pressed) || event.is_action_pressed(&"ui_accept"):
		refused.emit()
	elif left || event.is_action_released(&"ui_accept"):
		letGo.emit()


func _make_custom_tooltip(for_text: String) -> Object:
	return WimiHoverTip.panel(for_text, self)
