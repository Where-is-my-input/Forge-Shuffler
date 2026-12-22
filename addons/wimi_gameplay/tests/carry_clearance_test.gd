extends WimiTestCase
## WimiCarryClearance in an 8 x 8 m room (inner faces of the walls at +-4) with a
## window of thin glass to the north and a counter: against a wall, along it, in a
## corner, over the counter, a small thing that would fit whole behind the wall,
## and a table at thousands of angles by the walls.

const WORLD := 1 << 4 # a layer of the game's own, to see the mask used
const TOLERANCE := 0.01
const TABLE := AABB(Vector3(-1.0, 0.0, -0.5), Vector3(2.0, 0.75, 1.0))
const CRATE := AABB(Vector3(-0.225, 0.0, -0.225), Vector3(0.45, 0.46, 0.45))
const CARROT := AABB(Vector3(-0.08, 0.0, -0.08), Vector3(0.16, 0.28, 0.16))
const HAND := Vector3(0.28, -0.34, -0.75)
## How far from the holder's feet the table may be (m): half its diagonal, the carrying distance and some.
const REACH := 2.7
const ANGLES := 20000

var _room: Node3D
var _space: PhysicsDirectSpaceState3D


func before_each() -> void:
	_room = Node3D.new()
	add_node(_room)
	_solid(Vector3(8.4, 0.2, 8.4), Vector3(0, -0.1, 0))
	for side: float in [-1.0, 1.0]:
		_solid(Vector3(0.2, 3.0, 8.4), Vector3(4.1 * side, 1.5, 0))
	_solid(Vector3(8.4, 3.0, 0.2), Vector3(0, 1.5, 4.1))
	# The north wall round its window: x 0..2, y 1..2.2, thin glass in the middle.
	_solid(Vector3(4.2, 3.0, 0.2), Vector3(-2.1, 1.5, -4.1))
	_solid(Vector3(2.2, 3.0, 0.2), Vector3(3.1, 1.5, -4.1))
	_solid(Vector3(2.0, 1.0, 0.2), Vector3(1.0, 0.5, -4.1))
	_solid(Vector3(2.0, 0.8, 0.2), Vector3(1.0, 2.6, -4.1))
	_solid(Vector3(2.0, 1.2, 0.04), Vector3(1.0, 1.6, -4.1))
	# The counter: x -2.5..-1.5, z 2.7..3.3, its top at 0.9.
	_solid(Vector3(1.0, 0.9, 0.6), Vector3(-2.0, 0.45, 3.0))
	await physics_frames(2)
	_space = _room.get_world_3d().direct_space_state


