extends Control
## Test fixture: something Back dismisses (see WimiBackNavigation).

var dismissed: int = 0


func dismiss() -> void:
	dismissed += 1
	visible = false
