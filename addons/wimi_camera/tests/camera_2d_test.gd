extends WimiTestCase

## A glide is measured step by step: every frame as long as the next, however slow the game
## the suite runs in, or a hitch would look like a jump.
const ENGINE_ARGS := ["--fixed-fps", "60"]

const GROUP := &"wimi_camera_test_members"


func _viewport(size: Vector2i = Vector2i(1280, 720)) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.disable_3d = true
	viewport.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_node(viewport)
	return viewport


func _group_camera(viewport: SubViewport) -> WimiGroupCamera2D:
	var camera := WimiGroupCamera2D.new()
	camera.group = GROUP
	camera.auto_update = false
	viewport.add_child(camera)
	return camera


func _member(viewport: SubViewport, at: Vector2) -> Node2D:
	var node := Node2D.new()
	node.position = at
	node.add_to_group(GROUP)
	viewport.add_child(node)
	return node


func test_frames_the_middle_and_clamps_zoom() -> void:
	var viewport := _viewport()
	var camera := _group_camera(viewport)
	_member(viewport, Vector2(-100.0, 0.0))
	_member(viewport, Vector2(300.0, 200.0))
	var members := camera.member_positions()
	check_eq(members.size(), 2, "both members are found")
	check(camera.frame_points(members, 0.016), "framing happens")
	check_near(camera.global_position, Vector2(100.0, 100.0), 0.001, "the first frame snaps to the middle")
	check_near(camera.zoom.x, camera.max_zoom, 0.0001, "a tight group zooms in to max_zoom")
	var far: Array[Vector2] = [Vector2(-5000.0, 0.0), Vector2(5000.0, 0.0)]
	camera.snap()
	camera.frame_points(far, 0.016)
	check_near(camera.zoom.x, camera.min_zoom, 0.0001, "a spread group zooms out to min_zoom")
	var empty: Array[Vector2] = []
	check(not camera.frame_points(empty, 0.016), "nothing to frame is reported")


func test_zoom_fits_box_with_margin() -> void:
	var viewport := _viewport()
	var camera := _group_camera(viewport)
	camera.min_zoom = 0.01
	camera.max_zoom = 10.0
	camera.margin = 100.0
	# 1080 + 200 margin = 1280 wide: exactly the viewport, so zoom 1.
	check_near(camera.zoom_for(Vector2(1080.0, 10.0), Vector2(1280.0, 720.0)), 1.0, 0.0001, "box plus margin fills the width")
	check_near(camera.zoom_for(Vector2(0.0, 1240.0), Vector2(1280.0, 720.0)), 0.5, 0.0001, "the taller side decides")


func test_smoothing_is_frame_rate_independent() -> void:
	var viewport := _viewport()
	var one := _group_camera(viewport)
	var two := _group_camera(viewport)
	var start: Array[Vector2] = [Vector2.ZERO, Vector2(100.0, 0.0)]
	var goal: Array[Vector2] = [Vector2(1000.0, 400.0), Vector2(2400.0, 900.0)]
	one.frame_points(start, 0.0)
	two.frame_points(start, 0.0)
	one.frame_points(goal, 0.1)
	two.frame_points(goal, 0.05)
	two.frame_points(goal, 0.05)
	check(one.global_position.distance_to(Vector2(50.0, 0.0)) > 1.0, "the camera moved toward the goal")
	check(one.global_position.distance_to(Vector2(1700.0, 650.0)) > 1.0, "but did not jump there")
	check_near(one.global_position, two.global_position, 0.01, "one 0.1 s step equals two 0.05 s steps")
	check_near(one.zoom.x, two.zoom.x, 0.0001, "the zoom eases the same way")
	check_near(WimiGroupCamera2D.smoothing_weight(6.0, 0.1), 1.0 - exp(-0.6), 0.000001, "weight is 1 - e^(-rate*dt)")


