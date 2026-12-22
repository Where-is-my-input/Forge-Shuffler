class_name WimiStandSpot
extends RefCounted
## Where somebody can stand: for a player who comes back after a dropped
## connection, respawns, or is teleported, when the level may have changed
## meanwhile. The first of the asked poses that is still free, else the nearest
## free place around them, those reached without crossing a wall first. Always on
## a floor, never inside a wall, furniture or another player.
##
##   var spot := WimiStandSpot.new(get_world_3d().direct_space_state)
##   spot.inside = func(p: Vector3) -> bool: return room.has_point(p)
##   var pose: Variant = spot.find([last_pose, spawn], everyone_elses_feet)
##   player.global_transform = pose if pose != null else spawn
##
## A pose is where the feet are. The players' own bodies must not be in `mask`:
## they go in `others`. Call it in the physics step, on whoever decides (the
## host).

## The floor counts as one up to about 45 degrees of slope.
const FLOOR_NORMAL_Y := 0.7
## The wall check's height, as a part of the capsule's: over low things.
const SIGHT := 0.8

## The capsule.
var radius := 0.3
var height := 1.75
## What is solid.
var mask := 1
## The least distance to somebody else, between the two axes (m).
var apart := 0.8
## Who leaned on a wall or a table comes back there: only going in further than this counts (m).
var touch := 0.02
## How far above the floor the feet are put (m).
var lift := 0.02
## The search around: every so much, up to how far (m), in how many directions.
var step := 0.4
var reach := 12.0
var directions := 16
## Where the floor is looked for: from this far above the pose to this far below (m).
var floor_up := 0.4
var floor_down := 2.5
## Takes the feet's place, gives whether somebody may be there (inside the
## room, outside a hazard). Not set: anywhere.
var inside := Callable()

var _space: PhysicsDirectSpaceState3D
var _boxes: Array[AABB] = []
var _places: Array[Transform3D] = []


func _init(space: PhysicsDirectSpaceState3D) -> void:
	_space = space


## Something solid that physics doesn't know about where it is, such as
## furniture in somebody's hands: `box` in its own space, `at` where it is.
func avoid(box: AABB, at: Transform3D) -> void:
	_boxes.append(box)
	_places.append(at)


## The pose (Transform3D) to stand in, turned as the one it came from; null when
## there is no place. `wanted`: best first; one that isn't finite is passed over.
func find(wanted: Array[Transform3D], others: Array[Vector3] = []) -> Variant:
	var starts: Array[Transform3D] = []
	for t in wanted:
		if t.is_finite():
			starts.append(t)
	for t in starts:
		var spot: Variant = stand(t.origin, others)
		if spot != null:
			return Transform3D(t.basis, spot as Vector3)
	for through_walls: bool in [false, true]:
		for t in starts:
			var spot: Variant = _around(t.origin, others, through_walls)
			if spot != null:
				return Transform3D(t.basis, spot as Vector3)
	return null


## The feet (Vector3) of somebody standing at `p`, on the floor there; null if they don't fit.
func stand(p: Vector3, others: Array[Vector3] = []) -> Variant:
	if not p.is_finite() or (inside.is_valid() and not bool(inside.call(p))):
		return null
	var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * floor_up, p + Vector3.DOWN * floor_down, mask)
	var under := _space.intersect_ray(ray)
	if under.is_empty() or (under["normal"] as Vector3).y < FLOOR_NORMAL_Y:
		return null
	var feet := Vector3(p.x, (under["position"] as Vector3).y + lift, p.z)
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius - touch
	capsule.height = height
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * (height / 2.0))
	query.collision_mask = mask
	if not _space.intersect_shape(query, 1).is_empty():
		return null
	for o in others:
		if Vector2(o.x - feet.x, o.z - feet.z).length() < apart and absf(o.y - feet.y) < height:
			return null
	var here: Array[Vector3] = [feet]
	for i in _boxes.size():
		var at := _places[i]
		if WimiDropSpot.hits_person(_boxes[i], at.origin, at.basis, here, -touch, radius) \
				and feet.y + height > at.origin.y + _boxes[i].position.y:
			return null
	return feet


## The free place nearest to `from`, in rings.
func _around(from: Vector3, others: Array[Vector3], through_walls: bool) -> Variant:
	for ring in range(1, int(reach / step) + 1):
		for i in directions:
			var a := TAU * i / directions
			var p := from + Vector3(cos(a), 0.0, sin(a)) * step * ring
			if not through_walls and _wall_between(from, p):
				continue
			var spot: Variant = stand(p, others)
			if spot != null:
				return spot
	return null


func _wall_between(a: Vector3, b: Vector3) -> bool:
	var up := Vector3.UP * (height * SIGHT)
	return not _space.intersect_ray(PhysicsRayQueryParameters3D.create(a + up, b + up, mask)).is_empty()
