class_name WimiFramingCamera3D
extends Camera3D
## Action camera that pans and zooms to keep a set of world points inside a
## safe part of the screen (the space between a top and a bottom HUD, say).
##
## It never reads game state: each frame the game passes what to aim at and
## which points must stay visible, and the camera keeps the orientation it had
## when it entered the tree, so stick/keyboard axes never rotate under the
## player. Works orthographic (zoom = `size`) and perspective (zoom = distance
## along the view axis, solved per point so near and far points both fit).
##
##   func _process(delta: float) -> void:
##       var aim := player.position.lerp(camera.lead(ball.position, ball_velocity), 0.45)
##       var keep := PackedVector3Array([player.position, player.position + Vector3.UP * 2.5, ball.position])
##       camera.frame(aim, keep, delta)
##
## Pan and zoom ease exponentially (frame-rate independent); a cut() (or
## frame(..., true)) snaps instead, for respawns, replays and player switches.
## By default visibility wins over zoom easing: if a point is about to leave the
## safe rect the camera zooms out at once, up to `max_size`.
##
## Options, all off by default, for a calmer camera (a team on a side view, say):
## critically damped springs instead of the exponential easing, each direction with
## its own time; a dead zone, so small moves of the aim don't move the view; and
## pushing the view along with a point near the edge instead of zooming out at once.
## A game that works out its own aim and size skips frame() and calls ease_to().
##
## "Size" below is the visible height at the focus point (Camera3D.size for an
## orthographic camera with keep_aspect KEEP_HEIGHT).

## Closest framing allowed: the smallest visible height at the focus.
@export var min_size: float = 22.0
## Farthest framing allowed; 0 = unlimited (points are always kept in view).
@export var max_size: float = 0.0
## How quickly the focus catches up with the aim (1/s).
@export var follow_rate: float = 5.5
## How quickly the zoom catches up (1/s).
@export var zoom_rate: float = 3.0
## Extra room around the fitted points, as a multiplier.
@export var fit_margin: float = 1.02
## lead(): seconds of velocity to look ahead, and the most it may lead by.
@export var lookahead_seconds: float = 0.18
@export var max_lookahead: float = 2.5
## lead() and frame() keep the aim inside this box; a zero-size box means
## unbounded.
@export var focus_bounds: AABB = AABB()
## Shift the aim so it sits at the centre of the safe rect rather than the
## centre of the screen.
@export var bias_to_safe_center: bool = true
## Hold the rest pose (the transform and size the camera had on entering the
## tree) and ignore frame() calls: a fixed "comfort" view.
@export var fixed: bool = false:
	set(value):
		fixed = value
		_initialized = false
		if fixed and _rest_captured:
			_apply_rest()

@export_group("Easing")
## Seconds a critically damped spring takes to catch up, about (it never
## overshoots a still target): across the view, up and down (and in depth),
## zooming out and zooming in. 0 = ease with follow_rate / zoom_rate instead.
@export var pan_time: float = 0.0
@export var rise_time: float = 0.0
@export var zoom_out_time: float = 0.0
@export var zoom_in_time: float = 0.0
## How far the aim may wander, across and up or down, before the view follows:
## world units at min_size, growing with the zoom.
@export var dead_zone: Vector2 = Vector2.ZERO
## Above 0, a point nearing the edge of the safe rect pushes the view along with
## it, at most this far per frame() call, instead of zooming the camera out at
## once. Points too far apart to fit push neither way: the zoom catches up.
@export var edge_push: float = 0.0
## With edge_push: how far inside the safe rect the points are kept, world units.
@export var edge_margin: float = 0.0
## Ease, dead zone and push go up and down along the world's up, not the view's:
## for a side view with a slight pitch whose action stays on an upright plane.
@export var upright: bool = false

@export_group("Safe area")
## Screen margins, in pixels, that the points must stay clear of (HUD bars).
@export var safe_left: float = 0.0
@export var safe_right: float = 0.0
@export var safe_top: float = 0.0
@export var safe_bottom: float = 0.0
## No margin takes more than this share of the screen's width or height, so
## a small window still leaves room for the action.
@export_range(0.0, 0.45) var safe_max_share: float = 0.3

