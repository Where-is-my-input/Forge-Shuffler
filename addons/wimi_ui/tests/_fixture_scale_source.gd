extends Node
## Test fixture: a settings node holding a HUD scale (see WimiHudScale).

signal hud_scale_changed(value: float)

var hud_scale: float = 1.0


func set_scale_value(value: float) -> void:
	hud_scale = value
	hud_scale_changed.emit(value)
