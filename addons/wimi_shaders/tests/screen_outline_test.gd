extends WimiTestCase
## WimiScreenOutline: a dark line where one thing stands in front of another, and only there.
## The picture needs a display: headless, only its set-up is checked.


## A white wall, and a white box well in front of its middle.
func _picture(outlined: bool) -> Image:
	var view := SubViewport.new()
	view.size = Vector2i(200, 200)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_node(view)
	var camera := Camera3D.new()
	camera.fov = 60.0
	view.add_child(camera)
	camera.make_current()
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for part: Array in [[Vector3(40.0, 40.0, 0.2), -10.0], [Vector3(2.0, 2.0, 0.2), -4.0]]:
		var thing := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[0]
		thing.mesh = box
		thing.material_override = white
		thing.position.z = part[1]
		view.add_child(thing)
	if outlined:
		view.add_child(WimiScreenOutline.make(Color.BLACK, 1.0))
	for i in 3:
		await RenderingServer.frame_post_draw
	return view.get_texture().get_image()


static func _darkest(image: Image, part: Rect2i) -> float:
	var least := 1.0
	for y in range(part.position.y, part.end.y):
		for x in range(part.position.x, part.end.x):
			least = minf(least, image.get_pixel(x, y).get_luminance())
	return least


func test_never_culled_and_first_of_the_see_through() -> void:
	var outline := WimiScreenOutline.make(Color.RED, 0.4, -7)
	add_node(outline)
	var look := outline.material_override as ShaderMaterial
	check_eq([look.render_priority, look.get_shader_parameter(&"line_opacity")], [-7, 0.4], "as asked")
	check_gt(outline.extra_cull_margin, 1000.0, "whichever way the camera looks")
	outline.set_look(&"threshold", 0.2)
	check_eq(look.get_shader_parameter(&"threshold"), 0.2, "changed later")


func test_a_line_on_the_rim_and_nowhere_else() -> void:
	if WimiShot.is_headless():
		check(true, "no display: skipped")
		return
	var plain: Image = await _picture(false)
	check_gt(_darkest(plain, Rect2i(0, 0, 200, 200)), 0.9, "without it, white on white")
	var lined: Image = await _picture(true)
	# The box's face, 3.9 m away and 1 m either way, ends about 44 px from the middle.
	check_lt(_darkest(lined, Rect2i(50, 95, 14, 10)), 0.4, "its left edge has a line")
	check_lt(_darkest(lined, Rect2i(95, 136, 10, 14)), 0.4, "its lower edge too")
	check_gt(_darkest(lined, Rect2i(75, 75, 50, 50)), 0.9, "none on its face")
	check_gt(_darkest(lined, Rect2i(5, 5, 30, 190)), 0.9, "none on the wall")
