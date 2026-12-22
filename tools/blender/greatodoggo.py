"""Forge Shuffler: the Greato Doggo, one model for its three variants.

    "/i/Blender/blender.exe" -b --factory-startup -P tools/blender/greatodoggo.py

writes assets/enemies/greatodoggo.glb: a mesh on 24 bones and the takes `idle`, `draw_back`,
`strike`, `hit` and `fall`. It is modelled over Art/GreatoDoggo.png, in units of 2268 by 1624
(figurelib.py), and textured by tools/paint_enemies.gd, which has the patches below too:
moving one means changing both.

It stands a little turned, its head nearer to you than its tail, and its feet are all on the
floor: in the drawing the hind ones are higher. Its head is HEAD times as big as drawn.
Its mouth is a real one: the upper teeth are the head's, the lower ones the jaw's, and it is
red inside. At rest it is shut behind `grin`, five plain teeth with a gap between them that is a
whole big pixel wide from where you stand; every pose with the mouth open puts that away (HIDDEN).

`strike` is a bite: the jaw is at its widest halfway to you and shut STRIKE_LANDS seconds in,
as Enemy.LUNGE_SECONDS says.
"""

import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import figurelib as figure  # noqa: E402
import stagelib as lib  # noqa: E402
from mathutils import Vector  # noqa: E402

OUT = os.path.join(lib.ROOT, "assets", "enemies", "greatodoggo.glb")
STRIKE_LANDS = 0.14

D = figure.Drawing((2268, 1624), 2.72, 2.72 * 256.0 / 241.0, 0.12)
FACE = D.patch((0, 0, 56, 64), [(140, 220), (710, 220), (140, 820)])
TAIL = D.patch((56, 0, 32, 64), [(1620, 0), (2268, 0), (1620, 945)])
EAR_L = D.patch((88, 0, 20, 32), [(0, 50), (250, 50), (0, 395)])
EAR_R = D.patch((108, 0, 20, 32), [(570, 35), (815, 35), (570, 385)])
BODY = D.patch((0, 64, 64, 64), [(330, 205), (1735, 205), (330, 1120)])
HIND = D.patch((64, 64, 32, 64), [(1450, 690), (1950, 690), (1450, 1560)])
FORE = D.patch((96, 64, 16, 64), [(655, 880), (930, 880), (655, 1624)])
TUFT = D.patch((112, 64, 16, 24), [(1885, 1160), (2050, 1160), (1885, 1430)])
# Painted, not from the drawing: a tooth, and the inside of the mouth (dark, then the tongue).
TOOTH = (88, 32, 16, 16)
MOUTH = (88, 48, 16, 16)

# The head is bigger than drawn, about where the neck takes hold of it.
HEAD = 1.14
NECK = (430, 520)
# And out in front of the chest, which would hide its cheek.
OUT_FRONT = 0.26


def head_at(x, y, z=0.0):
    return D.at(NECK[0] + (x - NECK[0]) * HEAD, NECK[1] + (y - NECK[1]) * HEAD, z * HEAD + OUT_FRONT)


def leans(x):
    """How far out its middle is at this place along it: the chest nearer than the rump."""
    return 0.10 - 0.38 * lib.smoothstep(350, 1800, x)


# A leg: the bones' name, where it turns, its rings from the top down (y, middle, half its
# width, half its depth), how far out it stands, how much lower than drawn its foot is, how
# lit it is, and the patch with the piece of the drawing it shows.
LEGS = {
    "fore_n": {"z": 0.36, "drop": 4, "shade": 1.0, "patch": FORE, "shift": (0, 0), "sides": 5, "turns": (930, 1240, 1480),
               "rings": [(820, 775, 82, 0.09), (960, 772, 100, 0.13), (1110, 748, 82, 0.11), (1240, 757, 54, 0.085),
                         (1345, 798, 54, 0.08), (1470, 830, 56, 0.085), (1545, 812, 100, 0.12), (1620, 800, 112, 0.13)]},
    "fore_f": {"z": -0.12, "drop": 22, "shade": 0.72, "patch": FORE, "shift": (215, 0), "sides": 4, "turns": (930, 1240, 1480),
               "rings": [(800, 570, 60, 0.09), (940, 545, 80, 0.11), (1090, 540, 72, 0.10), (1240, 556, 47, 0.08), (1470, 537, 48, 0.08),
                         (1540, 545, 96, 0.11), (1602, 550, 126, 0.12)]},
    "hind_n": {"z": 0.02, "drop": 70, "shade": 1.0, "patch": HIND, "shift": (0, 0), "sides": 5, "turns": (800, 1230, 1455),
               "rings": [(700, 1610, 100, 0.12), (840, 1596, 132, 0.17), (970, 1590, 108, 0.17), (1110, 1668, 98, 0.13),
                         (1240, 1806, 76, 0.09), (1340, 1846, 48, 0.075), (1450, 1868, 56, 0.08), (1510, 1842, 88, 0.11), (1553, 1838, 98, 0.12)]},
    "hind_f": {"z": -0.50, "drop": 62, "shade": 0.72, "patch": HIND, "shift": (330, 0), "sides": 4, "turns": (860, 1250, 1440),
               "rings": [(850, 1390, 95, 0.13), (1000, 1395, 100, 0.13), (1130, 1380, 78, 0.10), (1260, 1432, 48, 0.08),
                         (1430, 1420, 52, 0.08), (1495, 1385, 90, 0.10), (1561, 1370, 98, 0.12)]},
}


