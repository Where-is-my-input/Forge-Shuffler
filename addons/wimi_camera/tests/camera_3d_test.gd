extends WimiTestCase
## WimiOrbitCamera, WimiFlyCamera, WimiChaseCamera and WimiCameraShake.

const FLY_ACTIONS: Array[StringName] = [&"wimi_test_fly_f", &"wimi_test_fly_b", &"wimi_test_fly_l",
	&"wimi_test_fly_r", &"wimi_test_fly_u", &"wimi_test_fly_d", &"wimi_test_fly_x"]


func after_each() -> void:
	Engine.time_scale = 1.0
	for action in FLY_ACTIONS:
		if InputMap.has_action(action):
			Input.action_release(action)
			InputMap.erase_action(action)
	Input.action_release(&"ui_right")


func _viewport(size: Vector2i = Vector2i(1280, 720)) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.own_world_3d = true
	# The picking checks go through Camera3D's projections, which in a game
	# with physics interpolation on read the transform last drawn, not the
	# one just placed: off here, as the suites run in such games too.
	viewport.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_node(viewport)
	return viewport


func _orbit(viewport: SubViewport) -> WimiOrbitCamera:
	var camera := WimiOrbitCamera.new()
	viewport.add_child(camera)
	camera.current = true
	return camera


func test_orbit_overview_zoom_and_pan_limits() -> void:
	var camera := _orbit(_viewport())
	camera.show_overview()
	var expected := maxf(40.0 / (1280.0 / 720.0), 40.0 * sin(deg_to_rad(50.0))) * 1.28
	check_near(camera.size, expected, 0.001, "overview fits the area at yaw 0")
	check(camera.overview, "overview mode is on")
	camera.zoom_by(1000.0)
	check_near(camera.size, camera.max_size, 0.0001, "zoom out stops at max_size")
	camera.zoom_by(-1000.0)
	check_near(camera.size, camera.min_size, 0.0001, "zoom in stops at min_size")
	check(not camera.overview, "zooming leaves overview")
	camera.pan_to(Vector2(500.0, -500.0))
	check_eq(camera.pan_target, Vector2(20.0, -20.0), "pan_to stays inside the area")


func test_orbit_rotation_limits() -> void:
	var camera := _orbit(_viewport())
	camera.show_overview()
	var before := camera.size
	camera.rotate_by(Vector2(-200.0, 10000.0))
	check_near(camera.pitch_degrees, camera.max_pitch_deg, 0.0001, "pitch is clamped")
	check(camera.yaw_degrees > 0.0, "dragging left turns the yaw")
	check(not is_equal_approx(camera.size, before), "the overview refits as it turns")
	camera.rotate_by(Vector2(0.0, -10000.0))
	check_near(camera.pitch_degrees, camera.min_pitch_deg, 0.0001, "pitch is clamped below too")
	var to_focus := (camera.focus - camera.global_position).normalized()
	check_near(to_focus.dot(-camera.global_basis.z), 1.0, 0.0001, "the camera looks at its focus")
	check_near(camera.global_position.distance_to(camera.focus), camera.distance, 0.001, "at its distance")


func test_orbit_ground_picking() -> void:
	var viewport := _viewport()
	var camera := _orbit(viewport)
	camera.focus = Vector3(3.0, 0.0, -2.0)
	camera.place()
	var centre := Vector2(640.0, 360.0)
	check_near(camera.ground_at(centre), Vector2(3.0, -2.0), 0.001, "flat ground: the screen centre is the focus")
	camera.height_at = func(point: Vector2) -> float: return 4.0 * exp(-point.length_squared() / 50.0)
	camera.focus = Vector3(0.0, 0.0, 0.0)
	camera.place()
	var flat_guess := camera.project_ray_origin(centre)
	var hit := camera.ground_point(centre)
	check(not is_inf(hit.x), "the hill is hit")
	check_near(hit.y, camera.elevation(Vector2(hit.x, hit.z)), 0.01, "the hit lies on the ground")
	var along := (hit - flat_guess).normalized()
	check_near(along.dot(camera.project_ray_normal(centre)), 1.0, 0.001, "the hit lies on the pick ray")
	check(Vector2(hit.x, hit.z).distance_to(Vector2.ZERO) > 0.5, "a hill moves the hit toward the camera")


