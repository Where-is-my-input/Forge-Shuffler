class_name WimiPop3D
extends Label3D
## A word or number that pops up over something in a 3D world and frees itself: "+100",
## "Miss", the damage of a hit. It faces the camera, collides with nothing and nothing
## waits for it. (wimi_ui's WimiPops does the same on a flat screen.) It floats up and fades, or is
## tossed and falls out of the view:
##
##   WimiPop3D.pop(world, "+%d" % points, hit.position + Vector3.UP * 0.25, Color.GOLD)
##   WimiPop3D.toss(world, str(damage), enemy.global_position, Color.WHITE, 56)
##
## Both give the label back, to set a font or an outline colour on, or to change how it
## moves before its first frame.

## How long it floats, in seconds, and the part of that it fades in.
@export var seconds: float = 0.95
@export var fade_seconds: float = 0.5
## How far up it floats, in metres.
@export var rise: float = 0.6
## Tossed, in metres a second: it falls by `gravity` more every second. Not tossed when zero.
@export var velocity: Vector3 = Vector3.ZERO
@export var gravity: float = 5.9
## Tossed, it goes once no camera sees it, or after this long at most.
@export var longest: float = 8.0

var _start: Vector3 = Vector3.ZERO
var _alpha: float = 1.0
var _outline_alpha: float = 1.0
var _age: float = 0.0
var _seen: bool = false


func _init() -> void:
	# The words are the caller's, already in the player's language.
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	outline_size = 12


## One that floats up from `at` (in the world) and fades, a child of `parent`, which it
## then follows. `spread`: up to this far to the side, so that several at once from one
## place can be read. Null when `parent` isn't in the tree.
static func pop(parent: Node, words: String, at: Vector3, color: Color, letters: int = 48, spread: float = 0.0) -> WimiPop3D:
	if parent == null or not parent.is_inside_tree():
		return null
	var popped := WimiPop3D.new()
	popped.text = words
	popped.font_size = letters
	popped.modulate = color
	parent.add_child(popped)
	popped.global_position = at + Vector3(randf_range(-spread, spread), 0.0, randf_range(-spread, spread))
	return popped


## One thrown up and a little to some side, that falls, through anything in its way, until it is
## out of sight.
static func toss(parent: Node, words: String, at: Vector3, color: Color, letters: int = 48, up: float = 2.0, side: float = 0.7) -> WimiPop3D:
	var tossed := pop(parent, words, at, color, letters)
	if tossed != null:
		tossed.velocity = Vector3(randf_range(-side, side), up * randf_range(0.8, 1.2), randf_range(-side, side))
	return tossed


func _process(delta: float) -> void:
	if _age == 0.0:
		_start = position
		_alpha = modulate.a
		_outline_alpha = outline_modulate.a
	_age += delta
	if velocity != Vector3.ZERO:
		_fall()
		return
	var along := clampf(_age / maxf(seconds, 0.001), 0.0, 1.0)
	position = _start + Vector3.UP * rise * sin(along * PI / 2.0)
	var left := clampf((seconds - _age) / maxf(fade_seconds, 0.001), 0.0, 1.0)
	modulate.a = _alpha * left
	outline_modulate.a = _outline_alpha * left
	if _age >= seconds:
		queue_free()


func _fall() -> void:
	position = _start + velocity * _age + Vector3.DOWN * gravity * _age * _age / 2.0
	var camera := get_viewport().get_camera_3d()
	var sees := camera != null and camera.is_position_in_frustum(global_position)
	# Gone below the edge, not only started out of sight.
	if _age >= longest or (_seen and not sees and velocity.y < gravity * _age):
		queue_free()
	_seen = _seen or sees
