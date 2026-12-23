# Bereinigte Meshy-Modelle für Level 7 in bewegliche Teile trennen (nach clean_meshy_prop.py).
#   blender -b --factory-startup -P tools/blender/split_level7_props.py -- winch <in.glb> <out.glb>
#   blender -b --factory-startup -P tools/blender/split_level7_props.py -- boots <in.glb> <out.glb>
# winch: "Gestell" und "Trommel" (Ursprung auf der Achse, dreht sich um x).
# boots: "Links" und "Rechts" (Ursprung am Knöchel, Spitze nach vorn).
import sys

import bmesh
import bpy
from mathutils import Vector

kind, src, dst = sys.argv[sys.argv.index("--") + 1:][:3]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
obj = next(o for o in bpy.context.scene.objects if o.type == "MESH")
bpy.context.view_layer.objects.active = obj
obj.select_set(True)
bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

# Blender: x quer, z oben, Godot-z = -y
AXIS_Z = 0.825


def in_drum(c):
    r = Vector((c.y, c.z - AXIS_Z)).length
    return (-0.33 < c.x < 0.41 and r < 0.26) or (c.x > 0.635 and r < 0.29) or (abs(c.x) > 0.62 and r < 0.42 and not (c.x < 0.72 and c.x > 0))


test = in_drum if kind == "winch" else (lambda c: c.x > 0.0)
names = ("Gestell", "Trommel") if kind == "winch" else ("Rechts", "Links")
bpy.ops.object.mode_set(mode="OBJECT")
for p in obj.data.polygons:
    p.select = test(p.center)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_mode(type="FACE")
bpy.ops.object.mode_set(mode="OBJECT")
for p in obj.data.polygons:
    p.select = test(p.center)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.separate(type="SELECTED")
bpy.ops.object.mode_set(mode="OBJECT")
other = next(o for o in bpy.context.selected_objects if o != obj)
obj.name, other.name = names


# Lose Punkte des anderen Teils würden Ursprung und Kasten verfälschen
for o in (obj, other):
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(o.data)
    bm.free()


def origin(o, at):
    for v in o.data.vertices:
        v.co -= at
    o.location = at


if kind == "winch":
    origin(other, Vector((0, 0, AXIS_Z)))
else:
    for o in (obj, other):
        vs = [v.co for v in o.data.vertices]
        top = [v for v in vs if v.z > max(p.z for p in vs) * 0.8]
        # Knöchel: Mitte des Schafts, Höhe vom Boden setzt lava_boots.gd
        ankle = Vector((sum(v.x for v in top) / len(top), sum(v.y for v in top) / len(top), 0))
        origin(o, ankle)
for o in (obj, other):
    vs = [v.co for v in o.data.vertices]
    print("TEIL", o.name, len(o.data.polygons), [round(f(v[i] for v in vs), 3) for i in range(3) for f in (min, max)])
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", use_selection=True,
    export_image_format="JPEG", export_jpeg_quality=88)
