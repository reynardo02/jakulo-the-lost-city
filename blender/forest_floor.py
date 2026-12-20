"""Blender 5.2 --background --factory-startup --python blender/forest_floor.py"""
from math import cos, sin, pi, tau
from pathlib import Path
from random import Random

import bpy
from mathutils import Vector as V

OUT = Path(__file__).resolve().parents[1] / 'assets/nature'
rng = Random(936)
rand = rng.uniform
up = V((0, 0, 1))
verts, colors, faces = [], [], []


def radial(a):
    return V((cos(a), sin(a), 0))


def vertex(pos, color):
    verts.append(pos)
    colors.append((*color, 1))
    return len(verts) - 1


def stem(points, radii, sides, bark, fluted=False):
    # Längsrippen und dunklere Furchen laufen mit der Krümmung mit.
    grooves = [rand(.62, 1.24) for _ in range(sides)]
    side = V((1, 0, 0)) if abs((points[1]-points[0]).normalized().z) > .85 else up
    for i, (p, r) in enumerate(zip(points, radii)):
        axis = (points[min(i+1, len(points)-1)] - points[max(i-1, 0)]).normalized()
        normal = axis.cross(side).normalized()
        side = normal.cross(axis)
        ring = []
        for j, g in enumerate(grooves):
            a = tau*j/sides + .1*sin(i*.7)
            n = side*cos(a) + normal*sin(a)
            col = bark.lerp(V((.105,.155,.026)), max(0, n.z-.45)*rand(.2,1.3))
            if fluted:
                # Schmale, versetzt auslaufende Furchen zwischen den Rindenleisten.
                ridge = sin(17*a + .45*sin(i*.36+j*.12)) + .65*cos(29*a-i*.13)
                grooves_depth = max(0, .35-ridge)
                col *= (1.22-.42*grooves_depth)*(.98+.14*sin(j*12.7+i*.89))
                r_local = r*(.92+.08*g-.058*grooves_depth)
            else:
                r_local = r*(.83+.18*g)
            ring.append(vertex(p+n*r_local, col*g*(.8+.28*n.z)))
        if i:
            for j in range(sides):
                faces.append((prev[j-1],prev[j],ring[j],ring[j-1]))
        else:
            faces.append(tuple(reversed(ring)))
        prev = ring
    faces.append(tuple(ring))


def leaf(p, angle, length, tilt, green):
    # Gebogene Blattspreite mit heller Mittelrippe und abgesetzten Rändern.
    d, w = radial(angle), radial(angle+pi/2)
    width = rand(.20,.33)
    twist, curve = rand(-.16,.16), rand(-.19,.19)
    for i in range(7):
        t = i/6
        arc = sin(pi*t)
        spine = p + length*(d*t + up*(tilt*t+.28*arc) + w*curve*t*t)
        row = []
        for k in (-1,-.06,0,.06,1):
            edge = k*width*(.008+arc**.76)
            v = spine + length*(w*edge + up*(abs(edge)*.23+twist*edge*t-.04*k*k*arc))
            shade = green*(.53+.67*t)*(.78 if k < 0 else 1)
            if k == 0:
                shade = shade.lerp(V((.43,.57,.11)), .42)
            row.append(vertex(v, shade))
        if i:
            for j in range(4):
                faces.append((prev[j], row[j], row[j+1], prev[j+1]))
        prev = row


def bush(count):
    for i in range(count):
        a = i*2.39996
        spread = (i/count)**.6
        base = radial(a)*(.38*spread)
        tip = radial(a)*(.89*spread) + up*(1.15-.7*spread**2)*rand(.82,1.1)
        stem([base-up*.15, base.lerp(tip,.5)+up*.12, tip], [.036,.024,.009], 5, V((.12,.071,.032)))
        for j in range(9):
            t = .25+.093*j
            pos = base.lerp(tip,t)+up*(.12*sin(pi*t))
            tint = V((.015,.113,.046)).lerp(V((.19,.42,.045)), rand(.12,.95)*t**2)
            leaf(pos, a+j*2.40, rand(.35,.56), t*.97-.66+rand(-.34,.27), tint)


def roots():
    for i in range(9):
        a = i*tau/9 + rand(-.18,.18)
        d, w = radial(a), radial(a+pi/2)
        reach = rand(1.16,1.65)
        bend = rand(-.29,.29)
        points, radii = [], []
        for k in range(21):
            t = k/20
            z = .31*(1-t)**3 + .095*cos(10*t+i) - .11*t
            points.append(d*reach*t+w*bend*sin(t*7)+up*z)
            radii.append(.028 + .267*(1-t)**1.55)
        stem(points, radii, 24, V((.185,.084,.037))*rand(.74,1.2))
        for sign in (-1,1):
            start = points[rng.randrange(6,13)]
            fork = [start + (d*.46+w*sign*.43)*t + up*(.085*sin(t*6)-.21*t)
                    for t in (0,.18,.38,.54,.73,.92,1)]
            stem(fork, [.106,.092,.075,.061,.042,.022,.005], 11, V((.14,.064,.03)))
        for j in range(6):
            leaf(points[6]+up*.14, a+j*2.4, rand(.12,.26), rand(-.15,.85), V((.065,.205,.034)))


def export(path, low, high, colliders=()):
    # Die alten Szenen speichern die Zentrierung im Transform des Modells.
    lo = [min(v[i] for v in verts) for i in range(3)]
    hi = [max(v[i] for v in verts) for i in range(3)]
    coords = [[low[i]+(v[i]-lo[i])*(high[i]-low[i])/(hi[i]-lo[i]) for i in range(3)] for v in verts]
    mesh = bpy.data.meshes.new(path.stem)
    mesh.from_pydata(coords, [], faces)
    mesh.update()
    for face in mesh.polygons:
        face.use_smooth = True
    attr = mesh.color_attributes.new(name="Tint", type="BYTE_COLOR", domain="POINT")
    for item, col in zip(attr.data, colors):
        item.color = col
    mat = bpy.data.materials.new(path.stem)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    shader = nodes.get("Principled BSDF")
    shader.inputs['Roughness'].default_value = .82
    tint = nodes.new("ShaderNodeVertexColor")
    tint.layer_name = "Tint"
    mat.node_tree.links.new(tint.outputs["Color"], shader.inputs["Base Color"])
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(path.stem, mesh)
    bpy.context.collection.objects.link(obj)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    for collider in colliders:
        collider.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(path), use_selection=True, export_format="GLB",
                              export_vertex_color="MATERIAL", export_animations=False)
    verts.clear()
    colors.clear()
    faces.clear()


if __name__ == "__main__":
    roots()
    export(OUT/'roots.glb', (-1.515,-1.316,-.151), (1.613,1.409,.6))
    bush(21)
    export(OUT/'bush.glb', (-1.197,-1.004,-.107), (1.386,.583,1.215))
    bush(27)
    export(OUT/'jungle/jungle_bush_dense.glb', (-1.489,-1.493,.01), (1.63,1.691,1.455))
