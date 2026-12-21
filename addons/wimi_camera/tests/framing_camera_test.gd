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
