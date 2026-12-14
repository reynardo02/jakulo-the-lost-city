extends SceneTree
## Holt die Meshy-Animationen des Eiswichts (Rig 01a273a5-…, siehe docs/meshy-assets.md) aus
## den Animations-GLBs und speichert sie als AnimationLibrary, ohne Mesh (die GLBs sind je 15 MB).
## Die Spurpfade passen zum AnimationPlayer in assets/level6/eiswicht.glb.
## Beim Getroffen-werden, Stehen und Werfen wird die waagrechte Hüftbewegung entfernt, damit
## das Modell in seiner Kollisionskapsel bleibt; beim Sterben fällt er wirklich nach hinten.
## Aufruf: godot --headless --path . -s res://tools/act2/extract_wraith_anims.gd -- name=datei.glb ...

const OUT := "res://assets/level6/eiswicht_anims.res"
const KEEP_ROOT_MOTION := ["death"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var lib := AnimationLibrary.new()
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=", true, 1)
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(parts[1], state) != OK:
			push_error("Kann %s nicht laden" % parts[1])
			quit(1)
			return
		var scene := doc.generate_scene(state)
		var player := scene.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		var anim := player.get_animation(player.get_animation_list()[0]).duplicate(true) as Animation
		if not parts[0] in KEEP_ROOT_MOTION:
			for t in anim.get_track_count():
				if anim.track_get_type(t) == Animation.TYPE_POSITION_3D and str(anim.track_get_path(t)).ends_with(":Hips"):
					var first: Vector3 = anim.track_get_key_value(t, 0)
					for k in anim.track_get_key_count(t):
						var v: Vector3 = anim.track_get_key_value(t, k)
						anim.track_set_key_value(t, k, Vector3(first.x, v.y, first.z))
		anim.resource_name = parts[0]
		lib.add_animation(StringName(parts[0]), anim)
		print("%s: %.2f s, %d Spuren, Pfad %s" % [parts[0], anim.length, anim.get_track_count(), anim.track_get_path(0)])
		scene.free()
	print(ResourceSaver.save(lib, OUT))
	quit()