def middle_of(leg, y):
    """The middle of this leg at the drawing's height `y`."""
    rings = LEGS[leg]["rings"]
    for a, b in zip(rings, rings[1:]):
        if y <= b[0]:
            return a[1] + (b[1] - a[1]) * (y - a[0]) / (b[0] - a[0])
    return rings[-1][1]


def dropped(leg, y):
    return y + LEGS[leg]["drop"] * lib.smoothstep(950, 1450, y)


def leg_at(leg, y):
    return D.at(middle_of(leg, y), dropped(leg, y), LEGS[leg]["z"])


BONES = {
    "root": (None, D.at(1150, 1624)),
    "hips": ("root", D.at(1560, 720, leans(1560))),
    "chest": ("hips", D.at(1130, 740, leans(1130))),
    "neck": ("chest", D.at(690, 680, leans(690))),
    "head": ("neck", head_at(430, 540, 0.05)),
    "jaw": ("head", head_at(418, 645, 0.20)),
    "grin": ("head", head_at(418, 740, 0.45)),
    "ear_l": ("head", head_at(195, 320, 0.12)),
    "ear_r": ("head", head_at(645, 320, 0.12)),
    "tail_a": ("hips", D.at(1680, 690, leans(1680))),
    "tail_b": ("tail_a", D.at(1930, 520, leans(1680) - 0.05)),
    "tail_c": ("tail_b", D.at(2110, 310, leans(1680) - 0.05)),
}
FEET = {}
for name, leg in LEGS.items():
    FEET[name] = (name + "_a", name + "_b", name + "_c")
    carried_by = "chest" if name.startswith("fore") else "hips"
    for bone, y in zip(FEET[name], leg["turns"]):
        BONES[bone] = (carried_by, leg_at(name, y))
        carried_by = bone


# --- Its parts --------------------------------------------------------------------------

def thorn(body, at, patch, left, right, tip, z, fat=0.05, uv=None, back=False):
    """A tuft of fur, from two places of the drawing to its tip: a ridge in front, and
    nothing behind, where nobody sees it, unless it says `back`. `z`: how far out its root
    is, and its tip."""
    out, end = z
    a, b, t = at(left[0], left[1], out), at(right[0], right[1], out), at(tip[0], tip[1], end)
    m = ((left[0] + right[0]) / 2, (left[1] + right[1]) / 2)
    ridge = at(m[0], m[1], out + fat)
    show = uv or (lambda x, y: patch.uv(x, y))
    # Off the drawn line at its edges, which would be all there is of so small a thing.
    c = ((m[0] * 2 + tip[0]) / 3, (m[1] * 2 + tip[1]) / 3)

    def near(p):
        return show(p[0] + (c[0] - p[0]) * 0.18, p[1] + (c[1] - p[1]) * 0.18)
    side = (b - a)
    body.face([a, ridge, t], [near(left), near(m), near(tip)], Vector((0, 0, 1)) - side.normalized() * 0.5)
    body.face([ridge, b, t], [near(m), near(right), near(tip)], Vector((0, 0, 1)) + side.normalized() * 0.5)
    if back:
        body.face([a, b, t], [near(left), near(right), near(tip)], (0, 0, -1))


def trunk_bones(p):
    behind = lib.smoothstep(D.x(980), D.x(1420), p.x)
    return {"hips": behind, "chest": 1.0 - behind}


def trunk(body):
    """Its body, along it from the chest to the rump, and the neck up into the head."""
    rings = [(455, 560, 960, 0.20), (560, 455, 1050, 0.31), (720, 415, 1100, 0.35), (920, 385, 1112, 0.35), (1120, 372, 1055, 0.32),
             (1320, 375, 972, 0.29), (1500, 405, 985, 0.32), (1640, 490, 955, 0.27), (1722, 620, 860, 0.15)]
    sides = 8
    spots = []
    for x, top, low, deep in rings:
        ring = []
        for k in range(sides):
            a = math.tau * (k + 0.5) / sides
            ring.append((x, (top + low) / 2 - math.cos(a) * (low - top) / 2 * 1.05, leans(x) + math.sin(a) * deep))
        spots.append(ring)
    body.skin(trunk_bones)
    for i in range(len(spots) - 1):
        centre = D.at((rings[i][0] + rings[i + 1][0]) / 2, (rings[i][1] + rings[i][2] + rings[i + 1][1] + rings[i + 1][2]) / 4, leans((rings[i][0] + rings[i + 1][0]) / 2))
        for k in range(sides):
            n = (k + 1) % sides
            four = [spots[i][k], spots[i + 1][k], spots[i + 1][n], spots[i][n]]
            points = [D.at(*p) for p in four]
            body.tidy(points, [BODY.uv(p[0], p[1]) for p in four], sum(points, Vector()) / 4 - centre)
    for ring, tip, looks in ((spots[0], (370, 800, leans(370)), (-1, 0, 0.3)), (spots[-1], (1738, 740, leans(1738)), (1, 0, 0.3))):
        for k in range(sides):
            three = [ring[k], ring[(k + 1) % sides], tip]
            points = [D.at(*p) for p in three]
            body.face(points, [BODY.uv(p[0], p[1]) for p in three], sum(points, Vector()) / 3 - D.at(ring[0][0], (ring[0][1] + ring[4][1]) / 2, tip[2]))

    def neck_bones(p):
        at = lib.smoothstep(D.x(720), D.x(500), p.x)
        return {"chest": 1.0 - at, "head": at}
    # A tube from inside the chest to inside the head: it stretches when the head comes at you.
    body.skin(neck_bones, 0.85)
    ends = []
    for x, y, tall, deep, z in ((735, 690, 250, 0.26, leans(735)), (600, 590, 205, 0.22, 0.12), (490, 520, 190, 0.18, 0.22)):
        ends.append([(x, y - math.cos(math.tau * k / 6) * tall, z + math.sin(math.tau * k / 6) * deep) for k in range(6)])
    for i in range(2):
        for k in range(6):
            n = (k + 1) % 6
            four = [ends[i + 1][k], ends[i][k], ends[i][n], ends[i + 1][n]]
            points = [D.at(*p) for p in four]
            centre = sum((D.at(*p) for p in ends[i] + ends[i + 1]), Vector()) / 12
            body.tidy(points, [BODY.uv(p[0] + 180, p[1] + 60) for p in four], sum(points, Vector()) / 4 - centre)


