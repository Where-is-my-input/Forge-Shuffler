class_name ForgeButton
extends WimiFitButton
## One of the forge's buttons under a card: its caption and price always fit,
## the ore's icon after them, and its hover text wraps (WimiHoverTip). Greyed out it
## still says when it was pressed or let go (WimiRefusedPress), which a disabled
## Button keeps quiet.

## Pressed while greyed out: once per press.
signal refused
## Let go of, grey or not. Unlike button_up, which also comes the moment the button
## goes grey under the press, as the last ore is spent.
signal letGo


func _ready() -> void:
	super()
	var refusal: WimiRefusedPress = WimiRefusedPress.new()
	refusal.refused.connect(refused.emit)
	refusal.let_go.connect(letGo.emit)
	add_child(refusal)


func _make_custom_tooltip(for_text: String) -> Object:
	return WimiHoverTip.panel(for_text, self)
