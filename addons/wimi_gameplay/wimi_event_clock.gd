class_name WimiEventClock
extends RefCounted
## Speed-weighted turn order on integer event times. Every actor has the tick
## of its next turn; the smallest tick acts, the clock jumps there, and the
## actor is queued again at clock + delay(speed), where delay = ceil(numerator /
## speed). Nothing carries over between turns, and at equal ticks the lower
## rank goes first (deal the ranks from a seed for a fair, repeatable tie).
##
## It keeps nothing: the ticks live in the game's own state, where they are
## saved, copied, hashed and sent, and every function only reads what it is
## given. Actors are indices into parallel arrays (ticks[i] and ranks[i] are
## actor i's), NOT_QUEUED for one that is out of the queue. Integers only.
##
##   var ticks := PackedInt64Array([WimiEventClock.delay(10), WimiEventClock.delay(8)])
##   var ranks := PackedInt64Array([1, 0])
##   var who := WimiEventClock.next(ticks, ranks)            # 0, at tick 100
##   clock = ticks[who]
##   ticks[who] = clock + WimiEventClock.delay(speeds[who])  # when its turn ends
##
## A speed change counts from the actor's next queueing: queued ticks are never
## moved. WimiTurnScheduler is the other kind, a meter that keeps its own state
## and carries the overshoot over; the README says when to use which.

## The tick of an actor out of the queue: gone, waiting, or acting right now.
const NOT_QUEUED := -1


## Ticks between two turns at `speed`: numerator / speed, rounded up. A speed
## under 1 counts as 1. `numerator` (over 0) sets how fine the clock is.
static func delay(speed: int, numerator: int = 1000) -> int:
	var s := maxi(1, speed)
	@warning_ignore("integer_division")
	var ticks := (numerator + s - 1) / s
	return ticks


## Whether turn `a` comes before turn `b`: the smaller tick, then the smaller rank.
static func before(a_tick: int, a_rank: int, b_tick: int, b_rank: int) -> bool:
	return a_tick < b_tick or (a_tick == b_tick and a_rank < b_rank)


## The actor that acts next, or -1 when nobody is queued. (Equal ticks and
## equal ranks: the lower index.)
static func next(ticks: PackedInt64Array, ranks: PackedInt64Array) -> int:
	var best := -1
	for i in ticks.size():
		if ticks[i] == NOT_QUEUED:
			continue
		if best < 0 or before(ticks[i], ranks[i], ticks[best], ranks[best]):
			best = i
	return best


## Everyone in the queue, in the order they act (one turn each).
static func order(ticks: PackedInt64Array, ranks: PackedInt64Array) -> PackedInt32Array:
	var left := ticks.duplicate()
	var out := PackedInt32Array()
	var who := next(left, ranks)
	while who >= 0:
		out.append(who)
		left[who] = NOT_QUEUED
		who = next(left, ranks)
	return out


## The next `count` turns if nothing changes (no one leaves, enters or changes
## speed): actor, tick, actor, tick... in one flat array, so turn n is at
## [2 * n] and [2 * n + 1]. `delays[i]` is actor i's delay(). Nothing given is
## changed. To count an actor whose turn it is now, pass its next tick
## (clock + its delay) in `ticks`. Empty when nobody is queued.
static func preview(ticks: PackedInt64Array, ranks: PackedInt64Array, delays: PackedInt64Array,
		count: int) -> PackedInt64Array:
	var ahead := ticks.duplicate()
	var out := PackedInt64Array()
	for i in count:
		var who := next(ahead, ranks)
		if who < 0:
			break
		out.append(who)
		out.append(ahead[who])
		ahead[who] += delays[who]
	return out
