extends SceneTree
## Baut assets/prolog/james_fight_anims.res aus Meshy-Animationen (Rig-Task des Prologs
## 01a29f60-4cab-747a-84ee-64149c964796) für James in der Schaltkammer. Die rohen GLBs liegen
## nicht im Repo (je 15 MB); zum Neubauen mit `meshy download` nach _tmp_anims/ holen.
## Die Hüfte bleibt waagrecht am Platz (switch_chamber.gd bewegt James selbst), nur die Höhe
## und beim Schlag und Wurf die kleine Ausgleichsbewegung um den Startpunkt bleiben.
## Aufruf: godot --headless --path . -s res://tools/act2/build_james_fight_anims.gd

## Name -> [GLB, Meshy-Aktion, Hüfte ganz festhalten, Schleife]
const SOURCES := {
	"Swing": ["res://_tmp_anims/Swing.glb", "128 Heavy Hammer Swing", false, false],
	"Run": ["res://_tmp_anims/Run.glb", "14 Run 2", true, true],
	"Hit": ["res://_tmp_anims/Hit.glb", "178 Hit Reaction", true, false],
	"Throw": ["res://_tmp_anims/Throw.glb", "398 Crouch Charge and Throw", false, false],
	"Sneak": ["res://_tmp_anims/Sneak.glb", "559 Sneaky Walk", true, true],
	"Push": ["res://_tmp_anims/Push.glb", "261 Push and Walk Forward", true, true],
}
const OUT := "res://assets/prolog/james_fight_anims.res"


func _initialize() -> void:
	var lib := AnimationLibrary.new()
	for clip: String in SOURCES:
		var source: Array = SOURCES[clip]
		var scene := (load(source[0]) as PackedScene).instantiate()
		var player := scene.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		var anim := (player.get_animation(player.get_animation_list()[0]) as Animation).duplicate(true) as Animation
		for t in anim.get_track_count():
			if not str(anim.track_get_path(t)).ends_with(":Hips") or anim.track_get_type(t) != Animation.TYPE_POSITION_3D:
				continue
			var first: Vector3 = anim.track_get_key_value(t, 0)
			for k in anim.track_get_key_count(t):
				var pos: Vector3 = anim.track_get_key_value(t, k)
				if source[2]:
					pos = Vector3(0, pos.y, 0)
				else:
					pos = Vector3(pos.x - first.x, pos.y, pos.z - first.z)
				anim.track_set_key_value(t, k, pos)
		anim.loop_mode = Animation.LOOP_LINEAR if source[3] else Animation.LOOP_NONE
		lib.add_animation(clip, anim)
		print(clip, ": ", source[1], ", ", snappedf(anim.length, 0.01), " s")
		scene.free()
	ResourceSaver.save(lib, OUT, ResourceSaver.FLAG_COMPRESS)
	quit()
