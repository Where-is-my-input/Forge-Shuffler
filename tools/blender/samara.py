"""Forge Shuffler: Samara, one model for her three variants.

    "/i/Blender/blender.exe" -b --factory-startup -P tools/blender/samara.py

writes assets/enemies/samara.glb: a mesh on eleven bones and the takes `idle`, `draw_back`,
`strike`, `hit` and `fall`. She is modelled over Art/samara.png, in that drawing's units
(figurelib.py), and textured by tools/paint_enemies.gd, which has the patches below too:
moving one means changing both. Her head is a sixth bigger than in the drawing and her face two fifths: what
the hair leaves of it is about seven big pixels across in the game, and twenty tall.

`strike` meets you STRIKE_LANDS seconds in, as Enemy.LUNGE_SECONDS says; what comes after
is the way past you and home.
"""

import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import figurelib as figure  # noqa: E402
import stagelib as lib  # noqa: E402
from mathutils import Vector  # noqa: E402

OUT = os.path.join(lib.ROOT, "assets", "enemies", "samara.glb")
STRIKE_LANDS = 0.14

# Drawn 1919 units wide and 1932 tall; the battle shows her a third taller than drawn.
D = figure.Drawing((1919, 1932), 2.72, 2.72 * 194.0 / 256.0, 0.12)
FACE = D.patch((0, 0, 32, 64), [(845, 50), (1005, 50), (845, 340)])
HAIR = D.patch((32, 0, 32, 64), [(770, 0), (1110, 0), (770, 760)])
CAPE = D.patch((64, 0, 64, 64), [(615, 290), (1265, 290), (615, 1140)])
SKIRT = D.patch((0, 64, 64, 64), [(435, 1050), (1505, 1050), (435, 1920)])
BLADE = D.patch((64, 64, 32, 64), [(0, 855), (520, 855), (0, 1725)])
ARM = (96, 64, 16, 64)
HOOK = (112, 64, 16, 48)
TOES = (112, 112, 16, 16)

# Her middle, about which the left side is turned over to make the right one.
MIDDLE = 958.0

BONES = {
    "root": (None, D.at(950, 1932)),
    "hem": ("root", D.at(950, 1700)),
    "body": ("root", D.at(950, 1150)),
    "chest": ("body", D.at(945, 820)),
    "head": ("chest", D.at(940, 390, 0.02)),
    "arm_l": ("chest", D.at(790, 780, 0.02)),
    "fore_l": ("arm_l", D.at(612, 1400, 0.13)),
    "blade_l": ("fore_l", D.at(440, 1580, 0.17)),
    "arm_r": ("chest", D.at(2 * MIDDLE - 790, 780, 0.02)),
    "fore_r": ("arm_r", D.at(2 * MIDDLE - 612, 1400, 0.13)),
    "blade_r": ("fore_r", D.at(2 * MIDDLE - 440, 1580, 0.17)),
}


def share(p, top, bottom):
    """0 at the drawing's height `top`, 1 at `bottom`."""
    return lib.smoothstep(top, bottom, (1.0 - p.y / D.tall) * D.units[1])


# --- Which bones carry what ------------------------------------------------------------

def cape_bones(p):
    """The upper robe hangs from the chest; its sides are sleeves, and go up with the arms."""
    low = share(p, 480, 1000)
    side = lib.smoothstep(0.08, 0.30, abs(p.x - D.x(945)))
    arm = low * side * 0.5
    return {"arm_l" if p.x < D.x(945) else "arm_r": arm, "chest": 1.0 - arm}


def skirt_bones(p):
    low = share(p, 1100, 1800)
    return {"hem": low, "body": 1.0 - low}


def hair_bones(p):
    """Hair hangs from the head and lies on the robe."""
    low = share(p, 370, 620)
    return {"chest": low, "head": 1.0 - low}


# --- Her parts -------------------------------------------------------------------------

