"""Meshy-Falter für scripts/butterfly.gd vorbereiten.

blender -b -P tools/blender/split_butterfly.py -- <eingabe.glb> <ausgabe.glb> [spannweite_m] [dreiecke]

Dreht das Modell so, dass die Flügel waagrecht liegen (Kopf nach +z, oben +y), verkleinert
es auf die Spannweite, reduziert die Dreiecke und teilt es in drei Objekte: Body, WingL
(x < 0) und WingR (x > 0). Ursprung aller drei ist die Körperachse, so drehen die Flügel
im Spiel um z wie ein Scharnier. Textur wird auf 1024 px verkleinert.
"""
import sys
import bpy
import bmesh
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:]
src, dst = argv[0], argv[1]
span = float(argv[2]) if len(argv) > 2 else 0.18
tris = int(argv[3]) if len(argv) > 3 else 6000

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
bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

# Achsen bestimmen: dünnste Ausdehnung = Flügelnormale, breiteste = Spannweite
co = [v.co.copy() for v in obj.data.vertices]
lo = Vector((min(c[i] for c in co) for i in range(3)))
hi = Vector((max(c[i] for c in co) for i in range(3)))
size = hi - lo
order = sorted(range(3), key=lambda i: size[i])
thin, mid, wide = order[0], order[1], order[2]
print("Größe", tuple(size), "dünn", thin, "breit", wide)
# Zielachsen (Blender, z oben): Spannweite -> x, Länge (Kopf-Schwanz) -> y, Normale -> z
rot = Matrix.Identity(3)
cols = [None, None, None]
cols[0] = [0, 0, 0]; cols[0][wide] = 1
cols[1] = [0, 0, 0]; cols[1][mid] = 1
cols[2] = [0, 0, 0]; cols[2][thin] = 1
rot = Matrix((cols[0], cols[1], cols[2]))
if rot.determinant() < 0:
    rot[2] = -rot[2]   # Oberseite (im Meshy-Bild zur Kamera) nach oben
# Kopf (im Meshy-Bild oben) nach -y in Blender = +z in Godot, Flügel bleiben oben
rot = Matrix.Rotation(3.14159265, 3, "Z") @ rot
center = (lo + hi) * 0.5
obj.data.transform(Matrix.Translation(-center))
obj.data.transform(rot.to_4x4())
# Kopf zeigt im Meshy-Bild nach oben (+mid). Fühler = das schmale Ende mit größter Länge.
k = span / size[wide]
obj.data.transform(Matrix.Scale(k, 4))

# Dreiecke reduzieren
face_count = len(obj.data.polygons)
if face_count > tris:
    mod = obj.modifiers.new("dec", "DECIMATE")
    mod.ratio = tris / face_count
    bpy.ops.object.modifier_apply(modifier=mod.name)

# Körpermitte (x) aus den Vertices nahe der Längsachse
xs = sorted(v.co.x for v in obj.data.vertices)
body_half = span * 0.035


def split(name, test):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bm = bmesh.from_edit_mesh(obj.data)
    for f in bm.faces:
        f.select = test(f.calc_center_median())
    bmesh.update_edit_mesh(obj.data)
    bpy.ops.mesh.separate(type="SELECTED")
    bpy.ops.object.mode_set(mode="OBJECT")
    part = [o for o in bpy.context.selected_objects if o != obj][0]
    part.name = name
    part.data.name = name
    return part


split("WingL", lambda c: c.x < -body_half)
split("WingR", lambda c: c.x > body_half)
obj.name = "Body"
obj.data.name = "Body"

for img in bpy.data.images:
    if img.size[0] > 1024:
        img.scale(1024, 1024)

bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_image_format="JPEG",
    export_jpeg_quality=85, export_yup=True)
print("fertig", dst, "Dreiecke vorher", face_count)
