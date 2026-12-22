class_name WimiCarryClearance
extends RefCounted
## Where a carried object can be without going into walls, glass, counters or
## furniture, in a first- or third-person game: the object's box travels from an
## anchor by whoever holds it (the head, or the feet for something pushed along
## the floor) to where it is wanted, and stops at the first obstacle on the way.
## Walking into a wall pulls it back toward the holder as far as needed, and
## sideways it slides along the wall.
##
##   var t := head.global_transform * hand_offset
##   var space := get_world_3d().direct_space_state
##   held.global_transform = Transform3D(t.basis, WimiCarryClearance.place(
##       space, held_box, t.basis, head.global_position, t.origin))
##
## It only asks the physics space, from the holder's pose: every machine that
## knows the pose gets the same place, so nothing about it needs sending. Call
## it in the physics step. The object's own body must not be in `mask`, or goes
## in `exclude`; the holder's too.
##
## Jolt's cast_motion ignores what a shape already touches where it starts, so
## the anchor and the wanted place are pushed clear first (collide_shape). That
## push only counts when it leaves the anchor free and on the holder's side: a
## box almost all the way through a thin wall is given the wall's far face, and
## the anchor would end outside the room. Then the anchor is looked for around.
##
## Made for Jolt. Godot Physics now and then says a box deep in a wall touches
## nothing (3 of 20 000 tables by a wall in the test, where Jolt has none), and
## then it is left there for that frame.

## The slack on each side of the box (m): touching isn't going through.
const SKIN := 0.002
## Something on the floor counts from this height up (m), so the floor doesn't push it...
const FLOOR_CLEARANCE := 0.03
## ...and at least up to this one, so it only leaves a wall sideways (a low table
## would get out sooner under the wall, into the floor).
const COLUMN_HEIGHT := 2.0
## How much further a push goes (m), for the cast to start free.
const PUSH_EXTRA := 0.005
const MAX_PUSHES := 4
const MAX_CONTACTS := 16
## Where a push doesn't do, the nearest free spot is looked for in rings growing
## by this much (m), up to SEARCH_MAX, in this many directions.
const SEARCH_STEP := 0.15
const SEARCH_MAX := 2.4
const SEARCH_DIRS := 16
## Box shapes kept for the next calls, one per size.
const MAX_SHAPES := 64

static var _query: PhysicsShapeQueryParameters3D
static var _shapes: Dictionary[Vector3, BoxShape3D] = {}
## Whether the last _push_out() left the box free, and not only with nothing to push it by.
static var _pushed_free := false


## The object's origin (world space) nearest to `wanted` that goes through
## nothing in `mask`. `box` is the object's box in its own space and `rot` its
## orientation; `anchor` is the origin it would have right by the holder.
## `on_floor` is for what is pushed along the floor, its origin at its base: it
## is only moved sideways. `exclude`: bodies that don't count.
static func place(space: PhysicsDirectSpaceState3D, box: AABB, rot: Basis, anchor: Vector3, wanted: Vector3,
		on_floor: bool = false, mask: int = 1, exclude: Array[RID] = []) -> Vector3:
	if space == null or not box.has_volume():
		return wanted
	var checked := box.grow(-SKIN)
	if on_floor:
		var top := maxf(checked.end.y, COLUMN_HEIGHT)
		checked.position.y += FLOOR_CLEARANCE
		checked.size.y = top - checked.position.y
	if checked.size.x <= 0.0 or checked.size.y <= 0.0 or checked.size.z <= 0.0:
		return wanted
	var query := _query_for(checked.size, mask, exclude)
	var offset := rot * checked.get_center()
	var to := wanted + offset
	var from := _push_out(space, query, rot, anchor + offset, on_floor)
	if not _pushed_free or not _on_holder_side(space, query, anchor, from, on_floor):
		from = _find_free(space, query, rot, anchor + offset, to, anchor, on_floor)
	var safe := _cast(space, query, rot, from, to)
	if safe >= 1.0:
		return wanted
	# Something is on the way: the wanted place, pushed out of what it touches,
	# slides along the wall; if that is on its other side, the cast stops at it.
	var pushed := _push_out(space, query, rot, to, on_floor)
	if not pushed.is_equal_approx(to):
		to = pushed
		safe = _cast(space, query, rot, from, to)
	return from.lerp(to, safe) - offset


