extends SkeletonModifier3D
## Schleuder-Haltung des Spielers (scripts/sling_hand.gd). Legt die Meshy-Animation
## "Archery Shot 1" (gespiegelt aufs Spielerskelett übertragen, assets/character/anims/sling_draw.res)
## über die normale Animation: Der rechte Arm streckt die Schleuder zum Ziel, die linke Hand
## zieht das Band bis an die Wange. Oberkörper, Arme und Kopf folgen ganz; Hüfte und Beine nur
## im Stand (`stand`), damit der Spieler beim Gehen weiter normal läuft.
## `pitch` neigt den Oberkörper zum Ziel hinauf oder hinunter (Bogenmaß, um `lateral`).

const UPPER := {
	"mixamorig_Spine": 1.0, "mixamorig_Spine1": 1.0, "mixamorig_Spine2": 1.0,
	"mixamorig_Neck": 1.0, "mixamorig_Head": 1.0,
	"mixamorig_LeftShoulder": 1.0, "mixamorig_LeftArm": 1.0, "mixamorig_LeftForeArm": 1.0,
	"mixamorig_LeftHand": 1.0,
	"mixamorig_RightShoulder": 1.0, "mixamorig_RightArm": 1.0, "mixamorig_RightForeArm": 1.0,
	"mixamorig_RightHand": 1.0,
}
const LOWER := [
	"mixamorig_Hips", "mixamorig_LeftUpLeg", "mixamorig_LeftLeg", "mixamorig_LeftFoot",
	"mixamorig_LeftToeBase", "mixamorig_RightUpLeg", "mixamorig_RightLeg", "mixamorig_RightFoot",
	"mixamorig_RightToeBase",
]

var animation: Animation
var time := 0.0
var weight := 0.0
var stand := 1.0
var pitch := 0.0
var lateral := Vector3.RIGHT   ## Welt-Achse für `pitch`
var _bones: Array[int] = []
var _tracks: Array[int] = []
var _lower: Array[bool] = []
var _pitch_bone := -1


func setup(sk: Skeleton3D, anim: Animation) -> void:
	animation = anim
	_bones.clear()
	_tracks.clear()
	_lower.clear()
	for bone_name in UPPER.keys() + LOWER:
		var bone := sk.find_bone(bone_name)
		var track := _rotation_track(bone_name)
		if bone >= 0 and track >= 0:
			_bones.append(bone)
			_tracks.append(track)
			_lower.append(bone_name in LOWER)
	_pitch_bone = sk.find_bone("mixamorig_Spine1")


func _rotation_track(bone_name: String) -> int:
	for t in animation.get_track_count():
		if animation.track_get_type(t) == Animation.TYPE_ROTATION_3D \
				and String(animation.track_get_path(t)).ends_with(":" + bone_name):
			return t
	return -1


## Wohin der rechte Arm (Schulter -> Hand) zur Zeit `at` zeigt, im Raum des Skeletts, wenn
## nur der Oberkörper der Animation folgt (`with_legs` false) oder auch Hüfte und Beine.
func arm_direction(sk: Skeleton3D, at: float, with_legs: bool) -> Vector3:
	var shoulder := _pose_of(sk, sk.find_bone("mixamorig_RightArm"), at, with_legs)
	var hand := _pose_of(sk, sk.find_bone("mixamorig_RightHand"), at, with_legs)
	return hand.origin - shoulder.origin


func _pose_of(sk: Skeleton3D, bone: int, at: float, with_legs: bool) -> Transform3D:
	var chain: Array[int] = []
	var b := bone
	while b >= 0:
		chain.push_front(b)
		b = sk.get_bone_parent(b)
	var pose := Transform3D.IDENTITY
	for i in chain:
		var local := sk.get_bone_rest(i)
		var k := _bones.find(i)
		if k >= 0 and (with_legs or not _lower[k]):
			var q := animation.rotation_track_interpolate(_tracks[k], at)
			local.basis = Basis(q).scaled(local.basis.get_scale())
		pose = pose * local
	return pose


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or animation == null or weight <= 0.0:
		return
	var w := weight * influence
	for i in _bones.size():
		var amount := w * (stand if _lower[i] else 1.0)
		if amount <= 0.0:
			continue
		var target := animation.rotation_track_interpolate(_tracks[i], time)
		var current := sk.get_bone_pose_rotation(_bones[i])
		sk.set_bone_pose_rotation(_bones[i], current.slerp(target, amount))
	if _pitch_bone >= 0 and absf(pitch) > 0.001:
		# Oberkörper um die Querachse zum Ziel neigen (in Weltrichtung, dann zurück ins Lokale)
		var axis := (sk.global_basis.orthonormalized().inverse() * lateral).normalized()
		var global := sk.get_bone_global_pose(_pitch_bone)
		var turned := Quaternion(axis, pitch * w) * global.basis.get_rotation_quaternion()
		var parent := sk.get_bone_parent(_pitch_bone)
		var parent_rot := sk.get_bone_global_pose(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
		sk.set_bone_pose_rotation(_pitch_bone, (parent_rot.inverse() * turned).normalized())
