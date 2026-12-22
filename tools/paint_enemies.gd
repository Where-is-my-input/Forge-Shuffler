extends SceneTree
## Paints the 3D enemies' textures from their drawings: Art/<drawing>.png → one 128×128
## picture in assets/enemies/ for each variant. The drawings in Art/ are only read. Run it
## from Git Bash, from the project's root, then import:
##   godot --headless --path . --log-file build/paint.log --script res://tools/paint_enemies.gd
##
## A patch is a piece of the drawing, shrunk, with its place on the texture. The model's
## script (tools/blender/<enemy>.py) has the same patches under the same names: moving one
## means changing both. A place in a drawing is counted in UNITS, as wide and as tall as
## the enemy's own table says, whatever the picture's size.
##
## Each small pixel is the average of the solid drawing it covers. What isn't the patch's
## own, an arm in front of a robe or the empty air round it, takes the nearest pixel that
## is: a model's sides then have cloth on them, not a dark line.

const OUT: String = "res://assets/enemies/"
const SIZE: int = 128
## Samples each way for a small pixel.
const SAMPLES: int = 5


## A piece of the drawing and its place on the texture.
class Patch:
	var place: Rect2i
	## Its corners in the drawing: top left, top right, bottom right, bottom left.
	var corners: PackedVector2Array
	## Only what is inside this belongs to it (empty: all of it).
	var inside: PackedVector2Array
	## It belongs to the head, which some drawings have lower.
	var head: bool

	func _init(at: Rect2i, from: PackedVector2Array, only: PackedVector2Array = PackedVector2Array(), of_head: bool = false) -> void:
		place = at
		corners = from
		inside = only
		head = of_head


## A line painted over, on the texture: its points, how wide, and its colour.
class Stroke:
	var points: PackedVector2Array
	var width: float
	var color: Color

	func _init(along: PackedVector2Array, wide: float, painted: Color) -> void:
		points = along
		width = wide
		color = painted


## A variant: its drawing, the picture it makes, how much lower its head is, the lines that go
## over it, and what black becomes on its robe and arms: with none, a black robe is a hole in a
## dark room.
class Variant3D:
	var drawing: String
	var picture: String
	var head_drop: float
	var strokes: Array[Stroke]
	var darkest: Color

	func _init(from: String, to: String, drop: float, over: Array[Stroke], least: Color = Color.BLACK) -> void:
		drawing = from
		picture = to
		head_drop = drop
		strokes = over
		darkest = least


var _failed: bool = false


func _init() -> void:
	paint(Vector2(1919, 1932), _samara_patches(), [
		Variant3D.new("mina_maluca", "samara_1", 0.0, _samara_face(Color8(240, 214, 20), Color8(70, 34, 24))),
		Variant3D.new("samara2", "samara_2", 40.0, _samara_face(Color8(240, 34, 40), Color8(66, 14, 22))),
		Variant3D.new("samara3", "samara_3", 40.0, _samara_face(Color8(20, 150, 140), Color8(50, 18, 28)), Color8(15, 12, 16))])
	quit(1 if _failed else 0)


# --- Samara ---------------------------------------------------------------------------

