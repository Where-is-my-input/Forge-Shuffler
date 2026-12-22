extends SceneTree
## Paints the battle's room: its textures, small and in few colours, as PNGs in
## assets/stage/. The room's own shape comes from tools/blender/dungeon_room.py, which
## knows where on trim.png each stone is. Run it from Git Bash, from the project's
## root, then import:
##   godot --headless --path . --log-file build/paint.log --script res://tools/paint_stage.gd
## The same picture every time: nothing here is random but by a fixed seed.

const OUT: String = "res://assets/stage/"
const SIZE: int = 128
## Colours a texture may use, as a console's small palettes had.
const SHADES: int = 16

## Dark to light: the walls' warm grey, the floor's cold one, and the rest.
const WALL_RAMP: Array[Color] = [Color("0d0b0b"), Color("1d1b1b"), Color("32302f"), Color("494543"), Color("625d58"), Color("7d766e"), Color("9a9084")]
const FLOOR_RAMP: Array[Color] = [Color("07090a"), Color("151a1c"), Color("262d30"), Color("394246"), Color("4e595d"), Color("667376"), Color("84918f")]
const TRIM_RAMP: Array[Color] = [Color("0d0b0b"), Color("231f1e"), Color("3b3633"), Color("544d49"), Color("6d655f"), Color("887e75"), Color("a59a8c")]
const WOOD_RAMP: Array[Color] = [Color("120806"), Color("2c140d"), Color("4a2415"), Color("6b371f"), Color("8a4c2b"), Color("a9653a")]
const IRON_RAMP: Array[Color] = [Color("0a0808"), Color("1e1716"), Color("382a26"), Color("573f36"), Color("7a5a4a"), Color("a88068")]
## Lighter than the rest of the iron: a chain is a few pixels wide.
const CHAIN_RAMP: Array[Color] = [Color("0a0808"), Color("4a3f3a"), Color("8a7a6e"), Color("cdbba8")]
## The flame, outside in.
const FLAME: Array[Color] = [Color("8f2408"), Color("d9480f"), Color("f98a1c"), Color("ffc93a"), Color("fff2b4")]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_save(_paint_wall(), "wall")
	_save(_paint_floor(), "floor")
	_save(_paint_trim(), "trim")
	_save(_paint_flame(), "flame")
	quit()


func _save(image: Image, title: String) -> void:
	var error: Error = image.save_png(OUT + title + ".png")
	print("%s.png: %s" % [title, error_string(error)])


# --- What stone is made of -------------------------------------------------------------

## A number from 0 to 1 that is always the same for this place.
func _hash(x: int, y: int, salt: int) -> float:
	var h: int = (x * 374761393 + y * 668265263 + salt * 1274126177) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1103515245) & 0x7fffffff
	return float((h ^ (h >> 16)) & 0xffff) / 65535.0


## Smooth noise, 0 to 1, with bumps `cell` pixels wide, that meets itself every `period` pixels.
func _noise(x: float, y: float, cell: float, period: int, salt: int) -> float:
	var cells: int = maxi(roundi(period / cell), 1)
	var fx: float = x / cell
	var fy: float = y / cell
	var ix: int = floori(fx)
	var iy: int = floori(fy)
	var tx: float = smoothstep(0.0, 1.0, fx - ix)
	var ty: float = smoothstep(0.0, 1.0, fy - iy)
	var x0: int = posmod(ix, cells)
	var x1: int = posmod(ix + 1, cells)
	var y0: int = posmod(iy, cells)
	var y1: int = posmod(iy + 1, cells)
	return lerpf(lerpf(_hash(x0, y0, salt), _hash(x1, y0, salt), tx), lerpf(_hash(x0, y1, salt), _hash(x1, y1, salt), tx), ty)


## Rough stone around 0: big stains, then grain.
func _grain(x: int, y: int, salt: int) -> float:
	return (_noise(x, y, 16.0, SIZE, salt) - 0.5) * 0.20 + (_noise(x, y, 5.3333, SIZE, salt + 1) - 0.5) * 0.16 \
		+ (_hash(x, y, salt + 2) - 0.5) * 0.10


