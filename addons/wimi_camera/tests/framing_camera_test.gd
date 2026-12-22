extends WimiTestCase
## WimiFramingCamera3D: the checks of SabaoBall's tests/run_action_camera.gd,
## with plain points instead of a match state.

const STEP := 1.0 / 60.0


func _rig(projection: Camera3D.ProjectionType = Camera3D.PROJECTION_ORTHOGONAL, size: Vector2i = Vector2i(1440, 900)) -> WimiFramingCamera3D:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.own_world_3d = true
	# The checks see what is framed through Camera3D.unproject_position, which
	# in a game with physics interpolation on reads the transform last drawn,
	# not the one just framed: off here, as the suites run in such games too.
	viewport.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_node(viewport)
	var camera := WimiFramingCamera3D.new()
	camera.projection = projection
	camera.size = 38.0
	camera.fov = 50.0
	camera.min_size = 22.0
	camera.safe_top = 160.0
	camera.safe_bottom = 218.0
	camera.safe_left = 72.0
	camera.safe_right = 72.0
	camera.focus_bounds = AABB(Vector3(-8.5, -1.0, -13.5), Vector3(17.0, 10.0, 27.0))
	var eye := Vector3(0.0, 26.0, 20.0)
	camera.transform = Transform3D(Basis.looking_at(-eye, Vector3.UP), eye)
	viewport.add_child(camera)
	camera.current = true
	return camera


## The points a game would pass: the player's feet and head, the ball, and
## some width either side.
func _points(camera: WimiFramingCamera3D, player: Vector3, ball: Vector3, lead: Vector3) -> PackedVector3Array:
	var side := camera.global_basis.x * 0.8
	return PackedVector3Array([player - Vector3.UP * 0.7, player + Vector3.UP * 2.6, ball - Vector3.UP * 0.5,
		ball + Vector3.UP * 0.6, lead, player - side, player + side, ball - side, ball + side])


func _frame(camera: WimiFramingCamera3D, player: Vector3, ball: Vector3, velocity: Vector3 = Vector3.ZERO, snap: bool = false) -> void:
	var lead := camera.lead(ball, velocity)
	var aim := player.lerp(lead, 0.45)
	camera.frame(aim, _points(camera, player, ball, lead), STEP, snap)


func _visible(camera: WimiFramingCamera3D, player: Vector3, ball: Vector3, label: String) -> void:
	var size := camera.get_viewport().get_visible_rect().size
	var rect := camera.safe_rect(size).grow(0.5)
	for point in [player - Vector3.UP * 0.7, player + Vector3.UP * 2.6, ball]:
		var inside: bool = not camera.is_position_behind(point) and rect.has_point(camera.unproject_position(point))
		check(inside, "%s: %s stays inside the safe rect" % [label, point])


func test_close_view_and_smooth_pan() -> void:
	var camera := _rig()
	var rest_basis := camera.global_basis
	_frame(camera, Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.3, 1.0))
	check(camera.size < 30.0, "nearby action gets a closer view (size %s)" % camera.size)
	_visible(camera, Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.3, 1.0), "initial")
	var old_focus := camera.focus
	_frame(camera, Vector3(6.0, 1.0, 8.0), Vector3(7.0, 1.0, 10.0))
	var moved := camera.focus.distance_to(old_focus)
	check(moved > 0.01 and moved < 2.0, "ordinary action pans smoothly (moved %s)" % moved)
	_visible(camera, Vector3(6.0, 1.0, 8.0), Vector3(7.0, 1.0, 10.0), "moving before the pan settles")
	for i in 90:
		_frame(camera, Vector3(6.0, 1.0, 8.0), Vector3(7.0, 1.0, 10.0))
	check(camera.focus.distance_to(old_focus) > 5.0, "the camera follows the action away from the centre")
	check(camera.global_basis.is_equal_approx(rest_basis), "panning keeps the orientation")


func test_corners_stay_visible_both_projections() -> void:
	for projection in [Camera3D.PROJECTION_ORTHOGONAL, Camera3D.PROJECTION_PERSPECTIVE]:
		var camera := _rig(projection)
		var rest_basis := camera.global_basis
		var name := "orthographic" if projection == Camera3D.PROJECTION_ORTHOGONAL else "perspective"
		_frame(camera, Vector3.ZERO, Vector3.ZERO)
		for player in [Vector3(-7.0, 1.0, -11.0), Vector3(7.0, 3.0, 11.0), Vector3(-7.0, 1.0, 11.0)]:
			for ball in [Vector3(7.0, 5.0, 11.0), Vector3(-7.0, 0.3, -11.0), Vector3(7.0, 0.3, -11.0)]:
				_frame(camera, player, ball)
				_visible(camera, player, ball, "%s opposite corners" % name)
				check(camera.global_basis.is_equal_approx(rest_basis), "%s pan and zoom keep the orientation" % name)


