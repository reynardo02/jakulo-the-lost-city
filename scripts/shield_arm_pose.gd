extends SkeletonModifier3D
## Linker Arm in Schild-Haltung (scripts/shield_block.gd). Legt die Meshy-Animation "Block1"
## (assets/character/anims/shield_block.res, aufs Spielerskelett übertragen) nur auf die Knochen
## des linken Arms: Unterarm quer vor der Brust, Faust vor dem Kinn. Beine, Hüfte und rechter
## Arm laufen weiter wie die normale Animation (Gehen, Stehen, Fackel in der Rechten).
## `weight` blendet von der normalen Haltung (0) zur Schild-Haltung (1).

## Knochen und wie stark sie der Animation folgen. Der Oberkörper dreht sich halb mit (linke
## Schulter etwas vor, wie man einen Schild hält), Kopf und Blick bleiben nach vorn.
const BONES := {
	"mixamorig_Spine": 0.5, "mixamorig_Spine1": 0.5, "mixamorig_Spine2": 0.5,
	"mixamorig_LeftShoulder": 1.0, "mixamorig_LeftArm": 1.0, "mixamorig_LeftForeArm": 1.0,
	"mixamorig_LeftHand": 1.0,
}

var animation: Animation
var weight := 0.0
var _time := 0.0
var _bones: Array[int] = []
var _tracks: Array[int] = []
var _amounts: Array[float] = []


func setup(sk: Skeleton3D, anim: Animation) -> void:
	animation = anim
	_bones.clear()
	_tracks.clear()
	_amounts.clear()
	for bone_name in BONES:
		var bone := sk.find_bone(bone_name)
		var track := _rotation_track(bone_name)
		if bone >= 0 and track >= 0:
			_bones.append(bone)
			_tracks.append(track)
			_amounts.append(BONES[bone_name])


func _rotation_track(bone_name: String) -> int:
	for t in animation.get_track_count():
		if animation.track_get_type(t) == Animation.TYPE_ROTATION_3D \
				and String(animation.track_get_path(t)).ends_with(":" + bone_name):
			return t
	return -1


## Lage eines Knochens zum Zeitpunkt `time`, im Raum des Skeletts, so wie dieser Modifier ihn
## über die Ruhepose legt (Hüfte und übrige Knochen in Ruhepose).
func animated_global_pose(sk: Skeleton3D, bone: int, time: float) -> Transform3D:
	var chain: Array[int] = []
	var b := bone
	while b >= 0:
		chain.push_front(b)
		b = sk.get_bone_parent(b)
	var pose := Transform3D.IDENTITY
	for i in chain:
		var local := sk.get_bone_rest(i)
		var bone_name := sk.get_bone_name(i)
		var track := _rotation_track(bone_name) if BONES.has(bone_name) else -1
		if track >= 0:
			var rest := local.basis.get_rotation_quaternion()
			var q := rest.slerp(animation.rotation_track_interpolate(track, time), BONES[bone_name])
			local.basis = Basis(q).scaled(local.basis.get_scale())
		pose = pose * local
	return pose


func advance(delta: float) -> void:
	if animation and animation.length > 0.0:
		_time = fmod(_time + delta, animation.length)


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or animation == null or weight <= 0.0:
		return
	for i in _bones.size():
		var target := animation.rotation_track_interpolate(_tracks[i], _time)
		var current := sk.get_bone_pose_rotation(_bones[i])
		sk.set_bone_pose_rotation(_bones[i], current.slerp(target, weight * influence * _amounts[i]))
