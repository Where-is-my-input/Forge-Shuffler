class_name WimiHitBurst3D
extends Node3D
## A self-contained hit effect: a procedural expanding ring on the ground
## (hit_ring.gdshader) plus a burst of sparks (CPUParticles3D, so it runs on
## GL Compatibility), scaled by how strong the hit was. A miss plays a
## smaller, duller ring with no sparks. Frees itself when done.
##
##   WimiHitBurst3D.spawn(world_root, hit_position, 0.8)          # strong hit
##   WimiHitBurst3D.spawn(world_root, hit_position, 0.0, true)    # a miss
##
## Connect `played` to hook sounds (strength and miss are passed on).

signal played(strength: float, miss: bool)

const RING_SHADER := preload("res://addons/wimi_shaders/hit_ring.gdshader")

## Ring colour at strength 0 and 1, and for a miss.
@export var low_color: Color = Color(1.0, 0.85, 0.5)
@export var high_color: Color = Color(1.0, 0.25, 0.15)
@export var miss_color: Color = Color(0.6, 0.6, 0.65)
## Ring size (metres across) and brightness at strength 0 and 1.
@export var ring_scale: Vector2 = Vector2(0.5, 1.4)
@export var ring_alpha: Vector2 = Vector2(0.6, 1.4)
@export var miss_ring_scale: float = 0.3
@export var miss_ring_alpha: float = 0.35
## Sparks at strength 0 and 1: how many, how fast (m/s), how big (m).
@export var spark_count: Vector2i = Vector2i(4, 18)
@export var spark_speed: Vector2 = Vector2(0.6, 2.2)
@export var spark_size: Vector2 = Vector2(0.06, 0.14)
## Seconds: the ring grows, then fades; sparks live; the whole effect lasts.
@export var grow_time: float = 0.18
@export var fade_time: float = 0.35
@export var spark_lifetime: float = 0.5
@export var lifetime: float = 0.7
## Sparks are soft round dots (true) or plain flat squares (false).
@export var soft_sparks: bool = true
## The ring is a plain solid disc that grows and fades (no ring band, no
## faint inside), as MyKanjiCollection drew it.
@export var solid_disc: bool = false
## queue_free() once `lifetime` has passed.
@export var free_when_done: bool = true

var ring: MeshInstance3D
var sparks: CPUParticles3D
var ring_material: ShaderMaterial
var spark_material: StandardMaterial3D


## Adds a burst under `parent` at global `at` and plays it.
static func spawn(parent: Node, at: Vector3, strength: float, miss: bool = false) -> WimiHitBurst3D:
	var burst := WimiHitBurst3D.new()
	parent.add_child(burst)
	burst.global_position = at
	burst.play(strength, miss)
	return burst


func _init() -> void:
	ring = MeshInstance3D.new()
	ring.name = "Ring"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	ring.mesh = quad
	ring.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring_material = ShaderMaterial.new()
	ring_material.shader = RING_SHADER
	ring.material_override = ring_material
	add_child(ring)
	sparks = CPUParticles3D.new()
	sparks.name = "Sparks"
	sparks.emitting = false
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.direction = Vector3.UP
	sparks.spread = 180.0
	sparks.gravity = Vector3(0.0, -2.0, 0.0)
	var spark_mesh := QuadMesh.new()
	spark_mesh.size = Vector2.ONE
	sparks.mesh = spark_mesh
	spark_material = StandardMaterial3D.new()
	spark_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	spark_material.disable_receive_shadows = true
	spark_material.albedo_texture = _spark_texture()
	sparks.material_override = spark_material
	add_child(sparks)


## Plays the effect for a hit of `strength` (0 weak .. 1 strong), or a miss.
func play(strength: float, miss: bool = false) -> void:
	var t := clampf(strength, 0.0, 1.0)
	if miss:
		_animate_ring(miss_ring_scale, miss_color, miss_ring_alpha)
		sparks.emitting = false
	else:
		var color := low_color.lerp(high_color, t)
		_animate_ring(lerpf(ring_scale.x, ring_scale.y, t), color, lerpf(ring_alpha.x, ring_alpha.y, t))
		sparks.amount = maxi(1, roundi(lerpf(float(spark_count.x), float(spark_count.y), t)))
		var speed := lerpf(spark_speed.x, spark_speed.y, t)
		sparks.initial_velocity_min = speed * 0.6
		sparks.initial_velocity_max = speed
		sparks.scale_amount_min = lerpf(spark_size.x, spark_size.y, t)
		sparks.scale_amount_max = sparks.scale_amount_min
		sparks.lifetime = spark_lifetime
		spark_material.albedo_color = color
		spark_material.albedo_texture = _spark_texture() if soft_sparks else null
		sparks.restart()
		sparks.emitting = true
	played.emit(t, miss)
	if free_when_done and is_inside_tree():
		get_tree().create_timer(lifetime).timeout.connect(queue_free)


## A soft round dot (generated), so sparks are not hard squares.
static func _spark_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 32
	texture.height = 32
	return texture


func _animate_ring(target_scale: float, color: Color, alpha: float) -> void:
	ring.scale = Vector3.ONE * 0.05
	ring_material.set_shader_parameter(&"ring_color", color)
	ring_material.set_shader_parameter(&"progress", 0.0)
	ring_material.set_shader_parameter(&"intensity", alpha)
	ring_material.set_shader_parameter(&"solid", 1.0 if solid_disc else 0.0)
	if not is_inside_tree():
		return
	var tween := create_tween().set_parallel(true)
	tween.tween_property(ring, "scale", Vector3.ONE * target_scale, grow_time)
	tween.tween_property(ring_material, "shader_parameter/progress", 1.0, grow_time + fade_time)
	tween.tween_property(ring_material, "shader_parameter/intensity", 0.0, fade_time).set_delay(grow_time)