func test_zoom_returns_gradually_and_delta_zero_holds() -> void:
	var camera := _rig()
	_frame(camera, Vector3(-7.0, 1.0, -11.0), Vector3(7.0, 4.0, 11.0))
	var expanded := camera.framing_size
	_frame(camera, Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.3, 1.0))
	check(camera.framing_size < expanded and camera.framing_size > 30.0, "zoom returns inward gradually (%s from %s)" % [camera.framing_size, expanded])
	var held_position := camera.global_position
	var held_size := camera.size
	var points := _points(camera, Vector3.ZERO, Vector3(0.0, 0.3, 1.0), Vector3(0.0, 0.3, 1.0))
	for i in 20:
		camera.frame(Vector3(3.0, 0.0, 3.0), points, 0.0)
	check(camera.global_position == held_position and camera.size == held_size, "delta 0 (paused) holds the framing")


func test_cut_snaps() -> void:
	var camera := _rig()
	_frame(camera, Vector3.ZERO, Vector3.ZERO)
	camera.cut()
	_frame(camera, Vector3(-6.0, 1.0, -8.0), Vector3(-5.0, 0.3, -7.0))
	var aim := Vector3(-6.0, 1.0, -8.0).lerp(Vector3(-5.0, 0.3, -7.0), 0.45)
	# The aim is biased toward the safe rect's centre, so compare across the view.
	var gap := camera.focus - aim
	check_near(gap.dot(camera.global_basis.z), 0.0, 0.001, "after a cut the focus lands on the aim at once")
	check(gap.length() < 3.0, "the cut does not ease in")


func test_lead_is_capped_and_bounded() -> void:
	var camera := _rig()
	var still := camera.lead(Vector3.ZERO, Vector3.ZERO)
	var fast := camera.lead(Vector3.ZERO, Vector3(1000.0, 0.0, 0.0))
	check_near(still, Vector3.ZERO, 0.0001, "no velocity, no lead")
	check_near(fast.distance_to(still), camera.max_lookahead, 0.0001, "anticipation is capped at max_lookahead")
	var outside := camera.lead(Vector3(20.0, 0.0, 30.0), Vector3.ZERO)
	check_near(outside, Vector3(8.5, 0.0, 13.5), 0.0001, "lead stays inside focus_bounds")


func test_resized_viewports() -> void:
	for size in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(900, 900)]:
		var camera := _rig(Camera3D.PROJECTION_ORTHOGONAL, size)
		_frame(camera, Vector3(-7.0, 1.0, -11.0), Vector3(7.0, 4.0, 11.0))
		_visible(camera, Vector3(-7.0, 1.0, -11.0), Vector3(7.0, 4.0, 11.0), "viewport %s" % size)


func test_fixed_comfort_view() -> void:
	var camera := _rig()
	var rest_position := camera.global_position
	_frame(camera, Vector3(6.0, 1.0, 8.0), Vector3(7.0, 4.0, 10.0))
	check(camera.global_position != rest_position, "the action view moved")
	camera.fixed = true
	check(camera.global_position.is_equal_approx(rest_position) and is_equal_approx(camera.size, 38.0), "fixed restores the rest pose and size")
	_frame(camera, Vector3(-6.0, 1.0, -8.0), Vector3(-7.0, 4.0, -10.0))
	check(camera.global_position.is_equal_approx(rest_position), "fixed ignores the action")
	camera.fixed = false
	_frame(camera, Vector3(-6.0, 1.0, -8.0), Vector3(-7.0, 4.0, -10.0))
	check(not camera.global_position.is_equal_approx(rest_position), "leaving fixed snaps to the action")


func test_max_size_caps_zoom() -> void:
	var camera := _rig()
	camera.max_size = 25.0
	_frame(camera, Vector3(-7.0, 1.0, -11.0), Vector3(7.0, 4.0, 11.0))
	check_near(camera.size, 25.0, 0.0001, "max_size caps the zoom-out")


