class_name WimiDropSpot
extends RefCounted
## Where an object let go of comes to rest, in a level with walls, counters and
## furniture anywhere: a place counts only if the object's box touches nothing
## solid there, is inside the room and on the same side of the walls as whoever
## lets go. Then the object goes down to the surface below.
##
##   var drop := WimiDropSpot.new(space, room_inside, held_box, held_basis, [held.get_rid()])
##   var at: Variant = drop.hand(aimed_at, head.global_position)
##   if at == null:
##       say(tr("No room here"))  # the piece stays in hand
##   else:
##       held.global_transform = Transform3D(held_basis, at as Vector3)
##
## `hand()` is for what is carried in the hand: exactly where the player aimed
## when it fits, else the nearest free place. `furniture()` is for what stands
## on the floor: it also stays clear of the players, and looks around on a grid.
## Both give null when there is no place.
##
## Boxes are in the object's own space, its origin at its base. Whoever decides
## (the host) asks once, when the object is let go; call it in the physics step.
## `free_spot()`, `outside()` and `hits_person()` are geometry alone and need no
## physics, for a game that keeps its own list of what is where.
##
## Under Jolt the edges of what is solid are rounded by its shape's `margin` (0.04
## by default): an object only 1 or 2 cm over an edge rests up to 2.5 cm lower.

## How far (m) from the asked place a free one is looked for.
const REACH := 2.5
## A person's capsule, and how far from it furniture stays (m).
const PERSON_RADIUS := 0.3
const PERSON_MARGIN := 0.1
## The search for what goes in the hand: rings growing by this much (m), in this many directions.
const HAND_STEP := 0.05
const HAND_REACH := 2.4
const HAND_DIRS := 16
## The slack (m) to the room's own walls: without it rounding puts the object outside by a hair.
const WALL_GAP := 0.001
## How far above the base (m) the look for the surface below starts.
const RAY_LIFT := 0.05
## Heights found are rounded to this (m).
const HEIGHT_STEP := 0.001
## How many times it goes down, each shorter: physics only says between which two parts of the way it touches.
const FALLS := 4

## What is solid: the object never goes into it.
var solid_mask := 1
## What a small object can also stand on (other objects), beside what is solid.
var rest_mask := 0
## The grid (m) furniture is looked for on.
var furniture_step := 0.25
## How high (m) above its base nothing solid may stand between whoever lets go
## and the furniture's place: lower than the lowest wall of the game.
var sight_height := 0.1
var person_radius := PERSON_RADIUS
var person_margin := PERSON_MARGIN

var _space: PhysicsDirectSpaceState3D
var _room: AABB
var _box: AABB
var _rot: Basis
var _exclude: Array[RID]
var _query := PhysicsShapeQueryParameters3D.new()
## From the object's origin to the centre of the box physics checks, and that box's height above the base.
var _to_center: Vector3
var _lift: float


## `room` is the inside of the room (world space, not turned): its floor is
## where an object with nothing below stops. Outdoors, any area around the
## players. `exclude`: the object's own body.
func _init(space: PhysicsDirectSpaceState3D, room: AABB, box: AABB, rot: Basis = Basis.IDENTITY,
		exclude: Array[RID] = []) -> void:
	_space = space
	_room = room
	_box = box
	_rot = rot
	_exclude = exclude
	# A hair smaller (touching isn't going through), its base a little above the surface it stands on.
	var checked := box.grow(-WimiCarryClearance.SKIN)
	checked.position.y += WimiCarryClearance.FLOOR_CLEARANCE
	checked.size.y -= WimiCarryClearance.FLOOR_CLEARANCE
	# Something flatter than that is checked as a thin sheet.
	checked.size = checked.size.max(Vector3.ONE * HEIGHT_STEP)
	var shape := BoxShape3D.new()
	shape.size = checked.size
	shape.margin = 0.0
	_query.shape = shape
	_query.exclude = exclude
	_to_center = rot * checked.get_center()
	_lift = checked.position.y


