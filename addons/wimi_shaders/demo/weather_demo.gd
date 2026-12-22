extends Node3D
## Night weather: lamp_halo glows on a row of lamps, rain_drop streaks and
## snow_flake flecks (CPUParticles3D), a rain_glass pane with a wiper in
## front of the camera, and WimiHitBurst3D rings popping on the ground.

const DIR := "res://addons/wimi_shaders/"

var _glass: ShaderMaterial
var _wipe_times := PackedFloat32Array()
var _time: float = 0.0
var _next_burst: float = 0.3
var _burst_index: int = 0


func _ready() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.03, 0.04, 0.07)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.25, 0.28, 0.35)
	environment.ambient_light_energy = 0.5
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60.0, 60.0)
	ground.mesh = plane
	var asphalt := StandardMaterial3D.new()
	asphalt.albedo_color = Color(0.16, 0.17, 0.2)
	asphalt.roughness = 0.6
	ground.material_override = asphalt
	add_child(ground)

	var halo := ShaderMaterial.new()
	halo.shader = load(DIR + "lamp_halo.gdshader") as Shader
	var pole_material := StandardMaterial3D.new()
	pole_material.albedo_color = Color(0.3, 0.3, 0.32)
	for i in 6:
		var x := -9.0 + float(i) * 4.0
		var z := -6.0 - float(i) * 3.0
		var pole := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.08
		cylinder.bottom_radius = 0.1
		cylinder.height = 4.0
		pole.mesh = cylinder
		pole.material_override = pole_material
		pole.position = Vector3(x, 2.0, z)
		add_child(pole)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.8, 0.52)
		light.omni_range = 7.0
		light.light_energy = 1.5
		light.position = Vector3(x, 4.1, z)
		add_child(light)
		var glow := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(3.0, 3.0)
		glow.mesh = quad
		glow.material_override = halo
		glow.position = Vector3(x, 4.1, z)
		add_child(glow)

	add_child(_particles("rain_drop.gdshader", Vector3(-4.0, 9.0, -8.0), 600, true))
	add_child(_particles("snow_flake.gdshader", Vector3(6.0, 9.0, -8.0), 300, false))

	var camera := Camera3D.new()
	camera.fov = 65.0
	add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 2.2, 8.0), Vector3(0.0, 2.6, -10.0), Vector3.UP)
	camera.make_current()

	# A windscreen-sized pane just in front of the camera, wiped from below.
	var pane := MeshInstance3D.new()
	var pane_mesh := QuadMesh.new()
	pane_mesh.size = Vector2(1.6, 0.9)
	pane.mesh = pane_mesh
	_glass = ShaderMaterial.new()
	_glass.shader = load(DIR + "rain_glass.gdshader") as Shader
	_glass.set_shader_parameter(&"rain_amount", 0.8)
	_glass.set_shader_parameter(&"snow_amount", 0.3)
	_glass.set_shader_parameter(&"wiper_count", 1)
	_glass.set_shader_parameter(&"wiper_pivot_a", Vector2(0.0, -0.5))
	_glass.set_shader_parameter(&"wiper_inner", 0.1)
	_glass.set_shader_parameter(&"wiper_outer", 0.75)
	_glass.set_shader_parameter(&"wipe_angle_min", 0.2)
	_glass.set_shader_parameter(&"wipe_angle_max", PI - 0.2)
	pane.material_override = _glass
	camera.add_child(pane)
	pane.position = Vector3(0.0, 0.0, -0.75)
	_wipe_times.resize(96)
	_wipe_times.fill(-100.0)

	var hud := CanvasLayer.new()
	add_child(hud)
	var label := Label.new()
	label.text = "lamp_halo, rain_drop (left) and snow_flake (right) particles, rain_glass with a wiper, WimiHitBurst3D"
	label.position = Vector2(16.0, 48.0)
	hud.add_child(label)


func _process(delta: float) -> void:
	_time += delta
	_glass.set_shader_parameter(&"now", _time)
	# The wiper sweeps across and back every 2 s; stamp the bins it crosses.
	var sweep := 0.5 - 0.5 * cos(_time * PI)
	var bin := clampi(int(sweep * 48.0), 0, 47)
	_wipe_times[bin] = _time
	_glass.set_shader_parameter(&"wipe_time", _wipe_times)
	_next_burst -= delta
	if _next_burst <= 0.0:
		_next_burst = 0.45
		_burst_index += 1
		var spot := Vector3(sin(float(_burst_index) * 2.3) * 2.5, 0.05, 2.0 - fmod(float(_burst_index) * 1.7, 5.0))
		WimiHitBurst3D.spawn(self, spot, fmod(float(_burst_index) * 0.37, 1.0), _burst_index % 5 == 0)


func _particles(shader_file: String, at: Vector3, amount: int, rain: bool) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = 1.2 if rain else 6.0
	particles.preprocess = 6.0
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = Vector3(5.0, 0.5, 6.0)
	particles.direction = Vector3.DOWN
	particles.spread = 3.0 if rain else 20.0
	particles.initial_velocity_min = 7.0 if rain else 0.6
	particles.initial_velocity_max = 9.0 if rain else 1.2
	particles.gravity = Vector3(0.0, -2.0, 0.0) if rain else Vector3(0.3, -0.6, 0.0)
	particles.position = at
	var material := ShaderMaterial.new()
	material.shader = load(DIR + shader_file) as Shader
	if rain:
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.01
		capsule.height = 0.5
		capsule.radial_segments = 6
		capsule.rings = 2
		particles.mesh = capsule
	else:
		var quad := QuadMesh.new()
		quad.size = Vector2(0.08, 0.08)
		particles.mesh = quad
		material.set_shader_parameter(&"air_glow", Color(0.08, 0.09, 0.12))
	particles.material_override = material
	return particles
