"""Forge Shuffler: the Orc, one model for its three variants.

    "/i/Blender/blender.exe" -b --factory-startup -P tools/blender/orc.py

writes assets/enemies/orc.glb: a mesh on 23 bones and the takes `idle`, `draw_back`, `strike`,
`hit` and `fall`. It is modelled over Art/orc.png, in units of 1390 by 1787 (figurelib.py), and
textured by tools/paint_enemies.gd, which has the patches below too: moving one means changing
both.

It rests in the drawing's own pose, in the middle of a stride, and runs on the spot from there.
Its head is HEAD times as big as drawn, with eyes and teeth bigger still, and the torch is held
a little further out, or the two fires would be one. A limb is a row of rings, each said by the
two places of the drawing's outline it goes between: so the drawing falls on it by itself.

The fires are flat faces that cross, cut out by the texture, and as bright as their paint
wherever the light is. They have bones of their own that keep upright whatever carries them, and
a size: they go out by shrinking to nothing.

`strike` is the torch coming down across the picture: from behind the shoulder, over its head
halfway there, and at its furthest STRIKE_LANDS seconds in, as Enemy.LUNGE_SECONDS says.
"""

import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import figurelib as figure  # noqa: E402
import stagelib as lib  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

OUT = os.path.join(lib.ROOT, "assets", "enemies", "orc.glb")
STRIKE_LANDS = 0.14

# The battle shows it a third taller than drawn.
D = figure.Drawing((1390, 1787), 2.72, 2.72 * 152.0 / 256.0, 0.05)
FACE = D.patch((0, 0, 48, 48), [(555, 370), (895, 370), (555, 700)])
FIRE = D.patch((48, 0, 40, 36), [(605, 85), (1095, 85), (605, 500)])
GLOW = D.patch((88, 0, 32, 28), [(490, -5), (795, -5), (490, 250)])

CHEST = D.patch((0, 48, 40, 48), [(515, 680), (915, 680), (515, 1180)])
SHORTS = D.patch((40, 48, 48, 48), [(340, 1040), (1030, 1040), (340, 1655)])
FOREARM = D.patch((88, 48, 16, 32), [(355, 340), (475, 340), (355, 620)])
UPPER = D.patch((104, 48, 24, 16), [(365, 550), (605, 550), (365, 770)])
STUMP = D.patch((104, 64, 16, 24), [(850, 740), (1030, 740), (850, 1000)])
SHIN = D.patch((88, 80, 16, 32), [(165, 1045), (395, 1045), (165, 1490)])
FOOT = D.patch((0, 96, 28, 32), [(0, 1350), (290, 1350), (0, 1635)])
HEEL = D.patch((28, 96, 20, 32), [(1250, 1485), (1390, 1485), (1250, 1790)])
CALF = D.patch((48, 96, 32, 24), [(855, 1535), (1340, 1535), (855, 1750)])
# Painted, not from the drawing.
WOOD = (120, 0, 8, 28)
BAND = (88, 28, 8, 8)
FIST = (120, 64, 8, 24)
EYE, DARK, TOOTH, EMBER, LINE, FLESH = (92, 40), (100, 40), (108, 40), (116, 40), (124, 40), (108, 46)
SKIN = (24, 66)

HEAD = 1.36
# Where its chin is, how it leans (the drawing's: to your right) and how far it looks to your left.
CHIN = (668, 676)
LEAN, LOOK = -21.0, -22.0
# The torch and its arm, further out than drawn: in the drawing its fire all but touches the other.
OUTWARD = 150.0


def out_at(x, y, z=0.0, share=1.0):
    return D.at(x - OUTWARD * share, y, z)


POSED = Matrix.Rotation(math.radians(LEAN), 3, "Z") @ Matrix.Rotation(math.radians(LOOK), 3, "Y")


def head_at(x, y, z=0.0):
    """A place of its head: metres from its chin, to its left (your right), up and out of its face."""
    return D.at(CHIN[0], CHIN[1], 0.10) + POSED @ Vector((x, y, z)) * HEAD


def face_uv(x, y, z):
    """The piece of the drawing that is there."""
    p = POSED @ Vector((x, y, z))
    return FACE.uv(660 + p.x / D.wide * D.units[0], 668 - p.y / D.tall * D.units[1])


BROW = head_at(0, 0.36)
ELBOW, WRIST = (410, 592), (434, 338)
TORCH = ((428, 372), (580, 150))

BONES = {
    "root": (None, D.at(740, 1787)),
    "hips": ("root", D.at(745, 1180)),
    "chest": ("hips", D.at(715, 1050)),
    "head": ("chest", D.at(700, 700, 0.02)),
    "jaw": ("head", head_at(0, 0.10, 0.02)),
    "fire_a": ("head", BROW),
    "fire_b": ("fire_a", BROW + Vector((0.07, 0.20, 0))),
    "fire_c": ("fire_b", BROW + Vector((0.16, 0.38, 0))),
    "arm_a": ("chest", D.at(595, 712, 0.0)),
    "arm_b": ("arm_a", out_at(*ELBOW, 0.05)),
    "hand": ("arm_b", out_at(*WRIST, 0.09)),
    "glow_a": ("hand", out_at(*TORCH[1], 0.13)),
    "glow_b": ("glow_a", out_at(630, 95, 0.13)),
    "stump": ("chest", D.at(850, 785, 0.0)),
    "thigh_r": ("hips", D.at(665, 1195, -0.08)),
    "shin_r": ("thigh_r", D.at(285, 1120, 0.18)),
    "foot_r": ("shin_r", D.at(222, 1490, 0.20)),
    "thigh_l": ("hips", D.at(835, 1220, 0.08)),
    "shin_l": ("thigh_l", D.at(955, 1660, 0.10)),
    "foot_l": ("shin_l", D.at(1295, 1575, -0.14)),
}
LEGS = {"leg_r": ("thigh_r", "shin_r", "foot_r"), "leg_l": ("thigh_l", "shin_l", "foot_l")}
STEADY = ("head", "fire_b", "fire_c", "glow_a", "glow_b")


