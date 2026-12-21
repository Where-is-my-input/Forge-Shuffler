class_name WimiStatusBar
extends Range
## An HP / status bar: a (slanted) track, a fill that runs to `value`, and a
## row of small diamond pips after it (charges, lives, stocks). Drawn from the
## theme type StatusBar (WimiThemeBuilder makes it): styleboxes `background`
## and `fill`, colours `pip_color` (lit) and `pip_off_color`, constants
## `pip_size` and `pip_gap`. A WimiShapeBox fill keeps its slanted end as the
## bar empties.
##
##   var hp := WimiStatusBar.new()
##   hp.max_value = 100
##   hp.value = 72
##   hp.pips = 3
##   hp.pips_lit = 1

## The theme type the bar is drawn from.
const TYPE := &"StatusBar"

## How many pips follow the bar. 0: none, the bar takes the whole width.
@export var pips: int = 0:
	set(value):
		pips = maxi(0, value)
		update_minimum_size()
		queue_redraw()
## How many of them are lit, from the left.
@export var pips_lit: int = 0:
	set(value):
		pips_lit = value
		queue_redraw()


func _init() -> void:
	theme_type_variation = TYPE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	value_changed.connect(func(_value: float) -> void: queue_redraw())
	changed.connect(queue_redraw)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		update_minimum_size()
		queue_redraw()


func _get_minimum_size() -> Vector2:
	var height := float(get_theme_constant(&"pip_size")) if pips > 0 else 0.0
	var background := get_theme_stylebox(&"background")
	if background != null:
		height = maxf(height, background.get_minimum_size().y)
	return Vector2(pip_room() + 24.0, maxf(height, 6.0))


## The width the pips take at the right end, gap included.
func pip_room() -> float:
	if pips <= 0:
		return 0.0
	var pip := float(get_theme_constant(&"pip_size"))
	var gap := float(get_theme_constant(&"pip_gap"))
	return pips * (pip + gap)


## The bar's track, left of the pips.
func track_rect() -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(maxf(size.x - pip_room(), 0.0), size.y))


## The share of the track the fill takes, 0 to 1.
func ratio() -> float:
	var span := max_value - min_value
	return clampf((value - min_value) / span, 0.0, 1.0) if span > 0.0 else 0.0


## The rect the fill is drawn in for the current value. A slanted fill keeps
## its full slant, so a nearly empty bar still shows a sliver.
func fill_rect() -> Rect2:
	var track := track_rect()
	var lean := 0.0
	var fill := get_theme_stylebox(&"fill")
	if fill is WimiShapeBox:
		lean = absf((fill as WimiShapeBox).slant(track.size.y))
	var width := lean + (track.size.x - lean) * ratio()
	return Rect2(track.position, Vector2(width, track.size.y))


## The centre of pip `index`.
func pip_center(index: int) -> Vector2:
	var pip := float(get_theme_constant(&"pip_size"))
	var gap := float(get_theme_constant(&"pip_gap"))
	return Vector2(track_rect().end.x + gap + pip * 0.5 + index * (pip + gap), size.y * 0.5)


func _draw() -> void:
	var track := track_rect()
	var background := get_theme_stylebox(&"background")
	if background != null and track.size.x > 0.0:
		draw_style_box(background, track)
	var fill := get_theme_stylebox(&"fill")
	if fill != null and ratio() > 0.0:
		draw_style_box(fill, fill_rect())
	var pip := float(get_theme_constant(&"pip_size"))
	var lit := get_theme_color(&"pip_color")
	var off := get_theme_color(&"pip_off_color")
	for i in pips:
		draw_diamond(self, pip_center(i), pip, lit if i < pips_lit else off, i < pips_lit)


## A diamond `size` across centred on `center`: filled, or a 1.5 px outline.
static func draw_diamond(canvas: CanvasItem, center: Vector2, size: float, color: Color, filled: bool) -> void:
	var r := size * 0.5
	var points := PackedVector2Array([center + Vector2(0, -r), center + Vector2(r, 0), center + Vector2(0, r), center + Vector2(-r, 0)])
	if filled:
		canvas.draw_colored_polygon(points, color)
	else:
		points.append(points[0])
		canvas.draw_polyline(points, color, 1.5, true)
