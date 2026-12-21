@tool
class_name WimiBracketFrame
extends StyleBox
## A focus frame drawn as four corner brackets just outside the control, with
## an optional faint fill: it marks the focused control without hiding its
## own shape (a slanted button, a chamfered row).
##
##   var frame := WimiBracketFrame.new()
##   frame.color = Color("00e5ff")
##   $Play.add_theme_stylebox_override("focus", frame)
##
## WimiThemeBuilder uses it for every focusable control when the palette asks
## for `focus_brackets`.

## The brackets' colour.
@export var color: Color = Color("00e5ff"):
	set(value):
		color = value
		emit_changed()
## Their thickness in pixels.
@export var width: float = 3.0:
	set(value):
		width = value
		emit_changed()
## The length of each bracket's two arms, in pixels (at most 40% of the
## frame's shorter side).
@export var arm: float = 14.0:
	set(value):
		arm = value
		emit_changed()
## How far outside the control's rect the frame sits.
@export var grow: float = 4.0:
	set(value):
		grow = value
		emit_changed()
## A faint fill over the control while it is focused. Transparent: none.
@export var fill: Color = Color(0, 0, 0, 0):
	set(value):
		fill = value
		emit_changed()
## A thin full outline between the brackets. Transparent: none.
@export var edge: Color = Color(0, 0, 0, 0):
	set(value):
		edge = value
		emit_changed()


## A frame in `frame_color`, `frame_width` thick, arms `arm_length` long.
static func make(frame_color: Color, frame_width: float = 3.0, arm_length: float = 14.0, outside: float = 4.0) -> WimiBracketFrame:
	var frame := WimiBracketFrame.new()
	frame.color = frame_color
	frame.width = frame_width
	frame.arm = arm_length
	frame.grow = outside
	return frame


## The rects that make the brackets for a control filling `rect`: two per
## corner (a horizontal and a vertical arm), outside the rect by `grow`.
func bracket_rects(rect: Rect2) -> Array[Rect2]:
	var r := rect.grow(grow)
	var length := minf(arm, minf(r.size.x, r.size.y) * 0.4)
	var t := minf(width, length)
	var out: Array[Rect2] = []
	if length <= 0.0 or t <= 0.0:
		return out
	var left := r.position.x
	var top := r.position.y
	var right := r.end.x
	var bottom := r.end.y
	out.append(Rect2(left, top, length, t))
	out.append(Rect2(left, top, t, length))
	out.append(Rect2(right - length, top, length, t))
	out.append(Rect2(right - t, top, t, length))
	out.append(Rect2(left, bottom - t, length, t))
	out.append(Rect2(left, bottom - length, t, length))
	out.append(Rect2(right - length, bottom - t, length, t))
	out.append(Rect2(right - t, bottom - length, t, length))
	return out


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow(grow)


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var r := rect.grow(grow)
	if fill.a > 0.0:
		RenderingServer.canvas_item_add_rect(to_canvas_item, rect, fill)
	if edge.a > 0.0:
		var corners := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position])
		RenderingServer.canvas_item_add_polyline(to_canvas_item, corners, PackedColorArray([edge]), 1.0)
	for piece in bracket_rects(rect):
		RenderingServer.canvas_item_add_rect(to_canvas_item, piece, color)