# --- Its parts --------------------------------------------------------------------------

def inverse(p):
    """The place of the drawing under a point."""
    return (p.x / D.wide + 0.5) * D.units[0], (1.0 - p.y / D.tall) * D.units[1]


def tube(body, rings, patch, sides, shade=1.0, close=None, fat=1.06, turn=0.0, uv=None, lamps=1.0, even=0.0):
    """A limb. A ring: the two places of the outline it goes between, how far out its middle is
    and how deep it is to either side of that, the bones that carry it, how far it is moved
    out with the torch (0 to 1). `close`: what its end is shut with, a place on the texture.
    `even`: how much of the light is the same all round it, for a limb that turns over: its light is painted on.
    """
    spots, shown, weights = [], [], {}
    for ring in rings:
        (a, b, z, deep, bones), moved = ring[:5], (ring[5] if len(ring) > 5 else 0.0)
        # A cut end that shows itself: its front edge is this much further up the limb.
        slant = ring[6] if len(ring) > 6 else 0.0
        a, b = D.at(*a, z), D.at(*b, z)
        middle, half = (a + b) / 2, (b - a) / 2
        up = Vector((-half.y, half.x, 0)).normalized()
        up = -up if up.y < 0.0 else up
        off = Vector((-OUTWARD * moved / D.units[0] * D.wide, 0, 0))
        row, seen = [], []
        for k in range(sides):
            t = math.tau * (k + turn) / sides
            row.append(middle + half * math.sin(t) * fat + Vector((0, 0, math.cos(t) * deep)) + up * (max(math.cos(t), 0.0) * slant) + off)
            seen.append(inverse(middle + half * math.sin(t) * 0.84))
            weights[tuple(round(c, 4) for c in row[-1])] = bones
        spots.append(row)
        shown.append(seen)
    body.skin(lambda p: weights.get(tuple(round(c, 4) for c in p), rings[-1][4]), shade, lamps)
    for i in range(len(spots) - 1):
        centre = sum(spots[i] + spots[i + 1], Vector()) / (2 * sides)
        for k in range(sides):
            n = (k + 1) % sides
            four = [spots[i][k], spots[i][n], spots[i + 1][n], spots[i + 1][k]]
            seen = [shown[i][k], shown[i][n], shown[i + 1][n], shown[i + 1][k]]
            uvs = [patch.uv(*s) for s in seen] if uv is None else [uv(k, i), uv(k + 1, i), uv(k + 1, i + 1), uv(k, i + 1)]
            looks = sum(four, Vector()) / 4 - centre
            body.shade = evened(four, looks, shade, even)
            body.tidy(four, uvs, looks)
    if close is not None:
        end, before = spots[-1], spots[-2]
        body.face(end, [close] * sides, sum(end, Vector()) / sides - sum(before, Vector()) / sides)


def evened(four, looks, shade, even):
    n = (four[2] - four[0]).cross(four[3] - four[1]).normalized()
    n = -n if n.dot(looks) < 0.0 else n
    still = figure.light(sum(four, Vector()) / 4, n)[0][1]
    return shade * (1.0 - even + even * 0.84 / max(still, 0.1))


def trunk(body):
    turns = [0, 42, 85, 130, 180, 230, 275, 318]
    rings = [(690, 640, 745, 0.07, 0.09, "chest"), (738, 556, 868, 0.11, 0.13, "chest"), (830, 528, 862, 0.17, 0.15, "chest"),
             (930, 555, 856, 0.15, 0.13, "chest"), (1040, 574, 836, 0.10, 0.11, "both"), (1185, 590, 880, 0.11, 0.12, "hips")]
    weights = {"chest": {"chest": 1.0}, "both": {"chest": 0.5, "hips": 0.5}, "hips": {"hips": 1.0}}
    heights = [(D.y(r[0]), weights[r[5]]) for r in rings]
    body.skin(lambda p: min(heights, key=lambda h: abs(h[0] - p.y))[1])
    spots = [body.ring(D, turns, y, left, right, front + 0.05, back) for y, left, right, front, back, _b in rings]
    def centre_x(ring):
        return (ring[1] + ring[2]) / 2

    def shown(p, at):
        ring = rings[at[0]]
        return CHEST.uv(centre_x(ring) + (p[0] - centre_x(ring)) * 0.90, p[1])
    body.shell(spots, CHEST, uv=shown)
    # The neck, up into the head.
    tube(body, [((612, 765), (792, 765), 0.01, 0.10, {"chest": 1.0}), ((640, 640), (782, 625), 0.06, 0.09, {"head": 1.0})], CHEST, 6, 0.8,
         uv=lambda k, i: CHEST.uv(620 + 26 * abs(k % 6 - 3), 742 + 60 * i))


def shorts(body):
    body.skin("hips", 1.0)
    turns = [0, 45, 90, 135, 180, 225, 270, 315]

    def hoop(front, back, left, right, deep):
        # You see it from above: lower in front than behind.
        middle, y = (front + back) / 2, []
        for t in turns:
            y.append(middle + (front - middle) * math.cos(math.radians(t)))
        return body.ring(D, turns, y, left, right, deep + 0.03, deep)
    spots = [hoop(1172, 1112, 540, 920, 0.17), hoop(1214, 1154, 530, 932, 0.175),
             hoop(1300, 1270, 560, 930, 0.16), hoop(1385, 1370, 640, 880, 0.09)]
    body.shell(spots, SHORTS, uv=lambda p, at: SHORTS.uv(730 + (p[0] - 730) * 0.9, p[1] + (18 if at[0] == 0 else 0)))
    # Shut a little way down: the body turns in it, and would show it hollow.
    rim = [D.at(*p) - Vector((0, 0.03, 0)) for p in spots[0]]
    body.skin("hips", 0.45)
    body.face(rim, [SHORTS.uv(730, 1400)] * len(rim), (0, 1, 0))
    hip, both = {"hips": 1.0}, {"hips": 0.45, "thigh_r": 0.55}
    tube(body, [((640, 1080), (720, 1370), -0.05, 0.15, hip), ((520, 1078), (590, 1345), 0.03, 0.155, both),
                ((338, 1032), (408, 1306), 0.13, 0.155, {"thigh_r": 1.0})], SHORTS, 6, 1.0, close=DARK, turn=0.5)
    both = {"hips": 0.45, "thigh_l": 0.55}
    tube(body, [((690, 1250), (945, 1200), 0.05, 0.16, hip), ((728, 1400), (980, 1370), 0.08, 0.155, both),
                ((826, 1660), (1030, 1572), 0.10, 0.14, {"thigh_l": 1.0})], SHORTS, 6, 1.0, close=DARK, turn=0.5)


