"""Blender --background --factory-startup --python tools/blender/expedition.py"""
from pathlib import Path
from math import sin, cos, pi
import bpy
from mathutils import Vector

out = Path(__file__).resolve().parents[2] / "assets/props"
ops = bpy.ops
ops.wm.read_factory_settings(use_empty=True)


def material(name, rgb, metal=0, glow=0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    shader = m.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*rgb, 1)
    shader.inputs["Metallic"].default_value = metal
    shader.inputs["Roughness"].default_value = .38 if metal else .74
    if glow:
        shader.inputs["Emission Color"].default_value = (*rgb, 1)
        shader.inputs["Emission Strength"].default_value = glow
    return m


brass = material("Messing", (.79, .37, .083), .68)
iron = material("Brueniert", (.056, .073, .08), .55)
amber = material("Docht", (1, .41, .063), glow=3)
pine = material("Zeder", (.34, .133, .049))
oak = material("Eiche", (.22, .074, .032))
teal = material("Petrol", (.019, .19, .18))
paper = material("Pergament", (1, .75, .39), glow=.48)
wax = material("Siegellack", (.68, .035, .012))
ink = material("Tinte", (.07, .032, .018))


def finish(mat, bevel=0):
    obj = bpy.context.object
    obj.data.materials.append(mat)
    if bevel:
        edge = obj.modifiers.new("Kanten", "BEVEL")
        edge.width, edge.segments = bevel, 2
        ops.object.modifier_apply(modifier=edge.name)
    return obj


def box(pos, size, mat, bevel=.004):
    ops.mesh.primitive_cube_add(size=1, location=pos)
    bpy.context.object.dimensions = size
    ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(mat, bevel)


def rod(a, b, r, mat, top=None, n=12):
    d = Vector(b) - Vector(a)
    ops.mesh.primitive_cone_add(vertices=n, radius1=r, radius2=r if top is None else top,
                                depth=d.length, location=Vector(a) + d/2)
    obj = finish(mat)
    obj.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    return obj


def save(name):
    ops.object.select_all(action="SELECT")
    ops.object.join()
    bpy.context.scene.cursor.location = (0, 0, 0)
    ops.object.origin_set(type="ORIGIN_CURSOR")
    ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.context.object.name = name
    ops.export_scene.gltf(filepath=str(out / (name + ".glb")), export_format="GLB")
    ops.object.delete()


for z, h, r, rt, mat in [
    (0,.025,.115,.115,iron), (.025,.04,.113,.083,brass), (.065,.018,.1,.1,iron),
    (.083,.15,.082,.067,amber), (.233,.018,.096,.096,brass),
    (.251,.042,.113,.055,iron), (.293,.03,.046,.046,brass), (.323,.012,.06,.05,iron)]:
    rod((0,0,z), (0,0,z+h), r, mat, rt, 16)
for i in range(6):
    x, y = cos(i*pi/3), sin(i*pi/3)
    rod((x*.094,y*.094,.07), (x*.08,y*.08,.246), .007, iron)
    rod((x*.08,y*.08,.246), (x*.099,y*.099,.246), .009, brass)
for z in [.108,.202]:
    bpy.ops.mesh.primitive_torus_add(major_radius=.093-(z-.108)*.12, minor_radius=.0035,
                                    major_segments=24, minor_segments=6, location=(0,0,z))
    finish(brass)
points = [(.128*cos(i*pi/16),0,.28+.174*sin(i*pi/16)) for i in range(17)]
for a,b in zip([(.096,0,.24)] + points, points + [(-.096,0,.24)]):
    rod(a,b,.007,brass)
save("pit_lamp")

# Feldkiste mit genietetem Beschlag und aufgerollter Wolldecke
for i in range(4):
    box((0,0,.05+i*.1),(.62,.44,.099), pine if i%2 else oak,.008)
for x in [-.225,.225]:
    box((x,0,.204),(.05,.454,.408),iron)
    for y in [-.227,.227]:
        for z in [.045,.285,.36]:
            rod((x,y,z),(x,y*1.03,z),.011,brass)
for y in [-.23,.23]:
    box((0,y,.292),(.09,.016,.105),brass)
    box((0,y*1.05,.288),(.025,.01,.042),iron)
rod((-.28,.12,.501),(.28,.12,.501),.095,teal,n=20)
for x in [-.18,.18]:
    rod((x-.02,.12,.501),(x+.02,.12,.501),.1,oak,n=20)
    box((x,.023,.5),(.048,.014,.032),brass)
for side in [-1,1]:
    for r in [.033,.062,.088]:
        ops.mesh.primitive_torus_add(major_radius=r, minor_radius=.004, major_segments=20,
            minor_segments=5,location=(side*.28,.12,.501),rotation=(0,pi/2,0))
        finish(iron)
save("field_chest")

box((0,0,.009),(.34,.235,.018),teal,.007)
for i in range(3):
    box((0,0,.023+i*.009),(.322,.211,.009),paper,.002).rotation_euler.z = [.025,-.04,0][i]
for side in [-1,1]:
    rod((side*.15,-.115,.06),(side*.15,.115,.06),.028,paper,n=16)
    for i,w in enumerate([.088,.071,.097,.083,.05]):
        box((side*(.114-w/2),.062-i*.025,.046),(w,.005,.002),ink,0)
box((0,-.013,.051),(.028,.25,.009),wax)
rod((0,-.045,.055),(0,-.045,.069),.039,wax)
box((0,-.045,.071),(.032,.032,.006),brass,.001).rotation_euler.z=pi/4
save("sealed_letter")
