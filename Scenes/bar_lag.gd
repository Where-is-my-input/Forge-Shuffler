class_name BarLag
extends BarChunk
## What an HP bar has just lost: the bar's fill is at its new value at once, and
## the piece it lost stays in a lighter colour for a moment, then drains away.
## Under the bar's other BarChunk, which shows what a card would do next.

## How long the whole piece stays, and then takes to drain.
const HOLD_SECONDS: float = 0.3
const DRAIN_SECONDS: float = 0.35

var _drain: Tween


func _ready() -> void:
	super()
	bar.value_changed.connect(barMoved)


## The bar just fell from `from` to where it is now. Whatever was still draining
## stays part of the piece: two hits at once show as one.
func fallFrom(from: float) -> void:
	var top: float = maxf(from, from_value)
	stop()
	if top <= bar.value:
		clear()
		return
	showRange(top, bar.value)
	_drain = create_tween()
	_drain.tween_method(drainTo, top, bar.value, DRAIN_SECONDS).set_delay(HOLD_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_drain.tween_callback(clear)


func drainTo(top: float) -> void:
	showRange(maxf(top, to_value), to_value)


## A heal fills the bar at once, over whatever was still draining.
func barMoved(value: float) -> void:
	if value > to_value and from_value > to_value:
		showRange(maxf(from_value, value), value)


## Nothing to show any more.
func reset() -> void:
	stop()
	clear()


func stop() -> void:
	if _drain != null:
		_drain.kill()