def legs(body):
    thigh, shin, foot = [{b: 1.0} for b in LEGS["leg_r"]]
    knee = {"thigh_r": 0.5, "shin_r": 0.5}
    tube(body, [((362, 1062), (404, 1262), 0.14, 0.11, thigh), ((236, 1046), (352, 1215), 0.19, 0.10, knee),
                ((200, 1230), (346, 1262), 0.19, 0.095, shin), ((188, 1360), (300, 1385), 0.19, 0.08, shin), ((166, 1462), (268, 1492), 0.20, 0.065, shin)],
         SHIN, 6)
    tube(body, [((178, 1420), (278, 1500), 0.20, 0.06, shin), ((150, 1452), (282, 1622), 0.205, 0.075, foot), ((92, 1376), (150, 1592), 0.215, 0.09, foot),
                ((44, 1372), (30, 1500), 0.22, 0.095, foot)], FOOT, 5, 1.0, close=FOOT.uv(60, 1450))
    toes(body, "foot_r", FOOT, (66, 1392), (18, 1490), (-0.045, 0.012), 0.22)
    thigh, shin, foot = [{b: 1.0} for b in LEGS["leg_l"]]
    knee = {"thigh_l": 0.5, "shin_l": 0.5}
    tube(body, [((846, 1620), (1002, 1545), 0.10, 0.105, thigh), ((925, 1748), (1030, 1552), 0.10, 0.09, knee),
                ((1075, 1700), (1090, 1545), 0.02, 0.085, shin), ((1210, 1655), (1190, 1536), -0.07, 0.07, shin), ((1290, 1640), (1262, 1512), -0.13, 0.06, shin)],
         CALF, 6)
    tube(body, [((1262, 1600), (1290, 1500), -0.12, 0.05, shin), ((1258, 1625), (1366, 1492), -0.14, 0.065, foot), ((1262, 1668), (1386, 1640), -0.14, 0.085, foot),
                ((1282, 1752), (1386, 1745), -0.14, 0.09, foot)], HEEL, 5, 1.0, close=HEEL.uv(1330, 1700))
    toes(body, "foot_l", HEEL, (1296, 1750), (1372, 1742), (0.004, -0.050), -0.14)


def toes(body, bone, patch, first, last, along, z):
    """Four toes at the end of a foot, from one of its edges to the other."""
    body.skin(bone, 1.08)
    way = Vector((along[0], along[1], 0)) * 1.4
    for i in range(4):
        s = i / 3
        x, y = first[0] + (last[0] - first[0]) * s, first[1] + (last[1] - first[1]) * s
        root = D.at(x, y, z)
        side = (D.at(*last, z) - D.at(*first, z)).normalized() * 0.026
        tip = root + way * (1.25 - 0.18 * i)
        show = patch.uv(x, y)
        a, b, c = root - side, root + side, root + Vector((0, 0, 0.07))
        body.face([a, c, tip], [show] * 3, Vector((0, 0, 1)) - side.normalized() * 0.5)
        body.face([c, b, tip], [show] * 3, Vector((0, 0, 1)) + side.normalized() * 0.5)


