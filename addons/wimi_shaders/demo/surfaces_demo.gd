extends Node3D
## World surfaces: grid_surface (with hazard stripes), sea_water lapping a
## sloped beach, an inflatable floor dented by bouncing loads, and a field of
## posts faded by distance_fade.

const DIR := "res://addons/wimi_shaders/"

var _floor_material: ShaderMaterial
var _wall_material: ShaderMaterial
var _marks_material: ShaderMaterial
var _time: float = 0.0
var _balls: Array[MeshInstance3D] = []


func _ready() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.55, 0.7, 0.85)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.6, 0.65, 0.7)
	environment.ambient_light_energy = 0.7
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -35.0, 0.0)
	sun.light_energy = 1.1
	add_child(sun)

	_build_grid_room(Vector3(-16.0, 0.0, 0.0))
	_build_beach(Vector3(0.0, 0.0, -14.0))
	_build_inflatable(Vector3(14.0, 0.0, 0.0))
	_build_fading_field(Vector3(0.0, 0.0, 14.0))

	var camera := Camera3D.new()
	camera.fov = 60.0
	camera.far = 300.0
	add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 26.0, 30.0), Vector3(0.0, 0.0, 0.0), Vector3.UP)
	camera.make_current()

	var hud := CanvasLayer.new()
	add_child(hud)
	var label := Label.new()
	label.text = "grid_surface (left), sea_water (back), inflatable (right), distance_fade posts (front, fade 26-34 m)"
	label.position = Vector2(16.0, 48.0)
	hud.add_child(label)


func _process(delta: float) -> void:
	_time += delta
	var loads := PackedVector4Array()
	for i in _balls.size():
		var phase := float(i) * 2.1
		var bounce := absf(sin(_time * 2.4 + phase))
		var spot := Vector3(14.0 + sin(_time * 0.7 + phase) * 4.0, 0.0, cos(_time * 0.5 + phase * 1.3) * 6.0)
		if i == 2:
			# One ball runs along the wall so it bulges.
			spot = Vector3(14.0 + 5.6, 0.0, sin(_time * 0.6) * 5.0)
		_balls[i].position = spot + Vector3.UP * (0.6 + bounce * 2.0)
		loads.append(Vector4(spot.x, 0.6, spot.z, (1.0 - bounce) * 0.5))
	while loads.size() < 8:
		loads.append(Vector4.ZERO)
	_floor_material.set_shader_parameter(&"loads", loads)
	_wall_material.set_shader_parameter(&"loads", loads)
	_marks_material.set_shader_parameter(&"loads", loads)


func _shader_material(file: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(DIR + file) as Shader
	return material


func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = material
	node.position = at
	parent.add_child(node)
	return node


func _build_grid_room(at: Vector3) -> void:
	var room := Node3D.new()
	room.position = at
	add_child(room)
	var grid := _shader_material("grid_surface.gdshader")
	_box(room, Vector3(12.0, 0.4, 14.0), Vector3(0.0, -0.2, 0.0), grid)
	_box(room, Vector3(0.4, 5.0, 14.0), Vector3(-6.0, 2.5, 0.0), grid)
	var hazard := _shader_material("grid_surface.gdshader")
	hazard.set_shader_parameter(&"stripe_mix", 1.0)
	hazard.set_shader_parameter(&"line_color", Color(1.0, 0.85, 0.3))
	_box(room, Vector3(3.0, 2.0, 3.0), Vector3(1.0, 1.0, 1.0), hazard)


func _build_beach(at: Vector3) -> void:
	var beach := Node3D.new()
	beach.position = at
	add_child(beach)
	var sand := StandardMaterial3D.new()
	sand.albedo_color = Color(0.86, 0.78, 0.55)
	var slope := _box(beach, Vector3(20.0, 0.5, 18.0), Vector3(0.0, -1.2, 0.0), sand)
	slope.rotation_degrees = Vector3(-9.0, 0.0, 0.0)
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20.0, 18.0)
	plane.subdivide_width = 8
	plane.subdivide_depth = 8
	sea.mesh = plane
	var water := _shader_material("sea_water.gdshader")
	water.render_priority = -1
	sea.material_override = water
	sea.position = Vector3(0.0, -0.6, 0.0)
	beach.add_child(sea)


