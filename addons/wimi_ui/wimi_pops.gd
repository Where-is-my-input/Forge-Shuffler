class_name WimiPops
extends Node2D
## Where a game's hit numbers live: what a hit, a heal or a miss just did, popping up
## where it happened (WimiPopText). One that starts where another is still up goes
## under it, and as all of them rise alike they stay apart until they are gone. Part
## of the game's view: they shake, pause and go away with it.
##
##   var pops := WimiPops.new()
##   view.add_child(pops)
##   pops.pop("−%d" % damage, enemy.position, Color("fff1d0"), WimiPops.size_for(damage, enemy.max_hp))
##   pops.pop(tr("Miss"), enemy.position, Color.GRAY, 36)

## What every pop is like (see WimiPopText).
@export var seconds: float = 0.95
@export var rise: float = 42.0
## The outline round the letters, in pixels.
@export var outline: int = 14


## Pops `words` with its middle at `at`, or its left edge there when `from_left`.
func pop(words: String, at: Vector2, color: Color, font_size: int, from_left: bool = false) -> WimiPopText:
	var others := pops()
	var popped := WimiPopText.new()
	popped.seconds = seconds
	popped.rise = rise
	popped.add_theme_constant_override(&"outline_size", outline)
	add_child(popped)
	popped.say(words, color, font_size)
	popped.start = at - Vector2(0.0 if from_left else popped.size.x / 2.0, popped.size.y / 2.0)
	var box := popped.box()
	var top := box.position.y
	var moved := true
	while moved:
		moved = false
		for other in others:
			if box.intersects(other.box()):
				box.position.y = other.box().end.y
				moved = true
	popped.start += Vector2(0.0, box.position.y - top)
	popped.go()
	return popped


## The font size for a number that is `amount` of `whole` (a hit of the max HP): from
## `smallest`, next to nothing, up to `largest`, all of it.
static func size_for(amount: float, whole: float, smallest: int = 40, largest: int = 72) -> int:
	return roundi(lerpf(smallest, largest, clampf(amount / whole, 0.0, 1.0) if whole > 0.0 else 1.0))


## Those on screen, the oldest first.
func pops() -> Array[WimiPopText]:
	var out: Array[WimiPopText] = []
	for child in get_children():
		if child is WimiPopText and not child.is_queued_for_deletion():
			out.append(child as WimiPopText)
	return out


## Takes them all away at once.
func clear() -> void:
	for popped in pops():
		popped.queue_free()
