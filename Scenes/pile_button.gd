class_name PileButton
extends TextureButton
## A pile's picture on the table: the deck's or the discard pile's. Cards are
## dealt from its middle and land on it, which it shows with a small bump.

## How much bigger the pile gets when a card lands on it, and for how long.
const BUMP: float = 0.08
const BUMP_SECONDS: float = 0.16
## The focus ring's distance from the picture, in the view's pixels.
const RING_GROW: float = 2.0

var _restPosition: Vector2
var _restScale: Vector2
var _bump: Tween
var _ring: StyleBox = GameTheme.focus_ring()


func _ready() -> void:
	_restPosition = position
	_restScale = scale


## The gold ring, while the keys or the pad are on it.
func _draw() -> void:
	if has_focus(true):
		# Its picture is drawn much smaller than it is: the ring isn't.
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE / _restScale)
		draw_style_box(_ring, Rect2(Vector2.ZERO, size * _restScale).grow(RING_GROW))


## The middle of the picture, on screen.
func middle() -> Vector2:
	return get_global_transform() * (size / 2.0)


## A card landed here. Another one landing meanwhile starts it over.
func bump() -> void:
	if _bump != null:
		_bump.kill()
	grow(BUMP)
	_bump = create_tween()
	_bump.tween_method(grow, BUMP, 0.0, BUMP_SECONDS)


## Draws the pile this much bigger, from its middle.
func grow(by: float) -> void:
	scale = _restScale * (1.0 + by)
	position = _restPosition - size * _restScale * by / 2.0
