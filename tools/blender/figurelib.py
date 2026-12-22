"""Forge Shuffler: helpers for the enemies' Blender scripts, on top of stagelib.

An enemy is modelled over its drawing: a point is a place in the drawing (counted in
the drawing's units, down from its top left corner, as tools/paint_enemies.gd does) and
how far it comes out of it, in metres. So the front keeps the drawing's outline, and the
drawing itself, shrunk on the texture, falls on it by itself.

- `Drawing` turns such a point into the game's metres (feet on the floor at 0, the front
  at +Z), and a `Patch` of the texture into UVs.
- `Body` is a stagelib Sheet whose points know which bones carry them: say `body.skin(...)`
  before adding a part, with a bone's name or a function of the point.
- `Rig` holds the bones, turns takes into keys and writes the .glb.

Every bone turns about the game's own axes from the rest pose, in degrees: `pitch` + bows
to you, `yaw` + turns its front to your right, `roll` + leans its top to your left; `move`
is in metres; `size`, 1 if it isn't said, is how big it and what it carries are. A hard edge
everywhere: a face is lit as one, by the way it looks.
"""

import math
import os

import bpy
from mathutils import Matrix, Quaternion, Vector

import stagelib as lib

FPS = 30


class Drawing:
    """A drawing `units` wide and tall, shown `tall` metres tall and `wide` wide. It stands
    `back` metres behind the spot its feet are said to be at: what comes out of it then
    does so round that spot."""

    def __init__(self, units, tall, wide, back=0.0):
        self.units, self.tall, self.wide, self.back = units, tall, wide, back

    def at(self, x, y, z=0.0):
        return Vector((self.x(x), self.y(y), z - self.back))

    def x(self, x):
        return (x / self.units[0] - 0.5) * self.wide

    def y(self, y):
        return (1.0 - y / self.units[1]) * self.tall

    def patch(self, place, corners):
        return Patch(self, place, corners)


class Patch:
    """`place` (x, y, width, height) on the texture shows the four-cornered piece of the
    drawing with `corners`: top left, top right, bottom left (the fourth follows)."""

    def __init__(self, drawing, place, corners):
        self.drawing, self.place = drawing, place
        a, b, c = [Vector((p[0], p[1])) for p in corners]
        self.start = a
        across, down = b - a, c - a
        self.turn = Matrix(((across.x, down.x), (across.y, down.y))).inverted()

    def uv(self, x, y):
        """Where this place of the drawing is on the texture, kept off the patch's edge."""
        s = self.turn @ (Vector((x, y)) - self.start)
        px, py, w, h = self.place
        return (px + min(max(s.x * w, 0.6), w - 0.6), py + min(max(s.y * h, 0.6), h - 0.6))

    def part(self, u, v):
        """The place on the texture at this share of the patch, across and down."""
        px, py, w, h = self.place
        return (px + min(max(u * w, 0.6), w - 0.6), py + min(max(v * h, 0.6), h - 0.6))


