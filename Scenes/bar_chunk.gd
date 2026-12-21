class_name BarChunk
extends Control
## A piece of a ProgressBar drawn in its own colour, from one value to
## another: the damage or heal to come. Make it the bar's first child, filling
## it, so it lies over the bar's fill and under its number. It follows the
## bar's own scale and size.

## A chunk the bar is about to lose (`to` below `from`), over its fill.
@export var loss_color: Color = Color(1.0, 0.93, 0.8, 0.75)
## A chunk it is about to gain, over its empty part.
@export var gain_color: Color = Color(0.6, 1.0, 0.6, 0.75)

## The chunk runs from this value to `to_value` (nothing shows when equal).
var from_value: float = 0.0
var to_value: float = 0.0

@onready var bar: ProgressBar = get_parent() as ProgressBar


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.changed.connect(queue_redraw)
	clear()


## Shows the chunk between two of the bar's values.
func showRange(from: float, to: float) -> void:
	from_value = from
	to_value = to
	visible = not is_equal_approx(from, to)
	queue_redraw()


func clear() -> void:
	showRange(0.0, 0.0)


## Where the chunk is drawn, in the bar's own coordinates.
func chunkRect() -> Rect2:
	var left: float = edgeOf(minf(from_value, to_value))
	return Rect2(left, 0.0, edgeOf(maxf(from_value, to_value)) - left, bar.size.y)


## Where the bar's fill ends at `value`, the way ProgressBar draws it: the
## fill's stylebox is never narrower than its margins, and 0 draws nothing.
func edgeOf(value: float) -> float:
	var margins: float = bar.get_theme_stylebox(&"fill").get_minimum_size().x
	var share: float = clampf(inverse_lerp(bar.min_value, bar.max_value, value), 0.0, 1.0)
	var filled: float = roundf((bar.size.x - margins) * share)
	return filled + margins if filled > 0.0 else 0.0


func _draw() -> void:
	draw_rect(chunkRect(), loss_color if to_value < from_value else gain_color)
