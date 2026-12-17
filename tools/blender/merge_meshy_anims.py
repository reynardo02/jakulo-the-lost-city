"""Mehrere Meshy-Animations-GLBs desselben Rigs zu einem GLB mit benannten Animationen.

Aufruf:
  blender -b --python tools/blender/merge_meshy_anims.py -- <ausgabe.glb> Name1=<anim1.glb> Name2=<anim2.glb> ...

Die erste Datei liefert Mesh und Skelett, aus allen weiteren kommt nur die Animation.
Jede Animation heißt danach wie angegeben (z. B. Idle, Talk, Wave). Meshy exportiert jede
Animation mit einem eigenen Skelett gleicher Knochen, darum passen die Aktionen auf das erste.
Genutzt für die Prinzessin im Grünen Pfad (assets/character/princess.glb).
"""
import sys

import bpy


def import_glb(path):
    before = set(bpy.data.objects)
    actions_before = set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=path)
    new_objects = [o for o in bpy.data.objects if o not in before]
    new_actions = [a for a in bpy.data.actions if a not in actions_before]
    return new_objects, new_actions


def main():
    argv = sys.argv[sys.argv.index("--") + 1:]
    out = argv[0]
    pairs = [a.split("=", 1) for a in argv[1:]]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 30

    base_objects, base_actions = import_glb(pairs[0][1])
    arm = [o for o in base_objects if o.type == "ARMATURE"][0]
    base_actions[0].name = pairs[0][0]
    base_actions[0].use_fake_user = True
    for extra in base_actions[1:]:
        bpy.data.actions.remove(extra)

    for name, path in pairs[1:]:
        objects, actions = import_glb(path)
        action = actions[0]
        action.name = name
        action.use_fake_user = True
        for extra in actions[1:]:
            bpy.data.actions.remove(extra)
        for o in objects:
            bpy.data.objects.remove(o, do_unlink=True)

    # Jede Aktion als NLA-Spur, damit der Exporter alle mitnimmt
    arm.animation_data_create()
    for name, _ in pairs:
        track = arm.animation_data.nla_tracks.new()
        track.name = name
        track.strips.new(name, 0, bpy.data.actions[name])
    arm.animation_data.action = None

    bpy.ops.export_scene.gltf(
        filepath=out, export_format="GLB", export_animations=True, export_animation_mode="ACTIONS",
        export_force_sampling=True, export_frame_step=1, export_image_format="AUTO",
        export_skins=True, export_yup=True, export_apply=False,
    )
    print("exportiert:", out, [p[0] for p in pairs])


main()
