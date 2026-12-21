class_name WimiCameraLimits
extends RefCounted
## Fits a Camera2D's limits to a rectangle or a TileMapLayer's used cells, at
## once or with a tween (a room transition that eases the camera into the new
## bounds), one tween per camera at a time.
##
##   WimiCameraLimits.tween_to_layer($Camera2D, $Room2/Ground, 2.0)
##   WimiCameraLimits.apply($Camera2D, WimiCameraLimits.layer_rect($Ground))
##   WimiCameraLimits.glide_to($Camera2D, next_room_rect, 2.0)

## The camera's running limits tween is kept in this meta, so a new one (or
## apply()) stops it: two tweens on the same limits would fight, and the older
## one would win once the newer ended.
const TWEEN_META := &"wimi_camera_limits_tween"
## A limit at or beyond this (Camera2D's default is ±10000000) holds nothing.
const UNSET := 10000000


## The used cells of `layer` as a global-space rectangle (its transform's
## position and scale applied; rotation is not supported). Empty layers give
## an empty Rect2 at the layer's origin.
static func layer_rect(layer: TileMapLayer) -> Rect2:
	var used := layer.get_used_rect()
	var tile := Vector2(layer.tile_set.tile_size) if layer.tile_set != null else Vector2.ONE
	var start := layer.to_global(Vector2(used.position) * tile)
	var end := layer.to_global(Vector2(used.end) * tile)
	return Rect2(start, Vector2.ZERO).expand(end)


## The camera's four limits as a rectangle.
static func limits_rect(camera: Camera2D) -> Rect2:
	return Rect2(Vector2(camera.limit_left, camera.limit_top), Vector2.ZERO).expand(
			Vector2(camera.limit_right, camera.limit_bottom))


## Whether any of the camera's limits is still unset (Camera2D's default).
static func has_unset_limit(camera: Camera2D) -> bool:
	return camera.limit_left <= -UNSET or camera.limit_top <= -UNSET \
			or camera.limit_right >= UNSET or camera.limit_bottom >= UNSET


## Sets the four limits of `camera` to `rect` right away, stopping a running
## limits tween.
static func apply(camera: Camera2D, rect: Rect2) -> void:
	stop(camera)
	_set_limits(camera, rect)


## Stops the camera's running limits tween, if any: the limits stay where it
## left them.
static func stop(camera: Camera2D) -> void:
	var running: Variant = camera.get_meta(TWEEN_META) if camera.has_meta(TWEEN_META) else null
	if running is Tween and (running as Tween).is_valid():
		(running as Tween).kill()
	if camera.has_meta(TWEEN_META):
		camera.remove_meta(TWEEN_META)


## The camera's running limits tween, or null. A paused one (stepped by hand with custom_step)
## is not running, so it isn't reported here.
static func running_tween(camera: Camera2D) -> Tween:
	var running: Variant = camera.get_meta(TWEEN_META) if camera.has_meta(TWEEN_META) else null
	if running is Tween and (running as Tween).is_valid() and (running as Tween).is_running():
		return running as Tween
	return null


## Tweens the four limits of `camera` to `rect` over `duration` seconds and
## returns the Tween. It returns null, with the limits set at once, when
## `duration` <= 0 or when no limit has anywhere to go (1.0.x returned a Tween
## then too). A running limits tween on the camera is stopped first.
##
## With `from_view`, a limit that does not currently hold the camera back (the
## default ±10000000, say) and must close in past the edge of what is on
## screen starts from that edge, so the bounds close in smoothly instead of
## snapping in the tween's last frame. A limit that moves out starts where it
## is, so it never holds the camera back meanwhile. The part of a limit's way
## beyond the view's edge happens at once, as in glide_to().
static func tween_to(camera: Camera2D, rect: Rect2, duration: float = 2.0, from_view: bool = true) -> Tween:
	var legs: Array[Rect2] = [rect]
	return _tween_legs(camera, legs, duration, from_view)


## tween_to() with the used rect of `layer`.
static func tween_to_layer(camera: Camera2D, layer: TileMapLayer, duration: float = 2.0, from_view: bool = true) -> Tween:
	return tween_to(camera, layer_rect(layer), duration, from_view)


## Like tween_to(), for a camera going from one room (its limits now) to the
## next (`rect`): the camera never shows past the two rooms where they let it.
## When the rooms share a band at least as tall as the view (side by side) or
## as wide (one above the other), and touch or overlap along it, the limits
## first narrow to that band, then slide across along it, then widen into
## `rect` (glide_legs()). Otherwise the limits go straight there, as
## tween_to() does: what is shown stays inside the box around both rooms.
## Each leg takes a share of `duration` by how far its limits move where they
## show. With `from_view`, the part of a limit's way beyond the view's edge
## (it changes nothing on screen) happens at once, so the time goes to the
## edges the player can see: a limit closing in jumps to the view's edge, and
## one moving out that does not hold the view goes straight to its end. The
## view is read each step, so a camera moving meanwhile is never pushed.
static func glide_to(camera: Camera2D, rect: Rect2, duration: float = 2.0, from_view: bool = true) -> Tween:
	if duration <= 0.0 or not camera.is_inside_tree():
		apply(camera, rect)
		return null
	var from := _start_limits(camera, rect, from_view)
	return _tween_legs(camera, glide_legs(from, rect, visible_rect(camera).size), duration, from_view)


