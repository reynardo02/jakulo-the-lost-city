"""blender --background --factory-startup --python blender/portal_stone.py"""
from math import cos, sin
from pathlib import Path
from random import Random

import bpy

out = Path(__file__).resolve().parents[1] / "assets"
rng = Random(260)
rand = rng.uniform
verts, faces = [], []


def block(x, z, bottom, width, depth, height, rough=True):
    # Horizontal geschichteter Fels mit schrägen Bruchflächen und verwitterten Kanten.
    angle = rand(-.17, .17) if rough else 0
    cut = rand(.14,.37) if rough else .035
    outline = [(-1+cut,-1),(1-cut,-1),(1,-1+cut),(1,1-cut),
               (1-cut,1),(-1+cut,1),(-1,1-cut),(-1,-1+cut)]
    lean = rand(-.14,.14) if rough else 0
    levels = [(0,.86),(.16,1),(.72,.97),(1,.72)] if rough else [(0,1),(1,1)]
    for i, (h, scale) in enumerate(levels):
        loop = []
        for u,v in outline:
            radius = scale * (rand(.92,1.08) if rough else 1)
            a = width*.5*(u*radius+lean*h)
            b = depth*.5*v*radius
            y = bottom+height*(h+(rand(-.055,.055) if rough else 0))
            loop.append(len(verts))
            verts.append((x+a*cos(angle)-b*sin(angle),-z+a*sin(angle)+b*cos(angle),y))
        if i:
            for j in range(len(loop)):
                faces.append((prev[j-1],prev[j],loop[j],loop[j-1]))
        else:
            faces.append(tuple(reversed(loop)))
        prev = loop
    faces.append(tuple(loop))


def save(name, bevel):
    path = out / (name+".glb")
    mesh = bpy.data.meshes.new(path.stem)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(path.stem, mesh)
    bpy.context.collection.objects.link(obj)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    mod = obj.modifiers.new("Kanten","BEVEL")
    mod.width = bevel
    mod.segments = 2
    mod.use_clamp_overlap = False
    bpy.ops.export_scene.gltf(filepath=str(path), use_selection=True, export_apply=True,
                              export_format="GLB", export_animations=False)
    verts.clear()
    faces.clear()


# Der alte, verzierte Steinrahmen bleibt von beiden Seiten sichtbar.
for side in [-1,1]:
    for k in range(5):
        block(side*(2.47+.09*sin(k)),0,k*.93-.22,1.73,rand(1.72,2.26),1.35)
    for k in range(3):
        block(side*2.83,0,k*.97-.24,1.36,2.55,1.36)
    for z in [-1,1]:
        for j in range(4):
            block(side*rand(1.78,3.1),z*rand(.83,1.18),-.15,rand(.63,1.06),.91,rand(.47,1.06))
for j in range(-2,3):
    block(j*1.07,0,4.12,1.57,1.76,rand(.91,1.38))
block(0,0,4.95,2.3,1.47,.84)
save("ruins/portal_crag",.036)

for k in range(4):
    for j in [-1,1]:
        block(j*.78,0,k*1.03-.27,2.04,rand(1.7,2.24),rand(1.48,1.82))
for j in [-1,1]:
    block(0,j*.9,-.21,2.14,1.11,1.25)
save("ruins/portal_wing",.045)

# Ausgangspunkt am Treppenfuß. 80 Stufen mit 21 cm Steigung und 25 cm Auftritt.
for i in range(80):
    z = -(i+.5)*.25
    top = (i+1)*.21
    for j in [-1,0,1]:
        block(j*1.86,z,top-.33,1.855,.29,.33,False)
    for sign in [-1,1]:
        block(sign*3.13,z,top-.63,.72,.28,1.02,False)
    if i%4 == 0:
        block(0,z-.375,-.2,6.83,1.01,top+.12,False)
block(0,-23.7,0,10.6,7.5,16.47,False)
for i in range(6):
    for j in range(7):
        block((j-3)*1.57,-20.625-i*1.25,16.45,1.565,1.245,.35,False)
save("temple/summit_stairs",.013)