func test_safe_rect_caps_margins() -> void:
	var camera := _rig()
	var rect := camera.safe_rect(Vector2(1440.0, 900.0))
	check_eq(rect, Rect2(72.0, 160.0, 1296.0, 522.0), "pixel margins")
	var small := camera.safe_rect(Vector2(400.0, 300.0))
	check_near(small.position.y, 90.0, 0.0001, "a margin never takes more than safe_max_share")
	camera.safe_rect_provider = func(size: Vector2) -> Rect2: return Rect2(Vector2.ZERO, size * 0.5)
	check_eq(camera.safe_rect(Vector2(100.0, 80.0)), Rect2(0.0, 0.0, 50.0, 40.0), "a provider overrides the margins")


## Two seconds of play with the ball running from corner to corner, a cut at frame
## 60, zooming right in: the [focus, framing size] at some of the frames.
func _rally(camera: WimiFramingCamera3D) -> Array:
	camera.min_size = 10.0
	var seen: Array = []
	for f in 120:
		var t := f * STEP
		var player := Vector3(sin(t * 3.0) * 6.0, 1.0, cos(t * 2.0) * 9.0)
		var ball := Vector3(-7.0 + t * 7.0, 0.3 + absf(sin(t * 4.0)) * 4.0, sin(t * 2.5) * 11.0)
		if f == 60:
			camera.cut()
		_frame(camera, player, ball, Vector3(7.0, 0.0, cos(t * 2.5) * 27.5))
		if f in [0, 1, 30, 59, 60, 61, 119]:
			seen.append([camera.focus, camera.framing_size])
	return seen


func test_defaults_frame_as_before_the_easing_options() -> void:
	# Taken from 1.1.1, the last version without them.
	var orthographic := [
		[Vector3(-2.87249, 0.37910, 6.43790), 17.15847],
		[Vector3(-2.85342, 0.39022, 6.45492), 17.13931],
		[Vector3(0.91903, 1.96225, 8.42486), 12.54434],
		[Vector3(1.66255, 1.14368, 3.49676), 22.22212],
		[Vector3(0.80636, 1.66812, 0.32319), 16.83707],
		[Vector3(0.79580, 1.67539, 0.29433), 16.82050],
		[Vector3(0.98550, 1.91311, -8.50205), 11.49055],
	]
	var perspective := [
		[Vector3(-2.87249, 0.44474, 6.35257), 13.47645],
		[Vector3(-2.85342, 0.45542, 6.37016), 13.47118],
		[Vector3(0.91903, 1.95360, 8.43611), 11.79600],
		[Vector3(1.66255, 1.07525, 3.58572), 20.75077],
		[Vector3(0.80636, 1.57962, 0.43824), 20.76746],
		[Vector3(0.79580, 1.58682, 0.40947), 20.75253],
		[Vector3(0.98550, 1.90846, -8.49601), 12.46694],
	]
	for projection: Camera3D.ProjectionType in [Camera3D.PROJECTION_ORTHOGONAL, Camera3D.PROJECTION_PERSPECTIVE]:
		var expected: Array = orthographic if projection == Camera3D.PROJECTION_ORTHOGONAL else perspective
		var seen := _rally(_rig(projection))
		for i in expected.size():
			check_near(seen[i][0], expected[i][0], 0.0001, "projection %d, sample %d: the same focus" % [projection, i])
			check_near(seen[i][1], expected[i][1], 0.0001, "projection %d, sample %d: the same size" % [projection, i])


## A side view of the plane z = 0, 16:9, 20 m high at the focus, that a cut has
## put on the origin.
func _side_rig(pitch_deg: float = 0.0) -> WimiFramingCamera3D:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1600, 900)
	viewport.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF # as in _rig()
	add_node(viewport)
	var camera := WimiFramingCamera3D.new()
	camera.fov = 40.0
	camera.min_size = 20.0
	camera.rotation_degrees.x = pitch_deg
	viewport.add_child(camera)
	camera.ease_to(Vector3.ZERO, 20.0, PackedVector3Array(), STEP)
	return camera


## Frames until `value` (of the camera) is within a tenth of the way to `goal`.
func _frames_to(camera: WimiFramingCamera3D, aim: Vector3, size: float, value: Callable, goal: float) -> int:
	var start: float = value.call()
	for f in 600:
		camera.ease_to(aim, size, PackedVector3Array(), STEP)
		var now: float = value.call()
		check(absf(now - start) <= absf(goal - start) + 0.0001, "it never overshoots (%s for %s)" % [now, goal])
		if absf(goal - now) < absf(goal - start) * 0.1:
			return f
	return 600