def arms(body):
    chest, upper, fore, hand = {"chest": 1.0}, {"arm_a": 1.0}, {"arm_b": 1.0}, {"hand": 1.0}
    both = {"arm_a": 0.5, "arm_b": 0.5}
    tube(body, [((660, 690), (590, 830), 0.0, 0.09, chest), ((598, 630), (528, 772), 0.01, 0.095, {"arm_a": 0.7, "chest": 0.3}), ((520, 585), (444, 698), 0.03, 0.08, upper, 0.5),
                ((470, 545), (356, 620), 0.05, 0.075, both, 1.0)], UPPER, 6, even=0.75)
    tube(body, [((470, 545), (356, 620), 0.05, 0.075, both, 1.0), ((468, 490), (370, 505), 0.06, 0.065, fore, 1.0), ((458, 405), (384, 395), 0.08, 0.05, fore, 1.0),
                ((466, 350), (400, 330), 0.09, 0.042, hand, 1.0)], FOREARM, 6, even=0.75)
    # The torch, thicker than drawn, and the fist round it.
    a, b = [out_at(*p, 0.12) for p in TORCH]
    along = (b - a).normalized()
    across = Vector((0, 0, 1)).cross(along).normalized()

    def round_it(where, wide, deep, sides, turn=0.0):
        return [where + across * math.sin(math.tau * (k + turn) / sides) * wide + Vector((0, 0, 1)) * math.cos(math.tau * (k + turn) / sides) * deep for k in range(sides)]

    def joined(rows, uv, sides):
        for i in range(len(rows) - 1):
            centre = sum(rows[i] + rows[i + 1], Vector()) / (2 * sides)
            for k in range(sides):
                n = (k + 1) % sides
                four = [rows[i][k], rows[i][n], rows[i + 1][n], rows[i + 1][k]]
                looks = sum(four, Vector()) / 4 - centre
                body.shade = evened(four, looks, 1.05, 0.75)
                body.tidy(four, [uv(k, i), uv(k + 1, i), uv(k + 1, i + 1), uv(k, i + 1)], looks)
    body.skin("hand", 1.05)
    x, y, w, h = WOOD
    joined([round_it(b, 0.040, 0.040, 5), round_it(a, 0.036, 0.036, 5)], lambda k, i: (x + 1 + 1.4 * k, y + 1 + (h - 2) * i), 5)
    body.face(round_it(a, 0.036, 0.036, 5), [(x + 4, y + h - 2)] * 5, -along)
    body.skin("hand", 1.6, 0.0)
    body.face(round_it(b, 0.040, 0.040, 5), [EMBER] * 5, along)
    body.skin("hand", 1.1)
    x, y, w, h = FIST
    low, high = a + (b - a) * 0.12, a + (b - a) * 0.46
    rows = [round_it(high, 0.042, 0.045, 6), round_it(high - along * 0.02, 0.078, 0.085, 6), round_it(low + along * 0.02, 0.074, 0.080, 6), round_it(low, 0.040, 0.042, 6)]
    shares = [0.0, 0.08, 0.92, 1.0]
    joined(rows, lambda k, i: (x + 4, y + 1 + (h - 2) * shares[i]), 6)

    bare = {"stump": 1.0}
    tube(body, [((800, 700), (800, 900), 0.0, 0.10, chest), ((890, 736), (852, 905), 0.01, 0.105, {"stump": 0.65, "chest": 0.35}), ((952, 806), (862, 936), 0.02, 0.088, bare),
                ((1040, 938), (918, 1004), 0.03, 0.080, bare, 0.0, 0.062)], STUMP, 6, close=FLESH, even=0.6)
    # Its bone, half as big again as drawn.
    body.skin("stump", 1.9, 0.5)
    root, end = D.at(962, 940, 0.05), D.at(1034, 1060, 0.07)
    way = (end - root).normalized()
    side = Vector((0, 0, 1)).cross(way).normalized()
    shaft = [[p + side * math.sin(math.tau * k / 4) * 0.026 + Vector((0, 0, 1)) * math.cos(math.tau * k / 4) * 0.026 for k in range(4)] for p in (root, end)]
    centre = (root + end) / 2
    for k in range(4):
        four = [shaft[0][k], shaft[0][(k + 1) % 4], shaft[1][(k + 1) % 4], shaft[1][k]]
        body.tidy(four, [TOOTH] * 4, sum(four, Vector()) / 4 - centre)
    for s in (-1, 1):
        knob = end + side * 0.036 * s + way * 0.014
        points = [knob + v for v in (way * 0.042, side * 0.040, -way * 0.036, -side * 0.040)]
        for i in range(4):
            for z in (1, -1):
                three = [points[i], points[(i + 1) % 4], knob + Vector((0, 0, 0.042 * z))]
                body.face(three, [TOOTH] * 3, sum(three, Vector()) / 3 - knob)


# --- Its head, in its own metres ---------------------------------------------------------

TURNS = [-88, -55, -25, 0, 25, 55, 88, 128, 180, 232]
CROWN = (0.325, 0.168, 0.165)
EYES = (0.190, 0.180, 0.182)
LIP = ([0.125, 0.140, 0.092, 0.078, 0.092, 0.140, 0.125, 0.10, 0.10, 0.10], 0.165, 0.176)
LOW = ([0.125, 0.140, 0.000, -0.034, 0.000, 0.140, 0.125], 0.165, 0.166)
JAW = ([0.06, 0.000, -0.062, -0.088, -0.062, 0.000, 0.06, 0.03, 0.02, 0.03], 0.130, 0.140)


def around(row, i):
    y, wide, deep = row
    t = math.radians(TURNS[i])
    return Vector((math.sin(t) * wide, y[i] if isinstance(y, list) else y, math.cos(t) * deep))


def on_face(x, y):
    """How far out its face is there, above the mouth."""
    s = max(0.0, min(1.0, (y - EYES[0]) / (CROWN[0] - EYES[0])))
    wide, deep = [EYES[i] + (CROWN[i] - EYES[i]) * s for i in (1, 2)]
    line = [(math.sin(math.radians(t)) * wide, math.cos(math.radians(t)) * deep) for t in TURNS[:7]]
    for a, b in zip(line, line[1:]):
        if x <= b[0]:
            return a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0])
    return line[-1][1]