func test_vertical_bias_is_a_screen_share() -> void:
	var viewport := _viewport()
	var camera := _group_camera(viewport)
	var points: Array[Vector2] = [Vector2.ZERO, Vector2(2000.0, 0.0)]
	camera.frame_points(points, 0.016)
	var expected := -(camera.above_fraction - 0.5) * 720.0 / camera.zoom.y
	check_near(camera.offset.y, expected, 0.001, "offset keeps 2/3 of the screen above")
	camera.above_fraction = 0.5
	camera.frame_points(points, 0.016)
	check_near(camera.offset.y, 0.0, 0.0001, "0.5 is dead centre")


func test_auto_update_follows_the_group() -> void:
	var viewport := _viewport()
	var camera := WimiGroupCamera2D.new()
	camera.group = GROUP
	viewport.add_child(camera)
	_member(viewport, Vector2(400.0, -200.0))
	_member(viewport, Vector2(600.0, -200.0))
	await physics_frames(3)
	check_near(camera.global_position, Vector2(500.0, -200.0), 0.5, "physics updates frame the group")
	check(camera.is_current(), "the camera made itself current")


func _tile_layer() -> TileMapLayer:
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(16, 16)
	var source := TileSetAtlasSource.new()
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	source.texture = ImageTexture.create_from_image(image)
	source.texture_region_size = Vector2i(16, 16)
	source.create_tile(Vector2i.ZERO)
	tile_set.add_source(source, 0)
	var layer := TileMapLayer.new()
	layer.tile_set = tile_set
	layer.position = Vector2(100.0, 50.0)
	layer.set_cell(Vector2i(-2, -1), 0, Vector2i.ZERO)
	layer.set_cell(Vector2i(9, 4), 0, Vector2i.ZERO)
	return layer


func test_layer_rect_and_apply() -> void:
	var viewport := _viewport()
	var layer := _tile_layer()
	viewport.add_child(layer)
	var rect := WimiCameraLimits.layer_rect(layer)
	check_near(rect.position, Vector2(68.0, 34.0), 0.001, "used rect start in global pixels")
	check_near(rect.end, Vector2(260.0, 130.0), 0.001, "used rect end in global pixels")
	layer.scale = Vector2(2.0, 2.0)
	check_near(WimiCameraLimits.layer_rect(layer).end, Vector2(100.0, 50.0) + Vector2(320.0, 160.0), 0.001, "the layer's scale applies")
	var camera := Camera2D.new()
	viewport.add_child(camera)
	WimiCameraLimits.apply(camera, rect)
	check_eq([camera.limit_left, camera.limit_top, camera.limit_right, camera.limit_bottom], [68, 34, 260, 130], "limits applied")


func test_tween_limits() -> void:
	var viewport := _viewport()
	var layer := _tile_layer()
	viewport.add_child(layer)
	var camera := Camera2D.new()
	viewport.add_child(camera)
	camera.make_current()
	check(WimiCameraLimits.tween_to_layer(camera, layer, 0.0) == null, "zero duration applies at once")
	check_eq(camera.limit_right, 260, "applied without a tween")
	camera.limit_left = -10000000
	camera.limit_right = 10000000
	var tween := WimiCameraLimits.tween_to(camera, Rect2(-50.0, -40.0, 900.0, 700.0), 0.15)
	check(tween != null, "a tween is returned")
	check(camera.limit_left > -10000000, "an idle limit starts from the visible edge")
	check(await wait_signal(tween.finished, 3.0), "the tween finishes")
	check_eq([camera.limit_left, camera.limit_top, camera.limit_right, camera.limit_bottom], [-50, -40, 850, 660], "limits reached the rect")


# Whether every point of a 9 x 9 grid over `view` is inside `a` or `b`.
func _inside_either(view: Rect2, a: Rect2, b: Rect2) -> bool:
	for i: int in 9:
		for j: int in 9:
			var point := view.position + view.size * Vector2(i / 8.0, j / 8.0)
			point = point.clamp(view.position + Vector2.ONE, view.end - Vector2.ONE)
			if not (a.has_point(point) or b.has_point(point)):
				return false
	return true


