import bpy
import math
import random
from pathlib import Path

# blender --background --factory-startup --python tools/blender/inside_temple.py
out = Path(__file__).resolve().parents[2] / "assets/temple/inside"
out.mkdir(exist_ok=True)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()
random.seed(714)
mats = []
for name, color in zip(("Basalt", "Kalk", "Moos", "Schatten", "Gold", "Jade", "Glut"),
                       ("777163", "ab9774", "888f77", "232f31", "dc9538", "17dfc4", "ffca53")):
    mat = bpy.data.materials.new(name)
    rgb = tuple((x / 255)**2.2 for x in bytes.fromhex(color))
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*rgb, 1)
    shader.inputs["Metallic"].default_value = .55 if name == "Gold" else .05
    shader.inputs["Roughness"].default_value = .35 if name == "Gold" else .82
    if name in ("Jade", "Glut"):
        shader.inputs["Emission Color"].default_value = (*rgb, 1)
        shader.inputs["Emission Strength"].default_value = 2
    mats.append(mat)


def part(x, y, z, w, d, h, m, angle=0, sides=0):
    if sides:
        bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=0.5, depth=1)
    else:
        bpy.ops.mesh.primitive_cube_add(size=1)
    obj = bpy.context.object
    obj.location = x, y, z
    obj.scale = w, d, h
    obj.rotation_euler.z = angle
    obj.data.materials.append(mats[m])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bevel = obj.modifiers.new("Kanten", "BEVEL")
    bevel.width = min(.055, min(w, d, h)*.2)
    bevel.harden_normals = True
    bpy.ops.object.modifier_apply(modifier=bevel.name)