def skirt(body):
    turns = [0, 22, 45, 68, 90, 130, 180, -130, -90, -68, -45, -22]
    folds = [1.0, 0.93, 1.02, 0.94, 1.0, 1.0, 1.0, 1.0, 1.0, 0.94, 1.02, 0.93]
    rings = []
    for y, left, right, front, back, fold in (
            (860, 850, 1056, 0.10, 0.10, 0.0),
            (1040, 800, 1115, 0.13, 0.13, 0.0), (1250, 742, 1192, 0.20, 0.18, 0.4),
            (1480, 712, 1252, 0.26, 0.23, 0.8), (1700, 672, 1325, 0.32, 0.28, 1.0),
            (1840, 575, 1402, 0.36, 0.32, 1.2)):
        rings.append([(x, y, z * (1.0 + (folds[i] - 1.0) * fold)) for i, (x, y, z) in
                      enumerate(body.ring(D, turns, y, left, right, front, back, 955))])
    # The hem trails out at the sides, and lifts a little over her feet.
    low = [1898, 1896, 1900, 1912, 1914, 1916, 1918, 1916, 1914, 1912, 1900, 1896]
    rings.append([(x, y, z * folds[i]) for i, (x, y, z) in
                  enumerate(body.ring(D, turns, low, 430, 1512, 0.40, 0.38, 955))])
    body.skin(skirt_bones)
    # The first ring is up inside the upper robe, in its shadow.
    body.shell(rings, SKIRT)


def cape(body):
    turns = [0, 26, 55, 90, 125, 180, -125, -90, -55, -26]
    rings = [body.ring(D, turns, y, left, right, front, back, 940) for y, left, right, front, back in (
        (330, 868, 1012, 0.07, 0.08), (400, 800, 1090, 0.12, 0.13), (500, 762, 1146, 0.17, 0.17),
        (700, 716, 1186, 0.225, 0.22), (900, 668, 1226, 0.27, 0.25))]
    #        front                right side              back                left side
    hem = [1102, 1128, 1052, 1092, 1040, 1100, 1040, 1040, 1030, 1092]
    rings.append(body.ring(D, turns, hem, 630, 1256, 0.31, 0.28, 940))
    body.skin(cape_bones)
    body.shell(rings, CAPE)
    # Its inside, as high as the robe goes: dark, and out of the lower robe's way.
    body.skin(cape_bones, 0.6)
    low = rings[-1]
    for i in range(len(low)):
        k = (i + 1) % len(low)
        a, b = D.at(*low[i]), D.at(*low[k])
        inside = D.at(945, 420)
        body.face([a, b, inside], [SKIRT.part(0.5, 0.1), SKIRT.part(0.55, 0.1), SKIRT.part(0.5, 0.05)], (-(a + b).x, 0, -(a + b).z))


def head(body):
    """The hood of hair, down her back; the face on the front of it; and the hair that
    hangs over it, on her left side of the parting all the way down to her chest."""
    turns = [0, 35, 65, 90, 130, 180, -130, -90, -65, -35]
    rings = [body.ring(D, turns, y, left, right, front, back, 937) for y, left, right, front, back in (
        (2, 895, 985, 0.05, 0.05), (48, 812, 1062, 0.125, 0.15), (170, 776, 1100, 0.17, 0.205),
        (310, 768, 1108, 0.165, 0.215), (415, 752, 1128, 0.10, 0.225))]
    rings.append(body.ring(D, turns, [430, 430, 440, 600, 640, 600, 640, 600, 440, 430], 742, 1152, 0.08, 0.265, 937))
    rings.append(body.ring(D, turns, [430, 430, 440, 640, 790, 720, 810, 660, 440, 430], 752, 1140, 0.08, 0.29, 937))

    def strands(p, at):
        # Straight down everywhere, twice round the head.
        turn = at[1] / len(turns)
        return HAIR.part(abs((turn * 2.0) % 2.0 - 1.0), p[1] / 850.0)
    body.skin(hair_bones)
    top = rings[0]
    centre = D.at(938, -4, 0)
    for i in range(len(top)):
        k = (i + 1) % len(top)
        body.face([centre, D.at(*top[i]), D.at(*top[k])], [HAIR.part(0.5, 0.0), HAIR.part(0.3, 0.05), HAIR.part(0.6, 0.05)], (0, 1, 0))
    front = (0, 9)
    body.shell(rings, HAIR, lambda j, i: j >= 4 and i in (0, 1, 8, 9), strands)

    # The face: a mask with a nose line down it.
    body.skin("head")
    rows, uvs = [], []
    for y, edge, middle, v in ((40, 0.130, 0.145, 0.0), (150, 0.150, 0.190, 0.32), (265, 0.150, 0.205, 0.66), (398, 0.115, 0.165, 1.0)):
        wide = 1.0 if y < 390 else 0.84
        rows.append([(934 - 112 * wide, y, edge), (925, y, middle), (934 + 112 * wide, y, edge)])
        uvs.append([(0.5 - 0.5 * wide, v), (0.45, v), (0.5 + 0.5 * wide, v)])
    body.grid(rows, FACE, uvs=uvs)

    # The hair over the other half of it. Its near edge stands off the face.
    body.skin(hair_bones)
    rows = [[(918, 34, 0.150), (985, 24, 0.140), (1050, 40, 0.090)],
            [(954, 130, 0.215), (1010, 130, 0.215), (1090, 140, 0.095)],
            [(986, 260, 0.235), (1035, 260, 0.230), (1112, 270, 0.085)],
            [(996, 400, 0.225), (1045, 400, 0.220), (1118, 410, 0.090)],
            [(968, 520, 0.215), (1012, 530, 0.225), (1050, 520, 0.195)],
            [(1000, 660, 0.245), (1002, 662, 0.250), (1004, 660, 0.245)]]
    uvs = [[(u, y / 660.0) for u in (0.05, 0.5, 0.95)] for y in (34, 130, 260, 400, 520, 660)]
    body.grid(rows, HAIR, uvs=uvs)
    edge = [[(r[0][0] + 6, r[0][1], r[0][2] - 0.07), r[0]] for r in rows[:-1]] + [[rows[-1][0], rows[-1][0]]]
    body.grid(edge, HAIR, (-1, 0, 0.2), [[(0.0, u[0][1]), (0.1, u[0][1])] for u in uvs])

    # A lock down each side, on the shoulders.
    for rows in ([[(872, 40, 0.140), (916, 36, 0.150)], [(800, 150, 0.150), (846, 140, 0.185)],
                  [(772, 290, 0.140), (836, 290, 0.180)], [(752, 430, 0.140), (846, 420, 0.180)],
                  [(738, 560, 0.150), (812, 560, 0.195)], [(752, 690, 0.185), (756, 690, 0.190)]],
                 [[(1070, 360, 0.140), (1126, 350, 0.080)], [(1086, 450, 0.165), (1158, 440, 0.095)],
                  [(1172, 580, 0.120), (1176, 578, 0.110)]]):
        uvs = [[(u, r[0][1] / 700.0) for u in (0.55, 0.95)] for r in rows]
        body.grid(rows, HAIR, uvs=uvs)


