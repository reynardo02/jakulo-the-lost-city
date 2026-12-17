# Meshy-Rohmodell spieltauglich machen: Decimate, Origin unten Mitte, Größe in Metern,
# Texturen verkleinern, GLB exportieren.
#   blender -b --factory-startup -P tools/blender/clean_meshy_prop.py -- <in.glb> <out.glb> <dreiecke> <achse> <meter> [textur_px]
# <achse>: height (Höhe) oder length (längste waagrechte Seite).
import sys

import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
src, dst, target_tris, axis, meters = args[0], args[1], int(args[2]), args[3], float(args[4])
tex_px = int(args[5]) if len(args) > 5 else 1024

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
bpy.ops.object.select_all(action="DESELECT")
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1:
    bpy.ops.object.join()
obj = bpy.context.view_layer.objects.active
# Eltern (leere Knoten des GLB) loswerden, Transformation einbacken
bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
if tris > target_tris:
    mod = obj.modifiers.new("Decimate", "DECIMATE")
    mod.ratio = target_tris / tris
    bpy.ops.object.modifier_apply(modifier=mod.name)
print("Dreiecke: %d -> %d" % (tris, sum(len(p.vertices) - 2 for p in obj.data.polygons)))

# Größe und Origin (Blender: z oben)
vs = [v.co for v in obj.data.vertices]
lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
size = hi - lo
k = meters / (size.z if axis == "height" else max(size.x, size.y))
shift = Vector(((lo.x + hi.x) / 2.0, (lo.y + hi.y) / 2.0, lo.z))
for v in obj.data.vertices:
    v.co = (v.co - shift) * k
print("Größe (m): %.2f x %.2f x %.2f" % tuple(size * k))

# Texturen verkleinern
for img in bpy.data.images:
    if img.size[0] > tex_px:
        img.scale(tex_px, tex_px)

# Optional: Grundfarbe aufhellen/umfärben (Faktoren r,g,b), z. B. 1.7,1.6,1.45 für zu dunkle Rinde
if len(args) > 6:
    import numpy as np
    tint = np.array([float(x) for x in args[6].split(",")] + [1.0], dtype=np.float32)
    for mat in obj.data.materials:
        bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        link = bsdf.inputs["Base Color"].links if bsdf else []
        if link and link[0].from_node.type == "TEX_IMAGE":
            img = link[0].from_node.image
            px = np.empty(len(img.pixels), dtype=np.float32)
            img.pixels.foreach_get(px)
            px = np.clip(px.reshape(-1, 4) * tint, 0.0, 1.0).ravel()
            img.pixels.foreach_set(px)
            img.update()
            print("Grundfarbe getönt:", img.name, args[6])

bpy.ops.object.select_all(action="DESELECT")
obj.select_set(True)
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", use_selection=True,
    export_image_format="JPEG", export_jpeg_quality=88)
print("exportiert:", dst)
