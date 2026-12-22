class_name WimiScreenOutline
extends MeshInstance3D
## Outlines on everything in a 3D scene: a thin dark line on the rim of each thing that stands
## in front of another, drawn over the whole screen in one go, whatever the models are. No
## second surface, no change to any material.
##
##   world.add_child(WimiScreenOutline.make())
##
## It reads the depth picture, so what is see-through has no line, and it follows whichever
## camera is looking. Its parameters are the shader's (screen_outline.gdshader): line_color,
## line_opacity, threshold (how big a step makes a rim), fade_start and fade_end (metres).
## See-through things of a higher render priority are drawn over the lines.

const SHADER: Shader = preload("res://addons/wimi_shaders/screen_outline.gdshader")


## `priority`: its place among the see-through things; low, so that water, smoke and glass
## come after it.
static func make(color: Color = Color(0.09, 0.08, 0.07), opacity: float = 0.55, priority: int = -10) -> WimiScreenOutline:
	var outline := WimiScreenOutline.new()
	outline.name = "ScreenOutline"
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	outline.mesh = quad
	var look := ShaderMaterial.new()
	look.shader = SHADER
	look.render_priority = priority
	look.set_shader_parameter(&"line_color", color)
	look.set_shader_parameter(&"line_opacity", opacity)
	outline.material_override = look
	# Stretched over the screen by its shader: never culled, never shadowed.
	outline.extra_cull_margin = 16384.0
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outline.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return outline


## One of the shader's parameters, e.g. set_look(&"threshold", 0.1).
func set_look(parameter: StringName, value: Variant) -> void:
	(material_override as ShaderMaterial).set_shader_parameter(parameter, value)