## Optional override: func(viewport_size: Vector2) -> Rect2, in pixels.
var safe_rect_provider: Callable

## Where the camera looks now (world space, on the view axis).
var focus: Vector3 = Vector3.ZERO
## The current framing size (visible height at the focus).
var framing_size: float = 0.0

## The aim the view eases to: the last one given, less the dead zone.
var _held_aim: Vector3 = Vector3.ZERO
## The springs' speeds: across, up, depth, zoom.
var _speeds: Vector4 = Vector4.ZERO
var _initialized: bool = false
var _rest_captured: bool = false
var _rest_basis: Basis = Basis.IDENTITY
var _rest_position: Vector3 = Vector3.ZERO
var _rest_size: float = 1.0
var _rest_distance: float = 10.0


func _ready() -> void:
	capture_rest()


## Records the current transform as the rest pose: the orientation every
## framing keeps, the distance a perspective framing starts from, and the
## fixed view. `rest_focus` is the world point the rest pose looks at (only
## its depth along the view matters).
func capture_rest(rest_focus: Vector3 = Vector3.ZERO) -> void:
	_rest_basis = global_basis.orthonormalized()
	_rest_position = global_position
	_rest_distance = maxf(0.01, _rest_basis.z.dot(_rest_position - rest_focus))
	focus = _rest_position - _rest_basis.z * _rest_distance
	_rest_size = size if projection == PROJECTION_ORTHOGONAL else _rest_distance * 2.0 * _tan_half_vertical()
	framing_size = _rest_size
	_rest_captured = true
	_initialized = false


## Snap (rather than ease) on the next frame() or ease_to() call.
func cut() -> void:
	_initialized = false


## Aims at `target` and fits `points` into the safe rect, easing by `delta`
## seconds (snapping after cut(), or when `snap` is true). Does nothing while
## `fixed`. Pass delta 0 while paused to hold the framing.
func frame(target: Vector3, points: PackedVector3Array, delta: float, snap: bool = false) -> void:
	if fixed:
		return
	if not _rest_captured:
		capture_rest()
	var viewport_size := _viewport_size()
	var safe := safe_rect(viewport_size)
	var aim := _clamp_to_bounds(target)
	var desired := maxf(min_size, fit_size(aim, points, viewport_size, safe))
	if bias_to_safe_center:
		var aspect := viewport_size.x / viewport_size.y
		aim += _rest_basis.y * ((safe.get_center().y / viewport_size.y - 0.5) * desired)
		aim -= _rest_basis.x * ((safe.get_center().x / viewport_size.x - 0.5) * desired * aspect)
		desired = maxf(min_size, fit_size(aim, points, viewport_size, safe))
	ease_to(aim, desired, points, delta, snap)


## The easing half of frame(), for a game that works out its own aim and size:
## eases the focus to `aim` and the visible height to `wanted_size` by `delta`
## seconds, or puts them there at once after cut() or when `snap` is true.
## `wanted_size` is held to max_size only, `aim` to nothing; `points` are what must
## stay visible meanwhile. Does nothing while `fixed`.
func ease_to(aim: Vector3, wanted_size: float, points: PackedVector3Array, delta: float, snap: bool = false) -> void:
	if fixed:
		return
	if not _rest_captured:
		capture_rest()
	var snapping := snap or not _initialized
	var goal_size := _cap(wanted_size)
	_initialized = true
	if snapping:
		focus = aim
		framing_size = goal_size
		_held_aim = aim
		_speeds = Vector4.ZERO
	else:
		_hold_aim(aim)
		_ease_focus(maxf(delta, 0.0))
		_ease_size(goal_size, maxf(delta, 0.0))
	if edge_push <= 0.0:
		# Visibility wins over zoom easing when a point escapes.
		var viewport_size := _viewport_size()
		var needed := fit_size(focus, points, viewport_size, safe_rect(viewport_size))
		if needed > framing_size:
			framing_size = needed
			_speeds.w = maxf(_speeds.w, 0.0)
		framing_size = _cap(framing_size)
	elif not snapping and delta > 0.0:
		_push_along(points)
	_apply()