def head(body):
    centre = Vector((0, 0.15, 0))

    def put(points, uvs, looks):
        looks = POSED @ Vector(looks)
        points = [head_at(*p) for p in points]
        if len(points) == 4:
            body.tidy(points, uvs, looks)
        else:
            body.face(points, uvs, looks)

    def skin_uv(p, i):
        # What the drawing doesn't show wears the plain skin of its chest.
        return face_uv(*p) if i <= 6 else CHEST.uv(720 + 20 * (i % 3), 860 + 200 * (0.33 - p.y))
    jaw_low, jaw_high = head_at(0, 0.0).y, head_at(0, 0.10).y
    moving = {}

    def jaw_bones(p):
        return moving.get(tuple(round(c, 4) for c in p), {"head": 1.0})
    for i in range(1, 6):
        for row, share in ((LOW, 1.0 if 1 < i < 5 else 0.0), (JAW, 1.0 if 1 < i < 5 else 0.6)):
            moving[tuple(round(c, 4) for c in head_at(*around(row, i)))] = {"jaw": share, "head": 1.0 - share}

    body.skin("head", 1.0, 0.7)
    for above, below in ((CROWN, EYES), (EYES, LIP)):
        for i in range(10):
            k = (i + 1) % 10
            four = [around(above, i), around(above, k), around(below, k), around(below, i)]
            put(four, [skin_uv(p, max(i, k) if i < 9 else 9) for p in four], sum(four, Vector()) / 4 - centre)
    body.skin(jaw_bones, 0.92, 0.7)
    for i in range(10):
        k = (i + 1) % 10
        above = LOW if 1 <= i <= 4 else LIP
        four = [around(above, i), around(above, k), around(JAW, k), around(JAW, i)]
        put(four, [skin_uv(p, max(i, k) if i < 9 else 9) for p in four], sum(four, Vector()) / 4 - centre)
        put([around(JAW, i), around(JAW, k), Vector((0, 0.0, -0.01))], [SKIN] * 3, (0, -1, 0))

    # Behind its teeth: dark. The upper ones are the head's, the lower ones the jaw's, and the two rows bite past each other.
    throat = Vector((0, 0.05, 0.10))
    for i in range(1, 5):
        for row, looks in ((LIP, (0, -0.5, 1)), (LOW, (0, 0.5, 1))):
            body.skin("head" if row is LIP else jaw_bones, 1.0, 0.0)
            put([around(row, i), around(row, i + 1), throat], [DARK] * 3, looks)

    def lips(row, t):
        at = 1 + max(0.0, min(0.9999, t)) * 4
        a, b = around(row, int(at)), around(row, int(at) + 1)
        return a + (b - a) * (at - int(at))
    for i in range(5):
        a, b, m = 0.06 + 0.176 * i, 0.06 + 0.176 * (i + 1), 0.06 + 0.176 * (i + 0.5)
        body.skin("head", 2.2, 0.3)
        tip = lips(LIP, m).lerp(lips(LOW, m), 0.68)
        put([p + Vector((0, 0.004, 0.010)) for p in (lips(LIP, a), lips(LIP, b), tip)], [TOOTH] * 3, (0, 0, 1))
    for i in range(4):
        a, b, m = 0.15 + 0.176 * i, 0.15 + 0.176 * (i + 1), 0.15 + 0.176 * (i + 0.5)
        body.skin("jaw", 1.9, 0.3)
        tip = lips(LOW, m).lerp(lips(LIP, m), 0.46)
        put([p + Vector((0, -0.004, 0.004)) for p in (lips(LOW, a + 0.008), lips(LOW, b - 0.008), tip)], [TOOTH] * 3, (0, 0, 1))

    # Its eyes, in dark sockets under a frown.
    for s in (-1, 1):
        def over(points, out):
            return [Vector((s * (0.070 + x), 0.197 + y, on_face(s * (0.070 + x), 0.197 + y) + out)) for x, y in points]
        shape = [(0.030, 0.046), (-0.030, 0.016), (-0.024, -0.034), (0.003, -0.050), (0.028, -0.028)]
        body.skin("head", 1.0, 0.0)
        put(over([(x * 1.42, y * 1.36 + 0.002) for x, y in shape], 0.007), [LINE] * 5, (0, 0, 1))
        put(over([(0.072, 0.082), (-0.054, 0.024), (-0.050, 0.006), (0.070, 0.056)], 0.020), [LINE] * 4, (0, 0, 1))
        body.skin("head", 4.0, 0.0)
        put(over(shape, 0.015), [EYE] * 5, (0, 0, 1))

        # An ear, swept back.
        body.skin("head", 1.05)
        top, low, ridge, tip = (s * 0.160, 0.225, 0.02), (s * 0.160, 0.085, 0.02), (s * 0.225, 0.155, 0.035), (s * 0.350, 0.262, -0.21)
        for three, looks in (((top, ridge, tip), (0, 0.6, 1)), ((ridge, low, tip), (0, -0.6, 1)), ((top, low, tip), (0, 0, -1)), ((top, low, ridge), (0, 0, 1))):
            put([Vector(p) for p in three], [face_uv(0.10, 0.10, 0.12), face_uv(0.12, 0.12, 0.12), face_uv(0.10, 0.14, 0.12)], looks)

    # Its nose: a thorn, its tip turned up.
    body.skin("head", 1.12, 0.7)
    base = [Vector((0, 0.196, 0.168)), Vector((0.046, 0.098, 0.168)), Vector((-0.046, 0.098, 0.168))]
    neck = [Vector((0, 0.146, 0.400)), Vector((0.025, 0.098, 0.400)), Vector((-0.025, 0.098, 0.400))]
    tip = Vector((0, 0.160, 0.640))
    middle = Vector((0, 0.125, 0.28))
    show = [face_uv(0.09, 0.27, 0.15), face_uv(0.10, 0.10, 0.13), face_uv(0.10, 0.06, 0.13)]
    for i in range(3):
        # Light along the top and dark under it, or it is lost against the face.
        body.skin("head", 0.72 if i == 1 else 1.5, 0.7)
        k = (i + 1) % 3
        four = [base[i], base[k], neck[k], neck[i]]
        put(four, [show[i], show[k], show[k], show[i]], sum(four, Vector()) / 4 - middle)
        three = [neck[i], neck[k], tip]
        put(three, [show[i], show[k], show[i]], sum(three, Vector()) / 3 - Vector((0, 0.120, 0.45)))

    # The iron band its skull was cut along, and what glows inside it.
    x, y, w, h = BAND
    body.skin("head", 1.15)
    top, low = (0.378, 0.182, 0.180), (0.318, 0.184, 0.182)
    for i in range(10):
        k = (i + 1) % 10
        four = [around(top, i), around(top, k), around(low, k), around(low, i)]
        put(four, [(x + 0.5, y + 0.5), (x + w - 0.5, y + 0.5), (x + w - 0.5, y + h - 0.5), (x + 0.5, y + h - 0.5)], sum(four, Vector()) / 4 - Vector((0, 0.35, 0)))
    body.skin("head", 4.0, 0.0)
    put([around((0.368, 0.18, 0.178), i) for i in range(10)], [EMBER] * 10, (0, 1, 0))


# --- Its fires ---------------------------------------------------------------------------

