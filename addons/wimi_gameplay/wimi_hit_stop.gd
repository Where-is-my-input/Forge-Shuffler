class_name WimiHitStop
extends RefCounted
## "Hit stop": slow everything down for an instant as a blow lands, for
## impact. Dips Engine.time_scale, waits real time (unaffected by the dip),
## then restores the previous scale. Overlapping pulses extend the stop
## instead of restoring too early.
##
## The game's own clock wins: if anything else sets time_scale during a pulse
## (a pause menu stops it, Resume starts it), the pulse leaves it as it is.
##
##   WimiHitStop.pulse(0.09)          # fire and forget
##   await WimiHitStop.pulse(0.05)    # or wait for it

const DEFAULT_SCALE := 0.05
const DEFAULT_DURATION := 0.09

static var _depth := 0
static var _restore_scale := 1.0
## What the last pulse set time_scale to. Another value there is someone else's.
static var _held_scale := 1.0


## Holds time_scale at `scale` for `duration` real seconds.
static func pulse(duration: float = DEFAULT_DURATION, scale: float = DEFAULT_SCALE) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or duration <= 0.0:
		return
	# The first pulse, or the clock was changed under the one running: this is
	# the scale to go back to.
	if _depth == 0 or Engine.time_scale != _held_scale:
		_restore_scale = Engine.time_scale
	_depth += 1
	Engine.time_scale = minf(Engine.time_scale, scale)
	_held_scale = Engine.time_scale
	await tree.create_timer(duration, true, false, true).timeout
	_depth -= 1
	if _depth == 0 and Engine.time_scale == _held_scale:
		Engine.time_scale = _restore_scale


## Whether a pulse is running.
static func is_active() -> bool:
	return _depth > 0
