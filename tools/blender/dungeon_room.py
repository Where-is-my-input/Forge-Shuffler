"""Forge Shuffler: the dungeon the battles are fought in (N20a).

    blender -b --factory-startup -P tools/blender/dungeon_room.py

Makes assets/stage/room.glb: the room of Art/cenario.png in 3D. A flagged floor,
brick walls left and right, two round pillars with a torch each, and an arch that a
dark passage goes on from. Three meshes, one per texture (Wall, Floor, Trim), and
two places, FlameA and FlameB, where the flames burn.

The enemy stands at the origin, looking at +Z, where the camera is (0, 1.5, 4.5):
Scenes/battle_stage.gd. Nothing nearer to it than NEAR is ever seen, so nothing is
built there, nor over the top of the view.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import stagelib as lib  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

OUT = os.path.join(lib.ROOT, "assets", "stage", "room.glb")

# --- The room, in metres ---
NEAR = 3.35            # towards the camera
WALL_X = 2.38          # the side walls
TOP = 3.4
ARCH_Z = -1.5          # the wall the arch is in
DEEP_Z = -10.1         # where the passage ends, in the fog
ARCH_R = 1.6           # the opening: half its width, and its round top's radius
SPRING = 1.0           # how high the round part begins
RING = 0.30            # the arch's stones: how wide, and how far out of the wall
RING_OUT = 0.13
PILLAR_X, PILLAR_Z, PILLAR_R = 1.88, 0.20, 0.33
FLAG = 0.70            # a flagstone's side

# Where on trim.png each stone is (tools/paint_stage.gd paints them), in pixels.
REGIONS = {
    "drum": (0, 0, 64, 64), "drum2": (0, 64, 64, 128),
    "stone": (64, 0, 128, 64), "slab": (64, 64, 128, 96),
    "wood": (64, 96, 80, 128), "iron": (80, 96, 96, 128),
    "chain": (96, 96, 112, 128), "bone": (112, 96, 128, 128),
}
WALL_PX = 64.0         # the wall's texture: pixels a metre

FLAMES = [(-1.50, 1.74, 0.68), (1.50, 1.74, 0.68)]


# --- Light ---------------------------------------------------------------------------

def lamp(p, n, at):
    """How much of the flame at `at` reaches a corner."""
    to = Vector(at) - p
    d = to.length
    facing = max(0.0, n.dot(to / max(d, 0.001)) * 0.72 + 0.28)
    return facing * (max(0.0, 1.0 - (d / 5.5) ** 2) ** 2) / (1.0 + (d / 0.72) ** 2)


def light(p, n):
    # A cold light from nowhere: a pool of it round the enemy, less in corners, and
    # none by the camera or far down the passage.
    pool = math.exp(-((p.x / 1.9) ** 2 + ((p.z - 0.7) / 2.3) ** 2))
    still = 0.21 + 0.78 * pool * (0.30 + 0.70 * max(0.0, n.y)) + 0.16 * max(0.0, n.z)
    corner = lib.smoothstep(-0.1, 0.55, p.y) if abs(n.y) < 0.5 else 1.0
    if n.y > 0.5:
        side = (WALL_X if p.z > ARCH_Z else ARCH_R) - abs(p.x)
        corner = lib.smoothstep(-0.25, 0.7, side)
    still *= 0.35 + 0.65 * corner
    near = 1.0 - 0.70 * lib.smoothstep(1.1, 3.2, p.z)
    high = 1.0 - 0.7 * lib.smoothstep(1.9, 3.3, p.y)
    still *= near * high
    if p.z < ARCH_Z - 0.05:
        still *= 0.75
    a, b = [lamp(p, n, at) for at in FLAMES]
    # The pillars stand between a flame and the wall behind them.
    if n.z > 0.9 and p.z < ARCH_Z + 0.2 and abs(p.x) > 1.7:
        a, b = a * 0.8, b * 0.8
    if p.z < ARCH_Z - 0.05:
        deep = math.exp((p.z - ARCH_Z) * 0.25)
        a, b = a * deep, b * deep
    dim = 0.45 + 0.55 * near
    if abs(n.x) > 0.7 and abs(p.x) > WALL_X - 0.2:
        # The side walls hold back: grey stone but for a glow beside each torch, going
        # to black by the view's edges, as the drawing's cave mouth does. What matters
        # is between them.
        away = 1.0 - lib.smoothstep(0.3, 2.2, p.z)
        still = 0.30 * (0.30 + 0.70 * corner) * high * (0.10 + 0.90 * away)
        a, b = [v * 0.85 * math.exp(-(max(0.0, (Vector(at) - p).length - 0.85) / 0.62) ** 2)
                for v, at in zip((a, b), FLAMES)]
        return (still * 0.94, still * 0.97, still * 1.02), a, b
    return (still * 0.80, still * 0.92, still * 1.10), a * dim, b * dim


# --- The floor and the walls --------------------------------------------------------

def floor(sheet, dice):
    """Flags laid any way up: one quad each, so the picture bends on every one."""
    z = NEAR
    while z > DEEP_Z + 0.01:
        for i in range(7):
            x = (i - 3.5) * FLAG
            if z <= ARCH_Z + 0.01 and i in (0, 6):
                continue
            qx, qy = dice.randrange(2) * 64, dice.randrange(2) * 64
            uv = [(qx, qy), (qx + 64, qy), (qx + 64, qy + 64), (qx, qy + 64)]
            turn = dice.randrange(4)
            uv = uv[turn:] + uv[:turn]
            sheet.face([(x, 0, z - FLAG), (x + FLAG, 0, z - FLAG), (x + FLAG, 0, z), (x, 0, z)], uv, (0, 1, 0))
        z -= FLAG


def side_wall(sheet, sign, dice):
    """Bricks, out of true: its corners lean in and out a little."""
    across, up = 8, 6
    def spot(i, k):
        z = NEAR + (ARCH_Z - NEAR) * i / across
        y = TOP * k / up
        lean = 0.0 if k == 0 or i == across else (jitter[(i, k)] - 0.5) * 0.09
        return (sign * (WALL_X + lean), y, z)
    jitter = {(i, k): dice.random() for i in range(across + 1) for k in range(up + 1)}
    for i in range(across):
        for k in range(up):
            corners = [spot(i, k + 1), spot(i + 1, k + 1), spot(i + 1, k), spot(i, k)]
            uvs = [((-p[2]) * WALL_PX * sign, -p[1] * WALL_PX) for p in corners]
            sheet.face(corners, uvs, (-sign, 0, 0))


def around_arch(r, segments, z):
    """Points up the left jamb, over the top and down the right one."""
    points = [(-r, 0.0, z), (-r, SPRING * 0.5, z)]
    for i in range(segments + 1):
        a = math.pi - math.pi * i / segments
        points.append((math.cos(a) * r, SPRING + math.sin(a) * r, z))
    return points + [(r, SPRING * 0.5, z), (r, 0.0, z)]


def arch_wall(sheet):
    """The bricks round the arch, from its stones out to the walls."""
    inner = around_arch(ARCH_R + RING * 0.6, 12, ARCH_Z)
    outer = []
    for x, y, z in inner:
        if y <= SPRING:
            outer.append((math.copysign(WALL_X, x), y, z))
            continue
        d = Vector((x, y - SPRING))
        t = min((WALL_X / abs(d.x)) if abs(d.x) > 1e-6 else 99.0, ((TOP - SPRING) / d.y) if d.y > 1e-6 else 99.0)
        outer.append((d.x * t, SPRING + d.y * t, z))
    uv = lambda p: (p[0] * WALL_PX, -p[1] * WALL_PX)  # noqa: E731
    for i in range(len(inner) - 1):
        a, b, c, d = inner[i], outer[i], outer[i + 1], inner[i + 1]
        sheet.face([a, b, c, d], [uv(p) for p in (a, b, c, d)], (0, 0, 1))
        # The wall's corner, where one ray leaves the side and the next the top.
        if abs(b[0] - c[0]) > 0.01 and abs(b[1] - c[1]) > 0.01:
            k = (math.copysign(WALL_X, b[0] + c[0]), TOP, ARCH_Z)
            sheet.face([b, k, c], [uv(p) for p in (b, k, c)], (0, 0, 1))


def passage(sheet):
    """The round passage beyond the arch, into the fog."""
    zs = [ARCH_Z, -2.3, -3.3, -4.5, -6.0, -7.8, DEEP_Z]
    for z0, z1 in zip(zs, zs[1:]):
        near, far = around_arch(ARCH_R, 10, z0), around_arch(ARCH_R, 10, z1)
        run = 0.0
        for i in range(len(near) - 1):
            length = (Vector(near[i + 1]) - Vector(near[i])).length
            corners = [near[i], far[i], far[i + 1], near[i + 1]]
            uvs = [(-z0 * WALL_PX, run), (-z1 * WALL_PX, run), (-z1 * WALL_PX, run + length * WALL_PX), (-z0 * WALL_PX, run + length * WALL_PX)]
            middle = (Vector(near[i]) + Vector(near[i + 1])) * 0.5
            sheet.face(corners, uvs, (-middle.x, SPRING - middle.y if middle.y > SPRING else 0.0, 0.0))
            run += length * WALL_PX


# --- Stonework ------------------------------------------------------------------------

def arch_stones(sheet, dice):
    """The ring of stones round the arch, each a little out of line with the next."""
    def stone(inner0, inner1, outer0, outer1, region):
        out = RING_OUT + (dice.random() - 0.5) * 0.05
        front = [Vector((x, y, ARCH_Z + out)) for x, y in (outer0, outer1, inner1, inner0)]
        back = [Vector((p.x, p.y, ARCH_Z - 0.03)) for p in front]
        middle = sum(front, Vector((0, 0, 0))) / 4.0
        sheet.rect(front[0], front[1], front[2], front[3], region, (0, 0, 1))
        x0, y0, x1, y1 = region
        thin = (x0, y1 - 14, x1, y1)
        for i in range(4):
            j = (i + 1) % 4
            looks = (front[i] + front[j]) * 0.5 - middle
            sheet.rect(front[i], front[j], back[j], back[i], thin, looks)
    r0, r1 = ARCH_R, ARCH_R + RING
    stones = 13
    gap = 0.006
    for i in range(stones):
        a0 = math.pi - math.pi * i / stones - gap
        a1 = math.pi - math.pi * (i + 1) / stones + gap
        # The keystone stands proud.
        far = r1 + (0.10 if i == stones // 2 else (dice.random() - 0.5) * 0.05)
        at = lambda a, r: (math.cos(a) * r, SPRING + math.sin(a) * r)  # noqa: E731
        stone(at(a0, r0), at(a1, r0), at(a0, far), at(a1, far), REGIONS["stone"])
    for sign in (-1, 1):
        for k in range(3):
            y0, y1 = SPRING * k / 3.0 + 0.008, SPRING * (k + 1) / 3.0 - 0.008
            far = r1 + (0.07 if k % 2 == 0 else -0.04)
            stone((sign * r0, y1), (sign * r0, y0), (sign * far, y1), (sign * far, y0), REGIONS["stone"])
    # Two more rings down the passage, for the fog to swallow one after the other.
    for z in (-3.6, -6.2):
        inner, outer = around_arch(ARCH_R - 0.17, 10, z), around_arch(ARCH_R + 0.05, 10, z)
        for i in range(len(inner) - 1):
            sheet.rect(outer[i], outer[i + 1], inner[i + 1], inner[i], REGIONS["stone"], (0, 0, 1))


def pillar(sheet, sign, dice):
    """A round pillar of drums on a square foot, its light smooth round it."""
    sides = 10
    centre = (sign * PILLAR_X, PILLAR_Z)
    sheet.box((centre[0], 0.10, centre[1]), (0.92, 0.20, 0.92), REGIONS["slab"], skip=("-y", "-z"))
    sheet.box((centre[0], 0.27, centre[1]), (0.80, 0.14, 0.80), REGIONS["slab"], skip=("-y", "-z"))
    phase = math.pi / sides
    # The back can't be seen.
    seen = lambda i: math.cos(phase + 2.0 * math.pi * (i + 0.5) / sides) > -0.45  # noqa: E731
    slab = REGIONS["slab"]
    def moulding(i, _k):
        w = 64.0 / 5.0
        return (slab[0] + (i % 5) * w, slab[1], slab[0] + (i % 5 + 1) * w, slab[3])
    sheet.tube([(PILLAR_R + 0.05, 0.34), (PILLAR_R + 0.09, 0.40), (PILLAR_R + 0.05, 0.47), (PILLAR_R, 0.50)], sides, moulding, centre, phase, seen)
    heights = [0.50, 0.95, 1.40, 1.85, 2.30, 2.75, 3.40]
    shift = dice.randrange(5)
    def drum(i, k):
        # Two rows a drum; the drums take turns between the two pictures.
        kind = REGIONS["drum" if (k // 2) % 2 == 0 else "drum2"]
        w = 64.0 / 5.0
        u = kind[0] + ((i + shift) % 5) * w
        half = 32 if k % 2 == 0 else 0
        return (u, kind[1] + half, u + w, kind[1] + half + 32)
    sheet.tube([(PILLAR_R, y) for y in heights], sides, drum, centre, phase, seen)


def torch(sheet, sign, flame):
    """An iron plate on the pillar, an arm, and the torch leaning out of its ring."""
    flame = Vector(flame)
    foot = flame + Vector((sign * 0.10, -0.56, -0.10))
    pillar_at = Vector((sign * PILLAR_X, foot.y + 0.13, PILLAR_Z))
    away = Vector((foot.x - pillar_at.x, 0, foot.z - pillar_at.z)).normalized()
    plate = pillar_at + away * (PILLAR_R + 0.01)
    side = Vector((away.z, 0, -away.x))
    iron, wood = REGIONS["iron"], REGIONS["wood"]
    # The plate: eight-sided, domed.
    ring = []
    for i in range(8):
        a = 2.0 * math.pi * i / 8
        ring.append(plate + side * math.cos(a) * 0.085 + Vector((0, math.sin(a) * 0.15, 0)))
    top = plate + away * 0.07
    for i in range(8):
        a, b = ring[i], ring[(i + 1) % 8]
        looks = (a + b) * 0.5 - plate + away * 0.05
        sheet.face([a, b, top], [(iron[0], iron[3]), (iron[2], iron[3]), ((iron[0] + iron[2]) / 2, iron[1])], looks)
    def rod(p0, p1, r0, r1, sides, region):
        along = (p1 - p0).normalized()
        u = along.cross(Vector((0, 0, 1))).normalized()
        w = along.cross(u)
        x0, y0, x1, y1 = region
        step = (x1 - x0) / 3.0
        for i in range(sides):
            a0, a1 = 2 * math.pi * i / sides, 2 * math.pi * (i + 1) / sides
            d0, d1 = u * math.cos(a0) + w * math.sin(a0), u * math.cos(a1) + w * math.sin(a1)
            s = x0 + (i % 3) * step
            sheet.rect(p1 + d0 * r1, p1 + d1 * r1, p0 + d1 * r0, p0 + d0 * r0, (s, y0, s + step, y1), d0 + d1, [d0, d1, d1, d0])
    grip = foot.lerp(flame, 0.42)
    rod(plate + away * 0.03, grip + Vector((0, -0.02, 0)), 0.030, 0.026, 4, iron)
    rod(foot, flame + (foot - flame) * 0.12, 0.030, 0.052, 6, wood)
    cup0, cup1 = foot.lerp(flame, 0.66), foot.lerp(flame, 0.92)
    rod(cup0, cup1, 0.050, 0.085, 6, iron)
    rod(foot.lerp(flame, 0.36), foot.lerp(flame, 0.48), 0.052, 0.052, 6, iron)


def rubble(sheet, dice):
    """Broken stone in the corners, and somebody's bones."""
    for x, z, s in ((-1.98, 1.18, 0.26), (-2.16, 0.86, 0.17), (-1.70, 1.02, 0.12), (1.42, -1.02, 0.17), (1.68, -1.12, 0.27), (2.05, 1.30, 0.20)):
        turn = Matrix.Rotation(dice.random() * 3.0, 3, "Y") @ Matrix.Rotation(dice.random() * 0.6 - 0.3, 3, "X")
        sheet.box((x, s * 0.30, z), (s * 1.3, s * 0.8, s), REGIONS["stone"], turn, skip=("-y",))


