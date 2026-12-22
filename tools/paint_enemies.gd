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
	## What is inside this doesn't (empty: nothing is left out).
	var outside: PackedVector2Array
	## Its shape, for what is cut out of the picture, a flame: outside it the texture is see-through
	## (empty: it fills its place).
	var cut: PackedVector2Array
	## Where a flame is hottest, a place of the drawing, and how far from there it is still hot: from
	## pale yellow there to deep orange at its edges, over the drawing's own strokes.
	var heart: Vector2
	var reach: float = 0.0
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
	paint(Vector2(2268, 1624), _doggo_patches(), [
		Variant3D.new("GreatoDoggo", "greatodoggo_1", 0.0, _doggo_face(Color8(38, 6, 8), Color8(255, 132, 96))),
		Variant3D.new("GreatoDoggo2", "greatodoggo_2", 0.0, _doggo_face(Color8(20, 26, 6), Color8(255, 255, 190))),
		Variant3D.new("GreatoDoggo3", "greatodoggo_3", 0.0, _doggo_face(Color8(12, 8, 26), Color8(255, 176, 255)))], _doggo_blocks())
	paint(Vector2(1390, 1787), _orc_patches(), [
		Variant3D.new("orc", "orc_1", 0.0, _orc_strokes(Color8(255, 26, 18), Color8(8, 20, 8), Color8(66, 12, 16))),
		Variant3D.new("orc2", "orc_2", 0.0, _orc_strokes(Color8(255, 26, 18), Color8(18, 6, 4), Color8(96, 14, 18)), Color8(14, 6, 4)),
		Variant3D.new("orc3", "orc_3", 0.0, _orc_strokes(Color8(255, 208, 40), Color8(2, 14, 26), Color8(58, 10, 30)), Color8(12, 12, 20))], _orc_blocks())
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


# --- The Greato Doggo -----------------------------------------------------------------

## A place in the drawing, on the face's patch: 56 by 64 for this much of it.
const DOGGO_FACE: Rect2 = Rect2(140, 220, 570, 600)


