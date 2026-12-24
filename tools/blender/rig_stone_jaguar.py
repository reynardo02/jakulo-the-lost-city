"""Skelett, Goldadern und Kampfanimationen für den Steinjaguar (Level 9).

Aufruf:  python tools/blender/rig_stone_jaguar.py -- <meshy-remesh.glb> <ausgabe.glb>
(bpy als Python-Modul mit numpy, scipy und pillow, oder blender -b --python ... -- ...)

Eingabe ist das eingefärbte Meshy-Modell nach dem Remesh (24 000 Dreiecke). Es steht dort schräg,
das Skript dreht es gerade (Kopf nach +z), stellt es auf den Boden und bringt es auf Pferdegröße
(etwa 1,9 m hoch). Danach:
- Goldadern: Die Risse im Stein stehen in der Normalen-Textur. Daraus und aus den goldenen Zeichen
  entsteht eine Leucht-Textur; stone_jaguar.gd regelt ihre Stärke (Zorn, Schwachstelle).
- Skelett: Becken, Rücken, Hals, Kopf, Kiefer, fünf Schwanzglieder, vier Beine zu je drei Knochen.
  Gewichtet wird fast starr, damit die Steinplatten nicht wie Gummi wirken.
- Animationen: Die Pfoten werden mit zwei-Knochen-IK in der Seitenebene auf ihre Punkte gestellt,
  darum rutschen sie nicht, wenn sich der Rumpf hebt oder duckt. Zeiten der Treffer: siehe CLIPS.
"""
import io
import math
import os
import sys
import tempfile

import bpy
import numpy as np
from mathutils import Quaternion, Vector
from PIL import Image
from scipy import ndimage

FPS = 30
YAW = -34.56      # so schräg steht das Meshy-Modell
SCALE = 1.35
MID_X = -0.17     # Rückgrat im gedrehten Modell
FLOOR = -0.7044


def p3(x, y, z):
    """Messpunkt im gedrehten Meshy-Modell -> glTF-Koordinaten des fertigen Modells (m)."""
    return ((x - MID_X) * SCALE, (y - FLOOR) * SCALE, z * SCALE)


def g(v):
    """glTF (y oben, Kopf +z) -> Blender (z oben, Kopf -y)."""
    return Vector((v[0], -v[2], v[1]))


BONES = [
    ("Root", (MID_X, FLOOR, 0.0), (MID_X, FLOOR, 0.2), None),
    ("Hips", (MID_X, 0.32, -0.5), (MID_X, 0.34, -0.2), "Root"),
    ("Spine", (MID_X, 0.34, -0.2), (MID_X, 0.33, 0.15), "Hips"),
    ("Chest", (MID_X, 0.33, 0.15), (MID_X, 0.4, 0.5), "Spine"),
    ("Neck", (-0.16, 0.4, 0.5), (-0.08, 0.48, 0.72), "Chest"),
    ("Head", (-0.08, 0.48, 0.72), (0.05, 0.44, 1.03), "Neck"),
    ("Jaw", (-0.04, 0.37, 0.74), (0.04, 0.26, 0.96), "Head"),
    ("Tail1", (-0.15, 0.32, -0.6), (-0.06, 0.12, -0.72), "Hips"),
    ("Tail2", (-0.06, 0.12, -0.72), (0.03, -0.13, -0.84), "Tail1"),
    ("Tail3", (0.03, -0.13, -0.84), (0.09, -0.32, -0.93), "Tail2"),
    ("Tail4", (0.09, -0.32, -0.93), (0.12, -0.38, -1.05), "Tail3"),
    ("Tail5", (0.12, -0.38, -1.05), (0.15, -0.33, -1.22), "Tail4"),
]
# Bein: Schulter/Hüfte, Ellbogen/Knie, Handgelenk/Ferse, Krallen
LEGS = {
    "FL": ("Chest", (0.02, 0.27, 0.42), (0.05, -0.08, 0.33), (0.06, -0.5, 0.47), (0.14, -0.67, 0.7)),
    "FR": ("Chest", (-0.36, 0.27, 0.46), (-0.38, -0.08, 0.41), (-0.38, -0.5, 0.57), (-0.36, -0.67, 0.8)),
    "HL": ("Hips", (0.0, 0.24, -0.38), (0.03, -0.1, -0.27), (0.03, -0.42, -0.53), (0.09, -0.67, -0.28)),
    "HR": ("Hips", (-0.36, 0.24, -0.32), (-0.37, -0.1, -0.24), (-0.36, -0.42, -0.49), (-0.43, -0.67, -0.2)),
}
for leg, (parent, a, b, c, d) in LEGS.items():
    BONES += [(f"{leg}_Up", a, b, parent), (f"{leg}_Low", b, c, f"{leg}_Up"), (f"{leg}_Paw", c, d, f"{leg}_Low")]
