extends Node3D
## The 3D cameras side by side on one little arena:
##   1  WimiOrbitCamera      (arrows pan, wheel zooms, middle-drag orbits, O overview, F follow)
##   2  WimiFramingCamera3D  (keeps the runner and the ball inside the safe rect)
##   3  WimiChaseCamera      (left-drag orbits, wheel zooms, middle mouse recentres)
##   4  WimiFlyCamera        (hold left mouse to look, WASD / Space / Ctrl / Shift)
## Enter / Space: WimiCameraShake punch.

var _runner: MeshInstance3D
var _ball: MeshInstance3D
var _orbit: WimiOrbitCamera
var _framing: WimiFramingCamera3D
var _chase: WimiChaseCamera
var _fly: WimiFlyCamera
var _shake: WimiCameraShake
var _label: Label
var _time: float = 0.0
var _last_ball: Vector3 = Vector3.ZERO


func _ready() -> void:
	_build_world()
	_orbit = WimiOrbitCamera.new()
	_orbit.area = Rect2(-12.0, -12.0, 24.0, 24.0)
	_orbit.height_at = _height_at
	add_child(_orbit)
	_orbit.show_overview()
	var eye := Vector3(0.0, 24.0, 18.0)
	_framing = WimiFramingCamera3D.new()
	_framing.projection = Camera3D.PROJECTION_ORTHOGONAL
	_framing.size = 30.0
	_framing.min_size = 12.0
	_framing.safe_top = 90.0
	_framing.safe_bottom = 60.0
	_framing.transform = Transform3D(Basis.looking_at(-eye, Vector3.UP), eye)
	add_child(_framing)
	_chase = WimiChaseCamera.new()
	_chase.distance = 7.0
	_chase.height = 3.0
	_chase.look_ahead = 3.0
	add_child(_chase)
	_chase.target = _runner
	_fly = WimiFlyCamera.new()
	_fly.position = Vector3(0.0, 6.0, 16.0)
	_fly.rotation = Vector3(-0.35, 0.0, 0.0)
	add_child(_fly)
	_shake = WimiCameraShake.new()
	add_child(_shake)
	var hud := CanvasLayer.new()
	add_child(hud)
	_label = Label.new()
	_label.position = Vector2(16.0, 48.0)
	hud.add_child(_label)
	_use(1)


func _process(delta: float) -> void:
	_time += delta
	_runner.position = Vector3(cos(_time * 0.5) * 8.0, _height_at(Vector2(cos(_time * 0.5) * 8.0, sin(_time * 0.5) * 8.0)) + 0.6, sin(_time * 0.5) * 8.0)
	_runner.rotation.y = -_time * 0.5
	var ball := Vector3(sin(_time * 0.8) * 9.0, 0.5 + absf(sin(_time * 2.2)) * 2.0, sin(_time * 1.6) * 6.0)
	var velocity := (ball - _last_ball) / maxf(delta, 0.0001)
	_last_ball = ball
	_ball.position = ball
	var lead := _framing.lead(ball, velocity)
	var aim := _runner.position.lerp(lead, 0.45)
	var keep := PackedVector3Array([_runner.position - Vector3.UP * 0.6, _runner.position + Vector3.UP * 1.2, ball, lead])
	_framing.frame(aim, keep, delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept"):
		_shake.punch(1.0)
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_1:
			_use(1)
		KEY_2:
			_use(2)
		KEY_3:
			_use(3)
		KEY_4:
			_use(4)
		KEY_O:
			_orbit.show_overview()
		KEY_F:
			_orbit.follow(_runner)


func _use(which: int) -> void:
	var cameras: Array[Camera3D] = [_orbit, _framing, _chase, _fly]
	cameras[which - 1].make_current()
	_fly.release_mouse()
	_chase.release_mouse()
	var names: Array[String] = ["WimiOrbitCamera: arrows pan, wheel zooms, middle-drag orbits, O overview, F follow",
		"WimiFramingCamera3D: keeps the runner and the ball inside the safe rect",
		"WimiChaseCamera: left-drag orbits, wheel zooms, middle mouse recentres",
		"WimiFlyCamera: hold left mouse to look, WASD / Space / Ctrl / Shift"]
	_label.text = "1-4 switch cameras, Enter punches.\n" + names[which - 1]


func _height_at(point: Vector2) -> float:
	return 1.5 * exp(-point.distance_squared_to(Vector2(-6.0, -5.0)) / 12.0)


func _build_world() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("101e26")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("b3d2d6")
	environment.ambient_light_energy = 0.6
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -28.0, 0.0)
	sun.light_energy = 1.2
	add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(26.0, 26.0)
	plane.subdivide_width = 52
	plane.subdivide_depth = 52
	var tool := SurfaceTool.new()
	tool.create_from(plane, 0)
	var arrays := tool.commit_to_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		vertices[i].y = _height_at(Vector2(vertices[i].x, vertices[i].z))
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var hilly := ArrayMesh.new()
	hilly.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	tool.create_from(hilly, 0)
	tool.generate_normals()
	ground.mesh = tool.commit()
	ground.material_override = _material(Color("2c4547"))
	add_child(ground)
	for i in 8:
		var post := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.8, 1.5 + float(i % 3), 0.8)
		post.mesh = box
		post.material_override = _material(Color("58d6b1") if i % 2 == 0 else Color("efa36b"))
		var angle := float(i) * TAU / 8.0
		post.position = Vector3(cos(angle) * 11.5, box.size.y * 0.5, sin(angle) * 11.5)
		add_child(post)
	_runner = MeshInstance3D.new()
	var body := CapsuleMesh.new()
	body.radius = 0.4
	body.height = 1.2
	_runner.mesh = body
	_runner.material_override = _material(Color("ffd166"))
	add_child(_runner)
	_ball = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.35
	sphere.height = 0.7
	_ball.mesh = sphere
	_ball.material_override = _material(Color("ef476f"))
	add_child(_ball)


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	return material