func test_springs_have_their_own_times() -> void:
	var camera := _side_rig()
	camera.pan_time = 0.3
	camera.rise_time = 0.6
	camera.zoom_out_time = 0.5
	camera.zoom_in_time = 1.5
	var across := _frames_to(camera, Vector3(8, 0, 0), 20.0, func() -> float: return camera.focus.x, 8.0)
	var up := _frames_to(camera, Vector3(8, 8, 0), 20.0, func() -> float: return camera.focus.y, 8.0)
	var out := _frames_to(camera, Vector3(8, 8, 0), 40.0, func() -> float: return camera.framing_size, 40.0)
	for i in 600:
		camera.ease_to(Vector3(8, 8, 0), 40.0, PackedVector3Array(), STEP)
	var back := _frames_to(camera, Vector3(8, 8, 0), 20.0, func() -> float: return camera.framing_size, 20.0)
	check_between(float(up) / across, 1.8, 2.2, "twice the time up as across (%d and %d frames)" % [up, across])
	check_between(float(back) / out, 2.7, 3.3, "three times as long zooming in as out (%d and %d frames)" % [back, out])


func test_springs_start_gently_and_a_cut_stops_them() -> void:
	var camera := _side_rig()
	camera.pan_time = 0.5
	camera.rise_time = 0.5
	camera.zoom_out_time = 0.5
	camera.zoom_in_time = 0.5
	var aim := Vector3(10, 5, 0)
	camera.ease_to(aim, 40.0, PackedVector3Array(), STEP)
	var first := camera.focus.length()
	var before := camera.focus
	camera.ease_to(aim, 40.0, PackedVector3Array(), STEP)
	check_gt(camera.focus.distance_to(before), first * 1.5, "the pan picks up speed instead of jolting off")
	for i in 10:
		camera.ease_to(aim, 40.0, PackedVector3Array(), STEP)
	var held := camera.global_position
	camera.ease_to(aim, 40.0, PackedVector3Array(), 0.0)
	check_eq(camera.global_position, held, "delta 0 holds it, moving or not")
	camera.cut()
	camera.ease_to(aim, 40.0, PackedVector3Array(), STEP)
	check_near(camera.focus, aim, 0.0001, "a cut lands on the aim")
	check_near(camera.framing_size, 40.0, 0.0001, "and on the size")
	camera.ease_to(aim, 40.0, PackedVector3Array(), STEP)
	check_near(camera.focus, aim, 0.0001, "with no speed left over")
	check_near(camera.framing_size, 40.0, 0.0001, "in the zoom either")


func test_a_zoom_forced_out_does_not_spring_back() -> void:
	var camera := _side_rig()
	camera.zoom_in_time = 1.0
	camera.ease_to(Vector3.ZERO, 40.0, PackedVector3Array(), STEP, true)
	# A point holds the view open while the wanted size stays small.
	var far := PackedVector3Array([Vector3(0, 19, 0)])
	for i in 120:
		camera.ease_to(Vector3.ZERO, 20.0, far, STEP)
	var held := camera.framing_size
	check_near(held, 38.0 * camera.fit_margin, 0.001, "the point stays visible")
	camera.ease_to(Vector3.ZERO, 20.0, PackedVector3Array(), STEP)
	check_lt(held - camera.framing_size, 0.05, "once it is gone the zoom starts in from rest")


func test_dead_zone_ignores_small_moves_and_grows_with_the_zoom() -> void:
	var camera := _side_rig()
	camera.dead_zone = Vector2(2.0, 1.0)
	for i in 60:
		camera.ease_to(Vector3(sin(i * 0.2) * 1.9, cos(i * 0.2) * 0.9, 0), 20.0, PackedVector3Array(), STEP)
	check_near(camera.focus, Vector3.ZERO, 0.0001, "inside the zone nothing moves")
	for i in 600:
		camera.ease_to(Vector3(5, -4, 0), 20.0, PackedVector3Array(), STEP)
	check_near(camera.focus, Vector3(3, -3, 0), 0.001, "past it the view follows what lies outside")
	camera.ease_to(Vector3.ZERO, 40.0, PackedVector3Array(), STEP, true)
	check_near(camera.focus, Vector3.ZERO, 0.0001, "a snap forgets the aim it held")
	for i in 60:
		camera.ease_to(Vector3(3.9, 1.9, 0), 40.0, PackedVector3Array(), STEP)
	check_near(camera.focus, Vector3.ZERO, 0.0001, "twice the zoom, twice the zone")