def arm(body, side):
    """An arm, its thorns, the hook of its hand and its blade. `side`: -1 the one on your
    left, as drawn; 1 the other, turned over."""
    s = "l" if side < 0 else "r"

    def at(x, y, z):
        return D.at(x if side < 0 else 2 * MIDDLE - x, y, z)

    ax, ay, aw, ah = ARM

    def shown(k, step):
        # Its lit front from the drawing on every side; `step` down the arm.
        v = (0.0, 0.25, 0.5, 0.76, 0.98)
        return (ax + 3, ay + ah * v[step]), (ax + aw - 3, ay + ah * v[step + 1])
    elbow = D.y(1400)

    def arm_bones(p):
        low = lib.smoothstep(elbow + 0.12, elbow - 0.12, p.y)
        return {"arm_" + s: 1.0 - low, "fore_" + s: low}
    body.skin(arm_bones)
    body.limb([(at(800, 930, 0.05), 0.044, 0.048), (at(766, 1070, 0.09), 0.044, 0.048), (at(610, 1400, 0.13), 0.042, 0.046),
               (at(468, 1600, 0.165), 0.050, 0.048), (at(342, 1748, 0.19), 0.042, 0.042)], 6, shown)
    body.skin("fore_" + s)
    hx, hy, hw, hh = HOOK
    dark, tip = (hx + 6, hy + 6), (hx + 8, hy + 40)
    # The hook, the thorn over the elbow and the one under the wrist.
    body.spike([at(330, 1690, 0.19), at(318, 1745, 0.225), at(336, 1800, 0.19), at(345, 1745, 0.155)], at(172, 1778, 0.235), dark, tip)
    body.spike([at(520, 1500, 0.16), at(552, 1470, 0.19), at(590, 1440, 0.15)], at(526, 1366, 0.17), dark, tip)
    body.spike([at(410, 1650, 0.18), at(440, 1650, 0.20), at(470, 1612, 0.17)], at(442, 1742, 0.18), dark, tip)

    # The blade: an edge all round, and a ridge along it on either face.
    body.skin("blade_" + s, 1.1, 0.45)

    def forward(y):
        return 0.17 + 0.13 * lib.smoothstep(1500, 900, y)
    outer = [(113, 862), (42, 950), (8, 1080), (25, 1240), (85, 1400), (190, 1580), (318, 1712)]
    ridge = [(113, 862), (76, 1000), (92, 1122), (160, 1300), (250, 1460), (358, 1582)]
    hollow = [(180, 1204), (270, 1238), (338, 1420), (372, 1235), (440, 1444), (512, 1500), (475, 1550)]
    e, r, h = outer, ridge, hollow
    faces = [(e[0], e[1], r[1]), (e[1], e[2], r[1]), (e[2], r[2], r[1]), (e[2], e[3], r[2]), (e[3], r[3], r[2]), (e[3], e[4], r[3]),
             (e[4], r[4], r[3]), (e[4], e[5], r[4]), (e[5], r[5], r[4]), (e[5], e[6], r[5]),
             (r[2], h[0], r[3]), (h[0], h[1], r[3]), (h[1], h[2], r[3]), (r[3], h[2], r[4]), (r[4], h[2], r[5]),
             (h[2], h[3], h[4]), (h[2], h[4], h[5]), (h[2], h[5], h[6]), (h[2], h[6], r[5])]
    for way in (1, -1):
        for three in faces:
            points = [at(x, y, forward(y) + (0.034 * way if (x, y) in ridge[1:] else 0.0)) for x, y in three]
            body.face(points, [BLADE.uv(x, y) for x, y in three], (0, 0, way))


