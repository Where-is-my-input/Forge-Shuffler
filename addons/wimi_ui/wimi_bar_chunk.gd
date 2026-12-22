class_name WimiBarChunk
extends Control
## A piece of an HP bar in its own colour, from one value to another: what a move is
## about to take or give. A child of the bar, a ProgressBar or a WimiStatusBar
## (slanted ends and all), which it fills by itself; it lies over the bar's fill.
##
##   var chunk := WimiBarChunk.new()
##   hp_bar.add_child(chunk)
##   chunk.show_range(hp_bar.value, hp_bar.value - 12)   # what this card would take
##   chunk.clear()

## A piece the bar is about to lose (`to_value` below `from_value`), over its fill.
@export var loss_color: Color = Color(1.0, 0.93, 0.8, 0.75):
	set(value):
		loss_color = value
		queue_redraw()
## A piece it is about to gain, over its empty part.
@export var gain_color: Color = Color(0.6, 1.0, 0.6, 0.75):
	set(value):
		gain_color = value
		queue_redraw()

## The piece runs from this value to `to_value` (nothing shows when equal).
var from_value: float = 0.0
var to_value: float = 0.0
## The bar it is a piece of: its parent.
var bar: Range = null


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _ready() -> void:
	bar = get_parent() as Range
	if bar == null:
		push_error("%s: a child of the bar (a ProgressBar or a WimiStatusBar), not of %s" % [name, get_parent()])
		return
	bar.changed.connect(queue_redraw)


## Shows the piece between two of the bar's values.
func show_range(from: float, to: float) -> void:
	from_value = from
	to_value = to
	visible = not is_equal_approx(from, to)
	queue_redraw()


func clear() -> void:
	show_range(0.0, 0.0)


## Where the piece is drawn, in the bar's own coordinates: its four corners from the
## top left, clockwise.
func outline() -> PackedVector2Array:
	var low := edge_at(minf(from_value, to_value))
	var high := edge_at(maxf(from_value, to_value))
	var height := _height()
	return PackedVector2Array([Vector2(low.x, 0.0), Vector2(high.x, 0.0), Vector2(high.y, height), Vector2(low.y, height)])


## Where the bar's fill ends at `value`: x at its top, y at its bottom, which differ
## in a bar that leans.
func edge_at(value: float) -> Vector2:
	var span := bar.max_value - bar.min_value
	var share := clampf((value - bar.min_value) / span, 0.0, 1.0) if span > 0.0 else 0.0
	var fill := bar.get_theme_stylebox(&"fill")
	if bar is WimiStatusBar:
		# As WimiStatusBar.fill_rect(): the fill keeps all of its slant, however short.
		var track := (bar as WimiStatusBar).track_rect()
		var lean := (fill as WimiShapeBox).slant(track.size.y) if fill is WimiShapeBox else 0.0
		var end := track.position.x + (track.size.x - absf(lean)) * share
		return Vector2(end + maxf(lean, 0.0), end + maxf(-lean, 0.0))
	# As ProgressBar draws it: never narrower than the fill's margins, and 0 is nothing.
	var margins := fill.get_minimum_size().x if fill != null else 0.0
	var filled := roundf((bar.size.x - margins) * share)
	var x := filled + margins if filled > 0.0 else 0.0
	return Vector2(x, x)


func _height() -> float:
	return (bar as WimiStatusBar).track_rect().size.y if bar is WimiStatusBar else bar.size.y


func _draw() -> void:
	if bar == null:
		return
	var points := outline()
	# A piece with no width can't be cut into triangles.
	if points[1].x - points[0].x > 0.01:
		draw_colored_polygon(points, loss_color if to_value < from_value else gain_color)