def blaze(body, patch, rows, bones, axis, at, size, turns):
    """Flat faces through the fire's `axis` (its foot and its head, places of the drawing),
    turned about it by each of `turns`, seen from both sides. `rows`, from its foot up: places of the
    drawing, from left to right; each row moves with one of `bones`. Its foot goes to `at`."""
    foot, top = D.at(*axis[0]), D.at(*axis[1])
    up = (top - foot).normalized()
    where = {}
    body.skin(lambda p: {where[tuple(round(c, 4) for c in p)]: 1.0}, 4.0, 0.0)
    for turn in turns:
        about = Matrix.Rotation(math.radians(turn), 3, up)
        grid = []
        for row, bone in zip(rows, bones):
            line = []
            for x, y in row:
                p = D.at(x, y) - foot
                along = up * p.dot(up)
                p = at + (along + about @ (p - along)) * size
                where[tuple(round(c, 4) for c in p)] = bone
                line.append((p, patch.uv(x, y)))
            grid.append(line)
        faces = about @ Vector((0, 0, 1))
        for low, high in zip(grid, grid[1:]):
            for i in range(len(low) - 1):
                four = [high[i], high[i + 1], low[i + 1], low[i]]
                for looks in (faces, -faces):
                    body.tidy([p for p, _u in four], [u for _p, u in four], looks)


def fires(body):
    rows = [[(612, 398), (755, 470), (900, 498)], [(606, 260), (790, 300), (1000, 380)], [(632, 150), (850, 180), (1090, 240)], [(700, 90), (880, 86), (1090, 90)]]
    narrow = [[r[0], r[2]] for r in rows]
    bones = ["fire_a", "fire_b", "fire_c", "fire_c"]
    axis = ((760, 452), (930, 120))
    blaze(body, FIRE, rows, bones, axis, BROW, 1.08, [0])
    blaze(body, FIRE, narrow, bones, axis, BROW, 1.02, [62, -62])
    rows = [[(500, 248), (690, 248)], [(492, 110), (775, 130)], [(500, 0), (792, 0)]]
    axis = ((572, 226), (650, 30))
    blaze(body, GLOW, rows, ["glow_a", "glow_a", "glow_b"], axis, BONES["glow_a"][1], 1.06, [0, 62, -62])


# --- What it does -----------------------------------------------------------------------

class Runner(figure.Stance):
    """Its arm goes by where it points, not by angles: `x`, `y`, `z` for the upper arm, the
    forearm and the torch, in the room, whatever the chest does."""

    ARM = {"arm_a": ("arm_a", "arm_b"), "arm_b": ("arm_b", "hand"), "hand": None}

    def pointing(self, bone):
        ends = self.ARM[bone]
        if ends is None:
            return (out_at(*TORCH[1], 0.12) - out_at(*TORCH[0], 0.12)).normalized()
        return (self.rest(ends[1]) - self.rest(ends[0])).normalized()

    def solve(self, spec):
        out = super().solve(spec)
        turns = {}
        for bone, (parent, _at) in self.bones.items():
            carried = turns[parent] if parent else None
            q = out[bone]["turn"]
            if bone in self.ARM:
                s = spec[bone]
                now = carried @ self.pointing(bone)
                want = Vector((s["x"], s["y"], s["z"])).normalized()
                q = carried.inverted() @ now.rotation_difference(want) @ carried
            elif bone in self.steady:
                q = carried.inverted() @ figure.turned(spec.get(bone, {}))
            out[bone]["turn"] = q
            turns[bone] = carried @ q if parent else q
        # In every take: what one leaves small, the next makes whole.
        for bone in ("fire_a", "fire_b", "fire_c", "glow_a", "glow_b"):
            out[bone].setdefault("size", 1.0)
        return out


STANCE = Runner(BONES, LEGS, STEADY, swings=True)


def arm(a, b, c):
    return {bone: dict(zip("xyz", way)) for bone, way in zip(("arm_a", "arm_b", "hand"), (a, b, c))}


REST = arm(*[STANCE.pointing(b) for b in ("arm_a", "arm_b", "hand")])


# A stride, for one foot: how far along it is, how far ahead of its hip and over the floor its
# ankle is, and how far its toes have come down from where the front foot's are in the drawing.
# The front leg of the drawing is at 0 and the other one at 0.5.
STRIDE = [(0.00, 0.55, 0.45, 0), (0.10, 0.47, 0.27, 30), (0.18, 0.36, 0.15, 43), (0.30, 0.00, 0.14, 43), (0.40, -0.32, 0.20, 80), (0.50, -0.57, 0.32, 133),
          (0.62, -0.42, 0.52, 125), (0.75, 0.05, 0.50, 75), (0.88, 0.42, 0.53, 15)]
RUNS = Vector((-0.94, 0, 0.34))


def stride(at):
    at %= 1.0
    n = len(STRIDE)
    i = max(k for k in range(n) if STRIDE[k][0] <= at + 1e-9)
    spots = [STRIDE[(i + d) % n] for d in (-1, 0, 1, 2)]
    start, end = spots[1][0], spots[2][0] + (1.0 if i == n - 1 else 0.0)
    t = (at - start) / (end - start)
    # Straight through the places, easing round them.
    return [0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3) for a, b, c, d in zip(*[s[1:] for s in spots])]


def step(at, base):
    """The foot's move from where it is at rest, `base` in the stride."""
    ahead, high, toes_down = stride(at)
    first = stride(base)
    return {"foot": RUNS * (ahead - first[0]) + Vector((0, high - first[1], 0)), "roll": toes_down - first[2]}


