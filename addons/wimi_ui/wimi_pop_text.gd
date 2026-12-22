class_name WimiPopText
extends Label
## A word or number that jumps up from where something happened, rises, fades and
## frees itself: "−6", "+3", "Miss", "×2!". It only tells: it takes no mouse and
## nothing waits for it. WimiPops makes them and keeps them off each other; for one
## alone:
##
##   var name_up := WimiPopText.new()
##   add_child(name_up)
##   name_up.say("Sharper!", Color.GOLD, 40)
##   name_up.start = card.position - name_up.size / 2.0
##   name_up.go()

## How long it is on screen, in seconds, and the part of that it fades in.
@export var seconds: float = 0.95
@export var fade_seconds: float = 0.3
## How far up it goes, in pixels.
@export var rise: float = 42.0
## It jumps in from `from_scale` to `peak_scale` of its size, then settles.
@export var from_scale: float = 0.5
@export var peak_scale: float = 1.2
@export var grow_seconds: float = 0.07
@export var settle_seconds: float = 0.12
## Saying something new while it is still up, it only nudges up to this size.
@export var nudge_scale: float = 1.12

## Where it starts from, its top left corner: the others keep off that, not off
## where it is by now, since a later one rises as far.
var start: Vector2 = Vector2.ZERO:
	set(value):
		start = value
		position = value

var _jump: Tween = null
var _way: Tween = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The words are the caller's, already in the player's language.
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_theme_color_override(&"font_outline_color", Color.BLACK)
	add_theme_constant_override(&"outline_size", 14)


## What it says and how, once it is in the tree. Then set its `start`, and go().
func say(words: String, color: Color, font_size: int) -> void:
	add_theme_color_override(&"font_color", color)
	add_theme_font_size_override(&"font_size", font_size)
	_set_words(words)


## All the room it takes where it starts: itself at its largest.
func box() -> Rect2:
	var edge := size * (maxf(peak_scale, 1.0) - 1.0) / 2.0
	return Rect2(start - edge, size + edge * 2.0)


## Jumps in, goes up, fades and is gone.
func go() -> void:
	_stop()
	scale = Vector2.ONE * from_scale
	_jump = create_tween()
	_jump.tween_property(self, "scale", Vector2.ONE * peak_scale, grow_seconds)
	_jump.tween_property(self, "scale", Vector2.ONE, settle_seconds)
	_go_up()


## New words while it is still up: from where it is, and as long again. A held
## button counts up in one place.
func say_again(words: String) -> void:
	var middle := position + size / 2.0
	_set_words(words)
	position = middle - size / 2.0
	modulate.a = 1.0
	_stop()
	scale = Vector2.ONE * nudge_scale
	_jump = create_tween()
	_jump.tween_property(self, "scale", Vector2.ONE, settle_seconds)
	_go_up()


func _set_words(words: String) -> void:
	text = words
	size = get_minimum_size()
	pivot_offset = size / 2.0


## On up to `rise` over its start, from wherever it is; then it is gone.
func _go_up() -> void:
	_way = create_tween()
	_way.tween_property(self, "position:y", start.y - rise, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_way.parallel().tween_property(self, "modulate:a", 0.0, fade_seconds).set_delay(maxf(seconds - fade_seconds, 0.0))
	_way.tween_callback(queue_free)


func _stop() -> void:
	for tween: Tween in [_jump, _way]:
		if tween != null:
			tween.kill()