def fur(body):
    """The spikes along its back, in two rows, and the ruff under its head."""
    body.skin(trunk_bones, 0.78)
    for left, right, y, tip in ((775, 935, 440, (878, 312)), (880, 1030, 430, (948, 255)), (1030, 1175, 420, (1132, 205)),
                                (1150, 1245, 420, (1188, 230)), (1205, 1330, 420, (1290, 230)), (1310, 1440, 430, (1405, 203))):
        left, right = left - 22, right + 22
        thorn(body, D.at, BODY, (left, y), (right, y), tip, (leans(left) - 0.06, leans(left) - 0.12))
    body.skin(trunk_bones, 1.06)
    for left, right, y, tip in ((690, 805, 510, (766, 338)), (800, 905, 470, (850, 372)), (850, 1045, 470, (962, 282)), (1030, 1150, 455, (1105, 368)),
                                (1115, 1275, 460, (1222, 262)), (1260, 1385, 455, (1345, 312)), (1360, 1500, 460, (1476, 225)), (1480, 1580, 490, (1552, 322))):
        left, right = left - 26, right + 26
        thorn(body, D.at, BODY, (left, y), (right, y), tip, (leans(left) + 0.17, leans(left) + 0.10), 0.07)
    body.skin("chest", 1.0)
    for a, b, tip in (((400, 780), (440, 900), (326, 912)), ((410, 860), (480, 960), (322, 976)), ((430, 920), (520, 1000), (385, 1016)),
                      ((460, 960), (560, 1010), (435, 1062))):
        thorn(body, D.at, BODY, a, b, tip, (0.20, 0.28))


def leg(body, name):
    """A leg, its paw and the tufts behind it."""
    spec = LEGS[name]
    first, second, third = FEET[name]
    knee, ankle = [dropped(name, y) for y in spec["turns"][1:]]

    def bones(p):
        y = (1.0 - p.y / D.tall) * D.units[1]
        low = lib.smoothstep(knee - 70, knee + 70, y)
        end = lib.smoothstep(ankle - 25, ankle + 30, y)
        return {first: 1.0 - low, second: low * (1.0 - end), third: low * end}
    body.skin(bones, spec["shade"])
    sides, patch, shift = spec["sides"], spec["patch"], spec["shift"]
    rows = []
    for i, (y, x, wide, deep) in enumerate(spec["rings"]):
        row = []
        # Its top goes in under the flank: whichever way the leg swings, no end of it shows.
        z = spec["z"] if i else spec["z"] * 0.35 + leans(x) * 0.65
        for k in range(sides):
            a = math.tau * (k + (0.0 if sides % 2 else 0.5)) / sides
            row.append((x + math.sin(a) * wide * 1.06, y, z + math.cos(a) * deep, x + math.sin(a) * wide * 0.86))
        rows.append(row)

    def placed(p):
        return D.at(p[0], min(dropped(name, p[1]), 1624), p[2])
    for i in range(len(rows) - 1):
        centre = sum((placed(p) for p in rows[i] + rows[i + 1]), Vector()) / (2 * sides)
        for k in range(sides):
            n = (k + 1) % sides
            four = [rows[i][k], rows[i][n], rows[i + 1][n], rows[i + 1][k]]
            points = [placed(p) for p in four]
            body.tidy(points, [patch.uv(p[3] + shift[0], p[1] + shift[1]) for p in four], sum(points, Vector()) / 4 - centre)
    tufts = {
        "fore_n": [((845, 1430), (885, 1500), (955, 1335)), ((860, 1470), (890, 1540), (985, 1424)), ((870, 1500), (890, 1570), (932, 1512))],
        "fore_f": [((580, 1420), (615, 1500), (712, 1330)), ((590, 1470), (620, 1560), (702, 1475))],
        "hind_n": [((1775, 1130), (1840, 1200), (1895, 1025)), ((1815, 1165), (1850, 1225), (1918, 1128)),
                   ((1880, 1320), (1915, 1410), (2062, 1155)), ((1890, 1370), (1925, 1450), (2045, 1248)), ((1900, 1400), (1930, 1465), (2008, 1352))],
        "hind_f": [((1440, 1180), (1470, 1260), (1537, 1130)), ((1460, 1330), (1480, 1420), (1560, 1285)), ((1450, 1390), (1470, 1470), (1562, 1375))],
    }
    body.skin(bones, spec["shade"] * 1.05)
    low, high = 1160, 1430
    for a, b, tip in tufts[name]:
        # Wider at its root than drawn: thinner than a big pixel, it would come and go.
        a, b = (a[0], a[1] - 18), (b[0], b[1] + 18)
        def shown(x, y, a=a, tip=tip):
            # The same tuft on all of them: its root, and out to its tip.
            s = max(0.0, min(1.0, (x - a[0]) / (tip[0] - a[0])))
            return TUFT.uv(1890 + 150 * s, low + (high - low) * max(0.0, min(1.0, (y - tip[1]) / max(b[1] - tip[1], 1))))
        thorn(body, lambda x, y, z: D.at(x, dropped(name, y), z), TUFT, a, b, tip, (spec["z"] - 0.02, spec["z"] - 0.06), 0.06, uv=shown)


