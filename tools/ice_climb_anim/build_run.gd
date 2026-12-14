extends SceneTree
## Sprint in Modellkoordinaten (+Z vorwÃ¤rts). Aus dem Projekt mit --headless -s starten.
const MODEL := "res://assets/character/Meshy_AI_Adventure_Scout_All_Animations(1).glb"
const OUTPUT := "res://assets/character/anims/scout_run.res"
const FRAMES := 36
const PERIOD := 0.55
# ZwÃ¶lf Posen ab Bodenkontakt. Winkel zur Senkrechten, positiv nach vorn.
const THIGH := [39, 29, 5, -21, -32, -27, -10, 17, 44, 58, 56, 48]
const SHIN := [3, -23, -42, -49, -74, -103, -123, -108, -70, -34, -4, 12]
const BOOT := [-5, 0, 12, 31, 51, 65, 66, 54, 35, 18, 3, -10]
var sk: Skeleton3D
var clip := Animation.new()
var tracks := {}
var poses := {}


func _initialize() -> void:
	var model := (load(MODEL) as PackedScene).instantiate()
	sk = model.find_children("*", "Skeleton3D", true, false)[0]
	var player := model.get_node("AnimationPlayer") as AnimationPlayer
	var path := player.get_node(player.root_node).get_path_to(sk)
	clip.resource_name = "ScoutRun"
	clip.length = PERIOD
	clip.loop_mode = Animation.LOOP_LINEAR
	for frame in range(FRAMES + 1):
		var phase := float(frame % FRAMES) / FRAMES
		var time := frame * PERIOD / FRAMES
		_pose(phase)
		for bone in poses:
			var id := _id(bone)
			var parent := sk.get_bone_parent(id)
			var local: Basis = poses[bone]
			if parent >= 0:
				var name := String(sk.get_bone_name(parent)).trim_prefix("mixamorig_")
				local = poses[name].inverse() * local
			if frame == 0:
				tracks[bone] = clip.add_track(Animation.TYPE_ROTATION_3D)
				clip.track_set_path(tracks[bone], NodePath("%s:%s" % [path, sk.get_bone_name(id)]))
			clip.rotation_track_insert_key(tracks[bone], time, local.get_rotation_quaternion())
		if frame == 0:
			tracks.height = clip.add_track(Animation.TYPE_POSITION_3D)
			clip.track_set_path(tracks.height, NodePath("%s:mixamorig_Hips" % path))
		var hip := sk.get_bone_rest(_id("Hips")).origin
		hip.x += 0.021 * cos(TAU * (phase - 0.08))
		# Beim Aufsetzen und Abdrücken die Sohlenhöhe halten, dazwischen das Gewicht abfedern.
		var stride := fposmod(phase * 2.0, 1.0)
		hip.y = _angle([0.89, 0.89, 0.89, 0.89, 0.895, 0.91, 0.932, 0.946, 0.95, 0.946, 0.932, 0.909], stride)
		clip.position_track_insert_key(tracks.height, time, hip)
	model.free()
	quit(ResourceSaver.save(clip, OUTPUT))


func _id(bone: String) -> int:
	return sk.find_bone("mixamorig_" + bone)


func _rest(bone: String) -> Transform3D:
	return sk.get_bone_global_rest(_id(bone))


func _angle(values: Array, t: float) -> float:
	var f := t * values.size()
	var i := floori(f)
	var n := values.size()
	return cubic_interpolate(values[i], values[(i+1)%n], values[(i+n-1)%n], values[(i+2)%n], f-i)


func _aim(bone: String, end: String, angle: float, spread: float) -> Basis:
	var a := deg_to_rad(angle)
	var dir := Vector3(spread, -cos(a), sin(a)).normalized()
	var start := _rest(bone)
	var delta := Basis(Quaternion((_rest(end).origin - start.origin).normalized(), dir))
	poses[bone] = delta * start.basis
	return delta


func _pose(phase: float) -> void:
	var swing := cos(TAU * (phase + 0.035))
	var roll := sin(TAU * phase)
	for bone in ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head"]:
		var i := ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head"].find(bone)
		var tilt: float = [9, 12, 15, 17, 12, 5][i]
		var yaw: float = [-10, -3, 5, 12, 6, 2][i]
		var turn := Basis.from_euler(Vector3(deg_to_rad(tilt), deg_to_rad(yaw * swing), 0.035 * roll))
		poses[bone] = turn * _rest(bone).basis
	for side in ["Left", "Right"]:
		var sign_x := 1.0 if side == "Left" else -1.0
		var t := fposmod(phase + (0.0 if side == "Left" else 0.5), 1.0)
		poses[side+"Shoulder"] = poses.Spine2 * _rest("Spine2").basis.inverse() * _rest(side+"Shoulder").basis
		var arm := -18.0 - 39.0 * cos(TAU * t)
		_aim(side+"Arm", side+"ForeArm", arm, sign_x * 0.23)
		var forearm := _aim(side+"ForeArm", side+"Hand", arm + 82.0 - 9.0 * cos(TAU * (t - 0.06)), -sign_x * 0.17)
		poses[side+"Hand"] = forearm * _rest(side+"Hand").basis
		_aim(side+"UpLeg", side+"Leg", _angle(THIGH, t), -sign_x * 0.055)
		_aim(side+"Leg", side+"Foot", _angle(SHIN, t), -sign_x * 0.035)
		var foot := Basis(Vector3.RIGHT, deg_to_rad(_angle(BOOT, t)))
		for part in ["Foot", "ToeBase"]:
			poses[side+part] = foot * _rest(side+part).basis