func _doggo_patches() -> Array[Patch]:
	var face: Patch = Patch.new(Rect2i(0, 0, 56, 64), _rect(140, 220, 710, 820), [Vector2(190, 296), Vector2(300, 254),
		Vector2(430, 238), Vector2(560, 252), Vector2(662, 296), Vector2(674, 292), Vector2(698, 380), Vector2(688, 490),
		Vector2(620, 584), Vector2(590, 640), Vector2(526, 748), Vector2(490, 780), Vector2(410, 792), Vector2(346, 772),
		Vector2(306, 730), Vector2(240, 634), Vector2(208, 568), Vector2(158, 500), Vector2(148, 380), Vector2(158, 292)])
	# The grin: it has real teeth.
	face.outside = [Vector2(262, 624), Vector2(345, 696), Vector2(430, 702), Vector2(510, 684), Vector2(575, 616),
		Vector2(534, 736), Vector2(486, 784), Vector2(400, 790), Vector2(326, 756)]
	return [
		face,
		Patch.new(Rect2i(56, 0, 32, 64), _rect(1620, 0, 2268, 945), [Vector2(1632, 478), Vector2(1740, 380), Vector2(1850, 262),
			Vector2(1870, 366), Vector2(1990, 300), Vector2(2070, 230), Vector2(2100, 130), Vector2(2160, 60), Vector2(2240, 14),
			Vector2(2214, 100), Vector2(2212, 250), Vector2(2256, 210), Vector2(2230, 330), Vector2(2190, 460), Vector2(2080, 575),
			Vector2(2215, 578), Vector2(2100, 636), Vector2(1980, 726), Vector2(1890, 846), Vector2(1936, 836), Vector2(1850, 912),
			Vector2(1780, 930), Vector2(1710, 902), Vector2(1736, 740), Vector2(1700, 620)]),
		Patch.new(Rect2i(88, 0, 20, 32), _rect(0, 50, 250, 395), [Vector2(6, 66), Vector2(66, 104), Vector2(100, 140), Vector2(170, 206),
			Vector2(182, 146), Vector2(200, 200), Vector2(240, 262), Vector2(186, 292), Vector2(156, 290), Vector2(146, 382),
			Vector2(94, 330), Vector2(76, 296), Vector2(108, 304), Vector2(70, 240), Vector2(28, 196), Vector2(70, 210), Vector2(26, 150)]),
		Patch.new(Rect2i(108, 0, 20, 32), _rect(570, 35, 815, 385), [Vector2(582, 262), Vector2(640, 180), Vector2(722, 126), Vector2(730, 150),
			Vector2(790, 90), Vector2(808, 50), Vector2(806, 110), Vector2(770, 214), Vector2(798, 200), Vector2(790, 250),
			Vector2(752, 300), Vector2(790, 308), Vector2(740, 346), Vector2(706, 372), Vector2(690, 300), Vector2(660, 292)]),
		# Its flank, with the fur along its back, without the head or the near legs.
		Patch.new(Rect2i(0, 64, 64, 64), _rect(330, 205, 1735, 1120), [Vector2(720, 470), Vector2(764, 356), Vector2(788, 410),
			Vector2(872, 330), Vector2(888, 366), Vector2(948, 270), Vector2(1020, 336), Vector2(1070, 316), Vector2(1132, 222),
			Vector2(1180, 290), Vector2(1188, 240), Vector2(1240, 296), Vector2(1290, 244), Vector2(1318, 288), Vector2(1380, 270),
			Vector2(1404, 220), Vector2(1430, 294), Vector2(1470, 240), Vector2(1488, 366), Vector2(1546, 336), Vector2(1556, 424),
			Vector2(1625, 480), Vector2(1660, 580), Vector2(1700, 630), Vector2(1726, 730), Vector2(1650, 740), Vector2(1540, 690),
			Vector2(1456, 830), Vector2(1470, 980), Vector2(1350, 958), Vector2(1240, 976), Vector2(1100, 1040), Vector2(960, 1100),
			Vector2(850, 1108), Vector2(880, 930), Vector2(810, 776), Vector2(660, 890), Vector2(660, 1086), Vector2(560, 1040),
			Vector2(450, 1034), Vector2(400, 1004), Vector2(420, 950), Vector2(340, 966), Vector2(384, 890), Vector2(340, 900),
			Vector2(374, 806), Vector2(500, 794), Vector2(600, 650)]),
		# The near hind leg and the near front one: the far ones wear them too, in the shade.
		Patch.new(Rect2i(64, 64, 32, 64), _rect(1450, 690, 1950, 1560), [Vector2(1540, 704), Vector2(1700, 640), Vector2(1724, 740),
			Vector2(1712, 860), Vector2(1684, 960), Vector2(1780, 1112), Vector2(1884, 1244), Vector2(1884, 1340), Vector2(1926, 1450),
			Vector2(1926, 1500), Vector2(1896, 1546), Vector2(1750, 1550), Vector2(1756, 1512), Vector2(1818, 1470), Vector2(1794, 1330),
			Vector2(1610, 1156), Vector2(1522, 1056), Vector2(1482, 980), Vector2(1462, 830)]),
		Patch.new(Rect2i(96, 64, 16, 64), _rect(655, 880, 930, 1624), [Vector2(676, 890), Vector2(850, 890), Vector2(868, 930), Vector2(822, 1110),
			Vector2(800, 1240), Vector2(870, 1390), Vector2(890, 1470), Vector2(900, 1530), Vector2(790, 1612), Vector2(706, 1590),
			Vector2(706, 1540), Vector2(776, 1480), Vector2(726, 1290), Vector2(676, 1100)]),
		# A tuft at its heel.
		Patch.new(Rect2i(112, 64, 16, 24), _rect(1885, 1160, 2050, 1430), [Vector2(1894, 1290), Vector2(1942, 1216), Vector2(1950, 1262),
			Vector2(2010, 1180), Vector2(2044, 1164), Vector2(2010, 1262), Vector2(2040, 1256), Vector2(1964, 1384), Vector2(2000, 1362),
			Vector2(1990, 1410), Vector2(1934, 1448), Vector2(1894, 1350)])]


## A tooth, and the inside of the mouth: dark, red, and the tongue.
func _doggo_blocks() -> Dictionary[Rect2i, Color]:
	return {
		Rect2i(88, 32, 16, 16): Color8(250, 248, 240),
		Rect2i(88, 48, 16, 4): Color8(22, 4, 8),
		Rect2i(88, 52, 16, 5): Color8(88, 10, 18),
		Rect2i(88, 57, 16, 7): Color8(188, 46, 56)}


