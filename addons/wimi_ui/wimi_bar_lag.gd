class_name WimiBarLag
extends WimiBarChunk
## What an HP bar has just lost: the bar is at its new value at once, and the piece it
## lost stays in a lighter colour for a moment, then drains away. Two hits at once
## show as one piece, and a heal covers it. A child of the bar, before its other
## WimiBarChunk (what a move would do next), so that one lies on top.
##
##   var lag := WimiBarLag.new()
##   hp_bar.add_child(lag)
##   var before := hp_bar.value
##   hp_bar.value = hp
##   lag.fall_from(before)

## How long the whole piece stays, and then takes to drain.
@export var hold_seconds: float = 0.3
@export var drain_seconds: float = 0.35

var _drain: Tween = null


func _ready() -> void:
	super()
	if bar != null:
		bar.value_changed.connect(_bar_moved)


## The bar just fell from `from` to where it is now. Whatever was still draining stays
## part of the piece.
func fall_from(from: float) -> void:
	var top := maxf(from, from_value) if visible else from
	_stop()
	if top <= bar.value:
		clear()
		return
	show_range(top, bar.value)
	_drain = create_tween()
	_drain.tween_method(_drain_to, top, bar.value, drain_seconds).set_delay(hold_seconds) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_drain.tween_callback(clear)


## Nothing to show any more: another fight, another enemy on the same bar.
func reset() -> void:
	_stop()
	clear()


func _drain_to(top: float) -> void:
	show_range(maxf(top, to_value), to_value)


## A heal fills the bar at once, over whatever was still draining.
func _bar_moved(value: float) -> void:
	if value > to_value and from_value > to_value:
		show_range(maxf(from_value, value), value)


func _stop() -> void:
	if _drain != null:
		_drain.kill()
