extends WimiTestCase
## WimiDropSpot and WimiStandSpot in a room off the world's origin (inside: x 6..14,
## z -3..3, floor at y 1, 3 m high) with a wall across part of it, a counter and a
## crate one can stack on: what is dropped and who comes back are never in
## anything, never through a wall, and always on something.

const WORLD := 1 << 4 # layers of the game's own, to see the masks used
const THINGS := 1 << 5
const ROOM := AABB(Vector3(6, 1, -3), Vector3(8, 3, 6))
const TABLE := AABB(Vector3(-1.0, 0.0, -0.5), Vector3(2.0, 0.75, 1.0))
const CARROT := AABB(Vector3(-0.08, 0.0, -0.08), Vector3(0.16, 0.28, 0.16))
const COUNTER := AABB(Vector3(12, 1, 1.5), Vector3(1.5, 0.9, 1.0))
const WALL := AABB(Vector3(9.95, 1, -3), Vector3(0.1, 3, 4))
const CRATE := AABB(Vector3(7, 1, 2), Vector3(0.5, 0.5, 0.5))
const TRIES := 3000

var _root: Node3D
var _space: PhysicsDirectSpaceState3D
var _crate: StaticBody3D


func before_each() -> void:
	_root = Node3D.new()
	add_node(_root)
	_solid(AABB(Vector3(5, 0.8, -4), Vector3(10, 0.2, 8)), WORLD)
	for x: float in [5.8, 14.0]:
		_solid(AABB(Vector3(x, 1, -3.2), Vector3(0.2, 3, 6.4)), WORLD)
	for z: float in [-3.2, 3.0]:
		_solid(AABB(Vector3(5.8, 1, z), Vector3(8.4, 3, 0.2)), WORLD)
	_solid(COUNTER, WORLD)
	_solid(WALL, WORLD)
	_crate = _solid(CRATE, THINGS)
	await physics_frames(2)
	_space = _root.get_world_3d().direct_space_state