def tail(body):
    """A flame: a fat root, and tongues that leave it on either side."""
    z = leans(1680) - 0.05
    spine = [(1655, 690, 200, 0.12), (1800, 640, 215, 0.17), (1955, 485, 160, 0.15), (2090, 335, 102, 0.11), (2160, 180, 66, 0.07), (2256, -4, 6, 0.01)]
    joints = [D.x(1680), D.x(1930), D.x(2110)]

    def bones(p):
        b = lib.smoothstep(joints[1] - 0.14, joints[1] + 0.10, p.x)
        c = lib.smoothstep(joints[2] - 0.10, joints[2] + 0.08, p.x)
        return {"tail_a": 1.0 - b, "tail_b": b * (1.0 - c), "tail_c": b * c}
    body.skin(bones, 1.06)
    rings, sides = [], 6
    for i, (x, y, wide, deep) in enumerate(spine):
        a, b = spine[max(i - 1, 0)], spine[min(i + 1, len(spine) - 1)]
        along = Vector((b[0] - a[0], b[1] - a[1])).normalized()
        across = Vector((-along.y, along.x))
        rings.append([(x + across.x * math.cos(math.tau * k / sides) * wide, y + across.y * math.cos(math.tau * k / sides) * wide,
                       z + math.sin(math.tau * k / sides) * deep) for k in range(sides)])
    for i in range(len(rings) - 1):
        centre = sum((D.at(*p) for p in rings[i] + rings[i + 1]), Vector()) / (2 * sides)
        for k in range(sides):
            n = (k + 1) % sides
            four = [rings[i][k], rings[i][n], rings[i + 1][n], rings[i + 1][k]]
            points = [D.at(*p) for p in four]
            middle = spine[i]

            def shown(p):
                return TAIL.uv(p[0] + (middle[0] - p[0]) * 0.08, p[1] + (middle[1] - p[1]) * 0.08)
            body.tidy(points, [shown(p) for p in four], sum(points, Vector()) / 4 - centre)
    for a, b, tip in (((1735, 520), (1905, 420), (1856, 212)), ((1930, 400), (2090, 280), (2042, 176)), ((2150, 330), (2170, 480), (2286, 170)),
                      ((2070, 440), (1990, 680), (2262, 562)), ((1930, 640), (1790, 850), (1972, 836)), ((1800, 800), (1680, 780), (1850, 968))):
        thorn(body, D.at, TAIL, a, b, tip, (z, z - 0.03), 0.09)


# The mouth: the upper lip, and the lower one under it, from corner to corner, and the outside
# of the jaw. In the drawing's places, before HEAD.
UPPER = [(264, 628, 0.19), (304, 672, 0.33), (356, 697, 0.45), (418, 703, 0.50), (484, 696, 0.45), (533, 668, 0.33), (573, 618, 0.19)]
LOWER = [(264, 628, 0.19), (300, 720, 0.31), (346, 772, 0.42), (418, 792, 0.46), (490, 781, 0.42), (537, 717, 0.31), (573, 618, 0.19)]
CHIN = [(222, 588, 0.07), (254, 712, 0.20), (314, 802, 0.36), (418, 838, 0.43), (512, 815, 0.36), (579, 709, 0.20), (628, 582, 0.07)]
UNDER = [(270, 610, -0.10), (290, 680, -0.10), (340, 730, -0.08), (418, 750, -0.06), (495, 735, -0.08), (550, 680, -0.10), (590, 610, -0.10)]
# The mask: its crown, brow, under the eyes and the bridge of the nose; the upper lip is its last row.
MASK = [
    [(188, 300, 0.12), (262, 260, 0.17), (345, 238, 0.20), (425, 232, 0.21), (505, 236, 0.20), (590, 256, 0.17), (668, 296, 0.12)],
    [(146, 385, 0.09), (215, 392, 0.22), (330, 440, 0.30), (425, 450, 0.35), (520, 440, 0.30), (640, 392, 0.22), (705, 378, 0.09)],
    [(155, 495, 0.08), (250, 525, 0.21), (352, 515, 0.31), (425, 525, 0.40), (492, 515, 0.31), (595, 520, 0.21), (694, 485, 0.08)],
    [(222, 588, 0.07), (290, 612, 0.24), (358, 628, 0.41), (420, 640, 0.50), (486, 626, 0.41), (555, 602, 0.24), (628, 582, 0.07)],
    UPPER]