## A stone's light at (x, y) of its w×h face: bevelled, lit from above on the left, its
## edges eaten away. Below 0: the gap around it.
func _stone(x: int, y: int, w: int, h: int, at: Vector2i, salt: int) -> float:
	var worn: float = _noise(at.x, at.y, 4.0, SIZE, salt + 7) * 2.2
	var side: float = minf(x, w - 1 - x)
	var ends: float = minf(y, h - 1 - y)
	var edge: float = minf(side, ends) - worn * 0.7
	# Its corners are the first to go.
	edge = minf(edge, (side + ends) * 0.7 - 1.6 - worn * 0.5)
	if edge < 0.0:
		return -1.0
	var value: float = 0.0
	if edge < 2.0:
		var weight: float = 1.0 - edge * 0.5
		value += weight * (0.20 if y < h / 2.0 and ends <= side else (-0.17 if ends <= side else (0.08 if x < w / 2.0 else -0.10)))
	return value


## Draws a crack: a dark line that wanders, lit along its lower edge.
func _crack(values: PackedFloat32Array, from: Vector2, direction: float, length: int, salt: int, region: Rect2i) -> void:
	var at: Vector2 = from
	var angle: float = direction
	for i: int in length:
		angle += (_hash(i, salt, 91) - 0.5) * 1.1
		angle = lerpf(angle, direction, 0.15)
		at += Vector2.from_angle(angle)
		var p: Vector2i = Vector2i(at)
		if not region.has_point(p) or not region.has_point(p + Vector2i.DOWN):
			return
		if values[p.y * SIZE + p.x] < 0.13:
			return
		values[p.y * SIZE + p.x] = 0.10
		values[(p.y + 1) * SIZE + p.x] += 0.09


## The light `value` in the ramp's colours, in SHADES steps.
func _shade(ramp: Array[Color], value: float) -> Color:
	var step: float = roundf(clampf(value, 0.0, 1.0) * (SHADES - 1)) / (SHADES - 1) * (ramp.size() - 1)
	var low: int = mini(floori(step), ramp.size() - 2)
	var color: Color = ramp[low].lerp(ramp[low + 1], step - low)
	color.a = 1.0
	return color


# --- The four pictures ----------------------------------------------------------------

## Blocks in courses, 2 m of wall across: 8 courses of 4, none quite like the next.
func _paint_wall() -> Image:
	const COURSE: int = 16
	var values: PackedFloat32Array = PackedFloat32Array()
	values.resize(SIZE * SIZE)
	var warm: PackedFloat32Array = PackedFloat32Array()
	warm.resize(SIZE * SIZE)
	for course: int in 8:
		var starts: Array[int] = []
		for i: int in 4:
			starts.append(i * 32 + (16 if course % 2 == 1 else 0) + roundi((_hash(i, course, 3) - 0.5) * 11.0))
		for y: int in COURSE:
			for x: int in SIZE:
				var at: Vector2i = Vector2i(x, course * COURSE + y)
				# Before the first one it is still the last one, come round.
				var block: int = 3
				var left: int = starts[3] - SIZE
				for i: int in 4:
					if x >= starts[i]:
						block = i
						left = starts[i]
				var next: int = starts[0] if x < starts[0] else (starts[block + 1] if block < 3 else starts[0] + SIZE)
				var value: float = _stone(x - left, y, next - left - 1, COURSE - 1, at, 11)
				var i_at: int = at.y * SIZE + at.x
				if value < -0.5:
					values[i_at] = 0.05 + _hash(at.x, at.y, 5) * 0.07
					continue
				var tone: float = _hash(block, course, 21)
				values[i_at] = 0.43 + (tone - 0.5) * 0.24 + value + _grain(at.x, at.y, 31)
				warm[i_at] = _hash(block, course, 22)
				# Chips.
				if _hash(at.x, at.y, 33) > 0.985:
					values[i_at] -= 0.2
	var all: Rect2i = Rect2i(0, 0, SIZE, SIZE)
	_crack(values, Vector2(20, 20), 1.0, 22, 1, all)
	_crack(values, Vector2(92, 66), 2.0, 26, 2, all)
	_crack(values, Vector2(70, 100), 0.4, 18, 3, all)
	_crack(values, Vector2(110, 6), 1.9, 16, 4, all)
	var image: Image = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y: int in SIZE:
		for x: int in SIZE:
			var color: Color = _shade(WALL_RAMP, values[y * SIZE + x])
			var tint: float = warm[y * SIZE + x]
			if tint > 0.80:
				color = color.lerp(Color(color.r * 1.08, color.g * 0.97, color.b * 0.86), 0.8)
			elif tint < 0.25:
				color = color.lerp(Color(color.r * 0.88, color.g * 0.98, color.b * 1.06), 0.8)
			image.set_pixel(x, y, color)
	return image


