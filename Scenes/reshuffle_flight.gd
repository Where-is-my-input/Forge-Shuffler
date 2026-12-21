class_name ReshuffleFlight
extends Node2D
## A reshuffle, shown: a few card backs hopping from the discard pile to the
## deck. The cards themselves are already there (Player.reshuffle); this only
## draws, one node for the whole flight.

## From the first back leaving to the last one landing.
const SECONDS: float = 0.42
const BACKS: int = 5
## Each back leaves this share of a back's own flight after the one before.
const STAGGER: float = 0.18
## How high the backs hop, in pixels.
const ARC: float = 70.0
const TILT: float = 0.35
const DECK_ART: Texture2D = preload("res://Art/deck2.png")
## The front card of the deck's picture, and the scale the pile is drawn at.
const BACK_REGION: Rect2 = Rect2(0, 134, 727, 1133)
const BACK_SCALE: float = 0.108451

## 0 to 1 while the backs fly.
var progress: float = 0.0:
	set = setProgress

var _from: Vector2
var _to: Vector2
var _tween: Tween


func _ready() -> void:
	visible = false


## Sends the backs from `from` to `to`, then calls `landed`.
func fly(from: Vector2, to: Vector2, landed: Callable) -> void:
	clear()
	_from = from
	_to = to
	progress = 0.0
	visible = true
	_tween = create_tween()
	_tween.tween_property(self, "progress", 1.0, SECONDS)
	_tween.tween_callback(hide)
	_tween.tween_callback(landed)


## Takes the backs away at once.
func clear() -> void:
	if _tween != null:
		_tween.kill()
	visible = false


func setProgress(value: float) -> void:
	progress = value
	queue_redraw()


## How far along its own flight a back is, 0 to 1.
func backProgress(index: int) -> float:
	return clampf(progress * (1.0 + STAGGER * (BACKS - 1)) - STAGGER * index, 0.0, 1.0)


func _draw() -> void:
	var drawn: Vector2 = BACK_REGION.size * BACK_SCALE
	for index: int in BACKS:
		var along: float = backProgress(index)
		if along <= 0.0 or along >= 1.0:
			continue
		var at: Vector2 = _from.lerp(_to, smoothstep(0.0, 1.0, along)) + Vector2.UP * sin(PI * along) * ARC
		draw_set_transform(at, -TILT * sin(PI * along))
		draw_texture_rect_region(DECK_ART, Rect2(-drawn / 2.0, drawn), BACK_REGION)
