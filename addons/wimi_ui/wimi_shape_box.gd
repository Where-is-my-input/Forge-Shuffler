@tool
class_name WimiShapeBox
extends StyleBox
## A StyleBoxFlat with the extras a flat box lacks, for slanted "high tech"
## looks:
##
## - `skew`: the box leans right (a parallelogram) and stays inside its rect,
##   so neighbours never overlap and a focus frame round the rect holds it all.
##   `max_slant` caps how far a tall box leans, in pixels.
## - `fill_from` → `fill_to`: a left-to-right gradient fill (a status bar).
## - `hatch_color`: diagonal stripes at the right end (a primary button's mark).
##
## The flat box (`base`) keeps its colours, border, chamfers (corner_detail 1)
## and content margins; this box draws it and the extras over it.
##
##   var flat := WimiThemeBuilder.box(Color("ff2e9b"))
##   var style := WimiShapeBox.wrap(flat, 0.35)
##   style.hatch_color = Color(1, 1, 1, 0.4)
##   $Play.add_theme_stylebox_override("normal", style)

## The box drawn first: fill, border, corners. Null: only the extras.
@export var base: StyleBoxFlat:
	set(value):
		if base != null and base.changed.is_connected(_base_changed):
			base.changed.disconnect(_base_changed)
		base = value
		if base != null:
			base.changed.connect(_base_changed)
		_base_changed()
## How far the box leans: the top edge moves right by skew × height against
## the bottom edge (as StyleBoxFlat's skew.x). 0: upright.
@export var skew: float = 0.0:
	set(value):
		skew = value
		_base_changed()
## The most a box leans in pixels (top edge against bottom edge), so a tall
## box keeps a gentle slant. 0: no limit.
@export var max_slant: float = 0.0:
	set(value):
		max_slant = value
		_base_changed()
## A gradient fill, left to right, drawn under the base (give the base a
## transparent fill). Both transparent: none.
@export var fill_from: Color = Color(0, 0, 0, 0):
	set(value):
		fill_from = value
		emit_changed()
@export var fill_to: Color = Color(0, 0, 0, 0):
	set(value):
		fill_to = value
		emit_changed()
## Diagonal stripes at the right end. Transparent: none.
@export var hatch_color: Color = Color(0, 0, 0, 0):
	set(value):
		hatch_color = value
		emit_changed()
@export var hatch_stripes: int = 3:
	set(value):
		hatch_stripes = value
		emit_changed()
## The most of the box's width the stripes take, from the right end.
@export var hatch_room: float = 0.3:
	set(value):
		hatch_room = value
		emit_changed()
## The widest a stripe gets, and the tallest the striped band, in pixels: a
## tall box keeps a small mark.
@export var hatch_stripe: float = 7.0:
	set(value):
		hatch_stripe = value
		emit_changed()
@export var hatch_height: float = 26.0:
	set(value):
		hatch_height = value
		emit_changed()

## Flat boxes leaning a given amount, per slant in pixels (a tall box leans
## less than `skew` when max_slant caps it).
var _leaning: Dictionary = {}


## A shape box over `flat` leaning `skew`, with the flat box's content margins.
static func wrap(flat: StyleBoxFlat, lean: float = 0.0, most: float = 0.0) -> WimiShapeBox:
	var style := WimiShapeBox.new()
	style.base = flat
	style.skew = lean
	style.max_slant = most
	if flat != null:
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			style.set_content_margin(side, flat.get_content_margin(side))
	return style


## How far the top edge sits right of the bottom edge for a box `height`
## tall, in pixels.
func slant(height: float) -> float:
	var lean := absf(skew) * height
	if max_slant > 0.0:
		lean = minf(lean, max_slant)
	return lean * signf(skew)