## Where furniture let go of at `p` stands: Vector3, or null. `dropper` is where
## the feet of whoever lets go are (null: not known), `feet` everyone's.
func furniture(p: Vector3, dropper: Variant, feet: Array[Vector3], reach: float = REACH) -> Variant:
	var land := func(c: Vector3) -> Variant:
		if not is_free(c):
			return null
		if dropper is Vector3:
			var d: Vector3 = dropper
			var y := c.y + sight_height
			if not _sees(Vector3(d.x, y, d.z), Vector3(c.x + _to_center.x, y, c.z + _to_center.z)):
				return null
		return Vector3(c.x, _floor_under(c), c.z)
	return free_spot(_box, inside(p), _rot, feet, _room, furniture_step, reach, land, person_margin, person_radius)


## Where what goes in the hand, let go of at `p`, rests: Vector3, or null. `eye`
## is where the eyes of whoever lets go are (null: not known).
func hand(p: Vector3, eye: Variant, reach: float = HAND_REACH) -> Variant:
	return _rest(p, eye, reach, true)


## Where a piece pointed at `p` goes in a level editor: there if it fits, else
## the nearest free place up to `reach` m away that `eye` sees; null if none.
## `small`: it can stand on other objects, as in hand(); else only on what is
## solid, as in furniture().
func aim(p: Vector3, eye: Variant, reach: float, small: bool) -> Variant:
	return _rest(p, eye, reach, small)


## The height at which what stands at `p` stops when what was below it goes
## away: straight down. What was already a little inside something solid goes
## down to what its middle finds below.
func settle(p: Vector3, small: bool) -> float:
	if not is_free(p):
		return minf(_surface_under(p), p.y)
	return minf(maxf(_floor_under(p), _surface_under(p)) if small else _floor_under(p), p.y)


## `p` moved so the whole turned box is inside the room, between floor and ceiling.
func inside(p: Vector3) -> Vector3:
	var b := Transform3D(_rot, Vector3.ZERO) * _box
	var out := p
	for axis: int in [Vector3.AXIS_X, Vector3.AXIS_Z]:
		var lo := _room.position[axis] - b.position[axis] + WALL_GAP
		var hi := _room.end[axis] - b.end[axis] - WALL_GAP
		out[axis] = clampf(p[axis], lo, hi) if lo <= hi else _room.get_center()[axis]
	var bottom := _room.position.y
	out.y = clampf(p.y, bottom, maxf(_room.end.y - b.end.y - WALL_GAP, bottom))
	return out


## The object's box, standing at `p`, touches nothing solid.
func is_free(p: Vector3) -> bool:
	return not hits(p, solid_mask)


## The object's box, standing at `p`, touches something in `mask`.
func hits(p: Vector3, mask: int) -> bool:
	_query.collision_mask = mask
	_query.transform = Transform3D(_rot, p + _to_center)
	return not _space.collide_shape(_query, 1).is_empty()


## The first body in `mask` that the object's box touches, standing at `p`; null if none.
func first_hit(p: Vector3, mask: int) -> Node3D:
	if not hits(p, mask):
		return null
	var found := _space.intersect_shape(_query, 1)
	return null if found.is_empty() else found[0]["collider"] as Node3D


## Geometry alone: the place on a grid of `step` m around `p`, nearest to it and
## up to `reach` m away, where `box` turned by `rot` touches nobody in `feet`
## and is inside `room` (only x and z count); `p` itself when it is free, even
## outside the room. null if none. Ties go by the order of the search, always
## the same. `land`, when given, takes each place and says where the object
## ends up (Vector3), or null if it can't be there.
static func free_spot(box: AABB, p: Vector3, rot: Basis, feet: Array[Vector3], room: AABB, step: float,
		reach: float = REACH, land: Callable = Callable(), margin: float = PERSON_MARGIN,
		radius: float = PERSON_RADIUS) -> Variant:
	var first: Variant = _land_clear(box, p, rot, feet, land, margin, radius)
	if first != null:
		return first
	var n := ceili(reach / step)
	var best: Variant = null
	var best_d := INF
	for ix in range(-n, n + 1):
		for iz in range(-n, n + 1):
			var c := Vector3(p.x + ix * step, p.y, p.z + iz * step)
			var d := Vector2(ix, iz).length() * step
			if d > reach or d >= best_d or outside(box, c, rot, room):
				continue
			var spot: Variant = _land_clear(box, c, rot, feet, land, margin, radius)
			if spot != null:
				best = spot
				best_d = d
	return best