func test_glide_legs_keep_to_both_rooms() -> void:
	var view := Vector2(1280.0, 720.0)
	# A short wide room, and a tall one on its right going down.
	var a := Rect2(0.0, 0.0, 2000.0, 1000.0)
	var b := Rect2(2000.0, 0.0, 2000.0, 3000.0)
	var legs := WimiCameraLimits.glide_legs(a, b, view)
	check_eq(legs.size(), 3, "side by side: narrow, slide across, widen")
	check_eq(legs[legs.size() - 1], b, "the glide ends on the next room")
	check_eq(legs[1], Rect2(2000.0, 0.0, 2000.0, 1000.0), "it slides along the band both share")
	var at := a
	for leg: Rect2 in legs:
		for k: int in 11:
			var limits := Rect2(at.position.lerp(leg.position, k / 10.0), Vector2.ZERO).expand(at.end.lerp(leg.end, k / 10.0))
			check(_inside_either(limits, a, b), "limits %s on the way stay inside the two rooms" % limits)
		at = leg
	# One above the other, sharing the columns.
	var below := Rect2(-500.0, 1000.0, 3000.0, 2000.0)
	var down := WimiCameraLimits.glide_legs(a, below, view)
	check_eq(down[1], Rect2(0.0, 1000.0, 2000.0, 2000.0), "stacked rooms slide along the columns both share")
	# A band thinner than the view: straight there.
	var thin := Rect2(2000.0, 600.0, 2000.0, 3000.0)
	check_eq(WimiCameraLimits.glide_legs(a, thin, view), [thin] as Array[Rect2], "no shared band the view fits: one leg")
	check_eq(WimiCameraLimits.glide_legs(Rect2(0, 0, 4000, 4000), a, view), [a] as Array[Rect2], "a room inside the other: one leg")


func test_glide_never_shows_past_either_room() -> void:
	var viewport := _viewport()
	var camera := Camera2D.new()
	viewport.add_child(camera)
	camera.make_current()
	var a := Rect2(0.0, 0.0, 2000.0, 1000.0)
	var b := Rect2(2000.0, 0.0, 2000.0, 3000.0)
	WimiCameraLimits.apply(camera, a)
	# Just inside the next room, low down: a straight tween would show below the first room.
	camera.global_position = Vector2(2100.0, 2600.0)
	await frames(2)
	check(_inside_either(WimiCameraLimits.visible_rect(camera), a, a), "the view starts inside the first room")
	var tween := WimiCameraLimits.glide_to(camera, b, 0.4)
	check(tween != null, "a glide is returned")
	var outside := 0
	var last := WimiCameraLimits.visible_rect(camera).get_center()
	var biggest_step := 0.0
	while tween.is_running():
		await frames(1)
		var shown := WimiCameraLimits.visible_rect(camera)
		if not _inside_either(shown, a, b):
			outside += 1
		biggest_step = maxf(biggest_step, shown.get_center().distance_to(last))
		last = shown.get_center()
	check_eq(outside, 0, "no frame of the glide shows past both rooms")
	check_eq(WimiCameraLimits.limits_rect(camera), b, "the glide ends on the next room's limits")
	check_lt(biggest_step, 400.0, "the view moves on without a jump (largest step %.0f px)" % biggest_step)
	# The same with a straight tween shows past them: the glide is what keeps it in.
	WimiCameraLimits.apply(camera, a)
	await frames(1)
	var straight := WimiCameraLimits.tween_to(camera, b, 0.4)
	var straight_outside := 0
	while straight.is_running():
		await frames(1)
		if not _inside_either(WimiCameraLimits.visible_rect(camera), a, b):
			straight_outside += 1
	check_gt(straight_outside, 0, "a straight tween here shows past both rooms for a while")