class Body(lib.Sheet):
    """Faces, each corner with its bones, and each face with how much light its place
    gets (`shade`: less inside a sleeve or under a hem; `lamps`: the torches alone)."""

    def __init__(self, name, size=128):
        super().__init__(name, size)
        self.carried = "root"
        self.shade = 1.0
        self.lamps = 1.0
        self.extra = []  # (weights of each corner, shade, lamps)

    def skin(self, carried, shade=1.0, lamps=1.0):
        self.carried, self.shade, self.lamps = carried, shade, lamps

    def weights(self, p):
        if isinstance(self.carried, str):
            return {self.carried: 1.0}
        found = {b: w for b, w in self.carried(Vector(p)).items() if w > 0.01}
        whole = sum(found.values())
        return {b: w / whole for b, w in found.items()}

    def face(self, points, uvs, looks, normals=None):
        super().face(points, uvs, looks, normals)
        kept = self.faces[-1][0]
        self.extra.append(([self.weights(p) for p in kept], self.shade, self.lamps * self.shade))

    def drawn(self, points, patch, looks=(0, 0, 1)):
        """A face whose corners are places in the drawing, (x, y, z), showing them."""
        d = patch.drawing
        self.face([d.at(*p) for p in points], [patch.uv(p[0], p[1]) for p in points], looks)

    def grid(self, rows, patch, looks=(0, 0, 1), uvs=None):
        """Rows of places in the drawing, as many in each. `uvs`: the same rows as shares
        of the patch, where it isn't the drawing under them that is shown."""
        d = patch.drawing
        for j in range(len(rows) - 1):
            for i in range(len(rows[j]) - 1):
                where = [(j, i), (j, i + 1), (j + 1, i + 1), (j + 1, i)]
                points = [d.at(*rows[a][b]) for a, b in where]
                if uvs is None:
                    shown = [patch.uv(rows[a][b][0], rows[a][b][1]) for a, b in where]
                else:
                    shown = [patch.part(*uvs[a][b]) for a, b in where]
                self.tidy(points, shown, looks)

    def tidy(self, points, uvs, looks):
        """A four-cornered face as two triangles, the way that bulges out, leaving out
        what has no size."""
        a, b, c, d = points
        middle_ac, middle_bd = (a + c) / 2, (b + d) / 2
        first = (middle_ac - middle_bd).dot(Vector(looks)) >= 0
        for three in (((0, 1, 2), (0, 2, 3)) if first else ((0, 1, 3), (1, 2, 3))):
            p = [points[i] for i in three]
            if (p[1] - p[0]).cross(p[2] - p[0]).length > 1e-7:
                self.face(p, [uvs[i] for i in three], looks)

    def ring(self, drawing, turns, y, left, right, front, back, middle=None):
        """A ring round a robe or a head: one place in the drawing for each of `turns`
        (degrees, 0 the front, 90 your right). `y`: a number, or one for each."""
        middle = (left + right) / 2 if middle is None else middle
        spots = []
        for i, turn in enumerate(turns):
            s, c = math.sin(math.radians(turn)), math.cos(math.radians(turn))
            half = right - middle if s > 0 else middle - left
            spots.append((middle + half * s, y[i] if isinstance(y, (list, tuple)) else y, (front if c > 0 else back) * c))
        return spots

    def shell(self, rings, patch, skip=lambda j, i: False, uv=None):
        """The faces between rings, top to bottom, looking out."""
        d = patch.drawing
        n = len(rings[0])
        for j in range(len(rings) - 1):
            for i in range(n):
                if skip(j, i):
                    continue
                k = (i + 1) % n
                four = [rings[j][i], rings[j][k], rings[j + 1][k], rings[j + 1][i]]
                points = [d.at(*p) for p in four]
                centre = (d.at(*rings[j][0]) + d.at(*rings[j][n // 2]) + d.at(*rings[j + 1][0]) + d.at(*rings[j + 1][n // 2])) / 4
                looks = sum(points, Vector()) / 4 - centre
                looks.y = 0
                shown = [patch.uv(p[0], p[1]) for p in four] if uv is None else [uv(p, a) for p, a in zip(four, ((j, i), (j, i + 1), (j + 1, i + 1), (j + 1, i)))]
                self.tidy(points, shown, looks)

    def limb(self, path, sides, shown, close=True):
        """A tube along places (point, half width, half depth) in metres. `shown(side,
        step)`: a face's place on the texture, its top left and bottom right."""
        rings = []
        for i, (p, wide, deep) in enumerate(path):
            along = (Vector(path[min(i + 1, len(path) - 1)][0]) - Vector(path[max(i - 1, 0)][0])).normalized()
            across = Vector((0, 0, 1)).cross(along).normalized()
            out = along.cross(across)
            rings.append([Vector(p) + across * math.sin(math.tau * k / sides) * wide + out * math.cos(math.tau * k / sides) * deep for k in range(sides)])
        for i in range(len(rings) - 1):
            middle = (Vector(path[i][0]) + Vector(path[i + 1][0])) / 2
            for k in range(sides):
                four = [rings[i][k], rings[i][(k + 1) % sides], rings[i + 1][(k + 1) % sides], rings[i + 1][k]]
                (u0, v0), (u1, v1) = shown(k, i)
                self.tidy(four, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)], sum(four, Vector()) / 4 - middle)
        if close:
            end = rings[-1]
            (u0, v0), (u1, v1) = shown(0, len(rings) - 2)
            self.face(end, [(u0, v1)] * len(end), Vector(path[-1][0]) - Vector(path[-2][0]))

    def spike(self, base, tip, uvs, uv_tip):
        """A thorn: from the corners of its base to its tip."""
        middle = sum((Vector(p) for p in base), Vector()) / len(base)
        for i in range(len(base)):
            k = (i + 1) % len(base)
            face = [Vector(base[i]), Vector(base[k]), Vector(tip)]
            self.face(face, [uvs, uvs, uv_tip], sum(face, Vector()) / 3 - (middle * 2 + Vector(tip)) / 3)

    def make(self, light):
        """The mesh, unwelded between faces that look different ways, with its light and
        its bones."""
        kept = self.extra
        verts, polys, uvs, colours, lamps, carried = [], [], [], [], [], []
        for (points, face_uvs, normals), (weights, shade, near) in zip(self.faces, kept):
            poly = []
            n = normals[0]
            for p, uv, w in zip(points, face_uvs, weights):
                poly.append(len(verts))
                verts.append(tuple(lib.to_blender(p)))
                still, a, b = light(p, n)
                uvs.append((uv[0], 1.0 - uv[1]))
                colours.append([min(c * shade, 1.0) for c in still] + [1.0])
                lamps.append((a * near, 1.0 - b * near))
                carried.append(w)
            polys.append(poly)
        me = bpy.data.meshes.new(self.name)
        me.from_pydata(verts, [], polys)
        me.update()
        me.uv_layers.new(name="UVMap")
        me.uv_layers.new(name="Lamps")
        me.color_attributes.new(name="Light", type="FLOAT_COLOR", domain="CORNER")
        first, second = me.uv_layers["UVMap"], me.uv_layers["Lamps"]
        colour = me.color_attributes["Light"]
        for i in range(len(uvs)):
            first.data[i].uv = uvs[i]
            second.data[i].uv = lamps[i]
            colour.data[i].color = colours[i]
        me.color_attributes.active_color = colour
        me.uv_layers.active = first
        obj = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(obj)
        for i, w in enumerate(carried):
            for bone, much in w.items():
                group = obj.vertex_groups.get(bone) or obj.vertex_groups.new(name=bone)
                group.add([i], much, "REPLACE")
        print("mesh %s: %d triangles" % (self.name, self.tris()))
        return obj


class Rig:
    """`bones`: name -> (its parent or None, where it turns, in the game's metres)."""

    def __init__(self, name, bones, mesh):
        self.bones, self.mesh = bones, mesh
        data = bpy.data.armatures.new(name)
        self.arm = bpy.data.objects.new(name, data)
        bpy.context.scene.collection.objects.link(self.arm)
        bpy.context.view_layer.objects.active = self.arm
        bpy.ops.object.mode_set(mode="EDIT")
        for bone, (parent, at) in bones.items():
            made = data.edit_bones.new(bone)
            made.head = lib.to_blender(at)
            # Along Blender's Y, unrolled: its own axes are the scene's.
            made.tail = made.head + Vector((0, 0.1, 0))
            made.roll = 0.0
            if parent:
                made.parent = data.edit_bones[parent]
        bpy.ops.object.mode_set(mode="OBJECT")
        mesh.parent = self.arm
        mesh.modifiers.new("Armature", "ARMATURE").object = self.arm
        for bone in self.arm.pose.bones:
            bone.rotation_mode = "QUATERNION"
        self.takes = {}

    def pose(self, spec):
        """Sets the pose: {bone: {"pitch", "yaw", "roll", "move"}}, or its whole
        "turn" as Stance works it out; the others at rest."""
        for bone in self.arm.pose.bones:
            s = spec.get(bone.name, {})
            q = (Quaternion((0, 0, 1), math.radians(s.get("yaw", 0.0)))
                 @ Quaternion((1, 0, 0), math.radians(s.get("pitch", 0.0)))
                 @ Quaternion((0, -1, 0), math.radians(s.get("roll", 0.0))))
            if "turn" in s:
                # The game's x, y, z are Blender's x, z, -y.
                t = s["turn"]
                q = Quaternion((t.w, t.x, -t.z, t.y))
            bone.rotation_quaternion = q
            bone.location = lib.to_blender(s.get("move", (0, 0, 0)))
            bone.scale = (s.get("size", 1.0),) * 3

    def take(self, name, keys, ease="BEZIER"):
        """A take of {seconds: pose}. A pose is the whole pose at that moment."""
        self.arm.animation_data_create()
        action = bpy.data.actions.new(name)
        action.use_fake_user = True
        self.arm.animation_data.action = action
        # Only a take that says a size has any: the others stay as small as they were.
        channels = ["rotation_quaternion", "location"] + (["scale"] if any("size" in s for spec in keys.values() for s in spec.values()) else [])
        for seconds, spec in keys.items():
            self.pose(spec)
            for bone in self.arm.pose.bones:
                for channel in channels:
                    bone.keyframe_insert(channel, frame=seconds * FPS, group=bone.name)
        for curve in action.fcurves:
            for key in curve.keyframe_points:
                key.interpolation = ease
                key.handle_left_type = key.handle_right_type = "AUTO_CLAMPED"
            curve.update()
        action.use_frame_range = True
        action.frame_range = (0, max(keys) * FPS)
        self.takes[name] = action
        self.arm.animation_data.action = None

    def export(self, path):
        self.pose({})
        for name, action in self.takes.items():
            track = self.arm.animation_data.nla_tracks.new()
            track.name = name
            track.strips.new(name, 0, action).name = name
        self.arm.animation_data.action = None
        bpy.context.scene.render.fps = FPS
        bpy.ops.object.select_all(action="DESELECT")
        for obj in (self.arm, self.mesh):
            obj.select_set(True)
        bpy.context.view_layer.objects.active = self.arm
        os.makedirs(os.path.dirname(path), exist_ok=True)
        bpy.ops.export_scene.gltf(
            filepath=path, export_format="GLB", use_selection=True,
            export_apply=True, export_yup=True, export_materials="NONE", export_normals=False,
            export_vertex_color="ACTIVE", export_all_vertex_colors=False,
            export_active_vertex_color_when_no_material=True,
            export_animations=True, export_animation_mode="NLA_TRACKS", export_skins=True,
            export_optimize_animation_size=False, export_morph=False,
            export_cameras=False, export_lights=False, export_extras=False)
        print("exported:", path, os.path.getsize(path), "bytes")


# --- What stands on its feet -------------------------------------------------------------

def turned(spec):
    """A bone's turn, in the game's own axes."""
    return (Quaternion((0, 1, 0), math.radians(spec.get("yaw", 0.0)))
            @ Quaternion((1, 0, 0), math.radians(spec.get("pitch", 0.0)))
            @ Quaternion((0, 0, 1), math.radians(spec.get("roll", 0.0))))


def mixed(a, b, s):
    """A pose `s` of the way from one to the other."""
    pose = {}
    for name in set(a) | set(b):
        p, q = a.get(name, {}), b.get(name, {})
        pose[name] = {}
        for k in set(p) | set(q):
            if k in ("move", "foot"):
                pose[name][k] = Vector(p.get(k, (0, 0, 0))).lerp(Vector(q.get(k, (0, 0, 0))), s)
            else:
                usual = 1.0 if k == "size" else 0.0
                pose[name][k] = p.get(k, usual) * (1.0 - s) + q.get(k, usual) * s
    return pose


EASES = {"line": lambda s: s, "out": lambda s: 1.0 - (1.0 - s) ** 2, "in": lambda s: s * s, "both": lambda s: s * s * (3.0 - 2.0 * s)}


class Stance:
    """Works out a beast's legs, so that its feet stay on the floor whatever its body does.

    `legs`: a leg's name -> its thigh, shin and foot bones. In a pose the leg's name says
    where its foot is: `foot`, metres from where it stands at rest; `held`, 0 to 1, how much
    the foot goes with the body instead of staying on the floor; `pitch`, `yaw` and `roll`,
    how it is turned. The knee keeps bending the way it does at rest.
    `steady`: bones whose turn is said from the room, not from the bone that carries them.
    `swings`: its knees are hinges, which keep their axis through a whole stride. Without it a knee
    keeps the side of the room it bends to, steadier for a leg that stays about where it is."""

    def __init__(self, bones, legs, steady=(), swings=False):
        self.bones, self.legs, self.steady, self.swings = bones, legs, steady, swings

    def rest(self, bone):
        return Vector(self.bones[bone][1])

    def solve(self, spec):
        turns, places, out = {}, {}, {}
        feet = {bone for leg in self.legs.values() for bone in leg}
        for bone, (parent, at) in self.bones.items():
            if bone in feet:
                continue
            s = spec.get(bone, {})
            q, move = turned(s), Vector(s.get("move", (0, 0, 0)))
            if parent is None:
                turns[bone], places[bone] = q, Vector(at) + move
            else:
                carried = turns[parent]
                if bone in self.steady:
                    q = carried.inverted() @ q
                turns[bone] = carried @ q
                places[bone] = places[parent] + carried @ (Vector(at) - self.rest(parent) + move)
            out[bone] = {"turn": q, "move": move}
            if "size" in s:
                out[bone]["size"] = s["size"]
        for leg, (thigh, shin, foot) in self.legs.items():
            s, body = spec.get(leg, {}), self.bones[thigh][0]
            hip, knee, ankle = self.rest(thigh), self.rest(shin), self.rest(foot)
            carried = turns[body]
            start = places[body] + carried @ (hip - self.rest(body))
            held = s.get("held", 0.0)
            moved = Vector(s.get("foot", (0, 0, 0)))
            swung = places[body] + carried @ (ankle + moved - self.rest(body))
            end = (ankle + moved).lerp(swung, held)
            upper, lower = (knee - hip).length, (ankle - knee).length
            to = end - start
            d = min(max(to.length, abs(upper - lower) * 1.05 + 0.02), (upper + lower) * 0.999)
            to.normalize()
            was = (ankle - hip).normalized()
            bends = (knee - hip) - was * (knee - hip).dot(was)
            bends.normalize()
            side = (carried @ was.cross(bends)).cross(to) if self.swings else carried @ bends
            side = (side - to * side.dot(to)).normalized()
            along = (upper ** 2 - lower ** 2 + d * d) / (2.0 * d)
            joint = start + to * along + side * math.sqrt(max(upper ** 2 - along ** 2, 0.0))
            end = start + to * d

            def aimed(a, b, pole, a0, b0, pole0):
                def frame(x, y):
                    x = x.normalized()
                    y = (y - x * y.dot(x)).normalized()
                    return Matrix((x, y, x.cross(y))).transposed()
                return (frame(b - a, pole) @ frame(b0 - a0, pole0).transposed()).to_quaternion()
            first = aimed(start, joint, side, hip, knee, bends)
            second = aimed(joint, end, side, knee, ankle, bends)
            third = turned(s) if held <= 0.0 else turned(s).slerp(second @ turned(s), held)
            out[thigh] = {"turn": carried.inverted() @ first}
            out[shin] = {"turn": first.inverted() @ second}
            out[foot] = {"turn": second.inverted() @ third}
        return out

    def play(self, keys):
        """Every frame of {seconds: pose, or (pose, how it is gone to: EASES)}, worked out."""
        times = sorted(keys)
        poses = [keys[t] if isinstance(keys[t], tuple) else (keys[t], "both") for t in times]
        frames, last = {}, {}
        for at in sorted({round(i / FPS, 5) for i in range(int(times[-1] * FPS + 0.001) + 1)} | set(times)):
            k = max(i for i, t in enumerate(times) if t <= at + 1e-6)
            if k == len(times) - 1:
                pose = poses[k][0]
            else:
                part = (at - times[k]) / (times[k + 1] - times[k])
                pose = mixed(poses[k][0], poses[k + 1][0], EASES[poses[k + 1][1]](part))
            frames[at] = self.solve(pose)
            for bone, s in frames[at].items():
                if bone in last:
                    s["turn"].make_compatible(last[bone])
                last[bone] = s["turn"]
        return frames


# --- The room's light ------------------------------------------------------------------

# The torches, as dungeon_room.py has them: an enemy stands between them, at the origin.
FLAMES = [(-1.50, 1.74, 0.68), (1.50, 1.74, 0.68)]


def lamp(p, n, at):
    """How much of the flame at `at` reaches a face."""
    to = Vector(at) - p
    d = to.length
    facing = 0.42 * max(0.0, n.dot(to / max(d, 0.001)) * 1.2 - 0.2)
    return facing * (max(0.0, 1.0 - (d / 5.5) ** 2) ** 2) / (1.0 + (d / 0.72) ** 2)


def light(p, n):
    """The drawing as it was drawn where it looks at you, darker as it turns away and
    down by the floor, and a torch on either side."""
    still = 0.38 + 0.53 * max(0.0, n.z) + 0.10 * n.y
    still *= 0.78 + 0.22 * lib.smoothstep(0.0, 0.7, p.y)
    a, b = [lamp(p, n, at) for at in FLAMES]
    return (still * 0.98, still, still * 1.04), a, b