func test_orbit_follow_and_pan_action() -> void:
	var viewport := _viewport()
	var camera := _orbit(viewport)
	var marker := Node3D.new()
	viewport.add_child(marker)
	marker.position = Vector3(6.0, 0.0, 4.0)
	camera.follow(marker)
	check_near(camera.size, camera.play_size, 0.0001, "follow zooms to play_size")
	for i in 120:
		camera.update_focus(1.0 / 60.0)
	check_near(camera.focus, Vector3(6.0, 0.0, 4.0), 0.01, "the followed node ends up centred")
	var start := camera.pan_target
	camera.pan(Vector2.RIGHT, 0.5)
	check(camera.follow_target == null, "panning stops following")
	check(camera.pan_target.x > start.x + 1.0 or camera.pan_target.x > 6.5, "panning moves the target right")
	var before := camera.pan_target.x
	Input.action_press(&"ui_right")
	await frames(5)
	Input.action_release(&"ui_right")
	check(camera.pan_target.x > before, "the pan action moves the view")


func _fly(viewport: SubViewport) -> WimiFlyCamera:
	var camera := WimiFlyCamera.new()
	camera.action_forward = FLY_ACTIONS[0]
	camera.action_back = FLY_ACTIONS[1]
	camera.action_left = FLY_ACTIONS[2]
	camera.action_right = FLY_ACTIONS[3]
	camera.action_up = FLY_ACTIONS[4]
	camera.action_down = FLY_ACTIONS[5]
	camera.action_fast = FLY_ACTIONS[6]
	viewport.add_child(camera)
	return camera


func test_fly_camera_registers_and_moves() -> void:
	var camera := _fly(_viewport())
	for action in FLY_ACTIONS:
		check(InputMap.has_action(action), "%s was registered" % action)
	check_eq((InputMap.action_get_events(FLY_ACTIONS[0])[0] as InputEventKey).physical_keycode, KEY_W, "forward is W")
	Input.action_press(FLY_ACTIONS[0])
	camera.fly(0.5)
	check_near(camera.position, Vector3(0.0, 0.0, -7.0), 0.001, "forward moves along -Z at speed")
	Input.action_press(FLY_ACTIONS[6])
	camera.fly(0.5)
	check_near(camera.position, Vector3(0.0, 0.0, -35.0), 0.001, "fast multiplies the speed")
	Input.action_release(FLY_ACTIONS[0])
	Input.action_release(FLY_ACTIONS[6])
	camera.look(Vector2(0.0, -100000.0))
	check_near(camera.rotation.x, deg_to_rad(camera.max_pitch_deg), 0.0001, "pitch is clamped")
	var before := camera.position
	Input.action_press(FLY_ACTIONS[4])
	camera.fly(1.0)
	check_near(camera.position - before, Vector3(0.0, 14.0, 0.0), 0.001, "up is world-vertical whatever the pitch")


func test_fly_camera_mouse_look() -> void:
	var camera := _fly(_viewport())
	camera.current = true
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	camera._unhandled_input(press)
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(100.0, 0.0)
	camera._unhandled_input(motion)
	check_near(camera.rotation.y, -0.25, 0.0001, "dragging right turns right")
	camera.release_mouse()
	camera._unhandled_input(motion)
	check_near(camera.rotation.y, -0.25, 0.0001, "no look once released")


func _chase(viewport: SubViewport, target: Node3D) -> WimiChaseCamera:
	var camera := WimiChaseCamera.new()
	camera.pad_look = false
	viewport.add_child(camera)
	camera.target = target
	camera.current = true
	return camera