# Like the intro's first rooms: a long room, and a shaft below its left end
# sharing its columns. The right limit's long way is all off screen; the time
# goes to the bottom limit, which opens ahead of a camera falling down the
# shaft from the first step (1.1.0 before this gave 60 % of it to the right
# limit, and the fall went past the view's bottom meanwhile).
func test_glide_time_goes_to_what_shows() -> void:
	var viewport := _viewport()
	var camera := Camera2D.new()
	viewport.add_child(camera)
	camera.make_current()
	var a := Rect2(0.0, 0.0, 8000.0, 1000.0)
	var b := Rect2(0.0, 0.0, 2000.0, 5000.0)
	check_eq(WimiCameraLimits.glide_legs(a, b, Vector2(1280.0, 720.0)).size(), 3, "the shaft shares the room's columns")
	WimiCameraLimits.apply(camera, a)
	camera.global_position = Vector2(900.0, 900.0)
	await frames(2)
	var tween := WimiCameraLimits.glide_to(camera, b, 1.0)
	check(tween != null, "a glide is returned")
	tween.pause()
	var below := 0
	var worst := 0.0
	for tick: int in 70:
		tween.custom_step(1.0 / 60.0)
		if tick == 0:
			check_eq(camera.limit_right, 2000, "the right limit, off screen all its way, closes in at once")
			check_gt(camera.limit_bottom, 1000, "the bottom limit opens from the first step")
		# Falling 1200 px/s: the camera's point must stay in what it shows.
		camera.global_position.y += 20.0
		await frames(1)
		var past := camera.global_position.y - WimiCameraLimits.visible_rect(camera).end.y
		if past > 0.0:
			below += 1
			worst = maxf(worst, past)
	check_eq(below, 0, "the falling camera never goes past the view's bottom (%.0f px at most)" % worst)
	check_eq(WimiCameraLimits.limits_rect(camera), b, "the glide ends on the shaft's limits")
	# A limit moving out that does not hold the view goes to its end at once,
	# and a glide whose limits all move off screen takes no time.
	WimiCameraLimits.apply(camera, Rect2(-3000.0, -3000.0, 6000.0, 6000.0))
	camera.global_position = Vector2.ZERO
	await frames(2)
	var unseen := WimiCameraLimits.tween_to(camera, Rect2(-5000.0, -2000.0, 9000.0, 4000.0), 1.0)
	unseen.pause()
	var done: Array[bool] = [false]
	unseen.finished.connect(func() -> void: done[0] = true)
	unseen.custom_step(1.0 / 60.0)
	check(done[0], "nothing on screen moves: done in one step")
	check(not unseen.custom_step(1.0 / 60.0), "and a finished tween has nothing left to step")
	check_eq(WimiCameraLimits.limits_rect(camera), Rect2(-5000.0, -2000.0, 9000.0, 4000.0), "every limit at its end")


func test_clamp_offset_keeps_a_shake_inside_the_limits() -> void:
	var viewport := _viewport()
	var camera := Camera2D.new()
	viewport.add_child(camera)
	camera.make_current()
	var limits := Rect2(0.0, 0.0, 4000.0, 2000.0)
	WimiCameraLimits.apply(camera, limits)
	camera.global_position = Vector2(100.0, 100.0)
	await frames(2)
	check_eq(WimiCameraLimits.clamp_offset(camera, Vector2(-30.0, -20.0)), Vector2.ZERO, "at the top-left walls, a shake into them is cut")
	check_eq(WimiCameraLimits.clamp_offset(camera, Vector2(30.0, 20.0)), Vector2(30.0, 20.0), "away from them it is kept")
	camera.offset = WimiCameraLimits.clamp_offset(camera, Vector2(-50.0, 40.0))
	await frames(1)
	var shown := WimiCameraLimits.visible_rect(camera)
	check(limits.encloses(shown), "with the offset, nothing past the limits shows (%s)" % shown)
	check_eq(WimiCameraLimits.clamp_offset(camera, Vector2(-50.0, 40.0)), Vector2(0.0, 40.0), "the camera's own offset is taken out first")
	camera.global_position = Vector2(2000.0, 1000.0)
	await frames(1)
	check_eq(WimiCameraLimits.clamp_offset(camera, Vector2(-30.0, -20.0)), Vector2(-30.0, -20.0), "away from the walls it is kept")
	WimiCameraLimits.apply(camera, Rect2(0.0, 0.0, 800.0, 2000.0))
	await frames(1)
	check_eq(WimiCameraLimits.clamp_offset(camera, Vector2(-30.0, -20.0)).x, 0.0, "limits narrower than the view: none across")