def toes(body):
    body.skin("root", 1.3)
    tx, ty, tw, th = TOES
    for left, right in ((676, 800), (1106, 1254)):
        a, b = D.x(left), D.x(right)
        front = [Vector((a, 0.055, 0.20)), Vector((b, 0.055, 0.20)), Vector((b, 0.045, 0.325)), Vector((a, 0.045, 0.325))]
        body.face(front, [(tx + 1, ty + 1), (tx + tw - 1, ty + 1), (tx + tw - 1, ty + th * 0.5), (tx + 1, ty + th * 0.5)], (0, 1, 0))
        down = [front[3], front[2], Vector((b, 0.0, 0.335)), Vector((a, 0.0, 0.335))]
        body.face(down, [(tx + 1, ty + th * 0.5), (tx + tw - 1, ty + th * 0.5), (tx + tw - 1, ty + th - 1), (tx + 1, ty + th - 1)], (0, 0, 1))
        for x, looks in ((a, -1), (b, 1)):
            body.face([Vector((x, 0.055, 0.20)), Vector((x, 0.045, 0.325)), Vector((x, 0.0, 0.335)), Vector((x, 0.0, 0.20))], [(tx + 3, ty + 4)] * 4, (looks, 0, 0))


# --- What she does ---------------------------------------------------------------------

def both(left, **more):
    """A pose given for her arm on your left, the other one the same, turned over."""
    pose = dict(more)
    for bone, spec in left.items():
        pose[bone + "_l"] = dict(spec)
        pose[bone + "_r"] = {k: (-v if k in ("yaw", "roll") else v) for k, v in spec.items()}
    return pose


def idle():
    """She sways like something hanging, her head going over to one side, her blades
    never still."""
    seconds, steps, keys = 4.4, 12, {}
    for i in range(steps + 1):
        t = math.tau * i / steps

        def wave(late=0.0, times=1):
            return math.sin(t * times - late)
        keys[seconds * i / steps] = {
            "body": {"roll": 1.6 * wave(), "yaw": 13.0 * wave(0.3), "pitch": 1.0 * wave(0, 2)},
            "chest": {"roll": 1.4 * wave(0.4), "yaw": 11.0 * wave(0.7), "pitch": 1.5 + 1.5 * wave(0.8, 2)},
            # Her face stays on you while the rest of her turns under it.
            "head": {"roll": -3.0 - 7.0 * wave(1.0), "yaw": 6.0 + 5.0 * wave(2.2) - 13.0 * wave(0.3) - 11.0 * wave(0.7), "pitch": 2.0 + 3.0 * wave(1.6, 2)},
            "hem": {"yaw": 3.0 * wave(1.2), "move": (0.012 * wave(1.5), 0, 0)},
            "arm_l": {"roll": 2.5 * wave(0.9) - 1.5, "pitch": 4.0 * wave(1.3)},
            "arm_r": {"roll": 2.5 * wave(1.3) + 1.5, "pitch": 4.0 * wave(2.3)},
            "fore_l": {"yaw": 5.0 * wave(1.6), "roll": 2.0 * wave(1.8)},
            "fore_r": {"yaw": 5.0 * wave(1.9), "roll": 2.0 * wave(2.2)},
            "blade_l": {"yaw": 14.0 * wave(1.9), "roll": 4.0 * wave(2.0)},
            "blade_r": {"yaw": 14.0 * wave(2.2), "roll": 4.0 * wave(2.5)}}
    return keys


