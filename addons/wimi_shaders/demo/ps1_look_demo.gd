extends Node3D
## The look of a 1990s console: one small room rendered at 320x360 and shown twice as
## big, with ps1_model on what stands in it and ps1_picture on the picture. On the
## right is the same room with every effect at 0. The light is painted into the
## corners: two lamps flicker by changing lamp_a and lamp_b alone.

const DIR := "res://addons/wimi_shaders/"
const VIEW := Vector2i(320, 360)
const LAMPS: Array[Vector3] = [Vector3(-2.6, 2.2, -1.5), Vector3(2.6, 2.2, -1.5)]
const LAMP_COLOR := Vector3(7.0, 3.4, 1.4)

var _time: float = 0.0
var _materials: Array[ShaderMaterial] = []
var _figures: Array[ShaderMaterial] = []
var _crates: Array[MeshInstance3D] = []


func _ready() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)
	for i in 2:
		_build_view(hud, i, 1.0 - float(i))
	var label := Label.new()
	label.text = "ps1_model + ps1_picture (left), the same room with every strength at 0 (right)"
	label.position = Vector2(16.0, 48.0)
	hud.add_child(label)


func _process(delta: float) -> void:
	_time += delta
	var a := LAMP_COLOR * (0.9 + 0.1 * sin(_time * 11.0) * sin(_time * 5.3))
	var b := LAMP_COLOR * (0.9 + 0.1 * sin(_time * 9.0 + 2.0) * sin(_time * 6.1))
	for material in _materials:
		material.set_shader_parameter(&"lamp_a", a)
		material.set_shader_parameter(&"lamp_b", b)
	for crate in _crates:
		crate.rotation.y = _time * 0.5
	# A hit, then it goes away in dots and comes back.
	var beat := fmod(_time, 5.0)
	for material in _figures:
		material.set_shader_parameter(&"flash", clampf(1.0 - absf(beat - 2.0) * 6.0, 0.0, 1.0))
		material.set_shader_parameter(&"vanish", clampf(minf(beat - 2.5, 5.0 - beat), 0.0, 1.0))


func _build_view(hud: CanvasLayer, column: int, strength: float) -> void:
	var viewport := SubViewport.new()
	viewport.size = VIEW
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color.BLACK
	var camera := Camera3D.new()
	camera.environment = environment
	camera.fov = 55.0
	viewport.add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 1.8, 5.0), Vector3(0.0, 1.1, 0.0), Vector3.UP)
	camera.make_current()

	var bricks := _brick_texture()
	var stone := _material(bricks, strength)
	_add_mesh(viewport, _painted_plane(Vector3(-4.0, 0.0, 4.0), Vector3(8.0, 0.0, 0.0), Vector3(0.0, 0.0, -8.0)), stone)
	_add_mesh(viewport, _painted_plane(Vector3(-4.0, 0.0, -4.0), Vector3(8.0, 0.0, 0.0), Vector3(0.0, 4.0, 0.0)), stone)
	_add_mesh(viewport, _painted_plane(Vector3(-4.0, 0.0, 4.0), Vector3(0.0, 0.0, -8.0), Vector3(0.0, 4.0, 0.0)), stone)
	_add_mesh(viewport, _painted_plane(Vector3(4.0, 0.0, -4.0), Vector3(0.0, 0.0, 8.0), Vector3(0.0, 4.0, 0.0)), stone)

	# A mesh with no light painted in: it is fully lit.
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var crate := _add_mesh(viewport, box, _material(bricks, strength))
	crate.position = Vector3(-1.5, 0.5, 0.6)
	_crates.append(crate)

	var figure_material := _material(_figure_texture(), strength)
	figure_material.set_shader_parameter(&"affine", 0.0)
	figure_material.set_shader_parameter(&"soft_alpha", strength)
	figure_material.set_shader_parameter(&"lamp_rim", 0.4 * strength)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.6, 2.0)
	var figure := _add_mesh(viewport, quad, figure_material)
	figure.position = Vector3(0.6, 1.0, 0.0)
	_figures.append(figure_material)

	var picture_material := ShaderMaterial.new()
	picture_material.shader = load(DIR + "ps1_picture.gdshader") as Shader
	picture_material.set_shader_parameter(&"strength", strength)
	var picture := Sprite2D.new()
	picture.texture = viewport.get_texture()
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.material = picture_material
	picture.centered = false
	picture.scale = Vector2(2.0, 2.0)
	picture.position = Vector2(float(column * VIEW.x * 2), 0.0)
	hud.add_child(picture)


func _material(texture: Texture2D, strength: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(DIR + "ps1_model.gdshader") as Shader
	material.set_shader_parameter(&"albedo_texture", texture)
	for effect: StringName in [&"wobble", &"affine", &"light_strength", &"fog_strength"]:
		material.set_shader_parameter(effect, strength)
	material.set_shader_parameter(&"light_color", Vector3(0.6, 0.65, 0.8))
	material.set_shader_parameter(&"fog_far", 14.0)
	_materials.append(material)
	return material


func _add_mesh(parent: Node, mesh: Mesh, material: ShaderMaterial) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	parent.add_child(node)
	return node


## A wall of 4 x 4 squares, facing right x up. Its light is painted here: the still one
## in COLOR, how much of each lamp reaches the corner in UV2.
func _painted_plane(from: Vector3, right: Vector3, up: Vector3) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in 4:
		for x in 4:
			for corner: Vector2 in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(1, 0)]:
				var at := Vector2(x, y) + corner
				var point := from + right * at.x / 4.0 + up * at.y / 4.0
				tool.set_color(Color(0.35, 0.35, 0.35))
				tool.set_uv(Vector2(at.x, 4.0 - at.y) * 0.5)
				tool.set_uv2(Vector2(_reach(point, LAMPS[0]), _reach(point, LAMPS[1])))
				tool.add_vertex(point)
	return tool.commit()


func _reach(point: Vector3, lamp: Vector3) -> float:
	return 1.0 / (1.0 + point.distance_squared_to(lamp))


func _brick_texture() -> ImageTexture:
	var image := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var row := floori(y / 16.0)
			var along := (x + (16 if row % 2 == 1 else 0)) % 32
			var joint := y % 16 < 2 or along < 2
			image.set_pixel(x, y, Color("2a2522") if joint else Color("8d7a68").darkened(0.08 * float((x * 7 + y * 13) % 4)))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## A ghost with a soft edge, for the dots.
func _figure_texture() -> ImageTexture:
	var image := Image.create_empty(64, 80, false, Image.FORMAT_RGBA8)
	for y in 80:
		for x in 64:
			var side := absf(float(x) - 31.5) / 24.0
			var top := maxf(0.0, (30.0 - float(y)) / 24.0)
			var alpha := clampf((1.0 - Vector2(side, top).length()) * 6.0, 0.0, 1.0)
			var eye := absf(absf(float(x) - 31.5) - 8.0) < 3.0 and absf(float(y) - 28.0) < 4.0
			image.set_pixel(x, y, Color(0.9, 0.8, 0.2, alpha) if eye else Color(0.25, 0.12, 0.32, alpha))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