func test_one_limits_tween_at_a_time() -> void:
	var viewport := _viewport()
	var camera := Camera2D.new()
	viewport.add_child(camera)
	camera.make_current()
	WimiCameraLimits.apply(camera, Rect2(-1000.0, -1000.0, 2000.0, 2000.0))
	var slow := WimiCameraLimits.tween_to(camera, Rect2(-3000.0, -3000.0, 6000.0, 6000.0), 1.0)
	var quick := WimiCameraLimits.tween_to(camera, Rect2(-2000.0, -1000.0, 4000.0, 2000.0), 0.05)
	check(not slow.is_valid(), "a new tween stops the one running")
	check(WimiCameraLimits.running_tween(camera) == quick, "the camera's tween is the new one")
	await wait_signal(quick.finished, 2.0)
	await frames(10)
	check_eq(WimiCameraLimits.limits_rect(camera), Rect2(-2000.0, -1000.0, 4000.0, 2000.0), "the newest tween's limits stay")
	var running := WimiCameraLimits.tween_to(camera, Rect2(-3000.0, -3000.0, 6000.0, 6000.0), 1.0)
	WimiCameraLimits.apply(camera, Rect2(0.0, 0.0, 2000.0, 2000.0))
	check(not running.is_valid(), "apply() stops a running tween")
	await frames(5)
	check_eq(WimiCameraLimits.limits_rect(camera), Rect2(0.0, 0.0, 2000.0, 2000.0), "and its limits stay")


func test_limits_moving_out_never_hold_the_camera() -> void:
	var viewport := _viewport()
	var camera := Camera2D.new()
	viewport.add_child(camera)
	camera.make_current()
	# Unset limits (the default): the ones that move out are set at once, the others from the view.
	check(WimiCameraLimits.has_unset_limit(camera), "a new camera's limits are unset")
	WimiCameraLimits.tween_to(camera, Rect2(-100.0, -5000.0, 5000.0, 10000.0), 0.5)
	check_eq(camera.limit_left, -640, "an unset limit closing in starts at the view's edge")
	check_eq(camera.limit_right, 4900, "an unset limit outside the view is set at once")
	check(not WimiCameraLimits.has_unset_limit(camera), "no limit is left unset")
	# A set limit moving out starts where it is, not at the view's edge.
	WimiCameraLimits.apply(camera, Rect2(-2000.0, -2000.0, 4000.0, 4000.0))
	await frames(1)
	WimiCameraLimits.tween_to(camera, Rect2(-3000.0, -3000.0, 6000.0, 6000.0), 0.5)
	check_eq(camera.limit_left, -2000, "a limit moving out starts where it was")


func test_fit_view_centres_a_small_room() -> void:
	var fitted := WimiCameraLimits.fit_view(Rect2(100.0, 100.0, 400.0, 2000.0), Vector2(1280.0, 720.0))
	check_eq(fitted, Rect2(-340.0, 100.0, 1280.0, 2000.0), "grown around its centre to the view's width only")
	check_eq(WimiCameraLimits.fit_view(Rect2(0, 0, 2000, 2000), Vector2(1280, 720)), Rect2(0, 0, 2000, 2000), "a big room is kept")