def idle():
    """It runs on the spot: it hangs in the pose of the drawing for more than half of the time, then
    steps through, taller as its legs pass; both fires burn."""
    steps, keys = 60, {}
    for i in range(steps + 1):
        u = i / steps
        at = u - 0.130 * math.sin(math.tau * u)

        def wave(late=0.0, times=1, t=u):
            return math.sin(math.tau * t * times - late)

        def swing(late=0.0, times=1):
            # Nothing at the drawing's own pose.
            return math.sin(math.tau * at * times - late) + math.sin(late)
        twist = 1.0 - math.cos(math.tau * at)
        reach = [Vector(REST[b][k] for k in "xyz") for b in ("arm_a", "arm_b", "hand")]
        reach[0] += Vector((0.05 * swing(0, 2), 0.06 * swing(0.3, 2) - 0.09 * (1.0 - math.cos(2 * math.tau * at)), 0.05 * twist))
        reach[1] += Vector((0.08 * swing(0.5, 2), 0, 0.10 * swing(0.4)))
        reach[2] += Vector((0.09 * swing(0.9, 2), 0, 0.14 * swing(0.8)))
        pose = arm(*reach)
        pose.update({
            "hips": {"move": (0, 0.080 * (1.0 - math.cos(2 * math.tau * at)) + 0.010 * swing(0.6, 2), 0), "yaw": 7.0 * twist},
            "chest": {"yaw": -10.0 * twist, "roll": 1.6 * swing(0.4, 2), "pitch": 2.0 * swing(0.2, 2)},
            "head": {"roll": 2.6 * swing(0.8, 2), "yaw": 2.0 * swing(0.3), "pitch": 2.4 * swing(1.2, 2)},
            "jaw": {"pitch": 1.0 + 1.5 * wave(0.5, 2)},
            "stump": {"pitch": -13.0 * twist, "roll": 5.0 * swing(0.5, 2)},
            "fire_a": {"size": 1.0 + 0.035 * wave(0.3, 7), "roll": 2.0 * wave(0, 4)},
            "fire_b": {"size": 1.0 + 0.05 * wave(1.8, 6), "roll": 4.5 * wave(0.6, 4) - 2.0 * wave(0.2, 2), "yaw": 9.0 * wave(0.4, 3)},
            "fire_c": {"size": 1.0 + 0.10 * wave(2.9, 6), "roll": 10.0 * wave(1.9, 4) + 5.0 * wave(0.4, 7), "yaw": 12.0 * wave(1.1, 3)},
            "glow_a": {"size": 1.0 + 0.05 * wave(0.9, 7), "roll": 5.0 * wave(0.4, 5), "yaw": 14.0 * wave(0.2, 3)},
            "glow_b": {"size": 1.0 + 0.12 * wave(2.2, 6), "roll": 11.0 * wave(1.6, 5), "yaw": 10.0 * wave(1.0, 4)},
            "leg_r": step(at, 0.0), "leg_l": step(at + 0.5, 0.5)})
        keys[2.0 * u] = (pose, "line")
    return keys


# Wound up on its back leg, the front knee high, the torch behind its shoulder.
COILED = dict(arm((-0.88, 0.38, -0.30), (-0.30, 0.82, -0.50), (-0.50, 0.12, -0.86)), **{
    "hips": {"move": (0.12, -0.13, -0.10), "yaw": -14, "pitch": -5}, "chest": {"yaw": -24, "pitch": -12, "roll": -9},
    "head": {"yaw": 18, "pitch": 6, "roll": 10}, "jaw": {"pitch": 4}, "stump": {"pitch": -40, "roll": 12},
    "fire_b": {"roll": -8}, "fire_c": {"roll": -14}, "glow_a": {"size": 1.1, "roll": 14}, "glow_b": {"roll": 16},
    "leg_r": {"foot": (0.20, 0.10, 0.04), "roll": 10}, "leg_l": {"foot": (-0.20, -0.18, 0.04), "roll": -90}})
# Over its head, on its way.
OVER = dict(arm((-0.30, 0.92, 0.22), (0.02, 0.92, 0.38), (0.10, 0.86, 0.50)), **{
    "hips": {"move": (0.0, 0.0, 0.12), "yaw": 0}, "chest": {"yaw": -2, "pitch": 0, "roll": -4},
    "head": {"yaw": 20, "pitch": 2, "roll": 12}, "jaw": {"pitch": 20}, "stump": {"pitch": 10, "roll": 20},
    "fire_b": {"pitch": -14}, "fire_c": {"pitch": -22}, "glow_a": {"size": 1.15, "pitch": -24, "roll": 12}, "glow_b": {"pitch": -28, "roll": 14},
    "leg_r": {"foot": (0.08, -0.06, 0.24), "roll": 25}, "leg_l": {"foot": (-0.14, -0.12, 0.0), "roll": -60}})
# Down on you, across the picture, its weight on the foot it stamps with.
SLAMMED = dict(arm((0.12, -0.16, 0.97), (0.26, -0.26, 0.93), (0.80, -0.42, 0.52)), **{
    "hips": {"move": (-0.05, -0.18, 0.26), "yaw": 16, "pitch": 6}, "chest": {"yaw": 20, "pitch": 20, "roll": -8},
    "head": {"yaw": 20, "pitch": -10, "roll": 14, "move": (0, 0.05, 0.02)}, "jaw": {"pitch": 26}, "stump": {"pitch": 40, "roll": 30},
    "fire_b": {"pitch": -24, "roll": 10}, "fire_c": {"pitch": -34, "roll": 14}, "glow_a": {"size": 1.75, "pitch": -6, "roll": -6}, "glow_b": {"size": 1.1, "roll": 10},
    "leg_r": {"foot": (0.12, -0.31, 0.44), "roll": 43}, "leg_l": {"foot": (-0.10, -0.10, 0.0), "roll": -35}})
