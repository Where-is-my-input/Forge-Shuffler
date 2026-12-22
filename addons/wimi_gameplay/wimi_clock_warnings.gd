class_name WimiClockWarnings
extends RefCounted
## When a countdown speaks up before time runs out: one warning as it reaches each of a few
## marks, then a tick on each of the last seconds.
##
##   var clock := WimiClockWarnings.new([60, 30], 10)
##   match clock.read(seconds_left):               # each frame, on every machine
##       WimiClockWarnings.Call.WARNING: say(tr("%d seconds!") % WimiClockWarnings.shown(seconds_left))
##       WimiClockWarnings.Call.TICK: tick_sound.play()
##
## It reads the clock as the player sees it (whole seconds, rounded up), so on a guest it
## follows the snapshots: a clock set back a little repeats nothing, and one that jumps ahead
## still warns, once.

enum Call { NOTHING, WARNING, TICK }

## The marks, in seconds left, in any order.
var marks: Array[int] = []
## The last seconds that tick, one each.
var ticks: int = 0
## The lowest the clock has shown; -1 before the first reading.
var _lowest: int = -1


func _init(warn_at: Array[int] = [60, 30], last_seconds: int = 10) -> void:
	marks = warn_at
	ticks = last_seconds


## The seconds a clock shows with `seconds_left` to go.
static func shown(seconds_left: float) -> int:
	return ceili(maxf(0.0, seconds_left))


## Reads the clock and says what it calls for now. The first reading calls for nothing: who
## joins at 0:45 isn't told of the minute gone by. Nor does zero: that is the game's to say.
func read(seconds_left: float) -> Call:
	var now := shown(seconds_left)
	var before := _lowest
	if before >= 0 and now >= before:
		return Call.NOTHING
	_lowest = now
	if before < 0 or now == 0:
		return Call.NOTHING
	for at in marks:
		if before > at and now <= at:
			return Call.WARNING
	return Call.TICK if now <= ticks else Call.NOTHING


## For the next round: as if never read.
func reset() -> void:
	_lowest = -1
