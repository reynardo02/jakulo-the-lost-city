"""Blender --background --factory-startup --python blender/river_eel.py"""
from math import cos, sin, pi, exp
from pathlib import Path
import bpy
from mathutils import Vector

bpy.ops.wm.read_factory_settings(use_empty=True)
verts, faces, colors = [], [], []
back = Vector((.018, .046, .037))
flank = Vector((.23, .185, .067))
belly = Vector((.69, .58, .36))


def point(pos, tint):
    colors.append((*tint, 1))
    verts.append(pos)
    return len(verts)-1


def join(a, b, closed=True):
    for j in range(0 if closed else 1, len(a)):
        faces.append((a[j-1], b[j-1], b[j], a[j]))


def girth(t):
    return .204 * (1 - t**1.8)**.76 * (1 - .9*exp(-65*t))


# Blunt snout, broad gills and a laterally flattened whip-like tail.
previous = []
for i in range(101):
    t = i/100
    r = girth(t)
    loop = []
    for j in range(32):
        a = j*pi/16
        h = sin(a)
        tint = flank.lerp(back, min(1, max(0, h*1.35+.14)))
        tint = tint.lerp(belly, min(1, max(0, -h*2.35-1.05)))
        flecks = sin(142*t+7*sin(6*a+34*t))*cos(17*a+29*t)
        tint *= 1+.28*flecks
        if .09 < t < .107 and -.6 < h < .18:
            tint *= .32
        if i < 8 and j in (17, 31):
            tint *= .08
        loop.append(point((-3.5*t, cos(a)*r*(1-.63*t), h*r), tint))
    if previous:
        join(previous, loop)
    else:
        faces.append(tuple(loop))
    previous = loop

# Continuous dorsal and anal fins with a fine amber rim.
for sign, start in [(1, 21), (-1, 43)]:
    for i in range(start, 101):
        t = i/100
        span = sin(pi*(i-start)/(100-start))**.62
        row = []
        for j in range(4):
            w = j/3
            tint = back.lerp(flank, .1+.9*w*w)
            row.append(point((-3.5*t-.07*w*span, 0, sign*(girth(t)*.91+.127*w*span)), tint))
        if i > start:
            join(previous, row, False)
        previous = row

for side in (-1, 1):
    for i in range(13):
        t = i/12
        row = []
        for j in range(5):
            w = j/4
            row.append(point((-.4-.28*w, side*(.172+.16*w), -.05+.18*(t-.5)*sin(w*2.5)-.08*w),
                             back.lerp(flank, w*.85)))
        if i:
            join(previous, row, False)
        previous = row
    for radius, y, tint in [(.047,.154,(.65,.39,.066)), (.031,.177,(.003,.005,.004)), (.009,.205,(1,.96,.8))]:
        for i in range(9):
            loop = []
            for j in range(16):
                a, b = i*pi/8, j*pi/8
                loop.append(point((-.17+radius*sin(a)*cos(b), side*y+radius*sin(a)*sin(b),
                                   .053+radius*cos(a)), tint))
            if i:
                join(previous, loop)
            previous = loop

mesh = bpy.data.meshes.new("Flussaal")
mesh.from_pydata(verts, [], faces)
mesh.update()
for poly in mesh.polygons:
    poly.use_smooth = True
col = mesh.color_attributes.new(name="Skin", type="FLOAT_COLOR", domain="POINT")
for i, rgba in enumerate(colors):
    col.data[i].color = rgba
obj = bpy.data.objects.new("Flussaal", mesh)
bpy.context.collection.objects.link(obj)
path = Path(__file__).resolve().parents[1] / "assets/animals/river_eel.glb"
bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_vertex_color="ACTIVE",
                          export_all_vertex_colors=True, export_animations=False)
