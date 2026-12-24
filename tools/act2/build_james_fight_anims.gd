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
	"Hop": ["res://_tmp_anims/Hop.glb", "466 Regular Jump", true, false],
	# Level 9 (Endkampf): Bogen, Leiden, Verrat
	"Draw": ["res://_tmp_anims/Draw.glb", "222 Draw and Shoot from Back", true, false],
	"Aim": ["res://_tmp_anims/Aim.glb", "231 Archery Aim with Lateral Scan", true, true],
	"BowBack": ["res://_tmp_anims/BowBack.glb", "230 Walk Backward with Bow Aimed", true, true],
	"BowFwd": ["res://_tmp_anims/BowFwd.glb", "228 Walk Forward with Bow Aimed", true, true],
	"HitBow": ["res://_tmp_anims/HitBow.glb", "150 Hit Reaction with Bow", true, false],
	"Breath": ["res://_tmp_anims/Breath.glb", "31 Catching Breath", true, true],
	"Combo": ["res://_tmp_anims/Combo.glb", "92 Double Combo Attack", true, false],
	"FlyUp": ["res://_tmp_anims/FlyUp.glb", "7 BeHit FlyUp", true, false],
	"Groan": ["res://_tmp_anims/Groan.glb", "265 Groan Holding Stomach in Sleep", true, true],
	"Death": ["res://_tmp_anims/Death.glb", "188 Fall Dead from Abdominal Injury", false, false],
	"Take": ["res://_tmp_anims/Take.glb", "284 Collect Object", true, false],
	"Rage": ["res://_tmp_anims/Rage.glb", "311 Stand Talking Angry", true, true],
	"Limp": ["res://_tmp_anims/Limp.glb", "111 Injured Walk", true, true],
	# Unter der Säule: auf dem Bauch, streckt die Hand aus; kriecht hervor
	"ProneHelp": ["res://_tmp_anims/ProneHelp.glb", "372 Prone Reach Help", true, true],
	"CrawlBack": ["res://_tmp_anims/CrawlBack.glb", "340 Crawl and Look Back", true, true],
	"Cheer": ["res://_tmp_anims/Cheer.glb", "59 Victory Cheer", true, false],
	"Praise": ["res://_tmp_anims/Praise.glb", "49 Motivational Cheer", true, false],
	"Taunt": ["res://_tmp_anims/Taunt.glb", "88 Chest Pound Taunt", true, false],
}
const OUT := "res://assets/prolog/james_fight_anims.res"


func _initialize() -> void:
	# Clips, deren GLB gerade nicht da ist, bleiben, wie sie sind.
	var lib := AnimationLibrary.new()
	if ResourceLoader.exists(OUT):
		lib = (load(OUT) as AnimationLibrary).duplicate(true)
	# Anderer Ordner für die GLBs: -- <ordner> (muss nicht im Projekt liegen).
	var args := OS.get_cmdline_user_args()
	for clip: String in SOURCES:
		var source: Array = SOURCES[clip]
		var path: String = source[0] if args.is_empty() else args[0].path_join(str(source[0]).get_file())
		if not FileAccess.file_exists(path):
			continue
		var doc := GLTFDocument.new()
		var gltf := GLTFState.new()
		if doc.append_from_file(path, gltf) != OK:
			continue
		var scene := doc.generate_scene(gltf)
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
		if lib.has_animation(clip):
			lib.remove_animation(clip)
		lib.add_animation(clip, anim)
		print(clip, ": ", source[1], ", ", snappedf(anim.length, 0.01), " s")
		scene.free()
	ResourceSaver.save(lib, OUT, ResourceSaver.FLAG_COMPRESS)
	quit()