## The hottest of its eyes, and its lines again, thicker: the brows, the lips and the nose; and the sides of a tooth.
func _doggo_face(line: Color, core: Color) -> Array[Stroke]:
	return [
		_on_face([Vector2(196, 440), Vector2(232, 474), Vector2(290, 494)], 2.6, core),
		_on_face([Vector2(632, 436), Vector2(594, 474), Vector2(530, 494)], 2.6, core),
		_on_face([Vector2(200, 360), Vector2(254, 408), Vector2(306, 444), Vector2(366, 488)], 1.2, line),
		_on_face([Vector2(622, 360), Vector2(566, 408), Vector2(514, 444), Vector2(438, 488)], 1.2, line),
		_on_face([Vector2(364, 640), Vector2(390, 662)], 2.4, line),
		_on_face([Vector2(444, 636), Vector2(420, 660)], 2.4, line),
		_on_face([Vector2(214, 566), Vector2(264, 628), Vector2(304, 670), Vector2(356, 694), Vector2(420, 700), Vector2(484, 693),
			Vector2(533, 665), Vector2(573, 618), Vector2(612, 548)], 1.6, line),
		_on_face([Vector2(264, 628), Vector2(300, 722), Vector2(346, 774), Vector2(418, 794), Vector2(490, 783), Vector2(537, 719),
			Vector2(573, 618)], 1.6, line),
		Stroke.new([Vector2(88.5, 32), Vector2(96, 48), Vector2(103.5, 32)], 1.7, Color8(154, 144, 148))]


func _on_face(along: PackedVector2Array, wide: float, painted: Color) -> Stroke:
	var on: PackedVector2Array = []
	for point: Vector2 in along:
		on.append((point - DOGGO_FACE.position) / DOGGO_FACE.size * Vector2(56, 64))
	return Stroke.new(on, wide, painted)


# --- The Orc --------------------------------------------------------------------------

