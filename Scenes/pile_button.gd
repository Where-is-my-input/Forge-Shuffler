class_name PileButton
extends TextureButton
## A pile's picture on the table: the deck's or the discard pile's. Cards are
## dealt from its middle and land on it, which it shows with a small bump.

## How much bigger the pile gets when a card lands on it, and for how long.
const BUMP: float = 0.08
const BUMP_SECONDS: float = 0.16

var _restPosition: Vector2
var _restScale: Vector2
var _bump: Tween


func _ready() -> void:
	_restPosition = position
	_restScale = scale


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
