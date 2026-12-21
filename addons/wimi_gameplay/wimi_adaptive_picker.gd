class_name WimiAdaptivePicker
extends RefCounted
## Picks a boss's (or AI's) next move from a weighted pool that learns: a
## move that landed gains weight, one that missed loses it, and the same move
## is not picked twice in a row when there is a choice.
##
##   var picker := WimiAdaptivePicker.new(["slash", "dash", "fireball"], 1234)
##   var move: Variant = picker.next_move()
##   picker.report(hit)   # after the move resolved

## Weight gained on a hit and lost on a miss.
var reward := 1.0
var penalty := 0.5
## Weights stay within these bounds.
var min_weight := 0.25
var max_weight := 5.0
## Avoid repeating the last move when another has weight.
var avoid_repeat := true

var _moves: Array = []
var _weights: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _last: Variant = null


func _init(moves: Array = [], seed_value: int = 0) -> void:
	_moves = moves.duplicate()
	for move: Variant in _moves:
		_weights[move] = 1.0
	if seed_value != 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()


## The next move, or null with no moves.
func next_move() -> Variant:
	if _moves.is_empty():
		return null
	var pool := _moves.duplicate()
	if avoid_repeat and pool.size() > 1 and _last != null:
		pool.erase(_last)
	var total := 0.0
	for move: Variant in pool:
		total += float(_weights[move])
	var roll := _rng.randf() * total
	for move: Variant in pool:
		roll -= float(_weights[move])
		if roll <= 0.0:
			_last = move
			return move
	_last = pool[-1]
	return _last


## Tells the picker whether the last move worked.
func report(hit: bool) -> void:
	if _last == null:
		return
	var weight := float(_weights[_last]) + (reward if hit else -penalty)
	_weights[_last] = clampf(weight, min_weight, max_weight)


func weight(move: Variant) -> float:
	return float(_weights.get(move, 0.0))