## Four flagstones, each a quarter of the picture: the room lays them in any order and
## turned any way, so their edges are lit alike all round.
func _paint_floor() -> Image:
	const FLAG: int = 64
	var values: PackedFloat32Array = PackedFloat32Array()
	values.resize(SIZE * SIZE)
	for y: int in SIZE:
		for x: int in SIZE:
			var flag: Vector2i = Vector2i(floori(x / float(FLAG)), floori(y / float(FLAG)))
			var fx: int = x % FLAG
			var fy: int = y % FLAG
			var side: float = minf(fx, FLAG - 1 - fx)
			var ends: float = minf(fy, FLAG - 1 - fy)
			var worn: float = _noise(x, y, 8.0, SIZE, 41) * 2.6 + _noise(x, y, 3.0, SIZE, 42) * 1.2
			# Straight edges that wander, and corners cut off: dark diamonds where four meet.
			var edge: float = minf(minf(side, ends) - 0.2 - worn * 0.6, (side + ends) * 0.7 - 4.2 - worn * 0.4)
			var i_at: int = y * SIZE + x
			if edge < 0.0:
				values[i_at] = 0.02 + _hash(x, y, 43) * 0.08
				continue
			var tone: float = 0.46 + (_hash(flag.x, flag.y, 44) - 0.5) * 0.16
			var bowl: float = clampf(edge / 26.0, 0.0, 1.0)
			values[i_at] = tone + _grain(x, y, 45) * 1.25 - bowl * 0.09
			if edge < 1.0:
				values[i_at] += 0.02
			elif edge < 2.4:
				values[i_at] += 0.17
			elif edge < 4.0:
				values[i_at] += 0.06
			if _hash(x, y, 46) > 0.988:
				values[i_at] -= 0.16
	_crack(values, Vector2(6, 22), 0.5, 50, 11, Rect2i(0, 0, 64, 64))
	_crack(values, Vector2(34, 36), 1.9, 24, 12, Rect2i(0, 0, 64, 64))
	_crack(values, Vector2(100, 5), 1.4, 34, 13, Rect2i(64, 0, 64, 64))
	_crack(values, Vector2(10, 118), -0.7, 40, 14, Rect2i(0, 64, 64, 64))
	_crack(values, Vector2(30, 98), 0.2, 26, 15, Rect2i(0, 64, 64, 64))
	_crack(values, Vector2(120, 80), 2.5, 20, 16, Rect2i(64, 64, 64, 64))
	return _in_shades(values, FLOOR_RAMP)