func _solid(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = WORLD
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	_room.add_child(body)
	return body


func _place(box: AABB, rot: Basis, anchor: Vector3, wanted: Vector3, on_floor: bool = false) -> Vector3:
	return WimiCarryClearance.place(_space, box, rot, anchor, wanted, on_floor, WORLD)


## How far the box goes past the walls' inner faces; negative: room left.
func _past(box: AABB, rot: Basis, origin: Vector3) -> float:
	var b := Transform3D(rot, origin) * box
	return maxf(maxf(b.end.x, -b.position.x), maxf(b.end.z, -b.position.z)) - 4.0


func test_something_on_the_floor_stops_at_walls_and_slides_along_them() -> void:
	var at := _place(TABLE, Basis(), Vector3.ZERO, Vector3(0, 0, -1.5), true)
	check(at.is_equal_approx(Vector3(0, 0, -1.5)), "far from everything it is where it is wanted: %s" % at)

	# Facing the west wall, the anchor itself is in the wall: the table backs up until it touches.
	at = _place(TABLE, Basis(), Vector3(-3.7, 0, 0), Vector3(-5.2, 0, 0), true)
	check_near(_past(TABLE, Basis(), at), 0.0, 0.02, "it touches the wall")
	check(_past(TABLE, Basis(), at) <= TOLERANCE, "and doesn't go in")
	check(absf(at.z) < 0.001 and absf(at.y) < 0.001, "straight back, on the floor: %s" % at)

	# Walking along the north wall: it slides at the carrying distance instead of coming back.
	var along := Basis(Vector3.UP, PI)
	at = _place(TABLE, along, Vector3(-1.0, 0, -3.7), Vector3(-2.5, 0, -3.7), true)
	check(_past(TABLE, along, at) <= TOLERANCE, "along the wall it doesn't go in")
	check_near(at.x, -2.5, 0.01, "it keeps its distance")
	check_near(at.z, -3.5, 0.02, "close to the wall")

	# Turned 45 degrees in a corner it leaves both walls sideways, never into the floor.
	var diagonal := Basis(Vector3.UP, PI / 4.0)
	at = _place(TABLE, diagonal, Vector3(-3.7, 0, -3.7), Vector3(-4.76, 0, -4.76), true)
	check(_past(TABLE, diagonal, at) <= TOLERANCE, "out of both walls of a corner: %s" % at)
	check_near(at.y, 0.0, 0.001, "still on the floor")


func test_something_in_the_hand_never_passes_a_wall_or_glass() -> void:
	var west := Basis(Vector3.UP, PI / 2.0)
	var head := Vector3(-3.7, 1.55, 0.0)
	var at := _place(CRATE, west, head, head + west * HAND)
	check(_past(CRATE, west, at) <= TOLERANCE and _past(CRATE, west, at) >= -0.02, "a crate stops at the wall: %s" % at)
	at = _place(CARROT, west, head, Vector3(-4.5, 1.21, 0.0))
	check(at.x - 0.08 >= -4.0 - TOLERANCE, "a small thing doesn't end whole behind it: %s" % at)
	at = _place(CARROT, Basis(), Vector3(1.0, 1.55, -3.7), Vector3(1.0, 1.3, -4.45))
	check(at.z - 0.08 >= -4.08 - TOLERANCE, "nor past the thin glass of a window: %s" % at)
	at = _place(CRATE, Basis(), Vector3(-2.0, 1.55, 2.0), Vector3(-2.0, 0.8, 2.9))
	check(at.y >= 0.9 - TOLERANCE and at.y < 0.93, "looking down on a counter it lies on it: %s" % at)
	check(Vector2(at.x + 2.0, at.z - 2.9).length() < 0.02, "right where it is wanted")


func test_only_the_mask_counts_and_not_what_is_excluded() -> void:
	var through := Vector3(-5.2, 0, 0)
	check(WimiCarryClearance.place(_space, TABLE, Basis(), Vector3.ZERO, through, true, 2).is_equal_approx(through),
		"walls of another layer don't stop it")
	var crate := _solid(Vector3.ONE, Vector3(2.0, 0.5, 0.0))
	await physics_frames(2)
	var wanted := Vector3(2.0, 0.6, 0.0)
	var head := Vector3(0.0, 1.5, 0.0)
	check(not _place(CRATE, Basis(), head, wanted).is_equal_approx(wanted), "a crate in the way stops it")
	check(WimiCarryClearance.place(_space, CRATE, Basis(), head, wanted, false, WORLD, [crate.get_rid()]).is_equal_approx(wanted),
		"excluded, it doesn't")
	check(not _place(CRATE, Basis(), head, wanted).is_equal_approx(wanted), "and that is forgotten by the next call")


func test_a_table_at_any_angle_by_the_walls_stays_in_the_room_and_near() -> void:
	# Found by chance: here the anchor's box is almost all the way through two walls, and
	# the physics gives their far faces.
	var turned := Basis(Vector3.UP, 2.419)
	var by := Vector3(-3.636159, 0.0, -3.636097)
	var there := _place(TABLE, turned, by, Vector3(-4.228982, 0.0, -3.845453), true)
	check(_past(TABLE, turned, there) <= TOLERANCE, "the north-west corner: %s" % there)
	check(Vector2(there.x - by.x, there.z - by.z).length() <= REACH, "...and near the holder")
	var rng := RandomNumberGenerator.new()
	rng.seed = 14
	var outside := 0
	var far := 0
	for i in ANGLES:
		var feet := Vector3(rng.randf_range(2.8, 3.7), 0.0, rng.randf_range(-3.7, 3.7))
		if i % 2 == 1:
			# Not by the counter, which is on the west side.
			feet = Vector3(-feet.x, 0.0, rng.randf_range(-3.7, 1.5))
		var facing := rng.randf_range(-PI, PI)
		var rot := Basis(Vector3.UP, facing + rng.randf_range(-PI, PI))
		var wanted := feet + Vector3(-sin(facing), 0.0, -cos(facing)) * rng.randf_range(0.3, 1.6)
		var at := _place(TABLE, rot, feet, wanted, true)
		if _past(TABLE, rot, at) > TOLERANCE:
			outside += 1
		if Vector2(at.x - feet.x, at.z - feet.z).length() > REACH:
			far += 1
	# Godot Physics misses a few (see the class doc); Jolt, none.
	var allowed := 0 if _space.get_class().begins_with("Jolt") else 5
	check(outside <= allowed, "of %d, %d went into a wall (%s)" % [ANGLES, outside, _space.get_class()])
	check_eq(far, 0, "and none ended far from the holder")
