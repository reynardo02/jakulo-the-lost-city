"""Blender --background --factory-startup --python blender/rainforest.py"""
import sys
from pathlib import Path
from math import sin, cos, pi, tau

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from forest_floor import OUT, V, up, radial, vertex, faces, verts, stem, leaf, export, rand, rng

BARK = V((.17, .082, .041))
GOLD = 2.399963


def blade(p, direction, width, bend, tint):
    # Gekielte Blattspreite. Vier Dreiecke pro Blatt für die dichten Kronen.
    side = up.cross(direction).normalized() * width
    mid = p + direction * .44 + up * bend
    ids = [vertex(p, tint*.52), vertex(mid-side, tint*.79),
           vertex(mid+up*width*.38, tint*1.14), vertex(mid+side, tint*.92),
           vertex(p+direction, tint*1.23)]
    a,b,c,d,e = ids
    faces.extend([(a,b,c), (a,c,d), (c,b,e), (d,c,e)])


def crown(center, span, sun):
    # Seitentriebe mit versetzten Blattpaaren, am Rand hellerer Austrieb.
    for i in range(16):
        a = i*GOLD
        d, w = radial(a), radial(a+pi/2)
        reach = span * rand(.68, 1.08)
        shoot = d*reach + up*span*(.62-i*.061)
        tint = V((.012,.084,.03)).lerp(V((.16,.41,.054)), sun*rand(.35,1))
        for j in range(6):
            t = j/6
            p = center + shoot*t + up*span*.16*sin(pi*t)
            for sign in (-1,1):
                size = rand(.31,.53)*span
                aim = d*rand(.35,.8)+w*sign*rand(.48,.97)+up*rand(-.6,.24)
                blade(p, aim*size, size*rand(.24,.38), size*.22, tint*rand(.68,1.22))


def liana(p, length):
    points = [p-up*length*t + radial(t*8)*(.12*t) for t in (i/12 for i in range(13))]
    stem(points, [.03-.0016*i for i in range(13)], 5, V((.077,.104,.019)))
    for i in range(1,13):
        blade(points[i], radial(i*GOLD)*.18-up*.23, .097,.1,V((.069,.21,.038)))


def hardwood(giant=False):
    radius = .6 if giant else .47
    def trunk(t):
        return up*t*8.6 + V((.21*sin(7*t),.18*sin(5*t),0))*t
    ts = [i/40 for i in range(41)]
    stem([trunk(t) for t in ts], [radius*(1-.79*t+.65*(1-t)**22) for t in ts], 80, BARK, fluted=True)
    for i in range(8):
        d = radial(i*GOLD)
        stem([up*rand(1.3,2.1), d*.48+up*.82, d*.78+up*.38, d*1.13+up*.14,
              d*rand(1.45,1.95)-up*.06],[.24,.285,.23,.145,.045], 10,BARK*rand(.72,1.2))
    for i in range(4):
        a = i*GOLD
        p = trunk(.18+i*.105) + radial(a)*radius*.76
        for j in range(9):
            leaf(p, a+rand(-1.32,1.32), rand(.32,.68), rand(-.69,.75), V((.059,.208,.042)))
    for i in range(11):
        a = i*GOLD
        d, w = radial(a), radial(a+pi/2)
        t = .42+.045*i
        reach = rand(1.93,2.62)*(1-.038*i)
        base = trunk(t)
        end = base+d*reach+up*rand(1.48,2.24)
        elbow = base+d*reach*.33+up*1.12
        stem([base,elbow,elbow.lerp(end,.6)-up*.2,end], [.23,.171,.12,.064], 11,BARK)
        for side in (-1,1):
            tip = end+w*side*rand(.48,.9)+up*rand(.15,.83)
            stem([elbow.lerp(end,.55),end,tip],[.085,.067,.022],7,BARK)
            crown(tip,rand(.94,1.31), .39+i*.054)
        if i%3==0:
            liana(end,rand(1.5,3.8))
            liana(end+w*.25,rand(1.1,2.1))
    crown(trunk(1)+up*.5,1.55,1)


def palm():
    def center(t):
        return up*5.86*t + V((.55*t*t, .065*sin(pi*t), 0))
    points, radii = [], []
    for k in range(38):
        for offset, factor in [(0,1.06),(.19,.97),(.91,1)]:
            t = (k+offset)/38
            points.append(center(t))
            radii.append((.19-.048*t+.07*(1-t)**15)*factor)
    stem(points,radii,14,V((.26,.162,.083)))
    for i in range(16):
        a = i*GOLD
        d,w = radial(a),radial(a+pi/2)
        reach = 2.82-i*.086
        lift = -.99 + i*.12
        tint = V((.021,.12,.035)).lerp(V((.172,.38,.053)), i/16)
        def frond(t):
            return center(1)+d*reach*t+up*(lift*t+.69*sin(pi*t))
        stem([frond(j/12) for j in range(13)], [.056-.004*j for j in range(13)],6,tint)
        for j in range(1,26):
            t = j/26
            for sign in [-1,1]:
                size = (.17+.45*sin(pi*t)**.66)*rand(.84,1.11)
                blade(frond(t), (d*(.33+t*.5)+w*sign*.79-up*rand(.36,.86))*size,
                      .074*(1-.51*t),size*.145,tint*rand(.79,1.18))
    for i in range(6):
        p = center(.978)+radial(i*GOLD)*.235-up*(i%2)*.17
        stem([p+up*h for h in (-.17,-.115,0,.117,.18)],[.034,.112,.138,.11,.036],
             10,V((.23,.125,.028)))


def build(name, low, high, generate):
    # Vorhandene Spielkollisionen als unsichtbare Godot-Kollisionsmeshes mitnehmen.
    path = OUT/(name+'.glb')
    bpy.ops.import_scene.gltf(filepath=str(path))
    colliders = []
    for obj in list(bpy.context.selected_objects):
        if obj.name.endswith(('-col', '-colonly')):
            obj.name = obj.name.split('-')[0]+'-colonly'
            obj.data.materials.clear()
            colliders.append(obj)
        else:
            bpy.data.objects.remove(obj, do_unlink=True)
    assert len(colliders) == {'palm':2, 'jungle/giant_tree':0}.get(name,1)
    generate()
    # Höhe und Ausdehnung der Szene erhalten, ohne den Stamm seitlich zu verschieben.
    for axis in (0,1):
        for sign in (-1,1):
            extent = max(sign*v[axis] for v in verts)
            target = high[axis] if sign>0 else -low[axis]
            for v in verts:
                if v[axis]*sign > 0:
                    v[axis] *= target/extent
    export(path, low, high, colliders)
    for obj in colliders:
        bpy.data.objects.remove(obj, do_unlink=True)


rng.seed(447)
build("tree_large",(-4.3474,-4.1676,0),(4.2231,3.4485,10.0752),hardwood)
build("tree_medium",(-2.0816,-2.3197,0),(2.47,2.2134,6.2153),hardwood)
build("jungle/giant_tree",(-3.5883,-3.9343,-.1399),(4.8542,4.2614,14.4816),lambda: hardwood(True))
build("palm",(-2.2148,-2.8305,-.0038),(3.3009,2.7834,6.2841),palm)
