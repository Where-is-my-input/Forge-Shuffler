class_name SlashMark
extends Node2D
## The mark of the enemy's blow: a curved stroke drawn across the view in a tenth
## of a second, gone from its tail up just after. Red when it hurts you, the
## shield's colour when your block takes all of it, thin and pale when it misses.

const DRAW_SECONDS: float = 0.1
const HOLD_SECONDS: float = 0.05
const LEAVE_SECONDS: float = 0.16
const OUTLINE_COLOR: Color = Color(0.05, 0.01, 0.02)
## The outline shows this far out on each side.
const OUTLINE: float = 5.0
## The light core's share of the stroke's width.
const CORE: float = 0.38
const POINTS: int = 24
## How thin its ends get, of its width: any thinner and they break up into dots.
const TIP: float = 0.05

var _lines: Array[Line2D] = []
var _from: Vector2
var _bend: Vector2
var _to: Vector2
var _sweep: Tween


func _ready() -> void:
	var taper: Curve = Curve.new()
	taper.add_point(Vector2(0.0, TIP))
	taper.add_point(Vector2(0.6, 1.0))
	taper.add_point(Vector2(1.0, TIP))
	for i: int in 3:
		var line: Line2D = Line2D.new()
		line.width_curve = taper
		line.antialiased = true
		add_child(line)
		_lines.append(line)
	clear()


## Draws a stroke from `from` to `to`, bulging towards `bend`.
func swing(from: Vector2, bend: Vector2, to: Vector2, width: float, color: Color) -> void:
	clear()
	_from = from
	_bend = bend
	_to = to
	_lines[0].default_color = OUTLINE_COLOR
	_lines[0].width = width + OUTLINE * 2.0
	_lines[1].default_color = color
	_lines[1].width = width
	_lines[2].default_color = color.lerp(Color.WHITE, 0.7)
	_lines[2].width = width * CORE
	visible = true
	_sweep = create_tween()
	_sweep.tween_method(drawUpTo, 0.0, 1.0, DRAW_SECONDS)
	_sweep.tween_interval(HOLD_SECONDS)
	_sweep.tween_method(drawFrom, 0.0, 1.0, LEAVE_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_sweep.tween_callback(clear)


func clear() -> void:
	if _sweep != null:
		_sweep.kill()
	visible = false


func drawUpTo(head: float) -> void:
	drawPart(0.0, head)


func drawFrom(tail: float) -> void:
	drawPart(tail, 1.0)


## The stroke from `tail` to `head`, of 0 to 1 along it.
func drawPart(tail: float, head: float) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	if head - tail > 0.01:
		for i: int in POINTS:
			var along: float = lerpf(tail, head, float(i) / (POINTS - 1))
			points.append(_from.lerp(_bend, along).lerp(_bend.lerp(_to, along), along))
	for line: Line2D in _lines:
		line.points = points