## `point` led by `velocity` for lookahead_seconds, at most max_lookahead
## away, kept inside focus_bounds.
func lead(point: Vector3, velocity: Vector3) -> Vector3:
	return _clamp_to_bounds(point + (velocity * lookahead_seconds).limit_length(max_lookahead))


## The part of a `viewport_size` screen the points must stay in, in pixels.
func safe_rect(viewport_size: Vector2) -> Rect2:
	if safe_rect_provider.is_valid():
		var custom: Rect2 = safe_rect_provider.call(viewport_size)
		return custom
	var left := minf(safe_left, viewport_size.x * safe_max_share)
	var right := minf(safe_right, viewport_size.x * safe_max_share)
	var top := minf(safe_top, viewport_size.y * safe_max_share)
	var bottom := minf(safe_bottom, viewport_size.y * safe_max_share)
	return Rect2(Vector2(left, top), Vector2(viewport_size.x - left - right, viewport_size.y - top - bottom))


## The framing size that keeps every point inside `safe` with the view
## centred on `center` (before min_size / max_size).
func fit_size(center: Vector3, points: PackedVector3Array, viewport_size: Vector2, safe: Rect2) -> float:
	var aspect := viewport_size.x / maxf(viewport_size.y, 1.0)
	# Perspective: the visible height grows by `slope` per unit of depth past
	# the focus plane, so a point behind it needs less, one in front more.
	var slope := 0.0
	if projection == PROJECTION_PERSPECTIVE:
		slope = 2.0 * _tan_half_vertical()
	var needed := 0.0
	for point in points:
		var relative := point - center
		var horizontal := _rest_basis.x.dot(relative)
		var vertical := _rest_basis.y.dot(relative)
		var depth := -_rest_basis.z.dot(relative)
		var x_room := (safe.end.x / viewport_size.x - 0.5) if horizontal >= 0.0 else (0.5 - safe.position.x / viewport_size.x)
		var y_room := (0.5 - safe.position.y / viewport_size.y) if vertical >= 0.0 else (safe.end.y / viewport_size.y - 0.5)
		needed = maxf(needed, absf(horizontal) / maxf(0.01, x_room * aspect) - slope * depth)
		needed = maxf(needed, absf(vertical) / maxf(0.01, y_room) - slope * depth)
		if slope > 0.0:
			# Keep the point in front of the near plane.
			needed = maxf(needed, slope * (near * 2.0 - depth))
	return needed * fit_margin


## Puts the camera back at its rest pose and size.
func _apply_rest() -> void:
	global_basis = _rest_basis
	global_position = _rest_position
	framing_size = _rest_size
	focus = _rest_position - _rest_basis.z * _rest_distance
	if projection == PROJECTION_ORTHOGONAL:
		size = _size_property(_rest_size)


func _apply() -> void:
	var distance := _rest_distance
	if projection == PROJECTION_ORTHOGONAL:
		size = _size_property(framing_size)
	else:
		distance = framing_size / maxf(2.0 * _tan_half_vertical(), 0.0001)
	global_basis = _rest_basis
	global_position = focus + _rest_basis.z * distance


## The axes the easing works along: across, up, depth.
func _pan_axes() -> Basis:
	if not upright:
		return _rest_basis
	var across := _rest_basis.x
	return Basis(across, Vector3.UP, across.cross(Vector3.UP))


## Moves the held aim only by what `aim` lies outside the dead zone.
func _hold_aim(aim: Vector3) -> void:
	if dead_zone == Vector2.ZERO:
		_held_aim = aim
		return
	var axes := _pan_axes()
	var zone := Vector3(dead_zone.x, dead_zone.y, dead_zone.y) * (framing_size / maxf(min_size, 0.001))
	var off := (aim - _held_aim) * axes
	for axis in 3:
		off[axis] -= clampf(off[axis], -zone[axis], zone[axis])
	_held_aim += axes * off


func _ease_focus(delta: float) -> void:
	if pan_time <= 0.0 and rise_time <= 0.0:
		focus = focus.lerp(_held_aim, 1.0 - exp(-follow_rate * delta))
		return
	var axes := _pan_axes()
	var at := focus * axes
	var to := _held_aim * axes
	at.x = _ease(at.x, to.x, 0, pan_time, follow_rate, delta)
	at.y = _ease(at.y, to.y, 1, rise_time, follow_rate, delta)
	at.z = _ease(at.z, to.z, 2, rise_time, follow_rate, delta)
	focus = axes * at