func _build_inflatable(at: Vector3) -> void:
	var arena := Node3D.new()
	add_child(arena)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(12.0, 16.0)
	floor_mesh.subdivide_width = 96
	floor_mesh.subdivide_depth = 128
	var ground := MeshInstance3D.new()
	ground.mesh = floor_mesh
	_floor_material = _shader_material("inflatable.gdshader")
	_floor_material.set_shader_parameter(&"arena_center", Vector2(at.x, at.z))
	_floor_material.set_shader_parameter(&"arena_half_size", Vector2(5.5, 7.5))
	_floor_material.set_shader_parameter(&"chamber_height", 0.08)
	ground.material_override = _floor_material
	ground.position = at
	# The floor mesh is lifted by the shader; give it room so it is not culled.
	ground.extra_cull_margin = 2.0
	arena.add_child(ground)
	_wall_material = _shader_material("inflatable.gdshader")
	_wall_material.set_shader_parameter(&"wall", true)
	_wall_material.set_shader_parameter(&"tint", Color(0.95, 0.45, 0.2))
	_wall_material.set_shader_parameter(&"arena_center", Vector2(at.x, at.z))
	_wall_material.set_shader_parameter(&"arena_half_size", Vector2(5.5, 7.5))
	for side in [-1.0, 1.0]:
		var wall := MeshInstance3D.new()
		var wall_mesh := BoxMesh.new()
		wall_mesh.size = Vector3(0.8, 2.0, 16.0)
		wall_mesh.subdivide_height = 12
		wall_mesh.subdivide_depth = 64
		wall.mesh = wall_mesh
		wall.material_override = _wall_material
		wall.position = at + Vector3(float(side) * 6.0, 1.0, 0.0)
		wall.extra_cull_margin = 2.0
		arena.add_child(wall)
	var overlay := MeshInstance3D.new()
	var circle := PlaneMesh.new()
	circle.size = Vector2(4.0, 4.0)
	circle.subdivide_width = 32
	circle.subdivide_depth = 32
	overlay.mesh = circle
	var marks := _shader_material("inflatable_overlay.gdshader")
	_marks_material = marks
	marks.set_shader_parameter(&"chamber_height", 0.08)
	marks.set_shader_parameter(&"disk", true)
	marks.set_shader_parameter(&"tint", Color(1.0, 1.0, 1.0, 0.7))
	overlay.material_override = marks
	overlay.position = at
	overlay.extra_cull_margin = 2.0
	arena.add_child(overlay)
	_floor_material.set_shader_parameter(&"loads", PackedVector4Array([Vector4.ZERO]))
	marks.set_shader_parameter(&"loads", PackedVector4Array([Vector4.ZERO]))
	var ball_material := StandardMaterial3D.new()
	ball_material.albedo_color = Color(1.0, 0.95, 0.4)
	for i in 3:
		var ball := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.6
		sphere.height = 1.2
		ball.mesh = sphere
		ball.material_override = ball_material
		arena.add_child(ball)
		_balls.append(ball)


func _build_fading_field(at: Vector3) -> void:
	var palette := Image.create(4, 1, false, Image.FORMAT_RGBA8)
	palette.set_pixel(0, 0, Color(0.35, 0.6, 0.3))
	palette.set_pixel(1, 0, Color(0.5, 0.42, 0.3))
	palette.set_pixel(2, 0, Color(0.3, 0.5, 0.35))
	palette.set_pixel(3, 0, Color(0.45, 0.55, 0.25))
	var faded := _shader_material("distance_fade.gdshader")
	faded.set_shader_parameter(&"fade", Vector4(-2.0, -1.0, 26.0, 34.0))
	faded.set_shader_parameter(&"albedo_texture", ImageTexture.create_from_image(palette))
	var post := CylinderMesh.new()
	post.top_radius = 0.25
	post.bottom_radius = 0.35
	post.height = 2.0
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = post
	multimesh.instance_count = 21 * 9
	var index := 0
	for x in 21:
		for z in 9:
			multimesh.set_instance_transform(index, Transform3D(Basis(), at + Vector3(float(x - 10) * 1.6, 1.0, float(z) * 1.6 - 4.0)))
			index += 1
	var field := MultiMeshInstance3D.new()
	field.multimesh = multimesh
	field.material_override = faded
	add_child(field)
