class_name OreFlight
extends Node2D
## Ore flying to its counter: a handful of icons, however much ore it is, one
## after another. It only draws; it says when each one lands.

## At most this many icons, each leaving this long after the one before.
const MOST: int = 6
const STEP: float = 0.09
const SECONDS: float = 0.6
const ICON: int = 42
## They leave at this share of their size, and swing up and apart on the way.
const START_SCALE: float = 0.45
const GROW_SHARE: float = 0.3
const ARC: float = 170.0
const SPREAD: float = 46.0

## How many are flying or have landed, of which this many have landed.
var icons: int = 0
var landed: int = 0
## Seconds since the first one left.
var elapsed: float = 0.0:
	set = setElapsed

## Made once, up front: recolouring the art takes a moment.
@onready var icon: Texture2D = GameTheme.ore_icon(GameTheme.Ore.ORE, ICON)

var _from: Vector2
var _to: Vector2
var _onLanded: Callable
var _tween: Tween


func _ready() -> void:
	visible = false


## Sends `ore` from `from` to `to` after `delay` seconds, as at most MOST icons.
## `on_landed` is called as each lands, with how much of the ore is there by then.
func fly(from: Vector2, to: Vector2, ore: int, delay: float, on_landed: Callable) -> void:
	clear()
	_from = from
	_to = to
	_onLanded = func(count: int) -> void: on_landed.call(BattleRules.int_div(ore * count, icons))
	icons = mini(ore, MOST)
	landed = 0
	elapsed = 0.0
	visible = true
	_tween = create_tween()
	_tween.tween_interval(delay)
	_tween.tween_property(self, "elapsed", leavesAt(icons - 1) + SECONDS, leavesAt(icons - 1) + SECONDS)
	_tween.tween_callback(hide)


## Takes the icons away at once; none of them lands any more.
func clear() -> void:
	if _tween != null:
		_tween.kill()
	icons = 0
	visible = false


func leavesAt(index: int) -> float:
	return STEP * index


func setElapsed(value: float) -> void:
	elapsed = value
	while landed < icons and elapsed >= leavesAt(landed) + SECONDS:
		landed += 1
		_onLanded.call(landed)
	queue_redraw()


## Where an icon is, `along` its way (0 to 1).
func at(index: int, along: float) -> Vector2:
	var side: float = (index % 3 - 1) * SPREAD
	var over: Vector2 = _from.lerp(_to, 0.25) + Vector2(side, side / 2.0 - ARC)
	return _from.lerp(over, along).lerp(over.lerp(_to, along), along)


func _draw() -> void:
	for index: int in icons:
		var along: float = (elapsed - leavesAt(index)) / SECONDS
		if along <= 0.0 or along >= 1.0:
			continue
		var drawn: Vector2 = icon.get_size() * lerpf(START_SCALE, 1.0, minf(along / GROW_SHARE, 1.0))
		# Slow out of the enemy, fast into the counter.
		draw_texture_rect(icon, Rect2(at(index, pow(along, 1.5)) - drawn / 2.0, drawn), false)
