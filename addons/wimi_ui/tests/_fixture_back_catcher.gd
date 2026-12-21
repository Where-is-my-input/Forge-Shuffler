extends Node
## Test fixture: a game's own Back key further down the line (a pause key,
## say). Counts the ui_cancel presses that reach it unhandled.

var caught: int = 0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		caught += 1