func _samara_patches() -> Array[Patch]:
	return [
		Patch.new(Rect2i(0, 0, 32, 64), _rect(845, 50, 1005, 340), PackedVector2Array(), true),
		# Hair that hangs in front, with its lines.
		Patch.new(Rect2i(32, 0, 32, 64), [Vector2(922, 66), Vector2(1000, 66), Vector2(1052, 300), Vector2(985, 300)], PackedVector2Array(), true),
		# The upper robe, to its ragged hem.
		Patch.new(Rect2i(64, 0, 64, 64), _rect(615, 290, 1265, 1140), [Vector2(880, 300), Vector2(1010, 300),
			Vector2(1075, 350), Vector2(1140, 480), Vector2(1164, 600), Vector2(1200, 800), Vector2(1252, 1080),
			Vector2(1185, 1046), Vector2(1130, 1076), Vector2(1110, 1108), Vector2(1050, 1130), Vector2(990, 1105),
			Vector2(830, 1100), Vector2(770, 1062), Vector2(700, 1026), Vector2(636, 1034), Vector2(694, 800),
			Vector2(742, 600), Vector2(770, 480), Vector2(845, 350)]),
		# The lower robe, without the arms in front of it or the feet.
		Patch.new(Rect2i(0, 64, 64, 64), _rect(435, 1050, 1505, 1920), [Vector2(812, 1112), Vector2(990, 1118),
			Vector2(1050, 1138), Vector2(1120, 1112), Vector2(1190, 1285), Vector2(1248, 1460), Vector2(1266, 1550),
			Vector2(1320, 1700), Vector2(1355, 1800), Vector2(1395, 1858), Vector2(1485, 1905), Vector2(1255, 1885),
			Vector2(1100, 1880), Vector2(960, 1886), Vector2(800, 1884), Vector2(670, 1888), Vector2(630, 1908),
			Vector2(460, 1900), Vector2(565, 1850), Vector2(630, 1800), Vector2(684, 1700), Vector2(706, 1560),
			Vector2(728, 1400), Vector2(748, 1240)]),
		# The blade beside her right hand (on your left).
		Patch.new(Rect2i(64, 64, 32, 64), _rect(0, 855, 520, 1725), [Vector2(113, 866), Vector2(44, 950), Vector2(12, 1080),
			Vector2(29, 1240), Vector2(89, 1400), Vector2(194, 1580), Vector2(316, 1704), Vector2(333, 1650),
			Vector2(366, 1572), Vector2(470, 1545), Vector2(505, 1500), Vector2(437, 1444), Vector2(386, 1344),
			Vector2(370, 1245), Vector2(342, 1320), Vector2(336, 1416), Vector2(298, 1350), Vector2(267, 1242),
			Vector2(180, 1204), Vector2(108, 1124), Vector2(82, 1000)]),
		# The arm on the same side, from the sleeve to the elbow, and on to the hand.
		Patch.new(Rect2i(96, 64, 16, 32), [Vector2(745, 1064), Vector2(790, 1086), Vector2(640, 1400), Vector2(592, 1400)]),
		Patch.new(Rect2i(96, 96, 16, 32), [Vector2(592, 1410), Vector2(640, 1410), Vector2(425, 1680), Vector2(370, 1700)]),
		# The hook at the end of it.
		Patch.new(Rect2i(112, 64, 16, 48), [Vector2(326, 1712), Vector2(330, 1788), Vector2(180, 1775), Vector2(180, 1768)]),
		Patch.new(Rect2i(112, 112, 16, 16), _rect(1108, 1890, 1254, 1930))]


## Her eye and her smile again, thicker: at the size she is seen the drawing's own lines
## are thinner than a pixel.
func _samara_face(eye: Color, line: Color) -> Array[Stroke]:
	return [
		Stroke.new([Vector2(5.5, 34), Vector2(14.5, 34)], 5.5, Color8(250, 246, 240)),
		Stroke.new([Vector2(10, 33), Vector2(10, 35)], 6.5, eye),
		Stroke.new([Vector2(10, 32), Vector2(10, 36)], 1.6, line),
		Stroke.new([Vector2(2.5, 31.5), Vector2(8, 29.5), Vector2(16.5, 31.5)], 2.4, line),
		Stroke.new([Vector2(6, 45), Vector2(8.5, 48.5), Vector2(13, 50), Vector2(24, 49.5)], 2.4, line)]


func _rect(left: float, top: float, right: float, bottom: float) -> PackedVector2Array:
	return [Vector2(left, top), Vector2(right, top), Vector2(right, bottom), Vector2(left, bottom)]


# --- Painting -------------------------------------------------------------------------

