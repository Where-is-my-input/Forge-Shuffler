class_name PopText
extends Label
## A word or number that jumps up from a hit, rises and fades: "−6", "+3",
## "Miss", "×2!". It only tells: it takes no mouse, nothing waits for it, and it
## frees itself. HitPops makes them and keeps them off each other.

## How long one is on screen, and how far up it goes, in pixels.
const SECONDS: float = 0.95
const RISE: float = 42.0
## It jumps in from START to PEAK of its size, then settles.
const START: float = 0.5
const PEAK: float = 1.2
const GROW_SECONDS: float = 0.07
const SETTLE_SECONDS: float = 0.12
const FADE_SECONDS: float = 0.3
const OUTLINE: int = 14
## Saying something new while it's still up, it only nudges up to this size.
const NUDGE: float = 1.12

## Where it started from: the others keep off that, not off where it is by now,
## since a later one rises as far.
var start: Vector2 = Vector2.ZERO:
	set = setStart

var _jump: Tween
var _way: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_color_override(&"font_outline_color", Color.BLACK)
	add_theme_constant_override(&"outline_size", OUTLINE)


## What it says and how. Then place it by its `start` and box(), and rise().
func say(words: String, color: Color, font_size: int) -> void:
	text = words
	add_theme_color_override(&"font_color", color)
	add_theme_font_size_override(&"font_size", font_size)
	size = get_minimum_size()
	pivot_offset = size / 2.0


## Where it starts from: its top left corner.
func setStart(at: Vector2) -> void:
	start = at
	position = at


## All the room it takes where it starts: itself at its PEAK.
func box() -> Rect2:
	var edge: Vector2 = size * (PEAK - 1.0) / 2.0
	return Rect2(start - edge, size + edge * 2.0)


## Jumps in, goes up, fades and is gone.
func rise() -> void:
	scale = Vector2.ONE * START
	_jump = create_tween()
	_jump.tween_property(self, "scale", Vector2.ONE * PEAK, GROW_SECONDS)
	_jump.tween_property(self, "scale", Vector2.ONE, SETTLE_SECONDS)
	goUp()


## New words while it's still up: from where it is, and as long again.
func sayAgain(words: String) -> void:
	var middle: Vector2 = position + size / 2.0
	text = words
	size = get_minimum_size()
	pivot_offset = size / 2.0
	position = middle - size / 2.0
	modulate.a = 1.0
	_jump.kill()
	_way.kill()
	scale = Vector2.ONE * NUDGE
	_jump = create_tween()
	_jump.tween_property(self, "scale", Vector2.ONE, SETTLE_SECONDS)
	goUp()


## On up to RISE over its start, from wherever it is; then it's gone.
func goUp() -> void:
	_way = create_tween()
	_way.tween_property(self, "position:y", start.y - RISE, SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_way.parallel().tween_property(self, "modulate:a", 0.0, FADE_SECONDS).set_delay(SECONDS - FADE_SECONDS)
	_way.tween_callback(queue_free)