## The box at `p`, turned by `rot`, goes past the walls of `room` (x and z).
static func outside(box: AABB, p: Vector3, rot: Basis, room: AABB) -> bool:
	var b := Transform3D(rot, p) * box
	return b.position.x < room.position.x or b.end.x > room.end.x \
			or b.position.z < room.position.z or b.end.z > room.end.z


## The box at `p` touches the capsule of someone standing at `feet`. Who stands
## on top of it doesn't count. `margin` is the slack beyond the capsule
## (negative: touching doesn't count).
static func hits_person(box: AABB, p: Vector3, rot: Basis, feet: Array[Vector3], margin: float = PERSON_MARGIN,
		radius: float = PERSON_RADIUS) -> bool:
	var inverse := rot.inverse()
	var r := radius + margin
	for f in feet:
		if f.y >= p.y + box.end.y:
			continue
		var l := inverse * (f - p)
		var dx := maxf(maxf(box.position.x - l.x, l.x - box.end.x), 0.0)
		var dz := maxf(maxf(box.position.z - l.z, l.z - box.end.z), 0.0)
		if dx * dx + dz * dz < r * r:
			return true
	return false


static func _land_clear(box: AABB, c: Vector3, rot: Basis, feet: Array[Vector3], land: Callable, margin: float,
		radius: float) -> Variant:
	var spot: Variant = land.call(c) if land.is_valid() else c
	return null if spot == null or hits_person(box, spot as Vector3, rot, feet, margin, radius) else spot


func _rest(p: Vector3, eye: Variant, reach: float, small: bool) -> Variant:
	var at := inside(p)
	if not is_free(at):
		var near: Variant = _nearest_free(at, eye, reach)
		if near == null:
			return null
		at = near
	var y := _floor_under(at)
	return Vector3(at.x, maxf(y, _surface_under(at)) if small else y, at.z)


## The free place nearest to `p` that `eye` sees; in one ring, the nearest to the eye.
func _nearest_free(p: Vector3, eye: Variant, reach: float) -> Variant:
	for ring in range(1, roundi(reach / HAND_STEP) + 1):
		var best: Variant = null
		var best_d := INF
		for k in HAND_DIRS:
			var a := TAU * k / HAND_DIRS
			var c := p + Vector3(cos(a), 0.0, sin(a)) * (ring * HAND_STEP)
			var d := 0.0 if not eye is Vector3 else c.distance_squared_to(eye as Vector3)
			if d >= best_d or outside(_box, c, _rot, _room) or not is_free(c):
				continue
			if eye is Vector3 and not _sees(eye as Vector3, c + _to_center):
				continue
			best = c
			best_d = d
		if best != null:
			return best
	return null


func _sees(from: Vector3, to: Vector3) -> bool:
	if from.is_equal_approx(to):
		return true
	return _space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, solid_mask, _exclude)).is_empty()


## The height of what is solid below the object at `p`: the whole box goes down until it touches.
func _floor_under(p: Vector3) -> float:
	var bottom := _room.position.y
	var y := p.y
	var depth := p.y - bottom + _lift + 0.1
	_query.collision_mask = solid_mask
	for i in FALLS:
		_query.transform = Transform3D(_rot, Vector3(p.x, y, p.z) + _to_center)
		_query.motion = Vector3.DOWN * depth
		var found := _space.cast_motion(_query)
		_query.motion = Vector3.ZERO
		if found.size() != 2:
			break
		y -= depth * found[0]
		depth = depth * (found[1] - found[0]) + HEIGHT_STEP
	return maxf(snappedf(y + _lift, HEIGHT_STEP), bottom)


## The height of what is below the object's origin at `p`, counting what a small object can stand on.
func _surface_under(p: Vector3) -> float:
	var bottom := _room.position.y
	var query := PhysicsRayQueryParameters3D.create(p + Vector3.UP * RAY_LIFT, Vector3(p.x, bottom - 0.1, p.z),
		solid_mask | rest_mask, _exclude)
	var hit := _space.intersect_ray(query)
	return bottom if hit.is_empty() else maxf(snappedf((hit["position"] as Vector3).y, HEIGHT_STEP), bottom)
