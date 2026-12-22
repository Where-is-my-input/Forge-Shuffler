extends Node3D
## star_field (sky), sun_surface + sun_glare, and a planet wearing
## atmosphere_eclipse with a moon whose shadow crosses its air, and a world
## wrapped whole in cloud under the decked atmosphere (WIMI_ATMOSPHERE_DECK).

const DIR := "res://addons/wimi_shaders/"
const SUN_POSITION := Vector3(-70.0, 22.0, -160.0)
const SUN_RADIUS := 26.0
const PLANET_POSITION := Vector3(22.0, -4.0, -62.0)
const PLANET_RADIUS := 18.0
const AIR_RADIUS := 21.0
## The cloud world: its ground, the deck between DECK_BASE and DECK_TOP (its
## floor, drawn as a plain opaque sphere, at DECK_SOLID of the way up), its air.
const CLOUD_WORLD_POSITION := Vector3(-105.0, 16.0, -140.0)
const CLOUD_WORLD_RADIUS := 13.0
const CLOUD_WORLD_AIR := 15.6
const DECK_BASE := 13.45
const DECK_TOP := 14.3
const DECK_SOLID := 0.233

var _moon: MeshInstance3D
var _air: ShaderMaterial
var _time: float = 0.0


func _ready() -> void:
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load(DIR + "star_field.gdshader") as Shader
	var sky := Sky.new()
	sky.sky_material = sky_material
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.05, 0.05, 0.08)
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	var light := DirectionalLight3D.new()
	add_child(light)
	light.look_at_from_position(SUN_POSITION, PLANET_POSITION, Vector3.UP)

	var sun := MeshInstance3D.new()
	var sun_mesh := SphereMesh.new()
	sun_mesh.radius = SUN_RADIUS
	sun_mesh.height = SUN_RADIUS * 2.0
	sun.mesh = sun_mesh
	var sun_material := ShaderMaterial.new()
	sun_material.shader = load(DIR + "sun_surface.gdshader") as Shader
	sun_material.set_shader_parameter(&"blowout_near", SUN_RADIUS * 8.0)
	sun_material.set_shader_parameter(&"blowout_far", SUN_RADIUS * 37.0)
	sun.material_override = sun_material
	sun.position = SUN_POSITION
	add_child(sun)

	var glare := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * SUN_RADIUS * 2.0 / 0.2
	glare.mesh = quad
	var glare_material := ShaderMaterial.new()
	glare_material.shader = load(DIR + "sun_glare.gdshader") as Shader
	glare_material.set_shader_parameter(&"blowout_near", SUN_RADIUS * 8.0)
	glare_material.set_shader_parameter(&"blowout_far", SUN_RADIUS * 37.0)
	glare_material.set_shader_parameter(&"near_presence", 0.5)
	glare.material_override = glare_material
	glare.position = SUN_POSITION
	add_child(glare)

	var planet := MeshInstance3D.new()
	var planet_mesh := SphereMesh.new()
	planet_mesh.radius = PLANET_RADIUS
	planet_mesh.height = PLANET_RADIUS * 2.0
	planet.mesh = planet_mesh
	var ground := StandardMaterial3D.new()
	ground.albedo_color = Color(0.22, 0.42, 0.3)
	ground.roughness = 0.9
	planet.material_override = ground
	planet.position = PLANET_POSITION
	add_child(planet)

	var air := MeshInstance3D.new()
	var air_mesh := SphereMesh.new()
	air_mesh.radius = AIR_RADIUS * 1.02
	air_mesh.height = AIR_RADIUS * 2.04
	air.mesh = air_mesh
	_air = ShaderMaterial.new()
	_air.shader = load(DIR + "atmosphere_eclipse.gdshader") as Shader
	_air.set_shader_parameter(&"sun_position", SUN_POSITION)
	_air.set_shader_parameter(&"sun_radius", SUN_RADIUS)
	_air.set_shader_parameter(&"planet_radius", PLANET_RADIUS)
	_air.set_shader_parameter(&"atmosphere_radius", AIR_RADIUS)
	_air.set_shader_parameter(&"eclipse_sun_position", SUN_POSITION)
	_air.set_shader_parameter(&"eclipse_sun_radius", SUN_RADIUS)
	air.material_override = _air
	air.position = PLANET_POSITION
	add_child(air)

	_add_cloud_world()

	_moon = MeshInstance3D.new()
	var moon_mesh := SphereMesh.new()
	moon_mesh.radius = 4.0
	moon_mesh.height = 8.0
	_moon.mesh = moon_mesh
	var rock := StandardMaterial3D.new()
	rock.albedo_color = Color(0.6, 0.58, 0.55)
	_moon.material_override = rock
	add_child(_moon)

	var camera := Camera3D.new()
	camera.far = 4000.0
	camera.fov = 70.0
	add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 4.0, 0.0), Vector3(-8.0, 2.0, -100.0), Vector3.UP)
	camera.make_current()

	var hud := CanvasLayer.new()
	add_child(hud)
	var label := Label.new()
	label.text = "star_field sky, sun_surface + sun_glare, atmosphere_eclipse (the moon is fed to eclipse_occluders), and a cloud world under WIMI_ATMOSPHERE_DECK (left)"
	label.position = Vector2(16.0, 48.0)
	hud.add_child(label)
	_place_moon()


