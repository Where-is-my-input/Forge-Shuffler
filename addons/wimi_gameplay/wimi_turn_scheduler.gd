class_name WimiTurnScheduler
extends RefCounted
## Speed-weighted turn order (ATB style). Every tick each living actor's
## meter grows by its speed; the first to cross THRESHOLD acts and loses
## THRESHOLD (overshoot carries over). Over a fight each actor's share of
## turns converges to its speed relative to the others' (speed 50 acts 2.5x
## as often as speed 20). Ties break by meter, then speed, then id, so the
## order is fully deterministic.
##
##   var turns := WimiTurnScheduler.new({"hero": 50, "slime": 20})
##   var who: Variant = turns.next_actor(["hero", "slime"])
##   var preview := turns.peek_next(["hero", "slime"], 5)
##
## Actors are opaque ids (any hashable Variant). Speeds can change mid-fight
## with set_speed(); dead actors simply stop being passed in.

const THRESHOLD := 1000
const MAX_TICKS_PER_CALL := 100000

var _speed: Dictionary = {}
var _meter: Dictionary = {}


func _init(speed_by_id: Dictionary = {}) -> void:
	for id: Variant in speed_by_id:
		set_speed(id, int(speed_by_id[id]))


func set_speed(id: Variant, speed: int) -> void:
	_speed[id] = maxi(speed, 0)
	if not _meter.has(id):
		_meter[id] = 0


## The next actor among `alive_ids`, advancing the schedule. null when
## `alive_ids` is empty.
func next_actor(alive_ids: Array) -> Variant:
	return _advance(_meter, alive_ids)


## Up to `count` upcoming actors without changing the real schedule.
func peek_next(alive_ids: Array, count: int) -> Array:
	var meters := _meter.duplicate()
	var out: Array = []
	for i in count:
		var actor: Variant = _advance(meters, alive_ids)
		if actor == null:
			break
		out.append(actor)
	return out


## The meter of `id`, 0..THRESHOLD (for a turn gauge).
func meter(id: Variant) -> int:
	return int(_meter.get(id, 0))


func _advance(meters: Dictionary, alive_ids: Array) -> Variant:
	if alive_ids.is_empty():
		return null
	var fastest := 0
	for id: Variant in alive_ids:
		fastest = maxi(fastest, int(_speed.get(id, 0)))
	if fastest <= 0:
		return alive_ids[0]
	for tick in MAX_TICKS_PER_CALL:
		var crossed: Array = []
		for id: Variant in alive_ids:
			meters[id] = int(meters.get(id, 0)) + int(_speed.get(id, 0))
			if int(meters[id]) >= THRESHOLD:
				crossed.append(id)
		if crossed.is_empty():
			continue
		crossed.sort_custom(func(a: Variant, b: Variant) -> bool: return _before(a, b, meters))
		var winner: Variant = crossed[0]
		meters[winner] = int(meters[winner]) - THRESHOLD
		return winner
	return alive_ids[0]


func _before(a: Variant, b: Variant, meters: Dictionary) -> bool:
	if int(meters[a]) != int(meters[b]):
		return int(meters[a]) > int(meters[b])
	var speed_a := int(_speed.get(a, 0))
	var speed_b := int(_speed.get(b, 0))
	if speed_a != speed_b:
		return speed_a > speed_b
	return str(a) < str(b)