# Drawn up, her arms out and the blades over her head like a mantis.
RAISED = both({"arm": {"roll": -66, "yaw": -12, "pitch": 8}, "fore": {"roll": -34, "yaw": -6}, "blade": {"roll": 46, "pitch": -8}},
              body={"pitch": -6, "yaw": -6}, chest={"pitch": -11, "yaw": -8}, head={"pitch": 20, "roll": -10, "yaw": 22}, hem={"yaw": -3})
# The blades come round and meet in front of her.
LANDED = both({"arm": {"pitch": -64, "yaw": 10, "roll": -8}, "fore": {"pitch": -48, "yaw": 6}, "blade": {"pitch": 112, "roll": -38}},
              body={"pitch": 9, "yaw": 2}, chest={"pitch": 17, "yaw": 4}, head={"pitch": -14, "roll": 8, "yaw": -1}, hem={"yaw": 4})
# And on, past each other.
PAST = both({"arm": {"pitch": -46, "yaw": 22, "roll": 6}, "fore": {"pitch": -30, "yaw": 16}, "blade": {"pitch": 78, "roll": -92}},
            body={"pitch": 11, "yaw": 12}, chest={"pitch": 20, "yaw": 18}, head={"pitch": -12, "roll": 10, "yaw": -14}, hem={"yaw": 7})
STRUCK = both({"arm": {"roll": -20, "yaw": 22, "pitch": -26}, "fore": {"roll": -10, "yaw": 14, "pitch": -16}, "blade": {"roll": -10, "yaw": 14}},
              body={"pitch": -8, "yaw": 9}, chest={"pitch": -17, "yaw": 14, "roll": -4}, head={"pitch": -22, "yaw": 16, "roll": -14}, hem={"yaw": -3})
SWAYED = both({"arm": {"roll": 4, "pitch": 6}, "fore": {"roll": 3, "pitch": 4}, "blade": {"yaw": -6, "pitch": 6}},
              body={"pitch": 2, "yaw": -3}, chest={"pitch": 5, "yaw": -4}, head={"pitch": 9, "yaw": -5, "roll": 4})
# Her legs go, she folds over what is left of her, the blades down.
KNEELING = both({"arm": {"roll": -26, "yaw": 10, "pitch": -34}, "fore": {"roll": -12, "pitch": -22}, "blade": {"roll": 8, "pitch": 18}},
                body={"pitch": 10, "yaw": 10, "move": (0, -0.36, 0.02)}, chest={"pitch": 22, "yaw": 10}, head={"pitch": 24, "roll": 14}, hem={"yaw": 4})
FOLDED = both({"arm": {"roll": -44, "yaw": 16, "pitch": -58}, "fore": {"roll": -20, "pitch": -30}, "blade": {"roll": 30, "pitch": 34}},
              body={"pitch": 22, "yaw": 22, "roll": -8, "move": (0.05, -0.82, 0.06)}, chest={"pitch": 44, "yaw": 16, "roll": -8},
              head={"pitch": 42, "roll": 22, "yaw": 10}, hem={"yaw": 8})
# And lies still, a little lower.
SPENT = both({"arm": {"roll": -50, "yaw": 18, "pitch": -62}, "fore": {"roll": -24, "pitch": -26}, "blade": {"roll": 38, "pitch": 40}},
             body={"pitch": 26, "yaw": 24, "roll": -10, "move": (0.05, -0.90, 0.06)}, chest={"pitch": 50, "yaw": 16, "roll": -8},
             head={"pitch": 48, "roll": 24, "yaw": 10}, hem={"yaw": 8})


def main():
    lib.reset_scene()
    body = figure.Body("Samara")
    skirt(body)
    cape(body)
    head(body)
    arm(body, -1)
    arm(body, 1)
    toes(body)
    mesh = body.make(figure.light)
    rig = figure.Rig("Rig", BONES, mesh)
    rig.take("idle", idle())
    rig.take("draw_back", {0.0: {}, 0.24: RAISED, 0.32: RAISED})
    rig.take("strike", {0.0: RAISED, STRIKE_LANDS: LANDED, 0.21: LANDED, 0.30: PAST, 0.53: {}}, "LINEAR")
    rig.take("hit", {0.0: STRUCK, 0.05: STRUCK, 0.22: SWAYED, 0.4: {}})
    # Folded by the middle of Enemy.FALL_SECONDS, while most of her is still there: the dots
    # that take her come late.
    rig.take("fall", {0.0: STRUCK, 0.05: STRUCK, 0.22: KNEELING, 0.42: FOLDED, 0.9: SPENT})
    rig.export(OUT)


main()