## The limits, in order, that a glide from `from` to `to` goes through, ending
## with `to`, for a view of `view_size` (see glide_to()). Every rectangle the
## limits pass through on the way is inside `from` or `to`, or inside a band
## both share, when the rooms allow it.
static func glide_legs(from: Rect2, to: Rect2, view_size: Vector2) -> Array[Rect2]:
	var legs: Array[Rect2] = []
	if from.encloses(to) or to.encloses(from):
		legs.append(to)
		return legs
	var top := maxf(from.position.y, to.position.y)
	var bottom := minf(from.end.y, to.end.y)
	var left := maxf(from.position.x, to.position.x)
	var right := minf(from.end.x, to.end.x)
	# Side by side: they share rows [top, bottom] the view fits in, and their
	# columns touch or overlap.
	var side_by_side := bottom - top >= view_size.y and left <= right
	# One above the other: they share columns [left, right] the view fits in,
	# and their rows touch or overlap.
	var stacked := right - left >= view_size.x and top <= bottom
	var across: Array[Rect2] = []
	var down: Array[Rect2] = []
	if side_by_side:
		across = [_rect(from.position.x, top, from.end.x, bottom),
				_rect(to.position.x, top, to.end.x, bottom), to]
	if stacked:
		down = [_rect(left, from.position.y, right, from.end.y),
				_rect(left, to.position.y, right, to.end.y), to]
	if not across.is_empty() and (down.is_empty() or _path_length(from, across) <= _path_length(from, down)):
		legs = across
	elif not down.is_empty():
		legs = down
	else:
		legs.append(to)
	return legs


## What `camera` shows right now, in global coordinates.
static func visible_rect(camera: Camera2D) -> Rect2:
	var size := camera.get_viewport_rect().size / Vector2(maxf(camera.zoom.x, 0.0001), maxf(camera.zoom.y, 0.0001))
	var center := camera.get_screen_center_position()
	return Rect2(center - size * 0.5, size)


## `offset` (a screen shake's, say) cut so the camera shows nothing past its
## limits with it: Camera2D moves the view by its offset after the limits, so
## at a wall an offset would show past it. On an axis where the limits are
## narrower than the view, the offset there is 0.
static func clamp_offset(camera: Camera2D, offset: Vector2) -> Vector2:
	var view := _limits_view(camera)
	var low := Vector2(camera.limit_left, camera.limit_top) - view.position
	var high := Vector2(camera.limit_right, camera.limit_bottom) - view.end
	var clamped := offset
	for axis: int in 2:
		clamped[axis] = clampf(offset[axis], low[axis], high[axis]) if low[axis] <= high[axis] else 0.0
	return clamped


## `rect` grown around its centre to at least `view_size`, so a camera kept to
## a room smaller than its view shows as much past each side (Camera2D alone
## would keep the left and top edges and show it all past the others).
static func fit_view(rect: Rect2, view_size: Vector2) -> Rect2:
	var grown := rect
	if grown.size.x < view_size.x:
		grown = grown.grow_individual((view_size.x - grown.size.x) * 0.5, 0.0, (view_size.x - grown.size.x) * 0.5, 0.0)
	if grown.size.y < view_size.y:
		grown = grown.grow_individual(0.0, (view_size.y - grown.size.y) * 0.5, 0.0, (view_size.y - grown.size.y) * 0.5)
	return grown


# Where the limits start a tween to `rect` from. A limit still unset starts at
# its end value when that is outside the view (nothing shown changes), else at
# the edge of the view. With `from_view`, a limit that must close in past the
# edge of the view and does not hold the camera back yet starts at that edge.
static func _start_limits(camera: Camera2D, rect: Rect2, from_view: bool) -> Rect2:
	var view := _limits_view(camera)
	var edges: Array[float] = [float(camera.limit_left), float(camera.limit_top),
			float(camera.limit_right), float(camera.limit_bottom)]
	var views: Array[float] = [floorf(view.position.x), floorf(view.position.y), ceilf(view.end.x), ceilf(view.end.y)]
	var ends: Array[float] = [rect.position.x, rect.position.y, rect.end.x, rect.end.y]
	for i: int in 4:
		# Left and top close in by growing, right and bottom by shrinking.
		var inward := 1.0 if i < 2 else -1.0
		var closes_in := (ends[i] - views[i]) * inward > 0.0
		if absf(edges[i]) >= UNSET:
			edges[i] = views[i] if closes_in else ends[i]
		elif from_view and closes_in and (views[i] - edges[i]) * inward > 0.0:
			edges[i] = views[i]
	return _rect(edges[0], edges[1], edges[2], edges[3])