REST = {name: (p3(*h), p3(*t)) for name, h, t, _ in BONES}


# ---------- Modell ----------

def load_model(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS
    bpy.ops.import_scene.gltf(filepath=path)
    ob = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]
    ob.data.transform(ob.matrix_world)
    ob.matrix_world.identity()
    ob.parent = None
    for other in [o for o in bpy.context.scene.objects if o != ob]:
        bpy.data.objects.remove(other)
    a = -math.radians(YAW)
    ca, sa = math.cos(a), math.sin(a)
    for v in ob.data.vertices:
        x, y, z = v.co.x, v.co.z, -v.co.y
        x, z = ca * x + sa * z, -sa * x + ca * z
        v.co = g(p3(x, y, z))
    # Mitdrehen reicht: Die Normalen-Textur liegt im Tangentenraum
    if ob.data.attributes.get("custom_normal"):
        bpy.context.view_layer.objects.active = ob
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    for poly in ob.data.polygons:
        poly.use_smooth = True
    ob.name = "Steinjaguar"
    return ob


def pixels(image):
    w, h = image.size
    a = np.empty(w * h * 4, np.float32)
    image.pixels.foreach_get(a)
    return a.reshape(h, w, 4)[::-1, :, :3]


def veins(ob):
    """Leucht-Textur aus den Rissen (Normalen-Textur) und den goldenen Zeichen (Farbe)."""
    mat = ob.data.materials[0]
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = [n for n in nodes if n.type == "BSDF_PRINCIPLED"][0]
    images = [n.image for n in nodes if n.type == "TEX_IMAGE"]
    def source(socket):
        node = socket.links[0].from_node
        while node.type != "TEX_IMAGE":
            node = [s for s in node.inputs if s.links][0].links[0].from_node
        return node.image
    base = pixels(source(bsdf.inputs["Base Color"]))
    normal = pixels(source(bsdf.inputs["Normal"])) * 2.0 - 1.0
    nx = ndimage.gaussian_filter(normal[:, :, 0], 1.6)
    ny = ndimage.gaussian_filter(normal[:, :, 1], 1.6)
    valley = -(np.gradient(nx, axis=1) - np.gradient(ny, axis=0))
    strong = valley > 0.035
    weak = valley > 0.018
    label, count = ndimage.label(weak, structure=np.ones((3, 3)))
    size = ndimage.sum(weak, label, range(1, count + 1))
    has = ndimage.maximum(strong, label, range(1, count + 1))
    good = np.concatenate([[False], (size > 260) & (np.asarray(has) > 0)])
    crack = np.clip((valley - 0.014) / 0.03, 0, 1) * good[label]
    # Nur an UV-Rändern knickt die Normale hart: dort (schwarzer Grund) nichts leuchten lassen
    empty = ndimage.binary_dilation(base.max(axis=2) < 0.02, iterations=5)
    crack[empty] = 0
    r, gr, b = base[:, :, 0], base[:, :, 1], base[:, :, 2]
    gold = np.clip((r - b * 1.55) * 6.0, 0, 1) * (r > 0.35)
    mask = np.clip(crack * 0.95 + gold, 0, 1)
    mask = np.clip(np.maximum(mask, ndimage.gaussian_filter(mask, 2.2) * 0.9), 0, 1)
    print("Adern: %.1f %% der Textur" % (mask.mean() * 100))
    rgb = np.stack([mask, mask * 0.55, mask * 0.12], 2)
    path = os.path.join(tempfile.mkdtemp(), "adern.png")
    Image.fromarray((rgb * 255).astype("uint8")).resize((1024, 1024), Image.LANCZOS).save(path)
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(path)
    tex.image.name = "adern"
    links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = 1.0
    for image in images:
        image.scale(1024, 1024)


