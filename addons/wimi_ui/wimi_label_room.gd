class_name WimiLabelRoom
extends RefCounted
## Finds room for labels over a world (names, damage, where an army was sent), so that none lies
## under a panel of the HUD or over another: whoever asks first has the place it wants, the
## others move aside a little or go without. Begun anew each frame, the most important first:
##
##   room.begin(Rect2(Vector2.ZERO, size), [minimap.get_rect(), health.get_rect()])
##   for marker in markers:
##       var move := room.place(Rect2(marker.wanted, marker.size), 40.0)
##       marker.visible = move.is_finite()
##       if marker.visible: marker.position = marker.wanted + move
##
## Rectangles in, moves out: it draws nothing and knows no node.

## Pixels kept free round everything.
var gap: float = 3.0

var _screen: Rect2 = Rect2()
var _panels: Array[Rect2] = []
var _taken: Array[Rect2] = []


func begin(screen: Rect2, panels: Array[Rect2]) -> void:
	_screen = screen
	_panels = panels
	_taken.clear()


## How far a label that wants to be at `wanted` has to move, at most `reach`
## pixels: Vector2.ZERO when it is free, Vector2.INF when there is no room.
func place(wanted: Rect2, reach: float) -> Vector2:
	if _is_free(wanted):
		_taken.append(wanted)
		return Vector2.ZERO
	var best := Vector2.INF
	for move in _moves(wanted, reach):
		if move.length() > reach or (best.is_finite() and move.length() >= best.length()):
			continue
		if _is_free(Rect2(wanted.position + move, wanted.size)):
			best = move
	if best.is_finite():
		_taken.append(Rect2(wanted.position + best, wanted.size))
	return best


## Whether `at` lies under a panel.
func covered(at: Vector2) -> bool:
	return _panels.any(func(panel: Rect2) -> bool: return panel.grow(gap).has_point(at))


func _is_free(rect: Rect2) -> bool:
	if not _screen.encloses(rect):
		return false
	for other in _panels:
		if other.intersects(rect):
			return false
	for other in _taken:
		if other.intersects(rect):
			return false
	return true


## Staying, or stepping just clear of one of the things in the way or of the screen's
## edge: straight up, down, left or right, or round a corner of two of them.
func _moves(wanted: Rect2, reach: float) -> Array[Vector2]:
	var across := PackedFloat32Array([0.0])
	var along := PackedFloat32Array([0.0])
	var in_the_way := _panels + _taken
	for other in in_the_way:
		if not other.intersects(wanted.grow(reach + gap)):
			continue
		across.append(other.position.x - wanted.end.x - gap)
		across.append(other.end.x - wanted.position.x + gap)
		along.append(other.position.y - wanted.end.y - gap)
		along.append(other.end.y - wanted.position.y + gap)
	if wanted.position.x < _screen.position.x:
		across.append(_screen.position.x - wanted.position.x)
	elif wanted.end.x > _screen.end.x:
		across.append(_screen.end.x - wanted.end.x)
	if wanted.position.y < _screen.position.y:
		along.append(_screen.position.y - wanted.position.y)
	elif wanted.end.y > _screen.end.y:
		along.append(_screen.end.y - wanted.end.y)
	var out: Array[Vector2] = []
	for x in across:
		for y in along:
			out.append(Vector2(x, y))
	return out