# And on by.
SWEPT = dict(arm((0.50, -0.50, 0.70), (0.82, -0.50, 0.30), (0.88, -0.42, 0.20)), **{
    "hips": {"move": (-0.02, -0.20, 0.22), "yaw": 22, "pitch": 6}, "chest": {"yaw": 32, "pitch": 24, "roll": -12},
    "head": {"yaw": 10, "pitch": 6, "roll": 8}, "jaw": {"pitch": 12}, "stump": {"pitch": 46, "roll": 24},
    "fire_b": {"roll": 16}, "fire_c": {"roll": 22}, "glow_a": {"size": 1.4, "roll": 40}, "glow_b": {"roll": 30},
    "leg_r": {"foot": (0.12, -0.31, 0.44), "roll": 43}, "leg_l": {"foot": (-0.10, -0.10, 0.0), "roll": -35}})
# Thrown back, the fires blown flat.
STRUCK = dict(arm((-0.86, 0.45, 0.10), (-0.55, 0.82, -0.10), (-0.35, 0.90, -0.20)), **{
    "hips": {"move": (0.10, -0.06, -0.18), "yaw": -6, "pitch": -8}, "chest": {"yaw": -8, "pitch": -18, "roll": -12},
    "head": {"yaw": 34, "pitch": -10, "roll": -16}, "jaw": {"pitch": 26}, "stump": {"pitch": -30, "roll": 34},
    "fire_a": {"roll": -16}, "fire_b": {"roll": -52, "pitch": -12}, "fire_c": {"roll": -66, "pitch": -14}, "glow_a": {"roll": -46}, "glow_b": {"roll": -64},
    "leg_r": {"foot": (0.02, 0.10, 0.06), "roll": -14}, "leg_l": {"foot": (-0.18, -0.18, 0.02), "roll": -90}})
SWAYED = dict(arm((-0.70, 0.62, 0.20), (-0.02, 0.98, 0.18), (0.30, 0.92, 0.10)), **{
    "hips": {"move": (0.02, -0.03, -0.04)}, "chest": {"yaw": 3, "pitch": 5, "roll": 3}, "head": {"yaw": 6, "pitch": 8, "roll": 6}, "jaw": {"pitch": 4},
    "stump": {"pitch": 6}, "fire_b": {"roll": 14}, "fire_c": {"roll": 22}, "glow_a": {"roll": 12}, "glow_b": {"roll": 18},
    "leg_r": {"foot": (0.03, -0.04, 0.0), "roll": 5}, "leg_l": {"foot": (-0.04, -0.03, 0.0), "roll": -10}})
# On its knees.
KNELT = dict(arm((-0.80, -0.20, 0.45), (-0.35, 0.30, 0.85), (-0.45, 0.65, 0.55)), **{
    "hips": {"move": (0.05, -0.40, 0.0), "pitch": -4, "roll": -6}, "chest": {"pitch": 14, "roll": -12}, "head": {"yaw": 16, "pitch": 16, "roll": -8}, "jaw": {"pitch": 20},
    "stump": {"pitch": -10, "roll": -8}, "fire_a": {"size": 0.80}, "glow_a": {"size": 0.80}, "fire_b": {"roll": 20}, "fire_c": {"roll": 26},
    "leg_r": {"foot": (0.50, -0.36, -0.52), "roll": 125}, "leg_l": {"foot": (-0.26, -0.24, -0.20), "roll": -8}})
# Over on the side of its stump, the torch arm fallen across the front.
LYING = dict(arm((-0.10, -0.12, 0.98), (-0.62, -0.10, 0.78), (-0.96, -0.02, 0.28)), **{
    "hips": {"move": (0.06, -0.73, 0.0), "roll": -80, "yaw": 0}, "chest": {"roll": -8, "yaw": 0}, "head": {"yaw": 14, "pitch": 4, "roll": -62}, "jaw": {"pitch": 18},
    "stump": {"pitch": 50, "roll": 30}, "fire_a": {"size": 0.34}, "glow_a": {"size": 0.34}, "fire_b": {"roll": 10}, "fire_c": {"roll": 10},
    "leg_r": {"foot": (-0.06, -0.30, 0.02), "roll": 40}, "leg_l": {"foot": (-1.10, -0.24, 0.06), "roll": -60}})
SPENT = dict(LYING, fire_a={"size": 0.01}, glow_a={"size": 0.01}, jaw={"pitch": 24}, head={"yaw": 16, "pitch": 8, "roll": -68})


def light(p, n):
    """The room's, and its own fires' on what is near them, which flickers with the torches."""
    still, a, b = figure.light(p, n)
    own = 0.0
    for at, much in ((BROW + Vector((0.05, 0.12, 0.06)), 0.20), (Vector(BONES["glow_a"][1]) + Vector((0.03, 0.10, 0.04)), 0.22)):
        to = at - p
        own += much * max(0.0, n.dot(to.normalized()) * 0.8 + 0.2) / (1.0 + (to.length / 0.24) ** 2)
    return still, a + own * 0.5, b + own * 0.5


def main():
    lib.reset_scene()
    body = figure.Body("Orc")
    for part in (trunk, shorts, legs, arms, head, fires):
        before = body.tris()
        part(body)
        print("%s: %d triangles" % (part.__name__, body.tris() - before))
    mesh = body.make(light)
    rig = figure.Rig("Rig", BONES, mesh)
    for name, keys in {
            "idle": idle(),
            "draw_back": {0.0: REST, 0.24: (COILED, "out"), 0.32: COILED},
            "strike": {0.0: COILED, 0.0667: (OVER, "in"), 0.1333: (SLAMMED, "in"), STRIKE_LANDS: SLAMMED, 0.21: SLAMMED, 0.30: (SWEPT, "out"), 17 / 30: REST},
            "hit": {0.0: STRUCK, 0.05: STRUCK, 0.22: (SWAYED, "out"), 0.4: REST},
            # Down by the middle of Enemy.FALL_SECONDS: the dots that take it come late.
            "fall": {0.0: STRUCK, 0.05: STRUCK, 0.20: (KNELT, "both"), 0.40: (LYING, "in"), 0.60: (SPENT, "out"), 0.9: SPENT}}.items():
        rig.take(name, STANCE.play(keys), "LINEAR")
    rig.export(OUT)


main()
