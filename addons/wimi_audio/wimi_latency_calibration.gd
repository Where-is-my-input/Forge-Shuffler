class_name WimiLatencyCalibration
extends RefCounted
## The sums of a latency calibration, for a rhythm or parry game: a beat a second, the
## moments at which the player pressed, and the compensation those ask for. Numbers only;
## the game's screen plays and shows the beats:
##
##   var calibration := WimiLatencyCalibration.new(clock_ms() + 2000.0)
##   # a sound and a flash at calibration.time_of(i), for i in calibration.beats
##   calibration.press(clock_ms())              # each press, with no compensation on it
##   # after the last beat
##   if calibration.verdict() == WimiLatencyCalibration.Verdict.OK:
##       settings.offset_ms = calibration.proposal_ms()     # judge presses at time - offset_ms
##
## Times are milliseconds of the game's clock, without the compensation in use: what is
## proposed doesn't depend on it. The middle value is taken, so a beat missed or a press lost
## changes nothing.

## FEW: too few presses to measure. SCATTERED: no rhythm in them (or a button hammered).
enum Verdict { OK, FEW, SCATTERED }

## Between one beat and the next.
var beat_ms: float = 1000.0
## All the beats, and how many of the first are only for getting the rhythm.
var beats: int = 12
var warmup: int = 3
## A press farther than this from a beat wasn't meant for it.
var max_distance_ms: float = 350.0
## With fewer beats pressed than this there is nothing to measure.
var min_presses: int = 5
## The typical distance from the middle value above which there is no rhythm.
var max_spread_ms: float = 60.0
## What the game will compensate. A common keyboard and monitor are near zero; a television out of its
## game mode is past 100 ms. Below zero is for who presses before the beat.
var min_offset_ms: int = -100
var max_offset_ms: int = 250

## When the first beat is.
var start_ms: float = 0.0
## Beat -> how far its press was, ms, after it above zero. Never one of the warm-up's.
var _deltas: Dictionary[int, float] = {}
## Presses among the beats that count which served none: too far, or a second one.
var _strays: int = 0


func _init(first_beat_ms: float = 0.0) -> void:
	start_ms = first_beat_ms


func time_of(beat: int) -> float:
	return start_ms + beat * beat_ms


## Notes a press and says which beat it is for, -1 for none. Only a beat's first counts.
func press(time_ms: float) -> int:
	var beat := roundi((time_ms - start_ms) / beat_ms)
	if beat < 0 or beat >= beats:
		return -1
	var delta := time_ms - time_of(beat)
	var near := absf(delta) <= max_distance_ms
	if beat >= warmup:
		if near and not _deltas.has(beat):
			_deltas[beat] = delta
		else:
			_strays += 1
	return beat if near else -1


func verdict() -> Verdict:
	# Who hammers the button always has a press near each beat.
	if _strays * 2 > _deltas.size() and _strays >= min_presses:
		return Verdict.SCATTERED
	if _deltas.size() < min_presses:
		return Verdict.FEW
	return Verdict.SCATTERED if _spread_ms() > max_spread_ms else Verdict.OK


## How long after (+) or before (-) the beat the player presses.
func measured_ms() -> int:
	return roundi(_median(_deltas.values()))


## The compensation to offer: that, within what the game accepts.
func proposal_ms() -> int:
	return clampi(measured_ms(), min_offset_ms, max_offset_ms)


func _spread_ms() -> float:
	var middle := _median(_deltas.values())
	return _median(_deltas.values().map(func(delta: float) -> float: return absf(delta - middle)))


static func _median(values: Array) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	var half := sorted.size() >> 1
	var upper: float = sorted[half]
	if sorted.size() % 2 == 1:
		return upper
	var lower: float = sorted[half - 1]
	return (lower + upper) * 0.5
