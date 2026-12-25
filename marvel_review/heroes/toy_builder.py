"""Toy-style hero builder for Blender 4.0+. Every hero gets its OWN body; only the tools are shared.

Axes: Z up, the hero looks toward -Y (this becomes +Z in Godot), the hero's left hand is +X, feet at Z=0.
Colours live in the vertices, so a hero has only two materials (body, glow) and stays cheap to draw.
"""
import math, random
import bpy, bmesh
from mathutils import Euler, Matrix, Vector
from mathutils.bvhtree import BVHTree

FPS = 30


def rgb(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c)


def _smooth(pts, n):
    """Catmull-Rom points through pts, n steps per piece."""
    p = [Vector(q) for q in pts]
    if len(p) < 3: return [p[0].lerp(p[1], i / n) for i in range(n + 1)]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        a, b, c, d = p[i - 1:i + 3]
        for k in range(n):
            t = k / n
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out + [p[-2]]


class Hero:
    def __init__(self, name, joints):
        """joints: bone -> (parent or None, (x, y, z)). The order must put parents first."""
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.name, self.joints = name, joints
        self.v, self.f, self.col, self.w, self.glow, self.flat = [], [], [], [], [], []
        self.actions = []

    # ---------------------------------------------------------------- shapes

    def _add(self, bm, bone, color, mat=None, glow=False, mirror=False, flat=False):
        if mat: bm.transform(mat)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.verts.index_update()
        for m in ([1, -1] if mirror else [1]):
            base = len(self.v)
            b = bone
            if m < 0 and isinstance(bone, str) and bone.endswith("L"): b = bone[:-1] + "R"
            for v in bm.verts:
                self.v.append(Vector((v.co.x * m, v.co.y, v.co.z)))
                self.w.append(b(v.co) if callable(b) else {b: 1.0})
                self.col.append(rgb(color(v.co) if callable(color) else color))
            for f in bm.faces:
                ids = [base + v.index for v in f.verts]
                self.f.append(ids if m > 0 else ids[::-1])
                self.glow.append(glow); self.flat.append(flat)
        bm.free()

    @staticmethod
    def _xf(loc, rot=(0, 0, 0), scale=(1, 1, 1)):
        return Matrix.LocRotScale(Vector(loc), Euler([math.radians(a) for a in rot]), Vector(scale))

    def ball(self, bone, color, loc, r, rot=(0, 0, 0), segs=14, rings=8, **k):
        r = (r, r, r) if isinstance(r, (int, float)) else r
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1)
        self._add(bm, bone, color, self._xf(loc, rot, r), **k)

    def box(self, bone, color, loc, size, bevel=0.04, rot=(0, 0, 0), taper=1.0, steps=2, **k):
        """Rounded box. taper: width of the top compared with the bottom."""
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            t = taper if v.co.z > 0 else 1.0
            v.co = Vector((v.co.x * size[0] * t, v.co.y * size[1] * t, v.co.z * size[2]))
        if bevel > 0:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(bevel, min(size) * 0.48), segments=steps, profile=0.6, affect="EDGES")
        self._add(bm, bone, color, self._xf(loc, rot), **k)

    def lathe(self, bone, color, profile, loc=(0, 0, 0), rot=(0, 0, 0), squash=1.0, segs=18, smooth=2, wave=None, **k):
        """Turned shape: profile is a list of (radius, height). wave(angle, height) scales the radius."""
        pts = _smooth([(r, 0, z) for r, z in profile], smooth) if smooth > 1 and len(profile) > 2 else [Vector((r, 0, z)) for r, z in profile]
        bm = bmesh.new(); rows = []
        for p in pts:
            row = []
            for i in range(segs):
                a = math.tau * i / segs
                r = max(p.x, 0.001) * (wave(a, p.z) if wave else 1.0)
                row.append(bm.verts.new((math.cos(a) * r, math.sin(a) * r * squash, p.z)))
            rows.append(row)
        for a, b in zip(rows, rows[1:]):
            for i in range(segs): bm.faces.new((a[i], a[(i + 1) % segs], b[(i + 1) % segs], b[i]))
        bm.faces.new(rows[0][::-1]); bm.faces.new(rows[-1])
        self._add(bm, bone, color, self._xf(loc, rot), **k)

    def tube(self, bone, color, pts, radii, segs=8, smooth=3, flatten=1.0, **k):
        """Bent limb, hair lock, scarf... radii has one value per point. flatten < 1 makes a ribbon."""
        path = _smooth(pts, smooth) if smooth > 1 else [Vector(p) for p in pts]
        n = len(path); m = len(radii) - 1
        bm = bmesh.new(); rows = []
        side = None
        for i, p in enumerate(path):
            d = (path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized()
            if side is None: side = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((0, 1, 0))).normalized()
            side = (side - d * side.dot(d)).normalized(); up = d.cross(side)
            t = i / (n - 1) * m; j = min(int(t), m - 1)
            r = radii[j] + (radii[j + 1] - radii[j]) * (t - j)
            rows.append([bm.verts.new(p + (side * math.cos(math.tau * s / segs) + up * math.sin(math.tau * s / segs) * flatten) * max(r, 0.002)) for s in range(segs)])
        for a, b in zip(rows, rows[1:]):
            for i in range(segs): bm.faces.new((a[i], a[(i + 1) % segs], b[(i + 1) % segs], b[i]))
        for row, end in ((rows[0], path[0]), (rows[-1], path[-1])):
            c = bm.verts.new(end)
            for i in range(segs): bm.faces.new((row[i], row[(i + 1) % segs], c))
        self._add(bm, bone, color, **k)

    def ring(self, bone, color, loc, big, small, rot=(0, 0, 0), scale=(1, 1, 1), segs=16, **k):
        pts = []
        bm = bmesh.new(); rows = []
        for i in range(segs):
            a = math.tau * i / segs
            rows.append([bm.verts.new(((big + small * math.cos(b)) * math.cos(a), (big + small * math.cos(b)) * math.sin(a), small * math.sin(b))) for b in [math.tau * j / 6 for j in range(6)]])
        for i in range(segs):
            a, b = rows[i], rows[(i + 1) % segs]
            for j in range(6): bm.faces.new((a[j], b[j], b[(j + 1) % 6], a[(j + 1) % 6]))
        self._add(bm, bone, color, self._xf(loc, rot, scale), **k)

    def plate(self, bone, color, outline, thick, loc, rot=(0, 0, 0), bevel=0.012, **k):
        """Flat shape cut out of a board. outline is (x, z); it faces -Y."""
        bm = bmesh.new()
        f = bm.faces.new([bm.verts.new((x, -thick / 2, z)) for x, z in outline])
        r = bmesh.ops.extrude_face_region(bm, geom=[f])
        bmesh.ops.translate(bm, vec=(0, thick, 0), verts=[g for g in r["geom"] if isinstance(g, bmesh.types.BMVert)])
        if bevel: bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES")
        self._add(bm, bone, color, self._xf(loc, rot), **k)

    def crystal(self, bone, color, loc, r, h, rot=(0, 0, 0), **k):
        self.lathe(bone, color, [(0.001, -h * 0.4), (r, -h * 0.05), (r * 0.8, h * 0.2), (0.001, h * 0.6)], loc, rot, segs=6, smooth=1, flat=True, **k)

    def eyes(self, x, y, z, r, iris, dark="#1b1626", tilt=0):
        """Big friendly eyes: white, iris, pupil and one light spot."""
        for s in (1, -1):
            self.ball("Head", "#fbf7ee", (x * s, y, z), (r * 0.82, r * 0.34, r), (0, 0, 16 * s), 12, 7)
            self.ball("Head", iris, (x * s * 0.94, y - r * 0.20, z - r * 0.06), (r * 0.56, r * 0.22, r * 0.72), (0, 0, 16 * s), 10, 6)
            self.ball("Head", dark, (x * s * 0.94, y - r * 0.32, z - r * 0.08), (r * 0.34, r * 0.16, r * 0.48), (0, 0, 16 * s), 8, 5)
            self.ball("Head", "#ffffff", (x * s * 0.94 + r * 0.18, y - r * 0.46, z + r * 0.22), r * 0.14, segs=6, rings=4)

    # ---------------------------------------------------------------- clips

    def clip(self, name, seconds, keys):
        """keys: list of (time 0..1, pose). pose: bone -> (rx, ry, rz) in degrees about world axes, and
        "@Bone" -> (x, y, z) shift. A bone keeps its last value until it is named again; start from rest.
        Leaning forward is +rx for the body, swinging forward is -rx for a hanging arm or leg."""
        arm = self.arm
        act = bpy.data.actions.new(name); act.use_fake_user = True
        arm.animation_data_create(); arm.animation_data.action = act
        used = {k.lstrip("@") for _, p in keys for k in p} | set(self.joints)
        now = {}
        for t, pose in keys:
            now.update(pose); fr = 1 + t * seconds * FPS
            for b in used:
                pb = arm.pose.bones[b]; B = arm.data.bones[b].matrix_local.to_3x3()
                R = Euler([math.radians(a) for a in now.get(b, (0, 0, 0))]).to_matrix()
                q = (B.inverted() @ R @ B).to_quaternion()
                if pb.rotation_quaternion.dot(q) < 0: q.negate()
                pb.rotation_quaternion = q
                pb.location = B.inverted() @ Vector(now.get("@" + b, (0, 0, 0)))
                pb.keyframe_insert("rotation_quaternion", frame=fr)
                pb.keyframe_insert("location", frame=fr)
        act.frame_range  # forces an update
        for pb in arm.pose.bones: pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)

    # ---------------------------------------------------------------- finish

    def _shade(self):
        """Soft shadow in the corners and lighter tops, painted into the vertices."""
        tree = BVHTree.FromPolygons(self.v, self.f)
        nrm = [Vector() for _ in self.v]
        for f in self.f:
            n = (self.v[f[1]] - self.v[f[0]]).cross(self.v[f[-1]] - self.v[f[0]])
            for i in f: nrm[i] += n
        rnd = random.Random(4); dirs = []
        while len(dirs) < 28:
            d = Vector([rnd.uniform(-1, 1) for _ in range(3)])
            if 0.1 < d.length <= 1: dirs.append(d.normalized())
        glows = set()
        for f, g in zip(self.f, self.glow):
            if g: glows.update(f)
        for i, p in enumerate(self.v):
            if i in glows: continue
            n = nrm[i].normalized(); hit = tot = 0
            for d in dirs:
                k = d.dot(n)
                if k < 0: d, k = -d, -k
                tot += k
                h = tree.ray_cast(p + n * 0.012, d, 0.32)
                if h[0]: hit += k * (1 - h[3] / 0.32)
            ao = 1 - 0.62 * min(1.0, hit / max(tot, 0.01) * 1.7)
            light = 0.94 + 0.12 * n.z
            c = self.col[i]
            cool = 1 - ao                                   # shadows go toward blue-violet, never to grey
            self.col[i] = tuple(min(1, c[j] * ao * light * 0.74 + cool * t) for j, t in enumerate((0.012, 0.006, 0.03)))
        # Godot's Compatibility renderer reads vertex colours as sRGB, so store them that way.
        # (In Blender itself the model therefore looks pale. That is expected.)
        self.col = [tuple(12.92 * v if v <= 0.0031308 else 1.055 * v ** (1 / 2.4) - 0.055 for v in c) for c in self.col]

    def resize(self, k):
        """Scale the whole hero (call before build). Keep every hero under 1.85 wide and 2.5 tall."""
        self.v = [p * k for p in self.v]
        self.joints = {b: (p, tuple(c * k for c in at)) for b, (p, at) in self.joints.items()}

    def build(self):
        self._shade()
        me = bpy.data.meshes.new(self.name + "_Mesh")
        me.from_pydata(self.v, [], self.f)
        body = bpy.data.materials.new(self.name + "_Body"); glow = bpy.data.materials.new(self.name + "_Glow")
        for m, rough in ((body, 0.62), (glow, 0.35)):
            m.use_nodes = True; nt = m.node_tree; b = nt.nodes["Principled BSDF"]
            vc = nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Col"
            nt.links.new(vc.outputs[0], b.inputs["Base Color"])
            b.inputs["Roughness"].default_value = rough
        g = glow.node_tree.nodes["Principled BSDF"]
        g.inputs["Emission Color"].default_value = (*rgb(self.glow_color), 1); g.inputs["Emission Strength"].default_value = 0.9
        me.materials.append(body); me.materials.append(glow)
        for p, gl, fl in zip(me.polygons, self.glow, self.flat):
            p.material_index = int(gl); p.use_smooth = not fl
        ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        for i, c in enumerate(self.col): ca.data[i].color = (*c, 1)
        me.color_attributes.active_color = ca
        ob = bpy.data.objects.new(self.name + "_Mesh", me); bpy.context.collection.objects.link(ob)
        ad = bpy.data.armatures.new(self.name + "_Rig"); self.arm = arm = bpy.data.objects.new(self.name + "_Rig", ad)
        bpy.context.collection.objects.link(arm)
        bpy.context.view_layer.objects.active = arm
        bpy.ops.object.mode_set(mode="EDIT")
        for b, (parent, at) in self.joints.items():
            e = ad.edit_bones.new(b); e.head = at; e.tail = Vector(at) + Vector((0, 0, 0.12))
            if parent: e.parent = ad.edit_bones[parent]
        bpy.ops.object.mode_set(mode="OBJECT")
        for pb in arm.pose.bones: pb.rotation_mode = "QUATERNION"
        groups = {b: ob.vertex_groups.new(name=b) for b in self.joints}
        for i, w in enumerate(self.w):
            for b, x in w.items():
                if x > 0.001: groups[b].add([i], x, "REPLACE")
        ob.parent = arm; ob.modifiers.new("Rig", "ARMATURE").object = arm
        self.obj = ob

    def export(self, path):
        bpy.context.scene.render.fps = FPS
        self.arm.animation_data.action = None
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=False,
            export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=True, export_skins=True, export_colors=True)
        tris = sum(len(f) - 2 for f in self.f)
        z = [p.z for p in self.v]; x = [p.x for p in self.v]
        print("HERO %s: %d triangles, height %.2f to %.2f, width %.2f" % (self.name, tris, min(z), max(z), max(x) - min(x)))


def both(name, x, y=0, z=0):
    """The same pose for the left and right limb, mirrored."""
    return {name + "L": (x, y, z), name + "R": (x, -y, -z)}