THROAT = (418, 660, -0.02)
EYES = [([(150, 372), (205, 378), (252, 424), (302, 458), (350, 490)], [(164, 432), (188, 480), (228, 510), (282, 521), (350, 490)]),
        ([(672, 368), (624, 376), (568, 424), (518, 458), (466, 492)], [(660, 424), (637, 476), (602, 508), (540, 520), (466, 492)])]


def between(line, t):
    """The place at this share of a line of places."""
    at = max(0.0, min(0.99999, t)) * (len(line) - 1)
    i = int(at)
    return tuple(a + (b - a) * (at - i) for a, b in zip(line[i], line[i + 1]))


def on_mask(x, y):
    """How far out the mask is there."""
    for rows in zip(MASK, MASK[1:]):
        for i in range(6):
            a, b, c, d = rows[0][i], rows[0][i + 1], rows[1][i + 1], rows[1][i]
            for p, q, r in ((a, b, c), (a, c, d), (a, b, d), (b, c, d)):
                whole = (q[0] - p[0]) * (r[1] - p[1]) - (r[0] - p[0]) * (q[1] - p[1])
                if abs(whole) < 1e-6:
                    continue
                v = ((x - p[0]) * (r[1] - p[1]) - (r[0] - p[0]) * (y - p[1])) / whole
                w = ((q[0] - p[0]) * (y - p[1]) - (x - p[0]) * (q[1] - p[1])) / whole
                if v >= -0.01 and w >= -0.01 and v + w <= 1.01:
                    return p[2] + (q[2] - p[2]) * v + (r[2] - p[2]) * w
    return min(p[2] for p in MASK[1])


def head(body):
    def quad(four, looks, uvs):
        body.tidy([head_at(*p) for p in four], uvs, looks)

    def faced(points):
        return [FACE.uv(p[0], p[1]) for p in points]
    body.skin("head", 1.0, 0.4)
    for a, b in zip(MASK, MASK[1:]):
        for i in range(6):
            four = [a[i], a[i + 1], b[i + 1], b[i]]
            quad(four, (0, 0, 1), faced(four))
    # The skull behind it: plain fur.
    rim = MASK[0] + [MASK[1][6], MASK[2][6], MASK[3][6], MASK[3][0], MASK[2][0], MASK[1][0]]
    back = [(425 + (p[0] - 425) * 0.72, 430 + (p[1] - 430) * 0.80, -0.22) for p in rim]
    centre = head_at(425, 430, -0.05)
    body.skin("head", 1.0)
    for i in range(len(rim)):
        k = (i + 1) % len(rim)
        four = [rim[i], rim[k], back[k], back[i]]
        across = 780 + 45 * (i % 6)
        uvs = [BODY.uv(across, 480), BODY.uv(across + 45, 480), BODY.uv(across + 45, 620), BODY.uv(across, 620)]
        quad(four, sum((head_at(*p) for p in four), Vector()) / 4 - centre, uvs)

    # The eyes, over the mask and as bright as their paint, wherever the light is.
    body.skin("head", 4.0, 0.0)
    for top, low in EYES:
        rows = [[(x, y, on_mask(x, y) + 0.022) for x, y in line] for line in (top, low)]
        for i in range(4):
            four = [rows[0][i], rows[0][i + 1], rows[1][i + 1], rows[1][i]]
            quad(four, (0, 0, 1), faced(four))
    # Their flames, up from the corners and off the face.
    for left, right, tip in (((150, 385), (186, 392), (146, 262)), ((184, 390), (216, 402), (190, 318)),
                             ((640, 390), (672, 380), (678, 258)), ((612, 400), (642, 388), (634, 316))):
        x = 262 if left[0] < 400 else 560
        thorn(body, head_at, FACE, left, right, tip, (on_mask(*left) + 0.03, on_mask(*left) + 0.09), 0.02, uv=lambda u, v, x=x: FACE.uv(x, 488))

    for ear, patch, hub, tongues in (
            ("ear_l", EAR_L, [(247, 270), (175, 205), (88, 190), (95, 300), (152, 392)],
             [((215, 235), (82, 290), (-2, 52)), ((247, 268), (150, 240), (186, 130)), ((172, 225), (85, 190), (105, 98)),
              ((100, 195), (105, 300), (16, 184)), ((150, 295), (148, 392), (64, 290))]),
            ("ear_r", EAR_R, [(578, 270), (650, 165), (745, 175), (738, 290), (702, 385)],
             [((620, 215), (748, 275), (812, 34)), ((580, 266), (690, 185), (727, 112)), ((728, 180), (738, 285), (806, 186)),
              ((692, 285), (702, 382), (803, 306))])):
        body.skin(ear, 1.1)
        for i in range(1, 4):
            three = [hub[0], hub[i], hub[i + 1]]
            for z, looks in ((0.13, 1), (0.06, -1)):
                body.face([head_at(x, y, z) for x, y in three], [patch.uv(x, y) for x, y in three], (0, 0, looks))
        for left, right, tip in tongues:
            thorn(body, head_at, patch, left, right, tip, (0.11, 0.05), 0.06, back=True)