static func _tween_legs(camera: Camera2D, legs: Array[Rect2], duration: float, from_view: bool) -> Tween:
	stop(camera)
	var last := legs[legs.size() - 1]
	if duration <= 0.0 or not camera.is_inside_tree():
		_set_limits(camera, last)
		return null
	var start := _start_limits(camera, last, from_view)
	_set_limits(camera, start)
	if _path_length(start, legs) <= 0.0:
		return null
	# Each leg's share of the time: how far its limits move where they show.
	var view := _limits_view(camera)
	var lengths: Array[float] = []
	var total := 0.0
	var at := start
	for leg: Rect2 in legs:
		var length := _shown_length(at, leg, view) if from_view else _leg_length(at, leg)
		lengths.append(length)
		total += length
		at = leg
	var tween := camera.create_tween()
	at = start
	for i: int in legs.size():
		var leg := legs[i]
		if _leg_length(at, leg) > 0.0:
			var time := duration * lengths[i] / total if total > 0.0 else 0.0
			tween.tween_method(_glide_step.bind(camera, at, leg, from_view), 0.0, 1.0, time)
		at = leg
	camera.set_meta(TWEEN_META, tween)
	return tween


# One step of a leg from `from` to `to`, `t` of the way. With `from_view`, the
# part of a limit's way that is beyond the view's edge (it changes nothing on
# screen) is skipped: a limit closing in jumps to the view's edge, or to its
# end when that is beyond the view too; a limit moving out that does not hold
# the view goes to its end at once. A limit never goes back the way it came.
static func _glide_step(t: float, camera: Camera2D, from: Rect2, to: Rect2, from_view: bool) -> void:
	if not is_instance_valid(camera):
		return
	var starts := _edges(from)
	var ends := _edges(to)
	var edges: Array[float] = []
	for i: int in 4:
		edges.append(lerpf(starts[i], ends[i], t))
	if from_view:
		var views := _view_edges(_limits_view(camera))
		var now := _edges(limits_rect(camera))
		for i: int in 4:
			var inward := 1.0 if i < 2 else -1.0
			var way := (ends[i] - starts[i]) * inward
			if way > 0.0:
				var unseen := views[i] if (ends[i] - views[i]) * inward > 0.0 else ends[i]
				edges[i] = _inmost(_inmost(edges[i], unseen, inward), now[i], inward)
			elif way < 0.0:
				if (views[i] - now[i]) * inward > 1.0:
					edges[i] = ends[i]
				edges[i] = _inmost(edges[i], now[i], -inward)
	_set_limits(camera, _rect(edges[0], edges[1], edges[2], edges[3]))


# The one of `a` and `b` farther in (inward 1: the larger, -1: the smaller).
static func _inmost(a: float, b: float, inward: float) -> float:
	return maxf(a, b) if inward > 0.0 else minf(a, b)


static func _edges(rect: Rect2) -> Array[float]:
	return [rect.position.x, rect.position.y, rect.end.x, rect.end.y]


static func _view_edges(view: Rect2) -> Array[float]:
	return [floorf(view.position.x), floorf(view.position.y), ceilf(view.end.x), ceilf(view.end.y)]


# What the limits keep the camera to now: the view without its offset (Camera2D
# moves the view by its offset after the limits).
static func _limits_view(camera: Camera2D) -> Rect2:
	var view := visible_rect(camera)
	view.position -= camera.offset
	return view


# How far a leg from `a` to `b` moves its limits where they show, seen from
# `view`: a limit closing in counts only inside the view, one moving out only
# when it holds the view (the farthest-moving edge counts).
static func _shown_length(a: Rect2, b: Rect2, view: Rect2) -> float:
	var starts := _edges(a)
	var ends := _edges(b)
	var views := _view_edges(view)
	var length := 0.0
	for i: int in 4:
		var inward := 1.0 if i < 2 else -1.0
		var way := (ends[i] - starts[i]) * inward
		if way > 0.0 and (ends[i] - views[i]) * inward > 0.0:
			length = maxf(length, absf(ends[i] - _inmost(starts[i], views[i], inward)))
		elif way < 0.0 and (views[i] - starts[i]) * inward <= 1.0:
			length = maxf(length, absf(ends[i] - starts[i]))
	return length


static func _set_limits(camera: Camera2D, rect: Rect2) -> void:
	camera.limit_left = floori(rect.position.x)
	camera.limit_top = floori(rect.position.y)
	camera.limit_right = ceili(rect.end.x)
	camera.limit_bottom = ceili(rect.end.y)


# How far the farthest-moving edge goes from `a` to `b`.
static func _leg_length(a: Rect2, b: Rect2) -> float:
	return maxf(maxf(absf(a.position.x - b.position.x), absf(a.end.x - b.end.x)),
			maxf(absf(a.position.y - b.position.y), absf(a.end.y - b.end.y)))


static func _path_length(from: Rect2, legs: Array[Rect2]) -> float:
	var length := 0.0
	var at := from
	for leg: Rect2 in legs:
		length += _leg_length(at, leg)
		at = leg
	return length


static func _rect(left: float, top: float, right: float, bottom: float) -> Rect2:
	return Rect2(left, top, right - left, bottom - top)