func test_edge_push_moves_the_view_instead_of_the_zoom() -> void:
	var camera := _side_rig()
	camera.edge_push = 0.5
	camera.edge_margin = 2.0
	camera.follow_rate = 0.0
	var half := Vector2(20.0 * 16.0 / 9.0, 20.0) * 0.5 - Vector2(2, 2)
	# The view follows a runner off to the right, then one falling away.
	var runner := Vector3.ZERO
	for i in 100:
		runner.x += 0.4
		camera.ease_to(Vector3.ZERO, 20.0, PackedVector3Array([runner]), STEP)
		check(runner.x - camera.focus.x <= half.x + 0.001, "the runner stays off the edge (%s)" % (runner.x - camera.focus.x))
	check_near(camera.focus, Vector3(40.0 - half.x, 0, 0), 0.001, "pushed only as far as it takes")
	check_near(camera.framing_size, 20.0, 0.0001, "and the zoom never moved")
	var before := camera.focus
	camera.ease_to(Vector3.ZERO, 20.0, PackedVector3Array([runner + Vector3(0, -30, 0)]), STEP)
	check_near(camera.focus - before, Vector3(0, -0.5, 0), 0.001, "a sudden drop pushes by edge_push at most")
	before = camera.focus
	camera.ease_to(Vector3.ZERO, 20.0, PackedVector3Array([before - Vector3(50, 0, 0), before + Vector3(50, 0, 0)]), STEP)
	check_near(camera.focus, before, 0.0001, "two too far apart push neither way")
	camera.ease_to(Vector3.ZERO, 20.0, PackedVector3Array([before + Vector3(half.x + 0.3, 0, 0), before - Vector3(half.x - 0.1, 0, 0)]), STEP)
	check_near(camera.focus.x - before.x, 0.1, 0.001, "nor one out at the other side")
	camera.ease_to(Vector3.ZERO, 20.0, PackedVector3Array([Vector3(30, 0, 0)]), STEP, true)
	check_near(camera.focus, Vector3.ZERO, 0.0001, "a snap isn't pushed")


func test_edge_push_keeps_to_the_safe_rect() -> void:
	var camera := _side_rig()
	camera.edge_push = 100.0
	camera.follow_rate = 0.0
	camera.safe_top = 180.0
	camera.safe_left = 160.0
	for depth: float in [-3.0, 0.0, 3.0]:
		var point := camera.focus + Vector3(-30, 30, depth)
		camera.ease_to(Vector3.ZERO, 20.0, PackedVector3Array([point]), STEP)
		check_near(camera.unproject_position(point), Vector2(160, 180), 0.01, "%s m deep, the point lands on the safe rect's corner" % depth)


func test_upright_keeps_to_the_plane() -> void:
	for upright: bool in [true, false]:
		var camera := _side_rig(-20.0)
		camera.upright = upright
		camera.edge_push = 100.0
		camera.follow_rate = 0.0
		camera.ease_to(Vector3.ZERO, 20.0, PackedVector3Array([Vector3(0, 15, 0)]), STEP)
		check_gt(camera.focus.y, 1.0, "pushed up")
		check_eq(absf(camera.focus.z) < 0.0001, upright, "upright, the focus stays on the plane (%s)" % camera.focus)
	var spring := _side_rig(-20.0)
	spring.upright = true
	spring.pan_time = 0.2
	spring.rise_time = 0.8
	for i in 10:
		spring.ease_to(Vector3(6, 6, 0), 20.0, PackedVector3Array(), STEP)
		check_near(spring.focus.z, 0.0, 0.0001, "and the springs keep it there")


func test_ease_to_takes_the_aim_and_size_as_given() -> void:
	var camera := _side_rig()
	camera.focus_bounds = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
	camera.ease_to(Vector3(50, 0, 0), 5.0, PackedVector3Array(), 0.0, true)
	check_near(camera.focus, Vector3(50, 0, 0), 0.0001, "focus_bounds don't hold the aim")
	check_near(camera.framing_size, 5.0, 0.0001, "nor min_size the size")
	camera.max_size = 30.0
	camera.ease_to(Vector3.ZERO, 50.0, PackedVector3Array(), 0.0, true)
	check_near(camera.framing_size, 30.0, 0.0001, "max_size does")
	camera.fixed = true
	var rest := camera.global_position
	camera.ease_to(Vector3(9, 9, 0), 25.0, PackedVector3Array(), STEP, true)
	check_eq(camera.global_position, rest, "fixed ignores it")
