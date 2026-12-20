extends SceneTree
## Holt die Meshy-Animationen des Bogenschützen (Rig 01a2938c-946e-…, siehe docs/meshy-assets.md)
## aus den Animations-GLBs und speichert sie ohne Mesh als AnimationLibrary. Die Spurpfade passen
## zum Skelett in assets/village/tribal_archer.glb. Die waagrechte Hüftbewegung wird entfernt
## (der Schütze bleibt an seinem Platz), beim Umfallen bleibt sie, damit er wirklich hinfällt.
## "Idle" ist der erste Moment der Schuss-Animation (Bogen locker in der Hand), als Schleife.
## "Back" = Walk Backward with Bow Aimed (Zurückweichen, Hüfte am Platz, der Schütze bewegt sich im Skript).
## Aufruf: godot --headless --path . -s res://tools/level3/extract_archer_anims.gd -- Shoot=datei.glb Down=datei.glb Back=datei.glb

const OUT := "res://assets/village/tribal_archer_anims.res"
const KEEP_ROOT_MOTION := ["Down"]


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
		if parts[0] == "Shoot":
			var idle := Animation.new()
			idle.length = 1.0
			idle.loop_mode = Animation.LOOP_LINEAR
			for t in anim.get_track_count():
				var track := idle.add_track(anim.track_get_type(t))
				idle.track_set_path(track, anim.track_get_path(t))
				if anim.track_get_key_count(t) > 0:
					idle.track_insert_key(track, 0.0, anim.track_get_key_value(t, 0))
			idle.resource_name = "Idle"
			lib.add_animation(&"Idle", idle)
		scene.free()
	print(ResourceSaver.save(lib, OUT))
	quit()
