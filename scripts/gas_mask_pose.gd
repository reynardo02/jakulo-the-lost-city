extends SkeletonModifier3D
## Arm-Haltung beim Halten der Gasmaske (scripts/gas_mask_hand.gd). Legt eine Meshy-Animation
## (aufs Spielerskelett übertragen) nur auf den Arm, der die Maske hält, und ein wenig auf
## Oberkörper und Kopf. Beine, Hüfte und der andere Arm laufen weiter wie die normale
## Animation. `time` wählt das Bild der Animation (der Halter fährt es beim Heben von
## `raise_from` bis `hold_at` ab), `weight` blendet von der normalen Haltung zur Maske.

var animation: Animation
var time := 0.0
var weight := 0.0
var bones := {}   # Knochenname -> wie stark er der Animation folgt
var _bones: Array[int] = []
var _tracks: Array[int] = []
var _amounts: Array[float] = []


func setup(sk: Skeleton3D, anim: Animation, bone_amounts: Dictionary) -> void:
	animation = anim
	bones = bone_amounts
	_bones.clear()
	_tracks.clear()
	_amounts.clear()
	for bone_name in bones:
		var bone := sk.find_bone(bone_name)
		var track := _rotation_track(bone_name)
		if bone >= 0 and track >= 0:
			_bones.append(bone)
			_tracks.append(track)
			_amounts.append(bones[bone_name])


func _rotation_track(bone_name: String) -> int:
	for t in animation.get_track_count():
		if animation.track_get_type(t) == Animation.TYPE_ROTATION_3D \
				and String(animation.track_get_path(t)).ends_with(":" + bone_name):
			return t
	return -1


## Lage eines Knochens zum Zeitpunkt `at` im Raum des Skeletts, wenn nur dieser Modifier auf
## die Ruhepose wirkt (alle übrigen Knochen in Ruhepose).
func animated_global_pose(sk: Skeleton3D, bone: int, at: float) -> Transform3D:
	var chain: Array[int] = []
	var b := bone
	while b >= 0:
		chain.push_front(b)
		b = sk.get_bone_parent(b)
	var pose := Transform3D.IDENTITY
	for i in chain:
		var local := sk.get_bone_rest(i)
		var bone_name := sk.get_bone_name(i)
		var track := _rotation_track(bone_name) if bones.has(bone_name) else -1
		if track >= 0:
			var rest := local.basis.get_rotation_quaternion()
			var q := rest.slerp(animation.rotation_track_interpolate(track, at), bones[bone_name])
			local.basis = Basis(q).scaled(local.basis.get_scale())
		pose = pose * local
	return pose


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or animation == null or weight <= 0.0:
		return
	for i in _bones.size():
		var target := animation.rotation_track_interpolate(_tracks[i], time)
		var current := sk.get_bone_pose_rotation(_bones[i])
		sk.set_bone_pose_rotation(_bones[i], current.slerp(target, weight * influence * _amounts[i]))