func _process(delta: float) -> void:
	_time += delta
	_place_moon()


func _place_moon() -> void:
	# Swing the moon across the sun-planet line so its shadow sweeps the air.
	var to_planet := (PLANET_POSITION - SUN_POSITION).normalized()
	var side := to_planet.cross(Vector3.UP).normalized()
	var along := PLANET_POSITION - to_planet * 34.0
	_moon.position = along + side * sin(_time * 0.4) * 10.0 + Vector3.UP * 3.0
	_air.set_shader_parameter(&"eclipse_occluders", PackedVector4Array([Vector4(_moon.position.x, _moon.position.y, _moon.position.z, 4.0),
		Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]))


## A world wrapped whole in cloud: its deck drawn flat, as an opaque ochre
## sphere at the floor, and the decked air over it, which veils the whole deck
## alike out to the tops' limb.
func _add_cloud_world() -> void:
	var floor_radius := DECK_BASE + DECK_SOLID * (DECK_TOP - DECK_BASE)
	var deck := MeshInstance3D.new()
	var deck_mesh := SphereMesh.new()
	deck_mesh.radius = floor_radius
	deck_mesh.height = floor_radius * 2.0
	deck.mesh = deck_mesh
	var ochre := StandardMaterial3D.new()
	ochre.albedo_color = Color(0.85, 0.72, 0.42)
	ochre.roughness = 1.0
	deck.material_override = ochre
	deck.position = CLOUD_WORLD_POSITION
	add_child(deck)

	var decked := Shader.new()
	decked.code = "shader_type spatial;\n#define WIMI_ATMOSPHERE_DECK\n#include \"%satmosphere.gdshaderinc\"\n" % DIR
	var air_material := ShaderMaterial.new()
	air_material.shader = decked
	air_material.set_shader_parameter(&"sun_position", SUN_POSITION)
	air_material.set_shader_parameter(&"sun_radius", SUN_RADIUS)
	air_material.set_shader_parameter(&"planet_radius", CLOUD_WORLD_RADIUS)
	air_material.set_shader_parameter(&"atmosphere_radius", CLOUD_WORLD_AIR)
	air_material.set_shader_parameter(&"rayleigh", Vector3(0.9, 0.7, 0.3))
	air_material.set_shader_parameter(&"deck_base_radius", DECK_BASE)
	air_material.set_shader_parameter(&"deck_top_radius", DECK_TOP)
	air_material.set_shader_parameter(&"deck_solid", DECK_SOLID)
	var air := MeshInstance3D.new()
	var air_mesh := SphereMesh.new()
	air_mesh.radius = CLOUD_WORLD_AIR * 1.03
	air_mesh.height = CLOUD_WORLD_AIR * 2.06
	air.mesh = air_mesh
	air.material_override = air_material
	air.position = CLOUD_WORLD_POSITION
	add_child(air)
