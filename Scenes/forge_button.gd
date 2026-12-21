class_name ForgeButton
extends WimiFitButton
## One of the forge's buttons under a card: its caption and price always fit,
## the ore's icon after them, and its hover text wraps (HoverHint).


func _make_custom_tooltip(for_text: String) -> Object:
	return HoverHint.panel(for_text)