## Paints the pictures of one enemy, whose drawings are `units` wide and tall.
func paint(units: Vector2, patches: Array[Patch], variants: Array[Variant3D]) -> void:
	for variant: Variant3D in variants:
		var drawing: Image = Image.load_from_file(ProjectSettings.globalize_path("res://Art/%s.png" % variant.drawing))
		drawing.convert(Image.FORMAT_RGBA8)
		var picture: Image = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
		for patch: Patch in patches:
			_lay(picture, drawing, patch, Vector2(drawing.get_size()) / units, variant.head_drop if patch.head else 0.0, Color.BLACK if patch.head else variant.darkest)
		for stroke: Stroke in variant.strokes:
			_draw(picture, stroke)
		var error: Error = picture.save_png(OUT + variant.picture + ".png")
		print("%s: %s → %s.png, %s" % [variant.drawing, drawing.get_size(), variant.picture, error_string(error)])
		_failed = _failed or error != OK


func _lay(picture: Image, drawing: Image, patch: Patch, to_pixels: Vector2, drop: float, darkest: Color) -> void:
	var size: Vector2i = patch.place.size
	var bounds: Rect2i = Rect2i(Vector2i.ZERO, drawing.get_size())
	var found: Dictionary[Vector2i, Color] = {}
	for y: int in size.y:
		for x: int in size.x:
			var sum: Color = Color(0, 0, 0, 0)
			for i: int in SAMPLES * SAMPLES:
				var part: Vector2 = Vector2((x + (i % SAMPLES + 0.5) / SAMPLES) / size.x, (y + (floori(i / float(SAMPLES)) + 0.5) / SAMPLES) / size.y)
				var spot: Vector2 = patch.corners[0].lerp(patch.corners[1], part.x).lerp(patch.corners[3].lerp(patch.corners[2], part.x), part.y)
				if not patch.inside.is_empty() and not Geometry2D.is_point_in_polygon(spot, patch.inside):
					continue
				var pixel: Vector2i = Vector2i((spot + Vector2(0.0, drop)) * to_pixels)
				if bounds.has_point(pixel):
					var color: Color = drawing.get_pixelv(pixel)
					sum += Color(color.r * color.a, color.g * color.a, color.b * color.a, color.a)
			if sum.a >= SAMPLES * SAMPLES * 0.3:
				found[Vector2i(x, y)] = Color(sum.r / sum.a, sum.g / sum.a, sum.b / sum.a)
	var filled: Dictionary[Vector2i, Color] = {}
	for y: int in size.y:
		for x: int in size.x:
			filled[Vector2i(x, y)] = _nearest(found, Vector2i(x, y), size)
	for at: Vector2i in filled:
		var color: Color = found[at] if found.has(at) else _around(filled, at)
		picture.set_pixelv(patch.place.position + at, darkest + color * (Color.WHITE - darkest))


## The average of the pixels round this one: what was filled in is plain cloth, without
## the lines a single red dot would draw across it.
func _around(filled: Dictionary[Vector2i, Color], at: Vector2i) -> Color:
	var sum: Color = Color(0, 0, 0, 0)
	for y: int in range(-4, 5):
		for x: int in range(-1, 2):
			if filled.has(at + Vector2i(x, y)):
				sum += filled[at + Vector2i(x, y)]
	return Color(sum.r / sum.a, sum.g / sum.a, sum.b / sum.a)


## The found colour nearest to this pixel: along its row first, then in the rows by it.
func _nearest(found: Dictionary[Vector2i, Color], at: Vector2i, size: Vector2i) -> Color:
	for up: int in size.y:
		for row: int in [at.y - up, at.y + up] as Array[int]:
			for across: int in size.x:
				for column: int in [at.x - across, at.x + across] as Array[int]:
					if found.has(Vector2i(column, row)):
						return found[Vector2i(column, row)]
	return Color.BLACK


func _draw(picture: Image, stroke: Stroke) -> void:
	for y: int in SIZE:
		for x: int in SIZE:
			for i: int in stroke.points.size() - 1:
				var middle: Vector2 = Vector2(x + 0.5, y + 0.5)
				if middle.distance_to(Geometry2D.get_closest_point_to_segment(middle, stroke.points[i], stroke.points[i + 1])) <= stroke.width * 0.5:
					picture.set_pixel(x, y, stroke.color)
