class_name WimiShake
extends RefCounted
## "No" without a word: a Control shakes from side to side for a moment, and what
## is short of (its number, say) turns red and back. Only how it is drawn moves,
## so nothing in its container is laid out again.
##
##   WimiShake.play(coins_panel, coins_label)
##   WimiShake.stop(coins_panel)   # at rest at once: the screen closes
##
## Played again before it ends, it starts over. For players who asked for less
## shaking, pass a smaller `reach` (0: only the colour), such as
## `comfort.scale_shake(WimiShake.REACH)` with WimiComfortOptions.

const REACH := 9.0
const SWINGS := 3.5
const SECONDS := 0.36
const COLOR := Color("ff6a5a")

const _META := &"_wimi_shake"

var _control: Control
var _tint: CanvasItem
var _color: Color
var _reach: float
var _swings: float
var _tween: Tween
var _was_enabled: bool
var _was_at: Vector2
var _was_color: Color


## Shakes `control` `reach` pixels to each side, `swings` times in `seconds`,
## fading out. `tint` (or null) turns `color` meanwhile.
static func play(control: Control, tint: CanvasItem = null, color: Color = COLOR, reach: float = REACH,
		swings: float = SWINGS, seconds: float = SECONDS) -> void:
	stop(control)
	if not control.is_inside_tree() or seconds <= 0.0:
		return
	var shake := WimiShake.new()
	shake._control = control
	shake._tint = tint
	shake._color = color
	shake._reach = reach
	shake._swings = swings
	shake._was_enabled = control.offset_transform_enabled
	shake._was_at = control.offset_transform_position
	if tint != null:
		shake._was_color = tint.self_modulate
	control.set_meta(_META, shake)
	shake._show(1.0)
	shake._tween = control.create_tween()
	shake._tween.tween_method(shake._show, 1.0, 0.0, seconds)
	shake._tween.tween_callback(WimiShake.stop.bind(control))


## At rest at once, as it was before the shake.
static func stop(control: Control) -> void:
	var shake := _of(control)
	if shake == null:
		return
	control.remove_meta(_META)
	if shake._tween != null:
		shake._tween.kill()
	control.offset_transform_position = shake._was_at
	control.offset_transform_enabled = shake._was_enabled
	if is_instance_valid(shake._tint):
		shake._tint.self_modulate = shake._was_color


static func is_playing(control: Control) -> bool:
	return _of(control) != null


static func _of(control: Control) -> WimiShake:
	return control.get_meta(_META) as WimiShake if control.has_meta(_META) else null


## `left` of the shake, from 1 to 0.
func _show(left: float) -> void:
	_control.offset_transform_enabled = true
	_control.offset_transform_position = _was_at + Vector2.RIGHT * sin((1.0 - left) * _swings * TAU) * _reach * left
	if is_instance_valid(_tint):
		_tint.self_modulate = _was_color.lerp(_color, minf(left * 2.0, 1.0))
