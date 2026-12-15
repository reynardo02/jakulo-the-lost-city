"""Blender im Hintergrund, aus dem Projekt. Meshy-Eingaben im temporären Verzeichnis
.godot (Aufträge und Dateinamen siehe docs/meshy-assets.md)."""
from pathlib import Path
import math
import random

import bpy
import bmesh
from mathutils import Vector

root = Path(__file__).resolve().parents[2]
ops = bpy.ops
rng = random.Random(147)
tau = math.tau


def reset(name=None):
    ops.wm.read_factory_settings(use_empty=True)
    if name:
        ops.import_scene.gltf(filepath=str(root / ".godot" / (name + ".glb")))
        ops.object.select_all(action="SELECT")
        ops.object.transform_apply(location=True, rotation=True, scale=True)


def save(path):
    ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = next(o for o in bpy.context.scene.objects if o.type == "MESH")
    if len(bpy.context.selected_objects) > 1:
        ops.object.join()
    obj = bpy.context.object
    obj.name = Path(path).stem
    ops.object.origin_set(type="ORIGIN_CURSOR")
    ops.object.transform_apply(location=True, rotation=True, scale=True)
    print("EXPORT", path, obj.dimensions[:], len(obj.data.polygons))
    ops.export_scene.gltf(filepath=str(root / "assets" / path), export_format="GLB",
                          use_selection=True, export_image_format="AUTO")


def material(name, color, metal=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Metallic"].default_value = metal
    shader.inputs["Roughness"].default_value = .38 if metal else .8
    return mat


def rod(a, b, r, mat, top=None):
    d = Vector(b) - Vector(a)
    ops.mesh.primitive_cone_add(vertices=16, radius1=r, radius2=top or r,
                                depth=d.length, location=Vector(a) + d / 2)
    obj = bpy.context.object
    obj.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    obj.data.materials.append(mat)


def texture_prop(name, path, dims):
    reset(name)
    obj = bpy.context.object
    print("INPUT", name, obj.dimensions[:])
    obj.dimensions = dims
    ops.object.transform_apply(location=False, rotation=False, scale=True)
    coords = [v.co for v in obj.data.vertices]
    offset = Vector(tuple((min(p[i] for p in coords) + max(p[i] for p in coords))/2 for i in range(3)))
    offset.z = min(p.z for p in coords)
    for p in coords:
        p -= offset
    save(path)


def sling():
    reset("Schleuderpreview")
    wood = material("Nussbaum", (.29,.104,.033))
    leather = material("Leder", (.095,.035,.017))
    thread = material("Leinen", (.66,.38,.14))
    brass = material("Messing", (.69,.33,.06), .65)
    ops.object.mode_set(mode="EDIT")
    ops.mesh.separate(type="LOOSE")
    ops.object.mode_set(mode="OBJECT")
    for obj in list(bpy.context.scene.objects):
        if len(obj.data.vertices) < 370:
            bpy.data.objects.remove(obj, do_unlink=True)
            continue
        # Nur die obere Gabel der Meshy-Vorschau behalten.
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bmesh.ops.bisect_plane(bm, geom=list(bm.verts)+list(bm.edges)+list(bm.faces),
                              plane_co=(0,0,.005), plane_no=(0,0,1), clear_inner=True)
        bmesh.ops.holes_fill(bm, edges=[edge for edge in bm.edges if edge.is_boundary])
        for v in bm.verts:
            v.co *= .34
            v.co.z += .14
        bm.to_mesh(obj.data)
        bm.free()
        obj.data.materials.clear()
        obj.data.materials.append(wood)
        for f in obj.data.polygons:
            f.use_smooth = True
    rod((0,0,0),(0,0,.16),.017,wood,.022)
    for i in range(12):
        z=.012+i*.009
        rod((0,0,z),(0,0,z+.0086),.021,leather,.022)
    for z in [.007,.121,.137]:
        rod((0,0,z),(0,0,z+.005),.023,brass)
    for s in [-1,1]:
        for i in range(4):
            z=.267+i*.004
            rod((s*.083,0,z),(s*.083,0,z+.0038),.017,thread)
        rod((s*.083,0,.275),(s*.018,0,.244),.003,leather)
    ops.mesh.primitive_uv_sphere_add(segments=16,ring_count=8,location=(0,0,.244))
    bpy.context.object.scale=(.026,.007,.013)
    bpy.context.object.data.materials.append(leather)
    save("props/scout_sling.glb")


def well():
    reset()
    # Die fehlerhaften gekreuzten Ringe der Vorschau durch offene Steinlagen ersetzen.
    stones = [material("Kalkstein"+str(i), (v,v*.88,v*.71)) for i,v in enumerate([.21,.26,.29,.33,.37])]
    dark = material("Fugen",(.105,.092,.075))
    jade = material("Jade",(.024,.26,.22),.28)
    gold = material("Bronze",(.49,.24,.055),.6)
    def block(a,b,inner,outer,z,h,mat,bevel,segments=4):
        verts, faces = [], []
        for j in range(segments+1):
            t=a+(b-a)*j/segments
            for r,dz in [(inner,0),(outer,0),(outer,h),(inner,h)]:
                verts.append((math.cos(t)*r,math.sin(t)*r,z+dz))
            if j:
                for k in range(4):
                    i=(j-1)*4
                    u,v=i+k,i+(k+1)%4
                    faces.append((u,u+4,v+4,v))
        i=segments*4
        faces.extend([(0,1,2,3),(i+3,i+2,i+1,i)])
        mesh=bpy.data.meshes.new("Stein")
        mesh.from_pydata(verts,[],faces)
        mesh.materials.append(mat)
        obj=bpy.data.objects.new("Stein",mesh)
        bpy.context.collection.objects.link(obj)
        bpy.context.view_layer.objects.active=obj
        if bevel:
            edge=obj.modifiers.new("Kanten","BEVEL")
            edge.width=bevel
            edge.segments=2
            ops.object.modifier_apply(modifier=edge.name)
    block(0,tau,.765,.949,.01,.739,dark,0,64)
    for row,(n,r,z,h) in enumerate([(15,1.034,0,.2),(18,.99,.201,.19),(18,.985,.393,.19),(16,1.052,.586,.187)]):
        for i in range(n):
            angle=tau*(i+.48*(row%2))/n
            block(angle+.004,angle+tau/n-.004,.718+rng.uniform(-.01,.01),r+rng.uniform(-.012,.012),
                  z,h+rng.uniform(-.005,.005),rng.choice(stones),rng.uniform(.009,.018))
    for j in range(8):
        angle=tau*(j+.5)/8
        for rad,size,mat in [(1.063,.093,gold),(1.074,.064,jade)]:
            ops.mesh.primitive_cube_add(size=1,location=(rad*math.cos(angle),rad*math.sin(angle),.678))
            obj=bpy.context.object
            obj.dimensions=(.015,size,size)
            ops.object.transform_apply(location=False,rotation=False,scale=True)
            obj.rotation_euler=(tau/8,0,angle)
            obj.data.materials.append(mat)
    save("props/spring_well.glb")


sling()
well()
texture_prop("Fackelfinal","props/scout_torch.glb",(.197,.196,1.35))
texture_prop("Treibholzfinal","deco/swamp_log.glb",(4.22,1.44,.95))