def export(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.join()
    bpy.context.scene.cursor.location = (0, 0, 0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.context.object.name = name
    bpy.ops.export_scene.gltf(filepath=str(out / (name + ".glb")), export_format="GLB")
    bpy.ops.object.delete()


for row in range(10):
    widths = [1, 2, 1] if row % 2 else [2, 2]
    start = -2
    for width in widths:
        part(start+width/2, 0, .4+row*.8, width, random.uniform(.76, .86), .8, random.choice([0, 0, 1, 2]))
        start += width
for z in (4.85, 5.85):
    part(0, 0, z, 4, 1.15, .22, 1)
for i in range(4):
    x = i-1.5
    for side in (-1, 1):
        for j in range(3):
            part(x+.21*(j-1), side*.45, 5.14+j*.21, .24, .18, .24, 4)
        part(x, side*.47, 5.35, .96, .08, .69, 3)
        part(x+.21, side*.53, 5.15, .16, .09, .16, 5)
for z, w, h, m in [(.26, 1.14, .52, 0), (.59, 1.03, .14, 1), (6.1, 1.06, .12, 4)]:
    part(0, 0, z, 4, w, h, m)
export("frieze")

for i in range(4):
    for j in range(4):
        part(i-1.5, j-1.5, -.25, 1, 1, .5, random.choice([0, 1, 2]))
export("paving")

for z, w, h, m in [(3.9, 1, 7.8, 0), (.35, 1.6, .7, 1), (.8, 1.35, .2, 4),
                   (6, 1.4, .45, 1), (6.4, 1.7, .35, 4), (7.25, 2, 1.4, 0)]:
    part(0, 0, z, w, w, h, m)
for s in (-1, 1):
    part(.32*s, -.51, 2.45, .08, .08, 3, 5)
    part(.39*s, -.59, 5, .76, .48, 1.4, 1)
    part(.39*s, -.84, 5, .55, .16, .43, 3)
    part(.35*s, -.93, 5, .18, .1, .24, 5)
    part(.42*s, -.83, 5.48, .85, .43, .22, 4)
    part(.38*s, -.84, 4.24, .18, .25, .48, 1)
part(0, -.87, 4.72, .29, .45, .68, 4)
for s in (-1, 1):
    for i in range(3):
        part(s*(.55+i*.14), -.63, 5.71+i*.14, .19, .31, .37+i*.21, 4 if i != 1 else 5)
    part(0, 0, 2.43+s*1.28, 1.17, 1.17, .15, 4)
    part(s*.81, -.72, 4.69, .26, .24, .55, 4)
    part(s*.81, -.85, 4.7, .14, .08, .24, 5)
for i in range(4):
    part(0, -.55, 1.65+i*.54, .39, .16, .39, 4)
    part(0, -.65, 1.65+i*.54, .22, .1, .22, 3)
part(0, -.83, 4.39, .63, .29, .16, 3)
export("guardian")

# Die Oberseite bleibt exakt bei z=0. Godot liest daraus den begehbaren Umriss.
def slab(points, z, thickness, scale, material):
    n = len(points)
    vertices = [(x*scale, y*scale, level) for level in (z-thickness, z) for x, y in points]
    faces = [tuple(reversed(range(n))), tuple(range(n, 2*n))]
    for i in range(n):
        j = (i+1) % n
        faces.append((i, j, j+n, i+n))
    mesh = bpy.data.meshes.new("Quader")
    mesh.from_pydata(vertices, [], faces)
    obj = bpy.data.objects.new("Stein", mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    mesh.materials.append(mats[material])


def bridge(name, outline, bend=False):
    slab(outline, -.35, .43, .84, 3)
    slab(outline, -.31, .12, .96, 4)
    slab(outline, 0, .32, 1, 1)
    for (x, y), (u, v) in zip(outline, outline[1:] + outline[:1]):
        length = math.hypot(u-x, v-y)
        a = math.atan2(v-y, u-x)
        for k, width, material in [(.94, .06, 4), (.87, .04, 5)]:
            part(k*(x+u)/2, k*(y+v)/2, .009, length*k, width, .024, material, a)
    # Sonnenrose und zwei in den Stein eingelegte Wegmarken.
    for r, h, m in [(1.18, .018, 4), (1.02, .03, 3), (.54, .04, 4), (.34, .05, 5)]:
        part(0, 0, h/2, r, r, h, m, sides=12)
    for i in range(12):
        a = i*math.pi/6
        part(.39*math.cos(a), .39*math.sin(a), .033, .16, .08, .022, 6 if i%3 == 0 else 4, a)
    for a in [-math.pi/2, 0 if bend else math.pi/2]:
        for d in [.83, 1.16, 1.49]:
            part(d*math.cos(a), d*math.sin(a), .019, .145, .145, .04, 5, a+math.pi/4)
    export(name)


bridge("span", [(-1.48,-2), (1.48,-2), (.89,-.48), (.89,.48),
                (1.48,2), (-1.48,2), (-.89,.48), (-.89,-.48)])
bridge("sun_disc", [(-.95,-2), (.95,-2), (2,-.95), (2,.95),
                    (.95,2), (-.95,2), (-2,.95), (-2,-.95)])
bridge("elbow", [(-1.05,-2), (1.05,-2), (1.05,-1.05), (2,-1.05),
                 (2,1.05), (-.45,1.05), (-1.05,.45)], True)
bridge("kite", [(-.82,-2), (.82,-2), (1.86,0), (.82,2), (-.82,2), (-1.86,0)])

# Gefiederte Schlangenköpfe wachen an den Seitenwänden über dem Abgrund.
for z, w, d, m in [(0,2.4,1.6,0), (.6,2.15,1.7,1), (1.2,2.6,1.8,0), (1.65,2.85,1.95,4)]:
    part(0, 0, z, w, d, .57, m)
for s in (-1, 1):
    for i in range(5):
        part(s*(.55+i*.39), .15, 2.2-i*.23, .42, .65, 1.55, 4 if i%2 else 2)
        bpy.context.object.rotation_euler.y = s*(.12+i*.22)
        part(s*(.55+i*.39), -.19, 2.2-i*.23, .11, .08, .94, 5)
        bpy.context.object.rotation_euler.y = s*(.12+i*.22)
    part(s*.72, -.94, .91, .88, .3, .65, 3)
    part(s*.7, -1.14, .87, .5, .15, .26, 6)
    part(s*.72, -1.14, 1.28, 1.3, .4, .26, 4)
    part(s*1.25, -.59, .25, .48, .85, .86, 4)
    part(s*1.25, -1.08, .25, .22, .18, .52, 5)
    part(s*.55, -1.93, -.34, .24, .26, .79, 1)
    part(s*.34, -2.13, .32, .24, .11, .21, 3)
part(0, -1.35, .23, 1.6, 1.56, .65, 1)
part(0, -1.53, -.18, 1.55, 1.18, .15, 4)
part(0, -1.19, -.74, 1.74, 1.4, .36, 0)
part(0, -1.35, -.53, .9, .98, .09, 5)
export("serpent")

# Kreuzkulisse mit vier Rastpunkten, separate Achse für die Animation in Godot.
for z, w, h, m in [(.08, 1.16, .16, 0), (.19, 1.06, .08, 4), (.36, .92, .3, 3),
                   (.52, 1.04, .08, 4), (.63, 1.17, .15, 1), (.719, 1.1, .035, 3)]:
    part(0, 0, z, w, w, h, m)
for s in (-1, 1):
    for t in (-1, 1):
        part(s*.37, t*.37, .36, .21, .21, .29, 1)
        part(s*.304, t*.304, .763, .427, .427, .08, 4)
        part(s*.304, t*.304, .802, .373, .373, .047, 0)
        part(s*.304, t*.304, .83, .123, .123, .04, 5, math.pi/4)
    for x, y in ((s*.46, 0), (0, s*.46)):
        part(x, y, .747, .105, .105, .04, 6, math.pi/4)
    part(0, s*.47, .36, .27, .05, .24, 4)
    part(0, s*.503, .36, .14, .04, .14, 5)
part(0, 0, .76, .35, .35, .12, 4, sides=12)
export("lever_base")

# Obsidianhebel mit beschlagenem Quergriff.
for z, w, h, m in [(0, .24, .22, 3), (.38, .135, .72, 4), (.4, .148, .36, 3),
                   (.15, .2, .08, 4), (.63, .19, .07, 4), (.73, .24, .15, 4)]:
    part(0, 0, z, w, w, h, m, sides=12)
for i in range(3):
    part(0, 0, .29+i*.11, .155, .155, .027, 5, sides=12)
for x, length, radius, m in [(0, .74, .19, 3), (0, .22, .23, 4)]:
    part(x, 0, .81, radius, radius, length, m, sides=12)
    bpy.context.object.rotation_euler.y = math.pi/2
for s in (-1, 1):
    for x, r, length, m in [(.15, .2, .035, 4), (.31, .21, .06, 6),
                            (.38, .255, .09, 4), (.43, .16, .05, 5)]:
        part(s*x, 0, .81, r, r, length, m, sides=12)
        bpy.context.object.rotation_euler.y = math.pi/2
part(0, -.12, .81, .125, .05, .125, 6)
export("lever_arm")

# Sonnenscheibe als Druckstein der verborgenen Kammer.
for z, w, h, m in [(.9, 1.04, .24, 0), (1.03, .86, .08, 4),
                   (1.09, .74, .08, 3), (1.15, .32, .1, 5)]:
    part(0, 0, z, w, w, h, m, sides=16)
for i in range(8):
    a = i*math.pi/4
    part(.27*math.cos(a), .27*math.sin(a), 1.16, .14, .07, .06, 4, a)
export("dial")

part(0, 0, 3, 4, .6, 6, 3)
for i in range(8):
    part((i-3.5)*.49, -.3, 3, .46, .23, 5.95, 0)
for z in (.3, 5.7):
    part(0, -.42, z, 4, .15, .26, 4)
    for i in range(9):
        part((i-4)*.43, -.51, z, .24, .07, .18, 3)
for s in (-1, 1):
    part(1.86*s, -.44, 3, .11, .13, 5.2, 4)
    for j in range(3):
        part(0, -.44, 3+s*(1.85+j*.25), 2.45-j*.65, .14, .2, 4 if j != 1 else 1)
for y, r, m in [(-.45, 3.35, 4), (-.54, 3.15, 3), (-.62, 2.21, 4),
                (-.7, 2.02, 0), (-.78, 1.66, 3)]:
    part(0, y, 3, r, r, .14, m, sides=32)
    bpy.context.object.rotation_euler.x = math.pi/2
for i in range(24):
    a = i*math.pi/12
    for radius, y, w, h, m in [(1.33, -.65, .23, .36, 4 if i%3 else 6),
                               (.94, -.8, .13, .11, 5)]:
        part(radius*math.sin(a), y, 3+radius*math.cos(a), w, .14, h, m)
        bpy.context.object.rotation_euler.y = a
for s in (-1, 1):
    part(.32*s, -.86, 3.32, .61, .22, .19, 4)
    part(.35*s, -.88, 3.1, .31, .12, .14, 6)
    part(.37*s, -.88, 2.64, .13, .15, .37, 1)
part(0, -.91, 2.98, .21, .24, .47, 4)
part(0, -.88, 2.63, .51, .16, .14, 5)
export("sun_gate")