def build_armature():
    data = bpy.data.armatures.new("JaguarRig")
    arm = bpy.data.objects.new("JaguarRig", data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for name, _, _, parent in BONES:
        b = data.edit_bones.new(name)
        b.head, b.tail = g(REST[name][0]), g(REST[name][1])
        way = (b.tail - b.head).normalized()
        b.align_roll(Vector((0, 0, 1)) if abs(way.z) < 0.7 else Vector((0, -1, 0)))
        if parent:
            b.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


def allowed(bone, x, y, z):
    """Darf der Punkt (Messkoordinaten des Meshy-Modells) an diesen Knochen?"""
    if bone == "Root":
        return False
    front, hind = 0.17 < z < 0.95, -0.62 < z < 0.02
    if bone[:2] in LEGS:
        side = x > MID_X - 0.02 if bone[1] == "L" else x < MID_X + 0.02
        if not side or not (front if bone[0] == "F" else hind):
            return False
        return y < 0.3 and (y < 0.0 or abs(x - MID_X) > 0.1)
    if bone.startswith("Tail"):
        return z < -0.55
    if bone == "Jaw":
        return z > 0.75 and y < 0.31
    if bone == "Head":
        return z > 0.62 and y > 0.2
    if bone == "Neck":
        return z > 0.4 and y > 0.05
    # Rumpf: nicht in die Beine hinein
    if y < -0.03 and (z > 0.3 or z < -0.12):
        return False
    return not (bone != "Hips" and z < -0.6)


def seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
    return (a + ab * t - p).length


def skin(ob, arm):
    groups = {name: ob.vertex_groups.new(name=name) for name, *_ in BONES if name != "Root"}
    rest = {n: (g(REST[n][0]), g(REST[n][1])) for n in groups}
    raw = [(v.co.x / SCALE + MID_X, v.co.z / SCALE + FLOOR, -v.co.y / SCALE) for v in ob.data.vertices]
    weights = np.zeros((len(raw), len(groups)))
    names = list(groups)
    for i, v in enumerate(ob.data.vertices):
        x, y, z = raw[i]
        found = []
        for k, name in enumerate(names):
            if allowed(name, x, y, z):
                d = seg_dist(v.co, *rest[name])
                if name == "Jaw":
                    d *= 0.25
                found.append((d, k))
        if not found:
            found = [(1.0, names.index("Spine"))]
        found.sort()
        for d, k in found[:3]:
            weights[i, k] = 1.0 / (d ** 5 + 1e-6)
    weights /= weights.sum(1, keepdims=True)
    # Einmal über die Nachbarn glätten, sonst reißen die Übergänge am Rumpf auf
    edges = np.array([e.vertices[:] for e in ob.data.edges])
    # Gleiche Punkte (UV-Nähte) teilen sich ihr Gewicht
    keys = {}
    same = np.array([keys.setdefault(tuple(round(c, 4) for c in r), len(keys)) for r in raw])
    for _ in range(3):
        total, n = np.zeros((len(keys), len(names))), np.zeros(len(keys))
        np.add.at(total, same, weights)
        np.add.at(n, same, 1)
        weights = (total / n[:, None])[same]
        near, cnt = weights.copy(), np.ones(len(raw))
        np.add.at(near, edges[:, 0], weights[edges[:, 1]])
        np.add.at(near, edges[:, 1], weights[edges[:, 0]])
        np.add.at(cnt, edges[:, 0], 1)
        np.add.at(cnt, edges[:, 1], 1)
        jaw = names.index("Jaw")
        fixed = weights[:, jaw] > 0.5
        smooth = near / cnt[:, None]
        smooth[fixed] = weights[fixed]
        weights = smooth
    total, n = np.zeros((len(keys), len(names))), np.zeros(len(keys))
    np.add.at(total, same, weights)
    np.add.at(n, same, 1)
    weights = (total / n[:, None])[same]
    for i in range(len(raw)):
        order = np.argsort(-weights[i])[:4]
        s = weights[i, order].sum()
        for k in order:
            if weights[i, k] / s > 0.02:
                groups[names[k]].add([i], float(weights[i, k] / s), "REPLACE")
    ob.modifiers.new("Armature", "ARMATURE").object = arm
    ob.parent = arm


# ---------- Posen ----------
SIDE = (-1, 0, 0)   # + schwingt Beine nach vorn, hebt Hals, Kopf und Rumpfvorderteil
UP = (0, 0, 1)      # + dreht nach links (+x)
ROLL = (0, -1, 0)   # um die Längsachse


def flat(p):
    return np.array([p[2], p[1]])   # Seitenebene: (vorn, oben)


def turn(v, deg):
    a = math.radians(deg)
    return np.array([v[0] * math.cos(a) - v[1] * math.sin(a), v[0] * math.sin(a) + v[1] * math.cos(a)])


class Pose:
    """Rumpf als Verschiebung und Neigungen, Pfoten als Ziele am Boden (Seitenebene, Meter)."""

    def __init__(self, dy=0.0, dz=0.0, hips=0.0, spine=0.0, chest=0.0, neck=0.0, head=0.0, jaw=0.0,
                 head_yaw=0.0, neck_yaw=0.0, chest_yaw=0.0, roll=0.0, paws=None, tail=None, extra=None, free=None):
        self.dy, self.dz = dy, dz
        self.hips, self.spine, self.chest = hips, spine, chest
        self.neck, self.head, self.jaw = neck, head, jaw
        self.head_yaw, self.neck_yaw, self.chest_yaw, self.roll = head_yaw, neck_yaw, chest_yaw, roll
        self.paws = paws or {}      # Bein -> (vor, hoch, Pfotenneigung) gegenüber dem Stand
        self.tail = tail or (0.0, 0.0)   # (heben je Glied, Ausschlag seitlich je Glied)
        self.extra = extra or {}    # Knochen -> [(Achse, Grad)]
        self.free = free or {}      # Bein -> (oben, unten, Pfote) direkt in Grad

    def solve(self):
        out = {}
        move = np.array([self.dz, self.dy])
        hip0, spine0, chest0 = (flat(REST[n][0]) for n in ("Hips", "Spine", "Chest"))
        hip1 = hip0 + move
        a = self.hips
        spine1 = hip1 + turn(spine0 - hip0, a)
        a2 = a + self.spine
        chest1 = spine1 + turn(chest0 - spine0, a2)
        a3 = a2 + self.chest
        out["Hips"] = [(SIDE, self.hips), (ROLL, self.roll)]
        out["Spine"] = [(SIDE, self.spine), (UP, self.chest_yaw * 0.5)]
        out["Chest"] = [(SIDE, self.chest), (UP, self.chest_yaw * 0.5)]
        out["Neck"] = [(SIDE, self.neck), (UP, self.neck_yaw)]
        out["Head"] = [(SIDE, self.head), (UP, self.head_yaw)]
        out["Jaw"] = [(SIDE, self.jaw)]
        for i in range(1, 6):
            out[f"Tail{i}"] = [(SIDE, self.tail[0]), (UP, self.tail[1] * math.sin(i * 0.9 + 0.4))]
        for leg, (parent, *_rest) in LEGS.items():
            up, low, paw = f"{leg}_Up", f"{leg}_Low", f"{leg}_Paw"
            base, base0, lean = (chest1, chest0, a3) if parent == "Chest" else (hip1, hip0, a)
            if leg in self.free:
                f = self.free[leg]
                out[up], out[low], out[paw] = [(SIDE, f[0])], [(SIDE, f[1])], [(SIDE, f[2])]
                continue
            top = base + turn(flat(REST[up][0]) - base0, lean)
            mid0, end0 = flat(REST[low][0]), flat(REST[paw][0])
            va, vb = mid0 - flat(REST[up][0]), end0 - mid0
            ahead, high, tilt = self.paws.get(leg, (0.0, 0.0, 0.0))
            goal = end0 + np.array([ahead, high])
            la, lb = np.linalg.norm(va), np.linalg.norm(vb)
            to = goal - top
            d = min(max(np.linalg.norm(to), abs(la - lb) + 0.02), (la + lb) * 0.998)
            aim = math.atan2(to[1], to[0])
            inner = math.acos(max(-1.0, min(1.0, (la * la + d * d - lb * lb) / (2 * la * d))))
            bend = -1.0 if leg[0] == "F" else 1.0    # Ellbogen nach hinten, Knie nach vorn
            aa = aim + bend * inner
            knee = top + la * np.array([math.cos(aa), math.sin(aa)])
            end = top + to / max(np.linalg.norm(to), 1e-6) * d
            bb = math.atan2(end[1] - knee[1], end[0] - knee[0])
            ra = math.degrees(aa - math.atan2(va[1], va[0]))
            rb = math.degrees(bb - math.atan2(vb[1], vb[0]))
            ra, rb = (ra + 180) % 360 - 180, (rb + 180) % 360 - 180
            out[up], out[low], out[paw] = [(SIDE, ra - lean)], [(SIDE, rb - ra)], [(SIDE, tilt - rb)]
        for bone, extra in self.extra.items():
            out.setdefault(bone, []).extend(extra)
        return out

    def mix(self, other, k):
        """Weicher Übergang: alle Zahlen anteilig."""
        def lerp(a, b):
            return a + (b - a) * k
        new = Pose()
        for key in ("dy", "dz", "hips", "spine", "chest", "neck", "head", "jaw", "head_yaw", "neck_yaw", "chest_yaw", "roll"):
            setattr(new, key, lerp(getattr(self, key), getattr(other, key)))
        new.tail = (lerp(self.tail[0], other.tail[0]), lerp(self.tail[1], other.tail[1]))
        for leg in LEGS:
            a, b = self.paws.get(leg, (0, 0, 0)), other.paws.get(leg, (0, 0, 0))
            new.paws[leg] = tuple(lerp(x, y) for x, y in zip(a, b))
        for bone in set(self.extra) | set(other.extra):
            new.extra[bone] = [(ax, w * (1 - k)) for ax, w in self.extra.get(bone, [])] + [(ax, w * k) for ax, w in other.extra.get(bone, [])]
        return new


def bone_turn(pb, axis, deg):
    local = pb.bone.matrix_local.to_3x3().inverted() @ Vector(axis)
    return Quaternion(local.normalized(), math.radians(deg))


def write(arm, name, seconds, pose_at):
    """pose_at(t in Sekunden) -> Pose; ein Schlüssel je Bild."""
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    arm.animation_data_create()
    arm.animation_data.action = act
    last = {}
    for f in range(round(seconds * FPS) + 1):
        pose = pose_at(f / FPS)
        turns = pose.solve()
        for pb in arm.pose.bones:
            q = Quaternion()
            for axis, deg in turns.get(pb.name, []):
                q = bone_turn(pb, axis, deg) @ q
            if pb.name in last and last[pb.name].dot(q) < 0:
                q.negate()
            last[pb.name] = q
            pb.rotation_mode = "QUATERNION"
            pb.rotation_quaternion = q
            pb.keyframe_insert("rotation_quaternion", frame=f + 1)
            if pb.name == "Hips":
                off = Vector((0, -pose.dz, pose.dy))
                pb.location = pb.bone.matrix_local.to_3x3().inverted() @ off
                pb.keyframe_insert("location", frame=f + 1)


def keys(points):
    """[(Zeit, Pose, Kurve)] -> pose_at. Kurve: 'weich', 'los' (schnell an), 'hau' (spät und hart)."""
    def at(t):
        if t <= points[0][0]:
            return points[0][1]
        for (t0, p0, _), (t1, p1, how) in zip(points, points[1:]):
            if t <= t1:
                k = (t - t0) / (t1 - t0)
                k = {"weich": k * k * (3 - 2 * k), "los": 1 - (1 - k) ** 2.5, "hau": k ** 2.2, "grade": k}[how]
                return p0.mix(p1, k)
        return points[-1][1]
    return at


def add(base, **more):
    """Kopie einer Pose mit überschriebenen Werten."""
    new = base.mix(base, 0.0)
    for key, value in more.items():
        if key == "paws":
            new.paws = {**new.paws, **value}
        elif key == "extra":
            new.extra = {**new.extra, **value}
        else:
            setattr(new, key, value)
    return new


STAND = Pose(neck=-6, head=2, jaw=12)
LOW = Pose(dy=-0.42, dz=-0.02, hips=-3, chest=3, neck=-16, head=10, jaw=10, tail=(-7, 5),
           paws={"FL": (0.12, 0, 0), "FR": (0.06, 0, 0), "HL": (0.1, 0, 0), "HR": (0.05, 0, 0)})
STATUE = Pose(dy=-0.6, neck=-4, head=-4, jaw=16, tail=(-9, 0),
              paws={"FL": (0.3, 0, 0), "FR": (0.22, 0, 0), "HL": (0.16, 0, 0), "HR": (0.1, 0, 0)})


def clip_idle(t):
    s = math.sin(math.tau * t / 2.4)
    return add(STAND, dy=-0.02 + 0.012 * s, chest=0.8 * s, neck=-8 - 1.5 * s, head_yaw=7 * math.sin(math.tau * t / 2.4 + 0.9), jaw=11 + 3 * s, tail=(1.5 * s, 9 * math.sin(math.tau * t / 2.4)))


def gait(t, period, order, stride, lift, stance):
    """Pfotenbahnen: im Stand gleichmäßig nach hinten, dann im Bogen nach vorn."""
    paws = {}
    for leg, off in order.items():
        k = (t / period + off) % 1.0
        if k < stance:
            paws[leg] = (stride * (0.5 - k / stance), 0.0, 0.0)
        else:
            u = (k - stance) / (1 - stance)
            paws[leg] = (stride * (-0.5 + u * u * (3 - 2 * u)), lift * math.sin(math.pi * u), -38 * math.sin(math.pi * u) * (1 - u))
    return paws


def clip_walk(t):
    a = math.tau * t / 1.2
    return Pose(dy=-0.1 + 0.02 * math.sin(2 * a), neck=-14, head=8, jaw=12, chest_yaw=4 * math.sin(a), roll=2 * math.sin(a), head_yaw=-3 * math.sin(a), tail=(-3, 10 * math.sin(a)),
                paws=gait(t, 1.2, {"HL": 0.0, "FL": 0.25, "HR": 0.5, "FR": 0.75}, 0.72, 0.2, 0.66))


def clip_run(t):
    a = math.tau * t / 0.56
    return Pose(dy=-0.12 + 0.07 * math.sin(a), hips=7 * math.sin(a), spine=-6 * math.sin(a + 0.5), chest=-6 * math.sin(a - 0.3), neck=-8 + 4 * math.sin(a), head=6, jaw=8, tail=(-9, 6 * math.sin(a)),
                paws=gait(t, 0.56, {"HL": 0.0, "HR": 0.1, "FL": 0.52, "FR": 0.62}, 1.05, 0.3, 0.42))


def clip_awaken(t):
    shake = 9 * math.sin(t * 34) * max(0.0, 1 - abs(t - 1.1) / 0.55)
    base = keys([(0, STATUE, ""), (0.6, add(STATUE, dy=-0.5, neck=-10), "weich"), (1.6, add(STATUE, dy=-0.42, neck=6, jaw=6), "weich"),
                 (2.3, add(STAND, dy=-0.06, neck=-12), "weich"), (2.8, ROAR_UP, "los"), (3.8, add(ROAR_UP, jaw=-14), "weich"), (4.4, STAND, "weich")])(t)
    trem = 1.6 * math.sin(t * 47) if 2.7 < t < 3.8 else 0.0
    return add(base, head_yaw=shake + trem, neck_yaw=shake * 0.5)


ROAR_UP = Pose(dy=-0.08, dz=-0.08, hips=-4, chest=7, neck=20, head=14, jaw=-12, tail=(-8, 12), paws={"FL": (0.12, 0, 0), "FR": (0.05, 0, 0)})


def clip_roar(t):
    base = keys([(0, STAND, ""), (0.35, add(LOW, dy=-0.2), "weich"), (0.65, ROAR_UP, "los"), (1.35, add(ROAR_UP, jaw=-15), "weich"), (1.7, STAND, "weich")])(t)
    return add(base, head_yaw=1.8 * math.sin(t * 47) if 0.6 < t < 1.4 else 0.0)


def clip_crouch(t):
    p = keys([(0, STAND, ""), (0.45, LOW, "weich"), (0.9, add(LOW, dy=-0.46, dz=-0.12), "weich")])(t)
    return add(p, tail=(-7, 14 * math.sin(t * 15)), roll=2.2 * math.sin(t * 13) * min(1, t))


def clip_leap(t):
    k = min(1.0, t / 0.22)
    p = Pose(hips=5 * k, chest=-4 * k, neck=-4 * k, head=6 * k, jaw=-8 * k, tail=(-9 * k, 0))
    w = 5 * math.sin(t * 11)
    p.free = {"FL": (52 * k, 10 * k + w, -20 * k), "FR": (44 * k, 14 * k - w, -20 * k), "HL": (-58 * k, -14 * k, -40 * k), "HR": (-50 * k, -22 * k, -40 * k)}
    return p


def clip_land(t):
    hit = Pose(dy=-0.5, dz=0.1, hips=6, chest=-6, neck=-20, head=16, jaw=4, tail=(-8, 0), paws={"FL": (0.25, 0, 0), "FR": (0.18, 0, 0), "HL": (0.2, 0, 0), "HR": (0.12, 0, 0)})
    return keys([(0, add(hit, dy=-0.16, chest=-9, tail=(-12, 0)), ""), (0.12, hit, "los"), (0.45, add(LOW, dy=-0.36), "weich"), (0.9, STAND, "weich")])(t)


STUN = Pose(dy=-0.3, hips=4, chest=-7, neck=-26, head=-6, jaw=-2, tail=(-5, 3), paws={"FL": (0.22, 0, 0), "FR": (-0.02, 0, 0)})


def clip_stunned(t):
    a = math.tau * t / 1.4
    return add(STUN, dy=-0.3 + 0.03 * math.sin(a), roll=5 * math.sin(a), head_yaw=16 * math.sin(a), neck_yaw=8 * math.sin(a + 0.6), chest=-7 + 2 * math.sin(a * 2), tail=(-5, 6 * math.sin(a)))


def swipe(side):
    s = 1.0 if side == "L" else -1.0
    leg, other = ("FL", "FR") if side == "L" else ("FR", "FL")
    ready = Pose(dy=-0.12, dz=-0.14, hips=-3, chest=11, neck=-4, head=4, jaw=-4, chest_yaw=16 * s, neck_yaw=-10 * s, roll=-4 * s, tail=(5, -8 * s),
                 paws={leg: (0.1, 0.95, 40), other: (0.06, 0, 0)}, extra={f"{leg}_Up": [(ROLL, 0), (UP, 34 * s)]})
    strike = Pose(dy=-0.26, dz=0.2, hips=2, chest=-6, neck=-12, head=10, jaw=-10, chest_yaw=-22 * s, neck_yaw=10 * s, roll=5 * s, tail=(3, 12 * s),
                  paws={leg: (0.62, 0.3, 12), other: (0.0, 0, 0)}, extra={f"{leg}_Up": [(ROLL, 0), (UP, -46 * s)]})
    done = add(strike, chest_yaw=-16 * s, paws={leg: (0.3, 0.0, 0)}, extra={f"{leg}_Up": [(ROLL, 0), (UP, -14 * s)]})
    return keys([(0, STAND, ""), (0.62, ready, "weich"), (0.74, ready, "grade"), (0.88, strike, "hau"), (1.1, done, "los"), (1.5, STAND, "weich")])


def clip_slam(t):
    rear = Pose(dy=0.12, dz=-0.3, hips=38, spine=6, chest=8, neck=-18, head=-6, jaw=-10, tail=(4, 0),
                paws={"FL": (0.0, 1.35, 30), "FR": (-0.05, 1.3, 30), "HL": (0.12, 0, 0), "HR": (0.08, 0, 0)})
    hit = Pose(dy=-0.42, dz=0.12, hips=3, chest=-9, neck=-14, head=14, jaw=-6, tail=(-9, 0), paws={"FL": (0.3, 0, 0), "FR": (0.24, 0, 0), "HL": (0.12, 0, 0), "HR": (0.06, 0, 0)})
    return keys([(0, STAND, ""), (0.3, add(LOW, dy=-0.25), "weich"), (0.85, rear, "weich"), (1.05, add(rear, dy=0.15), "weich"), (1.22, hit, "hau"), (1.5, add(hit, dy=-0.38), "weich"), (2.0, STAND, "weich")])(t)


def clip_hit(t):
    ouch = Pose(dy=-0.16, dz=-0.16, chest=6, neck=14, head=12, jaw=-12, head_yaw=26, neck_yaw=14, roll=7, tail=(8, 14), paws={"FL": (0.0, 0.14, -20)})
    return keys([(0, STAND, ""), (0.1, ouch, "los"), (0.3, add(ouch, head_yaw=-12, neck_yaw=-6, roll=-3, paws={"FL": (0, 0, 0)}), "weich"), (0.7, STAND, "weich")])(t)


def clip_perch(t):
    a = math.tau * t / 2.4
    return Pose(dy=-0.44 + 0.015 * math.sin(a), hips=2, chest=-6, neck=-30, head=2, jaw=8 - 5 * math.sin(a), head_yaw=14 * math.sin(a), tail=(-4, 16 * math.sin(a * 2)),
                paws={"FL": (-0.08, 0, 0), "FR": (-0.16, 0, 0), "HL": (0.34, 0, 0), "HR": (0.28, 0, 0)})


def clip_fall(t):
    a = math.tau * t / 0.5
    p = Pose(chest=8, neck=16, head=10, jaw=-14, tail=(8, 20 * math.sin(a)), roll=10 * math.sin(a * 0.5))
    p.free = {"FL": (35 + 25 * math.sin(a), -30, 10), "FR": (35 - 25 * math.sin(a), -30, 10), "HL": (20 * math.sin(a + 1), 25, 0), "HR": (-20 * math.sin(a + 1), 25, 0)}
    return p


def clip_limp(t):
    """Phase 3: angeschlagen, zieht das linke Vorderbein nach."""
    a = math.tau * t / 1.7
    paws = gait(t, 1.7, {"HL": 0.0, "FL": 0.25, "HR": 0.5, "FR": 0.75}, 0.6, 0.12, 0.7)
    paws["FL"] = (paws["FL"][0] * 0.6 + 0.05, paws["FL"][1] * 0.4, paws["FL"][2])
    return Pose(dy=-0.2 + 0.035 * math.sin(a * 2), neck=-22 + 3 * math.sin(a), head=8, jaw=2, chest_yaw=5 * math.sin(a), roll=5 * math.sin(a), chest=-3 + 3 * math.sin(a), tail=(-4, 7 * math.sin(a)), paws=paws)


def clip_collapse(t):
    knees = Pose(dy=-0.34, dz=0.1, hips=8, spine=-4, chest=-13, neck=-14, head=6, jaw=-10, roll=4, paws={"FL": (-0.2, 0, -30), "FR": (0.35, 0, 0)})
    down = Pose(dy=-0.72, dz=0.14, hips=2, chest=-3, neck=-22, head=-8, jaw=6, roll=9, tail=(-10, 0), neck_yaw=10,
                paws={"FL": (0.42, 0, 0), "FR": (0.5, 0, 0), "HL": (0.4, 0, 0), "HR": (0.3, 0, 0)})
    up = add(ROAR_UP, dy=-0.1, roll=-5)
    p = keys([(0, STAND, ""), (0.4, up, "los"), (1.1, add(up, jaw=-16, roll=5), "weich"), (1.6, knees, "hau"), (2.1, add(knees, dy=-0.4, neck=-4), "weich"), (2.7, down, "hau"), (3.2, add(down, neck=-27, jaw=9), "weich")])(t)
    return add(p, head_yaw=4 * math.sin(t * 31) * max(0, 1 - t / 2.2))


CLIPS = {
    "Statue": (0.2, lambda t: STATUE),
    "Awaken": (4.4, clip_awaken),      # brüllt ab 2,8 s
    "Idle": (2.4, clip_idle),
    "Walk": (1.2, clip_walk),          # 1,09 m je Sekunde bei Tempo 1 (Schritt 0,72 m in 0,66 * 1,2 s: 0,91 m/s)
    "Run": (0.56, clip_run),           # 4,5 m/s
    "Limp": (1.7, clip_limp),
    "Roar": (1.7, clip_roar),
    "Crouch": (0.9, clip_crouch),
    "Leap": (0.6, clip_leap),
    "Land": (0.9, clip_land),
    "Stunned": (1.4, clip_stunned),
    "SwipeL": (1.5, swipe("L")),       # trifft bei 0,86 s
    "SwipeR": (1.5, swipe("R")),
    "Slam": (2.0, clip_slam),          # trifft bei 1,22 s
    "Hit": (0.7, clip_hit),
    "Perch": (2.4, clip_perch),
    "Fall": (0.5, clip_fall),
    "Collapse": (3.2, clip_collapse),
}


def main():
    src, dst = sys.argv[sys.argv.index("--") + 1:][:2]
    ob = load_model(src)
    veins(ob)
    arm = build_armature()
    skin(ob, arm)
    bpy.context.view_layer.objects.active = arm
    for name, (seconds, pose_at) in CLIPS.items():
        write(arm, name, seconds, pose_at)
    arm.animation_data.action = bpy.data.actions["Idle"]
    bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_animations=True, export_animation_mode="ACTIONS",
                              export_force_sampling=True, export_frame_step=1, export_image_format="JPEG", export_image_quality=88,
                              export_skins=True, export_yup=True, export_apply=False)
    print("exportiert:", dst, "%.1f MB" % (os.path.getsize(dst) / 1e6))


main()