## How much of the way from `from` to `to` is free (1: all of it).
static func _cast(space: PhysicsDirectSpaceState3D, query: PhysicsShapeQueryParameters3D, rot: Basis,
		from: Vector3, to: Vector3) -> float:
	if from.is_equal_approx(to):
		return 1.0
	query.transform = Transform3D(rot, from)
	query.motion = to - from
	var found := space.cast_motion(query)
	query.motion = Vector3.ZERO
	return found[0] if found.size() == 2 else 1.0


## Pushes the box centred on `center` out of all it is in (`flat`: sideways only).
static func _push_out(space: PhysicsDirectSpaceState3D, query: PhysicsShapeQueryParameters3D, rot: Basis,
		center: Vector3, flat: bool) -> Vector3:
	var at := center
	for i in MAX_PUSHES:
		query.transform = Transform3D(rot, at)
		var points := space.collide_shape(query, MAX_CONTACTS)
		if points.is_empty():
			_pushed_free = true
			return at
		# Pairs (a point on the box, one on the obstacle): the difference takes the box out.
		var push := Vector3.ZERO
		for k in range(0, points.size() - 1, 2):
			var between := points[k + 1] - points[k]
			if flat:
				between.y = 0.0
			if between.length_squared() > push.length_squared():
				push = between
		var direction := push.normalized()
		if push.length_squared() < 1e-10:
			# Only touching: away along the surface's normal.
			var normal: Vector3 = space.get_rest_info(query).get("normal", Vector3.UP)
			if flat:
				normal.y = 0.0
			direction = normal.normalized()
			if direction == Vector3.ZERO:
				_pushed_free = false
				return at
		at += push + direction * PUSH_EXTRA
	_pushed_free = false
	return at


static func _query_for(size: Vector3, mask: int, exclude: Array[RID]) -> PhysicsShapeQueryParameters3D:
	if _query == null:
		_query = PhysicsShapeQueryParameters3D.new()
	var shape: BoxShape3D = _shapes.get(size)
	if shape == null:
		if _shapes.size() >= MAX_SHAPES:
			_shapes.clear()
		shape = BoxShape3D.new()
		shape.size = size
		# None: Jolt's margin rounds the corners, and they would go into the wall.
		shape.margin = 0.0
		_shapes[size] = shape
	_query.shape = shape
	_query.collision_mask = mask
	_query.exclude = exclude
	return _query


static func _is_free(space: PhysicsDirectSpaceState3D, query: PhysicsShapeQueryParameters3D, rot: Basis, center: Vector3) -> bool:
	query.transform = Transform3D(rot, center)
	return space.collide_shape(query, 1).is_empty()


## Nothing between the holder and the box's centre: they are on the same side of
## the walls (`flat`: at the centre's height, so the floor doesn't count).
static func _on_holder_side(space: PhysicsDirectSpaceState3D, query: PhysicsShapeQueryParameters3D, holder: Vector3,
		center: Vector3, flat: bool) -> bool:
	var from := Vector3(holder.x, center.y, holder.z) if flat else holder
	if from.is_equal_approx(center):
		return true
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, center, query.collision_mask, query.exclude)).is_empty()


## The free spot on the holder's side nearest to `center`, in growing rings; in
## one ring, the nearest to `toward`. `center` when there is none.
static func _find_free(space: PhysicsDirectSpaceState3D, query: PhysicsShapeQueryParameters3D, rot: Basis,
		center: Vector3, toward: Vector3, holder: Vector3, flat: bool) -> Vector3:
	var directions: Array[Vector3] = []
	for k in SEARCH_DIRS:
		directions.append(Vector3(cos(TAU * k / SEARCH_DIRS), 0.0, sin(TAU * k / SEARCH_DIRS)))
	if not flat:
		directions.append_array([Vector3.UP, Vector3.DOWN])
	var radius := SEARCH_STEP
	while radius <= SEARCH_MAX:
		var best := center
		var best_distance := INF
		for direction in directions:
			var spot := center + direction * radius
			var distance := spot.distance_squared_to(toward)
			if distance < best_distance and _is_free(space, query, rot, spot) \
					and _on_holder_side(space, query, holder, spot, flat):
				best_distance = distance
				best = spot
		if best_distance < INF:
			return best
		radius += SEARCH_STEP
	return center