func test_chase_snaps_behind_and_follows() -> void:
	var viewport := _viewport()
	var target := Node3D.new()
	viewport.add_child(target)
	var camera := _chase(viewport, target)
	check_near(camera.global_position, Vector3(0.0, 4.5, 12.0), 0.001, "snaps behind and above")
	target.position = Vector3(10.0, 0.0, 0.0)
	camera.follow(1.0 / 60.0)
	var x := camera.global_position.x
	check(x > 0.1 and x < 9.0, "eases after the target (x %s)" % x)
	for i in 240:
		camera.follow(1.0 / 60.0)
	check_near(camera.global_position, Vector3(10.0, 4.5, 12.0), 0.01, "catches up")
	target.rotation.y = PI * 0.5
	camera.snap()
	check_near(camera.global_position, Vector3(22.0, 4.5, 0.0), 0.001, "stays behind a turned target")


func test_chase_orbit_zoom_and_reset() -> void:
	var viewport := _viewport()
	var target := Node3D.new()
	viewport.add_child(target)
	var camera := _chase(viewport, target)
	camera.zoom_by(100.0)
	check_near(camera.zoom, camera.max_zoom, 0.0001, "zoom is clamped")
	camera.zoom = 1.0
	camera.set_orbit(PI * 0.5, 10.0)
	check_near(camera.get_orbit().y, deg_to_rad(camera.max_look_pitch_deg), 0.0001, "orbit pitch is clamped")
	camera.set_orbit(PI * 0.5, 0.0)
	camera.snap()
	check_near(camera.global_position, Vector3(12.0, 4.5, 0.0), 0.001, "a quarter orbit puts it at the side")
	camera.reset_view()
	for i in 180:
		camera.follow(1.0 / 60.0)
	check_near(camera.get_orbit(), Vector2.ZERO, 0.0001, "reset eases the orbit back behind")


func test_chase_inverted_look() -> void:
	var viewport := _viewport()
	var target := Node3D.new()
	viewport.add_child(target)
	var camera := _chase(viewport, target)
	camera.look_sensitivity = 0.01
	camera.set_orbit(0.0, 0.0)
	camera.orbit_by(Vector2(10.0, 10.0))
	check_near(camera.get_orbit(), Vector2(-0.1, -0.1), 0.0001, "the mouse down looks down")
	camera.invert_look = true
	camera.set_orbit(0.0, 0.0)
	camera.orbit_by(Vector2(10.0, 10.0))
	check_near(camera.get_orbit(), Vector2(-0.1, 0.1), 0.0001, "inverted it looks up, and left is still left")


func test_chase_clears_walls() -> void:
	var viewport := _viewport()
	var target := Node3D.new()
	viewport.add_child(target)
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20.0, 20.0, 1.0)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(0.0, 0.0, 6.0)
	viewport.add_child(wall)
	await physics_frames(2)
	var camera := _chase(viewport, target)
	camera.world_collision_mask = 1
	camera.snap()
	check(camera.global_position.z < 5.5, "the camera stops in front of the wall (z %s)" % camera.global_position.z)


func test_shake_decays_and_scales() -> void:
	var viewport := _viewport()
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.current = true
	var shaker := WimiCameraShake.new()
	shaker.camera = camera
	viewport.add_child(shaker)
	shaker.set_seed(7)
	shaker.shake(1.0)
	shaker._process(0.05)
	var offset := Vector2(camera.h_offset, camera.v_offset)
	check(offset.length() > 0.0, "shaking moves the camera")
	check(absf(camera.h_offset) <= shaker.max_offset_3d and absf(camera.v_offset) <= shaker.max_offset_3d, "within max_offset")
	shaker._process(1.0)
	check_eq(Vector2(camera.h_offset, camera.v_offset), Vector2.ZERO, "the shake decays back to rest")
	shaker.strength_scale = 0.0
	shaker.shake(1.0)
	check_eq(shaker.trauma, 0.0, "strength_scale 0 turns shake off")


