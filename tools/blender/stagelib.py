"""Forge Shuffler: helpers for the 3D stage's Blender scripts.

From Babelteca's tools/blender/bablib.py (the same axes, export and winding), for
textured models whose light is painted into their corners:

- Geometry is written in the game's coordinates (Godot: Y up, metres). Godot
  (x, y, z) is Blender (x, -z, y), which the glTF exporter turns back.
- A face says which way it looks, and is turned round if it was given the other
  way: no winding to remember.
- UVs are given as the picture is seen: (0, 0) its top left corner, in the
  texture's own pixels.
- Light: a function (point, normal) -> ((r, g, b), lamp_a, lamp_b). The first goes
  in the vertex colour, the lamps in a second UV layer.
"""

import math
import os
import random

import bpy
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def to_blender(v):
    return Vector((v[0], -v[2], v[1]))


def smoothstep(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


class Sheet:
    """Faces that share one texture, `size` pixels across."""

    def __init__(self, name, size=128):
        self.name, self.size = name, size
        self.faces = []  # (points, uvs, normals)

    def face(self, points, uvs, looks, normals=None):
        """A flat face. `looks`: the way it faces, roughly. `normals`: one a corner,
        for a round thing; without them the face's own."""
        points = [Vector(p) for p in points]
        uvs = [(u / self.size, v / self.size) for u, v in uvs]
        n = (points[1] - points[0]).cross(points[2] - points[0])
        if n.length < 1e-9:
            n = (points[2] - points[0]).cross(points[3] - points[0])
        n.normalize()
        if n.dot(Vector(looks)) < 0.0:
            points.reverse()
            uvs.reverse()
            normals = list(reversed(normals)) if normals else None
            n = -n
        self.faces.append((points, uvs, [Vector(m).normalized() for m in normals] if normals else [n] * len(points)))

    def rect(self, a, b, c, d, region, looks, normals=None):
        """A face a (top left), b (top right), c (bottom right), d (bottom left)
        showing `region` (x0, y0, x1, y1) of the texture."""
        x0, y0, x1, y1 = region
        self.face([a, b, c, d], [(x0, y0), (x1, y0), (x1, y1), (x0, y1)], looks, normals)

    def box(self, middle, size, region, turn=None, skip=()):
        """A box, every side showing `region`. `turn`: a matrix about its middle.
        `skip`: sides left out, as "-y"."""
        m, h = Vector(middle), Vector(size) * 0.5
        for axis in range(3):
            for sign in (-1, 1):
                if ("+" if sign > 0 else "-") + "xyz"[axis] in skip:
                    continue
                u, v = [(2, 1), (0, 2), (0, 1)][axis]
                corners = []
                for su, sv in ((-1, 1), (1, 1), (1, -1), (-1, -1)):
                    p = Vector((0, 0, 0))
                    p[axis], p[u], p[v] = sign * h[axis], su * h[u], sv * h[v]
                    corners.append(p)
                looks = Vector((0, 0, 0))
                looks[axis] = sign
                if turn is not None:
                    corners = [turn @ p for p in corners]
                    looks = turn @ looks
                self.rect(*[m + p for p in corners], region, looks)

    def tube(self, rings, sides, region_of, centre=(0, 0), phase=0.0, arc=None, squash=1.0):
        """Rings [(radius, y)] bottom to top about an upright axis at `centre` (x, z).
        `region_of(side, ring)` gives each face's part of the texture. `arc`: only the
        sides i it is true for."""
        def spot(i, r, y):
            a = phase + 2.0 * math.pi * i / sides
            return Vector((centre[0] + math.sin(a) * r, y, centre[1] + math.cos(a) * r * squash))

        def out(i):
            a = phase + 2.0 * math.pi * i / sides
            return Vector((math.sin(a), 0.0, math.cos(a)))
        for k in range(len(rings) - 1):
            (r0, y0), (r1, y1) = rings[k], rings[k + 1]
            for i in range(sides):
                if arc is not None and not arc(i):
                    continue
                tilt = Vector((0, (r0 - r1), 0)) / max(abs(y1 - y0), 0.02)
                looks = out(i + 0.5) + tilt
                self.rect(spot(i, r1, y1), spot(i + 1, r1, y1), spot(i + 1, r0, y0), spot(i, r0, y0),
                          region_of(i, k), looks, [out(i) + tilt, out(i + 1) + tilt, out(i + 1) + tilt, out(i) + tilt])

    def tris(self):
        return sum(len(p) - 2 for p, _u, _n in self.faces)

    def make(self, light):
        """The mesh object, its corners lit by `light`."""
        verts, polys, uvs, colours, lamps, seen = [], [], [], [], [], {}
        for points, face_uvs, normals in self.faces:
            poly = []
            for p, uv, n in zip(points, face_uvs, normals):
                key = tuple(round(c, 5) for c in p)
                if key not in seen:
                    seen[key] = len(verts)
                    verts.append(tuple(to_blender(p)))
                poly.append(seen[key])
                still, a, b = light(p, n)
                uvs.append((uv[0], 1.0 - uv[1]))
                colours.append((min(still[0], 1.0), min(still[1], 1.0), min(still[2], 1.0), 1.0))
                lamps.append((a, 1.0 - b))
            polys.append(poly)
        me = bpy.data.meshes.new(self.name)
        me.from_pydata(verts, [], polys)
        me.update()
        # Making a layer moves the ones before it: fetch them once all are there.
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
        print("mesh %s: %d triangles" % (self.name, self.tris()))
        return obj


def place(name, at):
    """An empty: a place the game reads."""
    obj = bpy.data.objects.new(name, None)
    obj.location = to_blender(at)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def export_glb(objs, path):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", use_selection=True,
        export_apply=True, export_yup=True, export_materials="NONE",
        export_vertex_color="ACTIVE", export_all_vertex_colors=False,
        export_active_vertex_color_when_no_material=True,
        export_animations=False, export_skins=False, export_morph=False,
        export_cameras=False, export_lights=False, export_extras=False)
    print("exported:", path, os.path.getsize(path), "bytes")


def dice(seed):
    return random.Random(seed)
