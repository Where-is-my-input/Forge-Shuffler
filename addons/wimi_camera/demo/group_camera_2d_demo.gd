extends Node2D
## WimiGroupCamera2D framing a few wandering dots, with Camera2D limits eased
## to a generated TileMapLayer (WimiCameraLimits) and a WimiCameraShake on
## ui_accept.

const GROUP := &"wimi_demo_dots"
const COLORS: Array[Color] = [Color("ffb347"), Color("5ec8ff"), Color("ff6f91"), Color("9be564")]

var _camera: WimiGroupCamera2D
var _shake: WimiCameraShake
var _dots: Array[Node2D] = []
var _time: float = 0.0


class Dot:
	extends Node2D
	var color: Color = Color.WHITE

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 18.0, color)
		draw_circle(Vector2.ZERO, 8.0, color.darkened(0.5))


func _ready() -> void:
	var layer := _make_floor()
	add_child(layer)
	for i in COLORS.size():
		var dot := Dot.new()
		dot.color = COLORS[i]
		dot.add_to_group(GROUP)
		add_child(dot)
		_dots.append(dot)
	_move_dots(0.0)
	_camera = WimiGroupCamera2D.new()
	_camera.group = GROUP
	_camera.margin = 120.0
	_camera.min_zoom = 0.35
	add_child(_camera)
	WimiCameraLimits.tween_to_layer(_camera, layer, 1.5)
	_shake = WimiCameraShake.new()
	_shake.camera = _camera
	add_child(_shake)
	var hud := CanvasLayer.new()
	add_child(hud)
	var label := Label.new()
	label.text = "WimiGroupCamera2D frames every dot (zoom clamps, 2/3 headroom).\nLimits eased to the tile layer by WimiCameraLimits. Enter / Space: WimiCameraShake."
	label.position = Vector2(16.0, 48.0)
	hud.add_child(label)


func _process(delta: float) -> void:
	_time += delta
	_move_dots(_time)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept"):
		_shake.shake(1.0)


func _move_dots(t: float) -> void:
	# Lissajous paths that drift together and apart, so the zoom has work to do.
	var spread := 300.0 + 260.0 * sin(t * 0.4)
	for i in _dots.size():
		var phase := float(i) * TAU / float(_dots.size())
		_dots[i].position = Vector2(1200.0, 640.0) + Vector2(cos(t * 0.9 + phase) * spread * 1.4, sin(t * 1.3 + phase * 2.0) * spread * 0.5)


## A 75x40 floor of 32 px checker tiles from a generated two-tile atlas.
func _make_floor() -> TileMapLayer:
	var image := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(0, 0, 32, 32), Color("1e2a38"))
	image.fill_rect(Rect2i(32, 0, 32, 32), Color("26364a"))
	image.fill_rect(Rect2i(0, 0, 32, 1), Color("33485f"))
	image.fill_rect(Rect2i(32, 0, 32, 1), Color("33485f"))
	var source := TileSetAtlasSource.new()
	source.texture = ImageTexture.create_from_image(image)
	source.texture_region_size = Vector2i(32, 32)
	source.create_tile(Vector2i(0, 0))
	source.create_tile(Vector2i(1, 0))
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(32, 32)
	tile_set.add_source(source, 0)
	var layer := TileMapLayer.new()
	layer.tile_set = tile_set
	for x in 75:
		for y in 40:
			layer.set_cell(Vector2i(x, y), 0, Vector2i((x + y) % 2, 0))
	return layer