func _ease_size(wanted_size: float, delta: float) -> void:
	var time := zoom_out_time if wanted_size > framing_size else zoom_in_time
	framing_size = _ease(framing_size, wanted_size, 3, time, zoom_rate, delta)


## One step from `current` to `target`: a critically damped spring of `time`
## seconds (its speed kept in _speeds[spring]), or at `rate` when time is 0.
func _ease(current: float, target: float, spring: int, time: float, rate: float, delta: float) -> float:
	if time <= 0.0:
		_speeds[spring] = 0.0
		return lerpf(current, target, 1.0 - exp(-rate * delta))
	if delta <= 0.0:
		return current
	var omega := 2.0 / time
	var x := omega * delta
	var decay := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var gap := current - target
	var moved := (_speeds[spring] + omega * gap) * delta
	_speeds[spring] = (_speeds[spring] - omega * moved) * decay
	return target + (gap + moved) * decay


## Shifts the view (and the aim it holds) so points past the edge margin come
## back inside it, by edge_push at most and never pushing one out opposite.
func _push_along(points: PackedVector3Array) -> void:
	if points.is_empty():
		return
	var viewport_size := _viewport_size()
	var safe := safe_rect(viewport_size)
	var axes := _pan_axes()
	var slope := 2.0 * _tan_half_vertical() if projection == PROJECTION_PERSPECTIVE else 0.0
	# The safe rect's sides as shares of the visible height from the centre.
	var width_share := viewport_size.x / viewport_size.y
	var low := Vector2((safe.position.x / viewport_size.x - 0.5) * width_share, 0.5 - safe.end.y / viewport_size.y)
	var high := Vector2((safe.end.x / viewport_size.x - 0.5) * width_share, 0.5 - safe.position.y / viewport_size.y)
	var past_low := Vector2(-INF, -INF)
	var past_high := Vector2(-INF, -INF)
	for point in points:
		var at := (point - focus) * axes
		# Like fit_size(): more is visible further off, less nearer.
		var visible_height := maxf(framing_size - slope * at.z, 0.0)
		var flat := Vector2(at.x, at.y)
		past_low = past_low.max(low * visible_height + Vector2.ONE * edge_margin - flat)
		past_high = past_high.max(flat - high * visible_height + Vector2.ONE * edge_margin)
	var push := Vector3.ZERO
	for axis in 2:
		if past_high[axis] > 0.0 and past_low[axis] <= 0.0:
			push[axis] = minf(minf(past_high[axis], -past_low[axis]), edge_push)
		elif past_low[axis] > 0.0 and past_high[axis] <= 0.0:
			push[axis] = -minf(minf(past_low[axis], -past_high[axis]), edge_push)
	var shift := axes * push
	focus += shift
	_held_aim += shift


func _cap(value: float) -> float:
	return minf(value, max_size) if max_size > 0.0 else value


func _clamp_to_bounds(point: Vector3) -> Vector3:
	if focus_bounds.size == Vector3.ZERO:
		return point
	return point.clamp(focus_bounds.position, focus_bounds.end)


func _viewport_size() -> Vector2:
	var viewport := get_viewport()
	var rect_size := viewport.get_visible_rect().size if viewport != null else Vector2(16.0, 9.0)
	return Vector2(maxf(rect_size.x, 1.0), maxf(rect_size.y, 1.0))


## tan(half the vertical field of view), whichever axis `fov` is set on.
func _tan_half_vertical() -> float:
	var t := tan(deg_to_rad(fov) * 0.5)
	if keep_aspect == KEEP_WIDTH:
		var viewport_size := _viewport_size()
		t /= viewport_size.x / viewport_size.y
	return t


## Camera3D.size for a visible height of `height` (size is the width with
## KEEP_WIDTH).
func _size_property(height: float) -> float:
	if keep_aspect == KEEP_WIDTH:
		var viewport_size := _viewport_size()
		return maxf(height * viewport_size.x / viewport_size.y, 0.001)
	return maxf(height, 0.001)