func _orc_patches() -> Array[Patch]:
	# The skin of its face alone: its eyes, nose and mouth are modelled.
	var face: Patch = Patch.new(Rect2i(0, 0, 48, 48), _rect(555, 370, 895, 700), [Vector2(612, 422), Vector2(700, 482), Vector2(790, 508),
		Vector2(860, 518), Vector2(840, 560), Vector2(800, 596), Vector2(764, 650), Vector2(712, 676), Vector2(640, 680), Vector2(604, 652),
		Vector2(576, 600), Vector2(572, 540), Vector2(588, 470)])
	face.outside = [Vector2(590, 462), Vector2(660, 500), Vector2(700, 526), Vector2(792, 532), Vector2(786, 594), Vector2(742, 618),
		Vector2(716, 656), Vector2(640, 672), Vector2(580, 640), Vector2(550, 560)]
	# The fires, with tongues longer than the drawing's, where it goes to pieces.
	var fire: Patch = Patch.new(Rect2i(48, 0, 40, 36), _rect(605, 85, 1095, 500), [Vector2(640, 372), Vector2(640, 260), Vector2(700, 200),
		Vector2(800, 165), Vector2(900, 160), Vector2(935, 210), Vector2(960, 260), Vector2(1050, 290), Vector2(960, 410), Vector2(890, 468), Vector2(760, 440)])
	fire.cut = [Vector2(618, 400), Vector2(608, 300), Vector2(646, 178), Vector2(676, 252), Vector2(738, 104), Vector2(776, 196), Vector2(888, 88),
		Vector2(884, 186), Vector2(1062, 92), Vector2(990, 228), Vector2(1092, 238), Vector2(1016, 330), Vector2(958, 416), Vector2(896, 500), Vector2(760, 476)]
	fire.heart = Vector2(770, 440)
	fire.reach = 380.0
	var glow: Patch = Patch.new(Rect2i(88, 0, 32, 28), _rect(490, -5, 795, 250), [Vector2(512, 170), Vector2(520, 64), Vector2(570, 30), Vector2(650, 12),
		Vector2(720, 20), Vector2(752, 66), Vector2(730, 130), Vector2(690, 186), Vector2(604, 228), Vector2(576, 176), Vector2(540, 164)])
	glow.cut = [Vector2(540, 236), Vector2(496, 168), Vector2(500, 52), Vector2(546, 96), Vector2(588, 4), Vector2(632, 58), Vector2(716, -4),
		Vector2(708, 70), Vector2(790, 48), Vector2(744, 132), Vector2(772, 168), Vector2(690, 206), Vector2(616, 248)]
	glow.heart = Vector2(620, 170)
	glow.reach = 210.0
	return [
		face, fire, glow,
		Patch.new(Rect2i(0, 48, 40, 48), _rect(515, 680, 915, 1180), [Vector2(606, 696), Vector2(764, 696), Vector2(870, 745), Vector2(845, 840),
			Vector2(852, 920), Vector2(832, 1000), Vector2(828, 1050), Vector2(872, 1122), Vector2(800, 1150), Vector2(640, 1158), Vector2(576, 1108),
			Vector2(584, 1060), Vector2(568, 920), Vector2(538, 860), Vector2(536, 770)]),
		Patch.new(Rect2i(40, 48, 48, 48), _rect(340, 1040, 1030, 1655), [Vector2(356, 1054), Vector2(470, 1070), Vector2(550, 1104), Vector2(640, 1178),
			Vector2(760, 1176), Vector2(896, 1132), Vector2(912, 1165), Vector2(945, 1240), Vector2(970, 1440), Vector2(1012, 1550), Vector2(992, 1592),
			Vector2(890, 1642), Vector2(840, 1636), Vector2(758, 1450), Vector2(712, 1368), Vector2(560, 1316), Vector2(420, 1288), Vector2(384, 1240),
			Vector2(398, 1215), Vector2(388, 1110)]),
		Patch.new(Rect2i(88, 48, 16, 32), _rect(355, 340, 475, 620), [Vector2(412, 352), Vector2(448, 372), Vector2(448, 490), Vector2(458, 555),
			Vector2(434, 590), Vector2(374, 604), Vector2(380, 520), Vector2(396, 390)]),
		Patch.new(Rect2i(104, 48, 24, 16), _rect(365, 550, 605, 770), [Vector2(462, 576), Vector2(580, 632), Vector2(560, 700), Vector2(526, 752),
			Vector2(380, 622), Vector2(410, 594)]),
		Patch.new(Rect2i(104, 64, 16, 24), _rect(850, 740, 1030, 1000), [Vector2(862, 756), Vector2(900, 760), Vector2(960, 838), Vector2(1008, 930),
			Vector2(940, 962), Vector2(872, 900)]),
		Patch.new(Rect2i(88, 80, 16, 32), _rect(165, 1045, 395, 1490), [Vector2(248, 1058), Vector2(342, 1056), Vector2(376, 1110), Vector2(376, 1225),
			Vector2(342, 1234), Vector2(292, 1370), Vector2(254, 1470), Vector2(186, 1440), Vector2(214, 1250), Vector2(220, 1120)]),
		Patch.new(Rect2i(0, 96, 28, 32), _rect(0, 1350, 290, 1635), [Vector2(76, 1374), Vector2(100, 1384), Vector2(170, 1450), Vector2(252, 1484),
			Vector2(268, 1580), Vector2(258, 1614), Vector2(206, 1616), Vector2(130, 1564), Vector2(50, 1510), Vector2(16, 1478), Vector2(24, 1420)]),
		Patch.new(Rect2i(28, 96, 20, 32), _rect(1250, 1485, 1390, 1790), [Vector2(1296, 1506), Vector2(1350, 1500), Vector2(1370, 1546), Vector2(1378, 1650),
			Vector2(1376, 1750), Vector2(1290, 1764), Vector2(1278, 1650), Vector2(1262, 1620)]),
		Patch.new(Rect2i(48, 96, 32, 24), _rect(855, 1535, 1340, 1750), [Vector2(884, 1664), Vector2(950, 1658), Vector2(1024, 1570), Vector2(1180, 1556),
			Vector2(1280, 1530), Vector2(1320, 1560), Vector2(1250, 1624), Vector2(1080, 1680), Vector2(940, 1732)]),
		# Its fist, out of the skin of its chest.
		Patch.new(Rect2i(120, 64, 8, 24), _rect(740, 830, 800, 890))]


## The torch's wood, the iron band, its mouth, a tooth and the bone, what glows in its skull; what each variant has
## of its own goes over these.
func _orc_blocks() -> Dictionary[Rect2i, Color]:
	return {
		Rect2i(120, 0, 8, 28): Color8(112, 72, 36),
		Rect2i(88, 28, 8, 8): Color8(142, 144, 150),
		Rect2i(96, 28, 24, 8): Color8(20, 6, 6),
		Rect2i(96, 36, 8, 8): Color8(20, 6, 8),
		Rect2i(104, 36, 8, 8): Color8(250, 246, 232),
		Rect2i(112, 36, 8, 8): Color8(255, 196, 96)}