def chain(sheet, x, z, top, bottom):
    """A strip of links that hangs, seen from the front."""
    x0, y0, x1, y1 = REGIONS["chain"]
    y = top
    half = 0.10
    while y > bottom + 0.01:
        sheet.rect((x - half, y, z), (x + half, y, z), (x + half, y - 0.4, z), (x - half, y - 0.4, z), (x0, y0, x1, y1), (0, 0, 1))
        y -= 0.4


def main():
    lib.reset_scene()
    dice = lib.dice(20)
    walls, flags, trim = lib.Sheet("Wall"), lib.Sheet("Floor"), lib.Sheet("Trim")
    floor(flags, dice)
    for sign in (-1, 1):
        side_wall(walls, sign, dice)
        pillar(trim, sign, dice)
    arch_wall(walls)
    passage(walls)
    arch_stones(trim, dice)
    for sign, flame in zip((-1, 1), FLAMES):
        torch(trim, sign, flame)
    rubble(trim, dice)
    chain(trim, -1.36, -1.20, 3.0, 1.75)
    chain(trim, 1.52, -1.10, 3.0, 2.15)
    print("the room: %d triangles" % sum(s.tris() for s in (walls, flags, trim)))
    objs = [s.make(light) for s in (walls, flags, trim)]
    objs += [lib.place("FlameA", FLAMES[0]), lib.place("FlameB", FLAMES[1])]
    lib.export_glb(objs, OUT)


main()
