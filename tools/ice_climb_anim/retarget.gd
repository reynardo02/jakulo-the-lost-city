extends SceneTree
## Überträgt Meshy-Animationen (Meshy-Rig, 24 Knochen, cm) auf das Mixamo-Skelett des Spielers
## und speichert sie als .res für die Bibliothek "extra".
## Verfahren: Je Knochen die Drehung gegenüber der Ruhepose in Weltkoordinaten (Delta) auf die
## Ruhepose des Spielerknochens legen, dann in lokale Drehungen zurückrechnen. Die Hüfte
## bekommt die Bewegung relativ zur Ruhepose (auf die Spielergröße skaliert), ohne das
## Hochwandern der Kletter-Schleife (das macht ice_wall.gd selbst).
## Mit [wurzel] = "strip" bleibt die Hüfte waagrecht an ihrem Platz (nur die Höhe bewegt sich),
## und das Skript gibt die waagrechte Hüftbewegung als Tabelle aus (Spieler-Meter, Blick +z):
## Die Bewegung wendet dann das Spielskript selbst auf den Spieler an (Rundhauskick).
## Mit [spiegeln] = "mirror" wird die Animation seitenverkehrt übertragen: Der linke Arm macht,
## was im Original der rechte macht, und umgekehrt (Schleuder in der Rechten statt Bogen in der Linken).
## Aufruf: godot --headless --path . -s res://tools/ice_climb_anim/retarget.gd -- <quelle.glb> <ziel.res> <Name> [schleife 0|1] [strip|-] [mirror]