## Everything that isn't wall or floor, each in its own corner (dungeon_room.py's REGIONS):
## the pillars' drums on the left; an arch stone, a slab, wood, iron, a chain and bones.
func _paint_trim() -> Image:
	var image: Image = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	# Two drums, one over the other, with a chisel's marks down them.
	for y: int in SIZE:
		for x: int in 64:
			var fy: int = y % 64
			var value: float = 0.50 + _grain(x, y, 51) * 1.1 + (_noise(x, y, 2.0, 64, 52) - 0.5) * 0.10
			value += (_noise(x, floori(y / 9.0), 4.0, 64, 53) - 0.5) * 0.12
			var joint: float = minf(fy, 63 - fy) - _noise(x, y, 4.0, 64, 54) * 1.4
			if joint < 0.6:
				value = 0.07
			elif joint < 2.0:
				value += 0.16 if fy < 32 else -0.16
			if _hash(x, y, 55) > 0.988:
				value -= 0.18
			image.set_pixel(x, y, _shade(TRIM_RAMP, value))
	# One stone of an arch.
	for y: int in 64:
		for x: int in 64:
			var value: float = _stone(x, y, 64, 64, Vector2i(x + 64, y), 61)
			if value < -0.5:
				value = 0.05
			else:
				value = 0.52 + value * 1.2 + _grain(x + 64, y, 62) * 1.2
				if _hash(x, y, 63) > 0.985:
					value -= 0.2
			image.set_pixel(x + 64, y, _shade(TRIM_RAMP, value))
	# A slab, lit along its top.
	for y: int in 32:
		for x: int in 64:
			var value: float = 0.46 + _grain(x, y + 64, 71) * 1.2
			var rough: float = _noise(x, y, 4.0, 64, 72) * 1.6
			if y < 1.6 + rough:
				value += 0.26
			elif y > 29.0 - rough:
				value -= 0.26
			image.set_pixel(x + 64, y + 64, _shade(TRIM_RAMP, value))
	for y: int in 32:
		for x: int in 16:
			# Wood, its grain along it.
			var wood: float = 0.45 + (_noise(x, y, 2.0, 16, 81) - 0.5) * 0.35 + (_noise(x, y * 0.25, 2.0, 16, 82) - 0.5) * 0.35
			if y % 11 == 10:
				wood -= 0.2
			image.set_pixel(x + 64, y + 96, _shade(WOOD_RAMP, wood))
			# Iron, rusty.
			var iron: float = 0.42 + (_noise(x, y, 4.0, 16, 83) - 0.5) * 0.5 + (_hash(x, y, 84) - 0.5) * 0.2
			if mini(x, 15 - x) < 1 or mini(y, 31 - y) < 1:
				iron += 0.2
			image.set_pixel(x + 80, y + 96, _shade(IRON_RAMP, iron))
			# A chain: a link seen from the front, then one from the side, twice over.
			image.set_pixel(x + 96, y + 96, _chain_at(x, y % 16))
			# Old bone.
			var bone: float = 0.70 + (_noise(x, y, 4.0, 16, 85) - 0.5) * 0.35 + (_hash(x, y, 86) - 0.5) * 0.12
			image.set_pixel(x + 112, y + 96, _shade([Color("1a120d"), Color("4a3a2c"), Color("84705a"), Color("b8a488"), Color("dccdb0")], bone))
	return image


## The chain's pixel, 16 to a pair of links; see-through beside them.
func _chain_at(x: int, y: int) -> Color:
	var across: float = absf(x - 7.5)
	var along: float = absf(y - 5.0)
	var ring: float = Vector2(across / 5.2, along / 6.6).length()
	if ring <= 1.0 and ring > 0.55:
		return _shade(CHAIN_RAMP, 0.85 if x < 7 else 0.55)
	var side: float = absf(y - 13.0)
	if across < 1.6 and (side < 5.0 or y < 2):
		return _shade(CHAIN_RAMP, 1.0 if x < 8 else 0.65)
	return Color(0.1, 0.08, 0.07, 0.0)


## Four pictures of one flame, 32×32 each, that follow each other.
func _paint_flame() -> Image:
	const CELL: int = 32
	var image: Image = Image.create_empty(CELL * 2, CELL * 2, false, Image.FORMAT_RGBA8)
	image.fill(Color(FLAME[1], 0.0))
	for frame: int in 4:
		var corner: Vector2i = Vector2i(frame % 2, floori(frame / 2.0)) * CELL
		var phase: float = frame * TAU / 4.0
		var tall: float = [27.0, 30.0, 26.0, 29.0][frame]
		for y: int in CELL:
			for x: int in CELL:
				var up: float = (CELL - 1 - y) / tall
				if up > 1.0:
					continue
				# Wide low down, a point at the top that leans one way, then the other.
				var middle: float = 15.5 + sin(phase + up * 4.2) * 4.6 * up * up + sin(phase * 2.0) * 0.8 * up
				var half: float = 8.6 * pow(1.0 - up, 0.72) * (0.55 + 0.9 * sqrt(up)) * smoothstep(-0.12, 0.16, up)
				half += sin(phase + up * 13.0 + x * 0.3) * 1.1 * up
				var off: float = absf(x - middle)
				if off > half:
					continue
				var deep: float = 1.0 - off / maxf(half, 0.001)
				# The heart is low and yellow; the tip is red.
				var heat: float = deep * 1.35 * (1.05 - up * 0.95) + 0.12
				var shade: int = clampi(floori(heat * 5.0), 0, 4)
				if deep < 0.16:
					shade = mini(shade, 1)
				image.set_pixelv(corner + Vector2i(x, y), FLAME[shade])
	return image


func _in_shades(values: PackedFloat32Array, ramp: Array[Color]) -> Image:
	var image: Image = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y: int in SIZE:
		for x: int in SIZE:
			image.set_pixel(x, y, _shade(ramp, values[y * SIZE + x]))
	return image