def mouth(body):
    """The jaw, the teeth and what is behind them."""
    hinge, low = head_at(418, 640).y, head_at(418, 705).y

    def jaw_bones(p):
        jaw = lib.smoothstep(hinge, low, p.y)
        return {"jaw": jaw, "head": 1.0 - jaw}
    mx, my, mw, mh = MOUTH
    dark, red, tongue = (mx + 8, my + 2), (mx + 8, my + 6), (mx + 8, my + 12)
    body.skin(jaw_bones, 1.0, 0.4)
    for i in range(6):
        four = [LOWER[i], LOWER[i + 1], CHIN[i + 1], CHIN[i]]
        body.tidy([head_at(*p) for p in four], [FACE.uv(p[0], min(p[1], 802)) for p in four], (0, 0, 1))
        four = [CHIN[i], CHIN[i + 1], UNDER[i + 1], UNDER[i]]
        points = [head_at(*p) for p in four]
        body.tidy(points, [BODY.uv(800 + 40 * i, 900), BODY.uv(840 + 40 * i, 900), BODY.uv(840 + 40 * i, 1000), BODY.uv(800 + 40 * i, 1000)],
                  sum(points, Vector()) / 4 - head_at(418, 640, 0.1))

    # Inside: a red bag from lip to lip, dark at its bottom, and the tongue on the lower half.
    throat = head_at(*THROAT)

    def bag_bones(p):
        return {"head": 1.0} if (p - throat).length < 0.01 else jaw_bones(p)
    for lips, looks in ((UPPER, (0, -0.4, 1)), (LOWER, (0, 0.4, 1))):
        body.skin("head" if lips is UPPER else bag_bones, 1.0, 0.4)
        for i in range(6):
            body.face([head_at(*lips[i]), head_at(*lips[i + 1]), throat], [red, red, dark], looks)
    body.skin(bag_bones, 1.3, 0.4)
    ways = [[(385, 700, 0.06), (418, 690, 0.08), (451, 700, 0.06)], [(370, 738, 0.26), (418, 722, 0.28), (466, 738, 0.26)], [(396, 752, 0.38), (418, 746, 0.40), (440, 752, 0.38)]]
    for a, b in zip(ways, ways[1:]):
        for i in range(2):
            four = [a[i], a[i + 1], b[i + 1], b[i]]
            body.tidy([head_at(*p) for p in four], [tongue] * 4, (0, 1, 0.5))

    tx, ty, tw, th = TOOTH

    def teeth(lips, to, count, reach, inside):
        for i in range(count):
            share_a, share_b = 0.01 + 0.98 * i / count, 0.01 + 0.98 * (i + 1) / count
            middle = (share_a + share_b) / 2
            long, wide = reach(i)
            half = (share_b - share_a) / 2 * wide
            a, b, m = between(lips, middle - half), between(lips, middle + half), between(lips, middle)
            end = between(to, middle)
            tip = tuple(p + (q - p) * long for p, q in zip(m, end))
            a, b = [head_at(p[0], p[1], p[2] - inside) for p in (a, b)]
            ridge, tip = head_at(m[0], m[1], m[2] - inside + 0.025), head_at(tip[0], tip[1], tip[2] - inside + 0.008)
            left, right, top, end = (tx + 1, ty + 1), (tx + tw - 1, ty + 1), (tx + tw / 2, ty + 1), (tx + tw / 2, ty + th - 1)
            body.face([a, ridge, tip], [left, top, end], (-0.4, 0, 1))
            body.face([ridge, b, tip], [top, right, end], (0.4, 0, 1))
            body.face([a, b, tip], [left, right, end], (0, 0, -1))
    # Five over, the second from either end its fangs, and six under, between them.
    body.skin("head", 2.0, 0.6)
    teeth(UPPER, LOWER, 5, lambda i: (1.0, 1.35) if i in (1, 3) else (0.80, 1.5), 0.012)
    body.skin(jaw_bones, 1.7, 0.6)
    teeth(LOWER, UPPER, 6, lambda i: (0.80, 1.5), 0.03)

    # The grin as it is seen at rest: five teeth side by side, with a gap a big pixel wide between
    # them, in front of the real ones. It ducks into the skull when the mouth opens (HIDDEN).
    hinge_at, shut = Vector(BONES["jaw"][1]), figure.turned({"pitch": SHUT})

    def across(line, x):
        for a, b in zip(line, line[1:]):
            if x <= b[0]:
                break
        return tuple(p + (q - p) * (x - a[0]) / (b[0] - a[0]) for p, q in zip(a, b))
    first, last, gap = 278, 560, 14
    wide = (last - first - 4 * gap) / 5
    cuts = [UPPER[0][0], first]
    for i in range(5):
        cuts += [cuts[-1] + wide, cuts[-1] + wide + gap] if i < 4 else [last, UPPER[-1][0]]
    body.skin("grin", 2.0, 0.6)
    out = Vector((0, 0, 0.035))
    for i, (a, b) in enumerate(zip(cuts, cuts[1:])):
        top = [head_at(*across(UPPER, x)) + out for x in (a, b)]
        low = [hinge_at + shut @ (head_at(*across(LOWER, x)) - hinge_at) + out for x in (b, a)]
        body.tidy(top + low, [(tx + tw / 2, ty + 3) if i % 2 else dark] * 4, (0, 0, 1))