func test_shake_is_still_while_the_clock_is_stopped() -> void:
	var viewport := _viewport()
	var camera := Camera2D.new()
	camera.offset = Vector2(5.0, 0.0)
	viewport.add_child(camera)
	var shaker := WimiCameraShake.new()
	shaker.camera = camera
	viewport.add_child(shaker)
	shaker.set_process(false)
	shaker.set_seed(7)
	shaker.shake(1.0)
	shaker._process(0.1)
	check(camera.offset != Vector2(5.0, 0.0), "shaking")
	var left := shaker.trauma
	for i in 3:
		shaker._process(0.0)
		check_near(camera.offset, Vector2(5.0, 0.0), 0.0001, "the clock stopped: at rest, at the camera's own offset")
	check_eq(shaker.trauma, left, "with what is left of the shake kept")
	shaker._process(0.1)
	check(not camera.offset.is_equal_approx(Vector2(5.0, 0.0)), "it goes on with the clock")
	shaker._process(1.0)
	check_near(camera.offset, Vector2(5.0, 0.0), 0.0001, "and ends at rest")
	shaker.shake(1.0)
	shaker._process(0.1)
	shaker._process(0.0)
	shaker.stop()
	check_near(camera.offset, Vector2(5.0, 0.0), 0.0001, "stop() with the clock stopped: at rest")
	shaker._process(0.1)
	check_near(camera.offset, Vector2(5.0, 0.0), 0.0001, "and nothing left to go on")


func test_time_scale_0_stills_the_shake() -> void:
	var viewport := _viewport()
	var camera := Camera3D.new()
	viewport.add_child(camera)
	var shaker := WimiCameraShake.new()
	shaker.camera = camera
	shaker.decay = 0.1
	viewport.add_child(shaker)
	shaker.shake(1.0)
	var shaking := func() -> bool: return Vector2(camera.h_offset, camera.v_offset) != Vector2.ZERO
	check(await wait_until(shaking, 2.0), "shaking")
	Engine.time_scale = 0.0
	await frames(3)
	check_eq(Vector2(camera.h_offset, camera.v_offset), Vector2.ZERO, "at rest while time_scale is 0")
	Engine.time_scale = 1.0
	check(await wait_until(shaking, 2.0), "and shaking again after")


func test_punch_kicks_fov_and_returns() -> void:
	var viewport := _viewport()
	var camera := Camera3D.new()
	camera.fov = 70.0
	viewport.add_child(camera)
	camera.current = true
	var shaker := WimiCameraShake.new()
	viewport.add_child(shaker)
	shaker.fov_in_time = 0.05
	shaker.fov_out_time = 0.1
	shaker.punch(1.0)
	# The kick is stepped by hand: on a busy PC one long frame would end the
	# 0.05 s dip before a frame-by-frame wait could see it.
	var kick: Tween = shaker._fov_tween
	kick.pause()
	OS.delay_msec(120)
	await tree.process_frame
	check_eq(camera.fov, 70.0, "a paused kick waits, however long the frame")
	kick.custom_step(shaker.fov_in_time)
	check(camera.fov < 66.0, "the FOV narrows")
	kick.custom_step(shaker.fov_out_time)
	check(is_equal_approx(camera.fov, 70.0), "and comes back")
	shaker.stop()
	check_eq(camera.h_offset, 0.0, "stop() puts the camera back")


func test_shake_2d_offset_is_additive() -> void:
	var viewport := _viewport()
	var camera := Camera2D.new()
	camera.offset = Vector2(5.0, -3.0)
	viewport.add_child(camera)
	var shaker := WimiCameraShake.new()
	shaker.camera = camera
	viewport.add_child(shaker)
	shaker.shake(1.0)
	shaker._process(0.05)
	check(camera.offset != Vector2(5.0, -3.0), "a 2D shake moves the offset")
	shaker._process(1.0)
	check_near(camera.offset, Vector2(5.0, -3.0), 0.0001, "and puts the base offset back")