func _solid(at: AABB, layer: int, margin: float = 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = at.size
	box.margin = margin # Jolt rounds the edges by it
	shape.shape = box
	body.add_child(shape)
	body.position = at.get_center()
	_root.add_child(body)
	return body


func _drop(box: AABB, rot: Basis = Basis.IDENTITY) -> WimiDropSpot:
	var drop := WimiDropSpot.new(_space, ROOM, box, rot)
	drop.solid_mask = WORLD
	drop.rest_mask = THINGS
	return drop


func _stand() -> WimiStandSpot:
	var spot := WimiStandSpot.new(_space)
	spot.mask = WORLD
	spot.inside = func(p: Vector3) -> bool: return ROOM.grow(0.05).has_point(p)
	return spot


## Whether the upright box overlaps a solid by more than a hair, by geometry alone.
func _in_something(box: AABB) -> bool:
	var smaller := box.grow(-0.01)
	return smaller.intersects(COUNTER) or smaller.intersects(WALL)


func test_what_is_in_the_hand_lands_where_it_was_aimed() -> void:
	var eye := Vector3(12, 2.6, -1)
	var at: Variant = _drop(CARROT).hand(Vector3(11.3, 2.0, -0.4), eye)
	check(at is Vector3 and (at as Vector3).is_equal_approx(Vector3(11.3, 1.0, -0.4)), "on the floor below: %s" % at)
	at = _drop(CARROT).hand(Vector3(12.7, 2.4, 2.0), eye)
	check(at is Vector3 and (at as Vector3).is_equal_approx(Vector3(12.7, 1.9, 2.0)), "on the counter: %s" % at)
	at = _drop(CARROT).hand(Vector3(7.25, 1.8, 2.25), null)
	check(at is Vector3 and (at as Vector3).is_equal_approx(Vector3(7.25, 1.5, 2.25)), "on the crate: %s" % at)
	var plain := _drop(CARROT)
	plain.rest_mask = 0
	at = plain.hand(Vector3(7.25, 1.8, 2.25), null)
	check(at is Vector3 and is_equal_approx((at as Vector3).y, 1.0), "rest_mask is what it can stand on: %s" % at)


func test_it_stays_on_the_droppers_side_of_a_wall() -> void:
	for side: float in [-1.0, 1.0]:
		var eye := Vector3(10.0 + side, 2.6, -1)
		var at: Variant = _drop(CARROT).hand(Vector3(10.0 - side * 0.04, 1.5, -1), eye)
		check(at is Vector3, "there is a place by the wall")
		if at is Vector3:
			check(((at as Vector3).x - 10.0) * side > 0.12, "beside the wall, on the dropper's side: %s" % at)


func test_no_place_gives_null() -> void:
	var closet := WimiDropSpot.new(_space, AABB(Vector3(12.2, 1, 1.6), Vector3(1, 0.8, 0.8)), CARROT)
	closet.solid_mask = WORLD
	check(closet.hand(Vector3(12.5, 1.2, 2), null) == null, "all of it is inside the counter")
	var feet: Array[Vector3] = []
	check(closet.furniture(Vector3(12.5, 1.2, 2), null, feet) == null, "for furniture too")


func test_over_a_rounded_edge_it_rests_a_little_lower() -> void:
	var shelf := AABB(Vector3(8, 1, -2), Vector3(1, 0.9, 1))
	_solid(shelf, WORLD, 0.04) # what a shape has unless told otherwise
	await physics_frames(2)
	var drop := _drop(CARROT)
	var worst := 0.0
	for i in 40:
		var over := 0.004 + i * 0.001
		var at: Variant = drop.hand(Vector3(shelf.position.x - 0.08 + over, 2.4, -1.5), null)
		if at is Vector3:
			worst = maxf(worst, shelf.end.y - (at as Vector3).y)
	check(worst < 0.03, "at most %.4f m lower" % worst)


func test_random_drops_are_never_in_anything() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var landed := 0
	var bad := 0
	for i in TRIES:
		var heavy := i % 2 == 0
		var box := TABLE if heavy else CARROT
		var rot := Basis(Vector3.UP, PI / 2.0 * rng.randi_range(0, 3))
		var feet: Array[Vector3] = [_random(rng), _random(rng)]
		for k in feet.size():
			feet[k].y = 1.0
		var drop := _drop(box, rot)
		var wanted := _random(rng)
		if heavy:
			wanted.y = 1.0
		var at: Variant = drop.furniture(wanted, feet[0], feet) if heavy else drop.hand(wanted, feet[0] + Vector3.UP * 1.6)
		if at == null:
			continue
		landed += 1
		var where := Transform3D(rot, at as Vector3)
		var world_box := where * box
		if _in_something(world_box) or WimiDropSpot.outside(box, where.origin, rot, ROOM.grow(0.002)):
			bad += 1
		elif heavy and WimiDropSpot.hits_person(box, where.origin, rot, feet, 0.0):
			bad += 1
		elif heavy and not is_equal_approx(where.origin.y, 1.0):
			bad += 1
	check_eq(bad, 0, "none in a wall, the counter, a player, outside or in the air")
	check(landed > TRIES * 0.7, "and most of them find a place: %d of %d" % [landed, TRIES])


func _random(rng: RandomNumberGenerator) -> Vector3:
	return Vector3(rng.randf_range(5.5, 14.5), rng.randf_range(1.0, 3.5), rng.randf_range(-3.5, 3.5))


func test_furniture_makes_way_for_people_without_physics() -> void:
	var here: Array[Vector3] = [Vector3(8, 1, 0)]
	var at: Variant = WimiDropSpot.free_spot(TABLE, Vector3(8, 1, 0), Basis(), here, ROOM, 0.25)
	check(at is Vector3 and not WimiDropSpot.hits_person(TABLE, at as Vector3, Basis(), here), "beside them: %s" % at)
	check(WimiDropSpot.free_spot(TABLE, Vector3(8, 1, 0), Basis(), here, ROOM, 0.25, 0.25) == null, "too short a reach: null")
	var above: Array[Vector3] = [Vector3(8, 1.8, 0)]
	check_eq(WimiDropSpot.free_spot(TABLE, Vector3(8, 1, 0), Basis(), above, ROOM, 0.25), Vector3(8, 1, 0), "who stands on it doesn't count")


func test_an_editor_can_aim_settle_and_say_what_is_in_the_way() -> void:
	var drop := _drop(CARROT)
	check_eq(drop.first_hit(Vector3(7.25, 1.2, 2.25), THINGS), _crate, "what it touches")
	check(drop.first_hit(Vector3(8.5, 1.2, 0), THINGS) == null, "nothing")
	check(drop.is_free(Vector3(7.25, 1.2, 2.25)), "asking about another layer doesn't change what is solid")
	check_near(drop.settle(Vector3(7.25, 2.5, 2.25), true), 1.5, 0.002, "something small comes down on the crate")
	check_near(drop.settle(Vector3(7.25, 2.5, 2.25), false), 1.0, 0.002, "furniture doesn't stand on it")
	var at: Variant = drop.aim(Vector3(12.7, 1.2, 1.6), Vector3(12.7, 2.6, -1), 1.0, false)
	check(at is Vector3 and (at as Vector3).z < 1.43, "pointed into the counter, it goes before it: %s" % at)


func test_who_comes_back_stands_where_they_were() -> void:
	var last := Transform3D(Basis(Vector3.UP, 1.0), Vector3(8, 1.02, 0))
	var spawn := Transform3D(Basis.IDENTITY, Vector3(12, 1, -2))
	var pose: Variant = _stand().find([last, spawn])
	check(pose is Transform3D and (pose as Transform3D).is_equal_approx(last), "the same place, turned the same way: %s" % pose)
	var there: Array[Vector3] = [Vector3(8.3, 1, 0)]
	pose = _stand().find([last, spawn], there)
	check(pose is Transform3D and (pose as Transform3D).origin.distance_to(spawn.origin) < 0.05, "somebody is there now: the start: %s" % pose)
	var nowhere := Transform3D(Basis.IDENTITY, Vector3(NAN, 0, INF))
	pose = _stand().find([nowhere, spawn])
	check(pose is Transform3D and (pose as Transform3D).origin.distance_to(spawn.origin) < 0.05, "a pose that isn't one is passed over")


func test_what_somebody_carries_counts_too() -> void:
	var spot := _stand()
	var last := Transform3D(Basis.IDENTITY, Vector3(8, 1, 0))
	spot.avoid(TABLE, last)
	var pose: Variant = spot.find([last])
	check(pose is Transform3D, "a place beside the table")
	if pose is Transform3D:
		var feet: Array[Vector3] = [(pose as Transform3D).origin]
		check(not WimiDropSpot.hits_person(TABLE, last.origin, last.basis, feet, -0.03), "not in it: %s" % feet[0])


func test_a_place_across_a_wall_is_the_last_choice() -> void:
	var spot := _stand()
	var last := Transform3D(Basis.IDENTITY, Vector3(9.6, 1, -1))
	spot.avoid(AABB(Vector3(-0.9, 0, -0.9), Vector3(1.25, 1, 1.8)), last)
	var pose: Variant = spot.find([last])
	check(pose is Transform3D and (pose as Transform3D).origin.x < 9.95, "the near side, though the far one is nearer: %s" % pose)
	spot.avoid(AABB(Vector3(-6, 0, -6), Vector3(6.3, 3, 12)), last)
	pose = spot.find([last])
	check(pose is Transform3D and (pose as Transform3D).origin.x > 10.05, "with that side full, the other: %s" % pose)
	spot.inside = func(_p: Vector3) -> bool: return false
	check(spot.find([last]) == null, "nowhere at all: null")


func test_random_returns_never_stand_in_anything() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var bad := 0
	for i in TRIES:
		var others: Array[Vector3] = [Vector3(rng.randf_range(6.3, 13.7), 1, rng.randf_range(-2.7, 2.7))]
		var pose: Variant = _stand().find([Transform3D(Basis.IDENTITY, _random(rng))], others)
		if not pose is Transform3D:
			bad += 1
			continue
		var feet := (pose as Transform3D).origin
		var body := AABB(feet - Vector3(0.2, 0, 0.2), Vector3(0.4, 1.75, 0.4))
		var on_counter := is_equal_approx(feet.y, COUNTER.end.y + 0.02)
		if _in_something(body) or not ROOM.has_point(feet) or not (on_counter or is_equal_approx(feet.y, 1.02)):
			bad += 1
		elif Vector2(feet.x - others[0].x, feet.z - others[0].z).length() < 0.79 and not on_counter:
			bad += 1
	check_eq(bad, 0, "all on the floor or the counter, in nothing and beside the other player")