# --- What it does -----------------------------------------------------------------------

def idle():
    """It breathes, its tail burns, an ear flicks, and its grin stays on you."""
    seconds, steps, keys = 3.2, 96, {}
    for i in range(steps + 1):
        t = math.tau * i / steps

        def wave(late=0.0, times=1):
            return math.sin(t * times - late)
        flick = max(0.0, wave(0.6, 1)) ** 12
        keys[seconds * i / steps] = ({
            "hips": {"move": (0.010 * wave(0.4), -0.012 + 0.012 * wave(0, 2), 0), "yaw": 1.5 * wave(0.5)},
            "chest": {"roll": 1.6 * wave(0.4, 2), "yaw": 2.5 * wave(0.9), "move": (0, 0.012 * wave(0.3, 2), 0)},
            "neck": {"roll": 2.5 * wave(0.9, 2), "yaw": 4.0 * wave(1.3)},
            "head": {"roll": 5.0 * wave(1.6), "yaw": REST["head"]["yaw"] + 3.0 * wave(2.2), "pitch": 2.0 + 3.0 * wave(1.4, 2)},
            "jaw": {"pitch": SHUT + 1.0 + 1.0 * wave(2.0, 2)},
            "ear_l": {"roll": 4.0 * wave(0.5, 3) + 16.0 * flick, "pitch": -14.0 * flick},
            "ear_r": {"roll": 4.0 * wave(1.7, 3), "pitch": 3.0 * wave(0.2, 2)},
            "tail_a": {"roll": 4.0 * wave(0.2, 2), "yaw": 7.0 * wave(0.0)},
            "tail_b": {"roll": 7.0 * wave(1.4, 2) + 2.0 * wave(0.3, 5), "yaw": 9.0 * wave(0.9)},
            "tail_c": {"roll": 12.0 * wave(2.6, 2) + 5.0 * wave(1.4, 5), "yaw": 10.0 * wave(1.8)}}, "line")
    return keys


# At rest its face is turned to where you stand, not straight ahead, and its mouth is shut tight.
SHUT = -8.0
REST = {"head": {"yaw": 14}, "jaw": {"pitch": SHUT}}
# The grin of its rest, out of the way of the open mouth.
HIDDEN = {"move": (0, 0.32, -0.40)}


# Down on its hind legs, its head low between its paws, the mouth opening.
CROUCHED = {
    "grin": HIDDEN,
    "hips": {"move": (0.16, -0.40, -0.10), "roll": 2, "yaw": 16}, "chest": {"roll": 9, "yaw": 10, "move": (0.05, 0, 0)}, "neck": {"roll": 14, "yaw": 4},
    "head": {"pitch": 14, "roll": 5, "yaw": 3}, "jaw": {"pitch": 38}, "ear_l": {"roll": 28, "pitch": -20}, "ear_r": {"roll": -28, "pitch": -20},
    "tail_a": {"roll": 22, "yaw": -10}, "tail_b": {"roll": 14, "yaw": -8}, "tail_c": {"roll": 16},
    "fore_n": {"foot": (-0.10, 0, 0.12)}, "fore_f": {"foot": (-0.06, 0, 0.02)}}
# In the air: the mouth as wide as it goes, the upper half of it thrown back.
GAPING = {
    "grin": HIDDEN,
    "hips": {"move": (-0.08, -0.10, 0.30), "roll": -14, "yaw": 34}, "chest": {"roll": -8, "yaw": 16}, "neck": {"roll": -6, "yaw": 8, "move": (-0.02, 0.04, 0.06)},
    "head": {"pitch": -24, "roll": -4, "yaw": 0}, "jaw": {"pitch": 66, "move": (0, -0.03, 0)}, "ear_l": {"roll": 34, "pitch": -40}, "ear_r": {"roll": -34, "pitch": -40},
    "tail_a": {"roll": -14, "yaw": -16}, "tail_b": {"roll": -10, "yaw": -12}, "tail_c": {"roll": -14},
    "fore_n": {"foot": (0.12, 0.34, 0.26), "held": 0.9, "pitch": -30}, "fore_f": {"foot": (-0.26, 0.26, 0.02), "held": 0.9, "pitch": -30}}
# Shut on you.
BITTEN = {
    "grin": HIDDEN,
    "hips": {"move": (-0.14, -0.06, 0.38), "roll": -11, "yaw": 40}, "chest": {"roll": -3, "yaw": 20}, "neck": {"roll": -2, "yaw": 10, "move": (-0.03, 0.04, 0.12)},
    "head": {"pitch": 3, "roll": 4, "yaw": 0}, "jaw": {"pitch": -2}, "ear_l": {"roll": 14, "pitch": -30}, "ear_r": {"roll": -14, "pitch": -30},
    "tail_a": {"roll": -8, "yaw": -20}, "tail_b": {"roll": -14, "yaw": -16}, "tail_c": {"roll": -20, "yaw": -8},
    "fore_n": {"foot": (0.10, 0.22, 0.24), "held": 0.8, "pitch": -14}, "fore_f": {"foot": (-0.24, 0.14, 0.00), "held": 0.8, "pitch": -14}}