## The shape's four corners in `rect` (top left, top right, bottom right,
## bottom left): a parallelogram whose top-right and bottom-left corners are
## the rect's.
func outline(rect: Rect2) -> PackedVector2Array:
	var lean := slant(rect.size.y)
	var left := rect.position.x
	var right := rect.end.x
	var top := rect.position.y
	var bottom := rect.end.y
	if lean >= 0.0:
		return PackedVector2Array([Vector2(left + lean, top), Vector2(right, top), Vector2(right - lean, bottom), Vector2(left, bottom)])
	return PackedVector2Array([Vector2(left, top), Vector2(right + lean, top), Vector2(right, bottom), Vector2(left - lean, bottom)])


func _get_draw_rect(rect: Rect2) -> Rect2:
	if base == null:
		return rect
	return rect.grow_individual(base.expand_margin_left, base.expand_margin_top, base.expand_margin_right, base.expand_margin_bottom)


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var lean := slant(rect.size.y)
	if fill_from.a > 0.0 or fill_to.a > 0.0:
		var points := outline(rect)
		if absf(lean) < rect.size.x:
			RenderingServer.canvas_item_add_polygon(to_canvas_item, points, PackedColorArray([fill_from, fill_to, fill_to, fill_from]))
	if base != null:
		# The flat box leans about its centre: draw it in the rect narrowed by
		# half the lean each side, so its corners land on the rect's.
		var inner := rect.grow_individual(-absf(lean) * 0.5, 0, -absf(lean) * 0.5, 0)
		if inner.size.x > 0.0:
			_leaning_flat(lean, rect.size.y).draw(to_canvas_item, inner)
	if hatch_color.a > 0.0 and hatch_stripes > 0:
		_draw_hatch(to_canvas_item, rect, lean)


func _draw_hatch(to_canvas_item: RID, rect: Rect2, lean: float) -> void:
	var height := rect.size.y
	# A band across the middle half of the box, at most hatch_height tall.
	var band := minf(height * 0.52, hatch_height)
	var band_top := rect.position.y + (height - band) * 0.5
	var band_bottom := band_top + band
	if band <= 0.0:
		return
	# Stripes lean like the box would uncapped, or like a "/" when it stands upright.
	var slope := absf(skew) if not is_zero_approx(skew) else 0.5
	var stripe := minf(maxf(2.0, height * 0.13), hatch_stripe)
	var gap := stripe * 0.9
	var width := hatch_stripes * stripe + (hatch_stripes - 1) * gap
	var most := rect.size.x * hatch_room
	if width > most:
		var shrink := most / width
		stripe *= shrink
		gap *= shrink
	# The last stripe keeps a little room from the box's right edge at both ends of the band.
	var rise := slope * band
	var room := stripe * 1.2
	var edge_bottom := rect.end.x - maxf(lean, 0.0) * (band_bottom - rect.position.y) / height
	var edge_top := rect.end.x - maxf(lean, 0.0) * (band_top - rect.position.y) / height
	var last := minf(edge_bottom - stripe, edge_top - rise - stripe) - room
	for i in hatch_stripes:
		var x := last - (hatch_stripes - 1 - i) * (stripe + gap)
		var points := PackedVector2Array([Vector2(x + rise, band_top), Vector2(x + rise + stripe, band_top), Vector2(x + stripe, band_bottom), Vector2(x, band_bottom)])
		RenderingServer.canvas_item_add_polygon(to_canvas_item, points, PackedColorArray([hatch_color]))


## The base leaning `lean` pixels over `height` (StyleBoxFlat's skew moves the
## top and bottom edges by skew × height / 2 each way), made once per slant.
func _leaning_flat(lean: float, height: float) -> StyleBoxFlat:
	if is_zero_approx(lean):
		return base
	var key := snappedf(lean / height, 0.0001)
	if not _leaning.has(key):
		var flat := base.duplicate() as StyleBoxFlat
		flat.skew = Vector2(key, 0)
		_leaning[key] = flat
	return _leaning[key]


func _base_changed() -> void:
	_leaning.clear()
	emit_changed()