## Its eyes, the black round them, the raw end of its arm; the rivets of the band, the lines
## between its fingers and the hottest of its fires.
func _orc_strokes(eye: Color, line: Color, raw: Color) -> Array[Stroke]:
	return [
		Stroke.new([Vector2(92, 40), Vector2(92, 41)], 6.0, eye),
		Stroke.new([Vector2(124, 40), Vector2(124, 41)], 6.0, line),
		Stroke.new([Vector2(108, 45), Vector2(108, 47)], 3.0, raw),
		Stroke.new([Vector2(88, 28.5), Vector2(96, 28.5)], 1.0, Color8(206, 208, 214)),
		Stroke.new([Vector2(88, 35.5), Vector2(96, 35.5)], 1.6, Color8(52, 52, 58)),
		Stroke.new([Vector2(92, 32), Vector2(92, 32.4)], 3.0, Color8(44, 44, 50)),
		Stroke.new([Vector2(121.5, 0), Vector2(122.5, 28)], 1.2, Color8(58, 34, 16)),
		Stroke.new([Vector2(126.5, 0), Vector2(125.5, 28)], 1.2, Color8(70, 42, 20)),
		Stroke.new([Vector2(120, 71.5), Vector2(128, 71.5)], 2.2, line),
		Stroke.new([Vector2(120, 80.5), Vector2(128, 80.5)], 2.2, line)]


func _rect(left: float, top: float, right: float, bottom: float) -> PackedVector2Array:
	return [Vector2(left, top), Vector2(right, top), Vector2(right, bottom), Vector2(left, bottom)]


# --- Painting -------------------------------------------------------------------------

## Paints the pictures of one enemy, whose drawings are `units` wide and tall. `blocks`: plain
## colours, for what isn't in the drawing.
func paint(units: Vector2, patches: Array[Patch], variants: Array[Variant3D], blocks: Dictionary[Rect2i, Color] = {}) -> void:
	for variant: Variant3D in variants:
		var drawing: Image = Image.load_from_file(ProjectSettings.globalize_path("res://Art/%s.png" % variant.drawing))
		drawing.convert(Image.FORMAT_RGBA8)
		var picture: Image = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
		for patch: Patch in patches:
			_lay(picture, drawing, patch, Vector2(drawing.get_size()) / units, variant.head_drop if patch.head else 0.0, Color.BLACK if patch.head else variant.darkest)
		for place: Rect2i in blocks:
			picture.fill_rect(place, blocks[place])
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
				if not patch.outside.is_empty() and Geometry2D.is_point_in_polygon(spot, patch.outside):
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
		var painted: Color = darkest + color * (Color.WHITE - darkest)
		if not patch.cut.is_empty():
			var part: Vector2 = (Vector2(at) + Vector2(0.5, 0.5)) / Vector2(size)
			var spot: Vector2 = patch.corners[0].lerp(patch.corners[1], part.x).lerp(patch.corners[3].lerp(patch.corners[2], part.x), part.y)
			painted.a = 1.0 if Geometry2D.is_point_in_polygon(spot, patch.cut) else 0.0
			if patch.reach > 0.0:
				painted = _burning(painted, clampf((1.0 - spot.distance_to(patch.heart) / patch.reach) * 0.85 + _to_edge(spot, patch.cut) / patch.reach * 0.9 - 0.1, 0.0, 1.0))
		picture.set_pixelv(patch.place.position + at, painted)


## How far inside a shape this place is.
func _to_edge(spot: Vector2, shape: PackedVector2Array) -> float:
	var nearest: float = INF
	for i: int in shape.size():
		nearest = minf(nearest, spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, shape[i], shape[(i + 1) % shape.size()])))
	return nearest if Geometry2D.is_point_in_polygon(spot, shape) else 0.0


## A flame's colour where it is this hot, 0 to 1: the drawing's strokes, lighter and darker, on a fire's scale.
func _burning(drawn: Color, heat: float) -> Color:
	var stroke: float = (drawn.get_luminance() - 0.62) * 1.1
	var at: float = clampf(heat + stroke, 0.0, 1.0)
	var burnt: Color = Color8(206, 58, 14).lerp(Color8(248, 138, 38), minf(at * 2.2, 1.0)).lerp(Color8(255, 236, 150), clampf(at * 1.9 - 0.85, 0.0, 1.0))
	return Color(drawn.lerp(burnt, 0.85), drawn.a)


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
