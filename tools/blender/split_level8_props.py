# Bereinigte Meshy-Modelle für Level 8 in bewegliche Teile trennen (nach clean_meshy_prop.py).
#   blender -b --factory-startup -P tools/blender/split_level8_props.py -- mirror <in.glb> <out.glb>
#   blender -b --factory-startup -P tools/blender/split_level8_props.py -- gate <in.glb> <out.glb> <x0> <x1> <z1> <y>
# mirror: "Fuss" (Sockel) und "Scheibe" (Bügel, Scheibe, Kurbel), beide um die Drehachse zentriert.
# gate: "Rahmen" und "Tor". Das Tor ist alles zwischen x0 und x1, unter z1 und hinter y (Blender-Achsen).
import sys

import bmesh
import bpy

args = sys.argv[sys.argv.index("--") + 1:]
kind, src, dst = args[:3]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
obj = next(o for o in bpy.context.scene.objects if o.type == "MESH")
bpy.context.view_layer.objects.active = obj
obj.select_set(True)
bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

if kind == "mirror":
    foot = [v.co.x for v in obj.data.vertices if v.co.z < 0.5]
    axis = (min(foot) + max(foot)) / 2
    for v in obj.data.vertices:
        v.co.x -= axis
    names = ("Fuss", "Scheibe")
    test = lambda c: c.z > 0.685
else:
    x0, x1, z1, y0 = (float(a) for a in args[3:7])
    names = ("Rahmen", "Tor")
    test = lambda c: x0 < c.x < x1 and c.z < z1 and c.y > y0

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
for o in (obj, other):
    # Lose Punkte des anderen Teils würden den Kasten verfälschen
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(o.data)
    bm.free()
    vs = [v.co for v in o.data.vertices]
    print("TEIL", o.name, len(o.data.polygons), [round(f(v[i] for v in vs), 3) for i in range(3) for f in (min, max)])
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", use_selection=True,
    export_image_format="JPEG", export_jpeg_quality=88)
