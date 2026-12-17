"""Skelett und Animationen für den Meshy-Jaguar (assets/animals/jaguar.glb).

Aufruf:  blender -b --python tools/blender/rig_jaguar.py -- <eingabe.glb> <ausgabe.glb> [<datei.blend>]
Eingabe ist das unbewegte Meshy-GLB (31 000 Dreiecke, ohne Skelett). Mit dem dritten Argument
wird zusätzlich die Blender-Datei gespeichert (liegt im Repo als blender/jaguar_rig.blend).

Baut ein Vierbeiner-Skelett (Becken, 3 Rückenwirbel, Hals, Kopf, 5 Schwanzglieder, je Bein
Oberarm/-schenkel, Unterarm/-schenkel, Pfote), gewichtet das Mesh selbst nach Abstand zu den
Knochen (ohne Bone-Heat, das scheitert an Meshy-Netzen) und legt diese Animationen an:
Idle (Atmen, Schwanz), Walk (Kreuzgang, Schleife), Crouch (ducken zum Sprung, hält am Ende),
Leap (gestreckt im Flug), Recover (Landen, Hinterteil federt).
Modell-Koordinaten wie im GLB: Kopf bei +z, Rücken +y, Füße bei y = -0.525.
"""
import math
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

FPS = 30


def g(x, y, z):
    """glTF-Koordinaten (y oben, Kopf +z) nach Blender (z oben, Kopf -y)."""
    return Vector((x, -z, y))


# Knochen: Name, Kopf, Ende (glTF-Koordinaten), Eltern
BONES = [
    ("Root", (0, -0.525, 0.0), (0, -0.525, 0.15), None),
    ("Hips", (0, 0.14, -0.36), (0, 0.15, -0.12), "Root"),
    ("Spine", (0, 0.15, -0.12), (0, 0.16, 0.15), "Hips"),
    ("Chest", (0, 0.16, 0.15), (0, 0.2, 0.42), "Spine"),
    ("Neck", (0, 0.2, 0.42), (0, 0.32, 0.64), "Chest"),
    ("Head", (0, 0.32, 0.64), (0, 0.3, 0.96), "Neck"),
    ("Tail1", (0, 0.2, -0.45), (0, 0.13, -0.56), "Hips"),
    ("Tail2", (0, 0.13, -0.56), (0, 0.07, -0.66), "Tail1"),
    ("Tail3", (0, 0.07, -0.66), (0, 0.045, -0.77), "Tail2"),
    ("Tail4", (0, 0.045, -0.77), (0, 0.06, -0.87), "Tail3"),
    ("Tail5", (0, 0.06, -0.87), (0, 0.1, -0.97), "Tail4"),
]
for side, sx in (("L", 1.0), ("R", -1.0)):
    x = 0.12 * sx
    BONES += [
        (f"UpperArm.{side}", (x, 0.1, 0.46), (x, -0.2, 0.5), "Chest"),
        (f"Forearm.{side}", (x, -0.2, 0.5), (x, -0.45, 0.49), f"UpperArm.{side}"),
        (f"FrontPaw.{side}", (x, -0.45, 0.49), (x, -0.52, 0.6), f"Forearm.{side}"),
        (f"Thigh.{side}", (x, 0.1, -0.33), (x, -0.13, -0.19), "Hips"),
        (f"Shin.{side}", (x, -0.13, -0.19), (x, -0.39, -0.3), f"Thigh.{side}"),
        (f"HindPaw.{side}", (x, -0.39, -0.3), (x, -0.52, -0.15), f"Shin.{side}"),
    ]