# It worries what it has, and goes on by.
SHAKEN = dict(BITTEN, head={"pitch": 8, "roll": -20, "yaw": -14}, hips={"move": (-0.10, -0.12, 0.36), "roll": -4, "yaw": 16}, chest={"roll": 2, "yaw": 6},
              neck={"roll": 6, "yaw": 0, "move": (0.02, 0, 0.10)}, jaw={"pitch": 12})
STRUCK = {
    "grin": HIDDEN,
    "hips": {"move": (0.10, -0.08, -0.12), "roll": -4, "yaw": -8}, "chest": {"roll": -7, "yaw": -9, "pitch": -5}, "neck": {"roll": -10, "yaw": -4, "move": (-0.10, 0.02, 0.14)},
    "head": {"pitch": -14, "roll": -24, "yaw": 36}, "jaw": {"pitch": 30}, "ear_l": {"roll": 26, "pitch": -34}, "ear_r": {"roll": -20, "pitch": -34},
    "tail_a": {"roll": -16, "yaw": 14}, "tail_b": {"roll": -18, "yaw": 10}, "tail_c": {"roll": -24}}
SWAYED = {
    "hips": {"move": (0.03, -0.06, -0.03), "yaw": 2}, "chest": {"roll": 3, "yaw": 2}, "neck": {"roll": 5}, "head": {"pitch": 12, "roll": 8, "yaw": 4}, "jaw": {"pitch": -2},
    "ear_l": {"roll": -6}, "ear_r": {"roll": 6}, "tail_a": {"roll": 5, "yaw": -4}, "tail_b": {"roll": 8}, "tail_c": {"roll": 12}}
# Its legs go from under it, front first.
BUCKLED = {
    "grin": HIDDEN,
    "hips": {"move": (0.02, -0.36, 0), "roll": 6}, "chest": {"roll": 12, "pitch": 4}, "neck": {"roll": 12}, "head": {"pitch": 14, "roll": 16, "yaw": 14}, "jaw": {"pitch": 18},
    "ear_l": {"roll": 18, "pitch": -10}, "ear_r": {"roll": -24, "pitch": -10}, "tail_a": {"roll": -10}, "tail_b": {"roll": -14}, "tail_c": {"roll": -10},
    "fore_n": {"foot": (-0.20, 0, 0.10)}, "fore_f": {"foot": (-0.24, 0, 0)}, "hind_n": {"foot": (0.12, 0, 0.08)}, "hind_f": {"foot": (0.10, 0, 0)}}
LYING = {
    "grin": HIDDEN,
    "hips": {"move": (0.02, -0.95, 0.02), "roll": 1, "pitch": 12}, "chest": {"roll": 6, "pitch": 8}, "neck": {"roll": 10, "move": (-0.04, 0.02, 0.10)},
    "head": {"pitch": -6, "roll": 20, "yaw": 10}, "jaw": {"pitch": 14}, "ear_l": {"roll": 34, "pitch": 10}, "ear_r": {"roll": -34, "pitch": 6},
    "tail_a": {"roll": -46}, "tail_b": {"roll": -26}, "tail_c": {"roll": -12},
    "fore_n": {"foot": (-0.50, 0.03, 0.34), "pitch": 30}, "fore_f": {"foot": (-0.62, 0.03, 0.10)}, "hind_n": {"foot": (0.36, 0.03, 0.44), "pitch": 30}, "hind_f": {"foot": (0.30, 0.03, 0.06)}}
SPENT = dict(LYING, hips={"move": (0.02, -0.99, 0.02), "roll": 1, "pitch": 14}, head={"pitch": -4, "roll": 26, "yaw": 12}, jaw={"pitch": 18},
             tail_a={"roll": -52}, tail_b={"roll": -30}, tail_c={"roll": -16})


def main():
    lib.reset_scene()
    body = figure.Body("GreatoDoggo")
    trunk(body)
    fur(body)
    for name in LEGS:
        leg(body, name)
    tail(body)
    head(body)
    mouth(body)
    mesh = body.make(figure.light)
    rig = figure.Rig("Rig", BONES, mesh)
    stance = figure.Stance(BONES, FEET, ("head",))
    for name, keys in {
            "idle": idle(),
            "draw_back": {0.0: REST, 0.24: (CROUCHED, "out"), 0.32: CROUCHED},
            "strike": {0.0: CROUCHED, 0.0667: (GAPING, "out"), 0.10: (GAPING, "line"), 0.1333: (BITTEN, "line"), STRIKE_LANDS: BITTEN, 0.21: BITTEN,
                       0.30: (SHAKEN, "line"), 16 / 30: REST},
            "hit": {0.0: STRUCK, 0.05: STRUCK, 0.22: (SWAYED, "out"), 0.4: REST},
            # Down by the middle of Enemy.FALL_SECONDS: the dots that take it come late.
            "fall": {0.0: STRUCK, 0.05: STRUCK, 0.20: (BUCKLED, "both"), 0.40: (LYING, "in"), 0.9: (SPENT, "out")}}.items():
        rig.take(name, stance.play(keys), "LINEAR")
    rig.export(OUT)


main()
