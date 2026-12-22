extends Control
## The canvas_item screen effects side by side over one colourful backdrop:
## each panel is a ColorRect reading the screen behind it.

const DIR := "res://addons/wimi_shaders/"

var _materials: Dictionary = {}
var _panels: Dictionary = {}
var _time: float = 0.0


class Backdrop:
	extends Control

	func _draw() -> void:
		var area := get_rect().size
		var bands := 24
		for i in bands:
			var t := float(i) / float(bands)
			draw_rect(Rect2(0.0, area.y * t, area.x, area.y / float(bands) + 1.0), Color.from_hsv(0.58 - t * 0.5, 0.55, 0.95 - t * 0.35))
		for i in 40:
			var x := fmod(float(i) * 137.0, area.x)
			var y := fmod(float(i) * 89.0 + 40.0, area.y)
			draw_circle(Vector2(x, y), 14.0 + float(i % 5) * 6.0, Color.from_hsv(fmod(float(i) * 0.13, 1.0), 0.8, 1.0))
		for i in 30:
			var x := float(i) * area.x / 30.0
			draw_rect(Rect2(x, area.y * 0.45, area.x / 60.0, area.y * 0.1), Color(0.05, 0.05, 0.08))
		var step := 64.0
		var lines := int(area.x / step) + 1
		for i in lines:
			draw_line(Vector2(float(i) * step, 0.0), Vector2(float(i) * step, area.y), Color(1.0, 1.0, 1.0, 0.35), 2.0)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var backdrop := Backdrop.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.set_anchors_preset(Control.PRESET_FULL_RECT)
	grid.offset_left = 16.0
	grid.offset_top = 48.0
	grid.offset_right = -16.0
	grid.offset_bottom = -16.0
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(grid)
	for name: String in ["none", "underwater", "acid_vision", "black_hole_lens", "rain_lens", "scope_vignette"]:
		var panel := ColorRect.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.color = Color(0.0, 0.0, 0.0, 0.0)
		if name != "none":
			var material := ShaderMaterial.new()
			material.shader = load(DIR + name + ".gdshader") as Shader
			panel.material = material
			_materials[name] = material
		grid.add_child(panel)
		_panels[name] = panel
		var label := Label.new()
		label.text = "(no effect)" if name == "none" else name + ".gdshader"
		label.position = Vector2(8.0, 6.0)
		label.add_theme_color_override("font_color", Color.WHITE)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 6)
		panel.add_child(label)
	var disc := ColorRect.new()
	disc.name = "BlackHoleDisc"
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var disc_material := ShaderMaterial.new()
	disc_material.shader = load(DIR + "black_hole.gdshader") as Shader
	disc_material.set_shader_parameter(&"use_time", true)
	disc_material.set_shader_parameter(&"active", 1.0)
	disc.material = disc_material
	add_child(disc)
	_materials["black_hole"] = disc_material
	var rain: ShaderMaterial = _materials["rain_lens"]
	rain.set_shader_parameter(&"rain_amount", 0.9)
	rain.set_shader_parameter(&"drop_size", 2.0)
	var acid: ShaderMaterial = _materials["acid_vision"]
	acid.set_shader_parameter(&"use_time", true)
	var title := Label.new()
	title.text = "wimi_shaders: canvas_item screen effects"
	title.position = Vector2(120.0, 12.0)
	add_child(title)


func _process(delta: float) -> void:
	_time += delta
	var rain: ShaderMaterial = _materials["rain_lens"]
	rain.set_shader_parameter(&"now", _time)
	var lens: ShaderMaterial = _materials["black_hole_lens"]
	var panel: ColorRect = _panels["black_hole_lens"]
	var screen := get_viewport_rect().size
	var centre := panel.get_global_rect().get_center()
	lens.set_shader_parameter(&"centre", centre / screen)
	lens.set_shader_parameter(&"age", 2.0 + _time)
	lens.set_shader_parameter(&"radius", panel.size.y * 0.45 / screen.y)
	lens.set_shader_parameter(&"core_radius", panel.size.y * 0.08 / screen.y)
	var disc := get_node("BlackHoleDisc") as ColorRect
	var disc_size := panel.size.y * 0.08 / 0.285 * 2.0
	disc.size = Vector2(disc_size, disc_size)
	disc.global_position = centre - disc.size * 0.5
	var vignette: ShaderMaterial = _materials["scope_vignette"]
	vignette.set_shader_parameter(&"aspect", panel.size.x / maxf(panel.size.y, 1.0))
