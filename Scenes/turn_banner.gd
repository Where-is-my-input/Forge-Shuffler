class_name TurnBanner
extends PanelContainer
## "Your turn": shown over the battle each time a hand is dealt, and gone by
## itself. It only tells: it takes no mouse and nothing waits for it.

const FADE_IN: float = 0.12
const HOLD: float = 0.7
const FADE_OUT: float = 0.25

var _tween: Tween


func _ready() -> void:
	visible = false


## Shows the banner from the start, for FADE_IN + `hold` + FADE_OUT seconds.
func announce(hold: float = HOLD) -> void:
	clear()
	visible = true
	modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, FADE_IN)
	_tween.tween_interval(hold)
	_tween.tween_property(self, "modulate:a", 0.0, FADE_OUT)
	_tween.tween_callback(hide)


## Takes it away at once: the turn is over before the banner is.
func clear() -> void:
	if _tween != null:
		_tween.kill()
	visible = false