const REF := "res://assets/character/Meshy_AI_Adventure_Scout_All_Animations(1).glb"
const FPS := 30.0
## Meshy-Name -> Mixamo-Name. Die Meshy-Wirbelsäule ist von der Hüfte aus Spine02, Spine01, Spine.
const MAP := {
	"Hips": "mixamorig_Hips",
	"Spine02": "mixamorig_Spine",
	"Spine01": "mixamorig_Spine1",
	"Spine": "mixamorig_Spine2",
	"neck": "mixamorig_Neck",
	"Head": "mixamorig_Head",
	"LeftShoulder": "mixamorig_LeftShoulder",
	"LeftArm": "mixamorig_LeftArm",
	"LeftForeArm": "mixamorig_LeftForeArm",
	"LeftHand": "mixamorig_LeftHand",
	"RightShoulder": "mixamorig_RightShoulder",
	"RightArm": "mixamorig_RightArm",
	"RightForeArm": "mixamorig_RightForeArm",
	"RightHand": "mixamorig_RightHand",
	"LeftUpLeg": "mixamorig_LeftUpLeg",
	"LeftLeg": "mixamorig_LeftLeg",
	"LeftFoot": "mixamorig_LeftFoot",
	"LeftToeBase": "mixamorig_LeftToeBase",
	"RightUpLeg": "mixamorig_RightUpLeg",
	"RightLeg": "mixamorig_RightLeg",
	"RightFoot": "mixamorig_RightFoot",
	"RightToeBase": "mixamorig_RightToeBase",
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3:
		push_error("Aufruf: -- <quelle.glb> <ziel.res> <Name> [schleife]")
		quit(1)
		return
	var loop := args.size() > 3 and args[3] == "1"
	var strip := args.size() > 4 and args[4] == "strip"
	var mirror := args.size() > 5 and args[5] == "mirror"
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(args[0], state) != OK:
		push_error("Kann %s nicht laden" % args[0])
		quit(1)
		return
	var src_scene := doc.generate_scene(state)
	root.add_child(src_scene)
	var ref := (load(REF) as PackedScene).instantiate()
	root.add_child(ref)
	await process_frame
	var src: Skeleton3D = src_scene.find_children("*", "Skeleton3D", true, false)[0]
	var tgt: Skeleton3D = ref.find_children("*", "Skeleton3D", true, false)[0]
	var player: AnimationPlayer = src_scene.find_children("*", "AnimationPlayer", true, false)[0]
	var src_anim := player.get_animation(player.get_animation_list()[0])
	var prefix := str(ref.get_node("AnimationPlayer").get_animation("Idle_9").track_get_path(0)).split(":")[0]

	var src_world := src.global_transform
	var tgt_world := tgt.global_transform
	# Ruheposen in Weltkoordinaten
	var src_rest := {}
	var tgt_rest := {}
	for src_name in MAP:
		var si := src.find_bone(src_name)
		var ti := tgt.find_bone(MAP[src_name])
		if si < 0 or ti < 0:
			push_error("Knochen fehlt: %s / %s" % [src_name, MAP[src_name]])
			quit(1)
			return
		src_rest[src_name] = src_world * src.get_bone_global_rest(si)
		tgt_rest[src_name] = tgt_world * tgt.get_bone_global_rest(ti)
	var hip_ratio: float = (tgt_rest["Hips"] as Transform3D).origin.y / maxf((src_rest["Hips"] as Transform3D).origin.y, 0.001)

	# Zielknochen in Eltern-Reihenfolge
	var order: Array = []
	for ti in tgt.get_bone_count():
		var tname := tgt.get_bone_name(ti)
		for src_name in MAP:
			if MAP[src_name] == tname:
				order.append(src_name)

	var out := Animation.new()
	out.length = src_anim.length
	out.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var rot_tracks := {}
	for src_name in order:
		var t := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(t, NodePath("%s:%s" % [prefix, MAP[src_name]]))
		rot_tracks[src_name] = t
	var hip_track := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(hip_track, NodePath("%s:mixamorig_Hips" % prefix))

	# Hüft-Weg der Schleife: Anfang und Ende, um das Hochwandern abzuziehen
	var frames := int(ceil(src_anim.length * FPS)) + 1
	var hip_start := Vector3.ZERO
	var hip_end := Vector3.ZERO
	var samples: Array = []
	player.play(player.get_animation_list()[0])
	for f in frames:
		var time := minf(float(f) / FPS, src_anim.length)
		player.seek(time, true)
		src.force_update_all_bone_transforms()
		var world_rot := {}
		var hip_pos := Vector3.ZERO
		for src_name in order:
			# Beim Spiegeln liest der linke Zielknochen den rechten Quellknochen und umgekehrt
			var read_name: String = _mirrored_name(src_name) if mirror else src_name
			var si := src.find_bone(read_name)
			var g := src_world * src.get_bone_global_pose(si)
			var delta := g.basis.orthonormalized().get_rotation_quaternion() * (src_rest[read_name] as Transform3D).basis.orthonormalized().get_rotation_quaternion().inverse()
			if mirror:
				# Spiegelung an der Körpermitte (Ebene x = 0 im Raum der Figur)
				var local_delta := src_world.basis.get_rotation_quaternion().inverse() * delta * src_world.basis.get_rotation_quaternion()
				local_delta = Quaternion(local_delta.x, -local_delta.y, -local_delta.z, local_delta.w)
				delta = src_world.basis.get_rotation_quaternion() * local_delta * src_world.basis.get_rotation_quaternion().inverse()
			world_rot[src_name] = delta * (tgt_rest[src_name] as Transform3D).basis.orthonormalized().get_rotation_quaternion()
			if src_name == "Hips":
				hip_pos = g.origin - (src_rest["Hips"] as Transform3D).origin
				if mirror:
					var hip_local := src_world.basis.inverse() * hip_pos
					hip_pos = src_world.basis * Vector3(-hip_local.x, hip_local.y, hip_local.z)
		if f == 0:
			hip_start = hip_pos
		hip_end = hip_pos
		samples.append([time, world_rot, hip_pos])

	var tgt_world_rot := tgt_world.basis.orthonormalized().get_rotation_quaternion()
	var root_table: Array[String] = []
	for sample in samples:
		var time: float = sample[0]
		var world_rot: Dictionary = sample[1]
		for src_name in order:
			var ti := tgt.find_bone(MAP[src_name])
			var parent := tgt.get_bone_parent(ti)
			var parent_rot := tgt_world_rot
			if parent >= 0:
				var parent_name := tgt.get_bone_name(parent)
				var found := false
				for other in MAP:
					if MAP[other] == parent_name:
						parent_rot = world_rot[other]
						found = true
				if not found:
					# Knochen ohne Gegenstück (z. B. Fingerwurzel): Ruhepose
					parent_rot = tgt_world_rot * tgt.get_bone_global_rest(parent).basis.orthonormalized().get_rotation_quaternion()
			var local: Quaternion = parent_rot.inverse() * (world_rot[src_name] as Quaternion)
			out.rotation_track_insert_key(rot_tracks[src_name], time, local.normalized())
		# Hüfte: Bewegung gegenüber der Ruhepose, Drift der Schleife linear abgezogen
		var t01 := time / maxf(out.length, 0.001)
		var hip: Vector3 = (sample[2] as Vector3) - hip_start.lerp(hip_end, t01)
		if strip:
			var moved: Vector3 = ((sample[2] as Vector3) - hip_start) * hip_ratio
			root_table.append("[%.3f, %.3f, %.3f]" % [time, moved.x, moved.z])
			hip = Vector3(0.0, (sample[2] as Vector3).y - hip_start.y, 0.0)
		var hip_skel := tgt.get_bone_rest(tgt.find_bone("mixamorig_Hips")).origin + tgt_world.basis.inverse() * (hip * hip_ratio)
		out.position_track_insert_key(hip_track, time, hip_skel)

	if strip:
		print("WURZEL := [" + ", ".join(root_table) + "]")
	out.resource_name = args[2]
	print("%s: %d Tracks, %.2fs, Drift %s -> %s" % [args[2], out.get_track_count(), out.length, (hip_end - hip_start).snapped(Vector3.ONE * 0.01), args[1]])
	print(ResourceSaver.save(out, args[1]))
	quit()


func _mirrored_name(bone: String) -> String:
	if bone.begins_with("Left"):
		return "Right" + bone.substr(4)
	if bone.begins_with("Right"):
		return "Left" + bone.substr(5)
	return bone