def build_armature():
    arm_data = bpy.data.armatures.new("JaguarRig")
    arm = bpy.data.objects.new("JaguarRig", arm_data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for name, head, tail, parent in BONES:
        b = arm_data.edit_bones.new(name)
        b.head = g(*head)
        b.tail = g(*tail)
        # Rolle so, dass die lokale x-Achse zur Seite zeigt (Beugen = Drehen um x).
        b.align_roll(Vector((0, 0, 1)) if abs((b.tail - b.head).normalized().z) < 0.7 else Vector((0, -1, 0)))
        if parent:
            b.parent = arm_data.edit_bones[parent]
            b.use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


def seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
    return (a + ab * t - p).length


def allowed(bone, p):
    """Welche Knochen ein Punkt (glTF-Koordinaten) überhaupt bekommen darf."""
    x, y, z = p
    if bone == "Root":
        return False
    is_leg = any(bone.startswith(k) for k in ("UpperArm", "Forearm", "FrontPaw", "Thigh", "Shin", "HindPaw"))
    if is_leg:
        side_ok = (x > -0.015) if bone.endswith(".L") else (x < 0.015)
        front = bone.startswith(("UpperArm", "Forearm", "FrontPaw"))
        region_ok = (z > 0.12) if front else (-0.5 < z < 0.12)
        # Oberer Rumpf (Rücken) gehört nicht zu den Beinen.
        return side_ok and region_ok and y < 0.12
    if bone.startswith("Tail"):
        return z < -0.4 and y > -0.1
    if bone in ("Head", "Neck"):
        return z > 0.35
    return True


def skin(mesh_ob, arm):
    rest = {b.name: (arm.matrix_world @ b.head_local, arm.matrix_world @ b.tail_local) for b in arm.data.bones}
    groups = {name: mesh_ob.vertex_groups.new(name=name) for name, *_ in BONES if name != "Root"}
    mw = mesh_ob.matrix_world
    for v in mesh_ob.data.vertices:
        pw = mw @ v.co
        pg = (pw.x, pw.z, -pw.y)
        cands = []
        for name in groups:
            if not allowed(name, pg):
                continue
            d = seg_dist(pw, *rest[name])
            cands.append((d, name))
        if not cands:
            cands = [(seg_dist(pw, *rest["Spine"]), "Spine")]
        cands.sort()
        best = cands[:3]
        ws = [1.0 / (d ** 4 + 1e-6) for d, _ in best]
        total = sum(ws)
        for (d, name), w in zip(best, ws):
            if w / total > 0.02:
                groups[name].add([v.index], w / total, "REPLACE")
    mod = mesh_ob.modifiers.new("Armature", "ARMATURE")
    mod.object = arm
    mesh_ob.parent = arm


# ---------- Animationen ----------

def rot(pb, axis_world, deg):
    """Pose-Drehung eines Knochens um eine Weltachse (Ruhelage), in Grad."""
    m = pb.bone.matrix_local.to_3x3()
    axis = (m.inverted() @ Vector(axis_world)).normalized()
    return Quaternion(axis, math.radians(deg))


SIDE = (-1, 0, 0)  # Beugen: + schwingt nach unten zeigende Knochen nach vorn, hebt Hals/Kopf
UP = (0, 0, 1)     # Kopf/Schwanz seitlich


def key_pose(arm, frame, pose, loc=None):
    """pose: {Knochen: [(achse, grad), ...]}; loc: {Knochen: Vector (Blender)}"""
    for pb in arm.pose.bones:
        q = Quaternion()
        for axis, deg in pose.get(pb.name, []):
            q = rot(pb, axis, deg) @ q
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = q
        pb.keyframe_insert("rotation_quaternion", frame=frame)
        if pb.name in ("Root", "Hips"):
            off = (loc or {}).get(pb.name, Vector())
            pb.location = pb.bone.matrix_local.to_3x3().inverted() @ off
            pb.keyframe_insert("location", frame=frame)


def new_action(arm, name):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    arm.animation_data_create()
    arm.animation_data.action = act
    return act


def tail_wave(t, amp, speed=1.0):
    return {f"Tail{i}": [(UP, amp * math.sin(math.tau * speed * t - i * 0.6)), (SIDE, -4.0 * i * 0.3)] for i in range(1, 6)}


def merge(*poses):
    out = {}
    for p in poses:
        for k, v in p.items():
            out.setdefault(k, []).extend(v)
    return out


def make_idle(arm):
    new_action(arm, "Idle")
    n = 60
    for f in range(0, n + 1, 5):
        t = f / n
        breath = math.sin(math.tau * t)
        pose = merge(
            {"Chest": [(SIDE, 1.5 * breath)], "Neck": [(SIDE, -1.5 * breath), (UP, 6 * math.sin(math.tau * t))],
             "Head": [(UP, 4 * math.sin(math.tau * t + 1))]},
            tail_wave(t, 10),
        )
        key_pose(arm, f + 1, pose)


def leg_cycle(phase):
    """Winkel (Grad) für Oberteil, Mittelteil, Pfote eines Beins bei Gangphase 0..1."""
    a = math.tau * phase
    swing = math.sin(a)              # +1 = vorn
    lift = max(0.0, math.cos(a))     # in der Luft, wenn das Bein nach vorn schwingt
    return swing, lift


def make_walk(arm):
    new_action(arm, "Walk")
    n = 30  # 1 s pro Schritt-Zyklus
    offsets = {"Hind.L": 0.0, "Front.L": 0.25, "Hind.R": 0.5, "Front.R": 0.75}
    for f in range(0, n + 1, 2):
        t = f / n
        pose = {}
        for leg, off in offsets.items():
            swing, lift = leg_cycle(t + off)
            side = leg[-1]
            if leg.startswith("Front"):
                pose[f"UpperArm.{side}"] = [(SIDE, 24 * swing)]
                pose[f"Forearm.{side}"] = [(SIDE, -38 * lift)]
                pose[f"FrontPaw.{side}"] = [(SIDE, 30 * lift)]
            else:
                pose[f"Thigh.{side}"] = [(SIDE, 22 * swing)]
                pose[f"Shin.{side}"] = [(SIDE, 30 * lift)]
                pose[f"HindPaw.{side}"] = [(SIDE, -25 * lift)]
        bob = math.sin(math.tau * 2 * t)
        pose = merge(pose, {
            "Spine": [(UP, 3 * math.sin(math.tau * t))],
            "Chest": [(UP, -3 * math.sin(math.tau * t))],
            "Neck": [(SIDE, 2 * bob)],
            "Head": [(SIDE, -2 * bob)],
        }, tail_wave(t, 12))
        key_pose(arm, f + 1, pose, {"Hips": Vector((0, 0, 0.012 * bob))})


def crouch_pose(k):
    return {
        "UpperArm.L": [(SIDE, -42 * k)], "UpperArm.R": [(SIDE, -42 * k)],
        "Forearm.L": [(SIDE, 78 * k)], "Forearm.R": [(SIDE, 78 * k)],
        "FrontPaw.L": [(SIDE, -36 * k)], "FrontPaw.R": [(SIDE, -36 * k)],
        "Thigh.L": [(SIDE, 40 * k)], "Thigh.R": [(SIDE, 40 * k)],
        "Shin.L": [(SIDE, -70 * k)], "Shin.R": [(SIDE, -70 * k)],
        "HindPaw.L": [(SIDE, 30 * k)], "HindPaw.R": [(SIDE, 30 * k)],
        "Neck": [(SIDE, -16 * k)], "Head": [(SIDE, 6 * k)],
    }


def make_crouch(arm):
    new_action(arm, "Crouch")
    n = 18
    for f in range(0, n + 1, 2):
        k = math.sin(min(f / 12, 1.0) * math.pi / 2)
        t = f / n
        pose = merge(crouch_pose(k), {f"Tail{i}": [(UP, 18 * math.sin(math.tau * 2.5 * t - i * 0.7)), (SIDE, -6.0 * i * 0.3 * k)] for i in range(1, 6)})
        key_pose(arm, f + 1, pose, {"Root": Vector((0, 0, -0.13 * k))})


def make_leap(arm):
    new_action(arm, "Leap")
    n = 18
    for f in range(0, n + 1, 2):
        k = math.sin(min(f / 6, 1.0) * math.pi / 2)
        pose = {
            "UpperArm.L": [(SIDE, 60 * k)], "UpperArm.R": [(SIDE, 55 * k)],
            "Forearm.L": [(SIDE, 15 * k)], "Forearm.R": [(SIDE, 20 * k)],
            "FrontPaw.L": [(SIDE, 25 * k)], "FrontPaw.R": [(SIDE, 25 * k)],
            "Thigh.L": [(SIDE, -55 * k)], "Thigh.R": [(SIDE, -50 * k)],
            "Shin.L": [(SIDE, -25 * k)], "Shin.R": [(SIDE, -25 * k)],
            "HindPaw.L": [(SIDE, -35 * k)], "HindPaw.R": [(SIDE, -35 * k)],
            "Neck": [(SIDE, -10 * k)], "Head": [(SIDE, 8 * k)],
            "Chest": [(SIDE, -6 * k)], "Hips": [(SIDE, 6 * k)],
        }
        pose = merge(pose, {f"Tail{i}": [(SIDE, -5.0 * k)] for i in range(1, 6)})
        key_pose(arm, f + 1, pose)


def make_recover(arm):
    new_action(arm, "Recover")
    n = 24
    for f in range(0, n + 1, 2):
        t = f / n
        k = math.exp(-t * 3.0) * math.cos(t * 6.0)
        pose = merge(crouch_pose(0.6 * max(k, 0.0) + 0.15), tail_wave(t, 15, 1.5))
        key_pose(arm, f + 1, pose, {"Root": Vector((0, 0, -0.1 * max(k, 0.0) - 0.02))})


def main():
    argv = sys.argv[sys.argv.index("--") + 1:]
    src, dst = argv[0], argv[1]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS
    bpy.ops.import_scene.gltf(filepath=src)
    mesh_ob = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]
    mesh_ob.name = "Jaguar"
    arm = build_armature()
    skin(mesh_ob, arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="POSE")
    for maker in (make_idle, make_walk, make_crouch, make_leap, make_recover):
        maker(arm)
    arm.animation_data.action = bpy.data.actions["Idle"]
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.export_scene.gltf(
        filepath=dst, export_format="GLB", export_animations=True, export_animation_mode="ACTIONS",
        export_force_sampling=True, export_frame_step=1, export_image_format="AUTO",
        export_skins=True, export_yup=True, export_apply=False,
    )
    if len(argv) > 2:
        bpy.ops.file.pack_all()
        bpy.ops.wm.save_as_mainfile(filepath=argv[2])
    print("exportiert:", dst, [a.name for a in bpy.data.actions])


main()
