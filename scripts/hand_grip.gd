extends SkeletonModifier3D
## Schließt die Finger beider Hände zur Faust, z. B. um den Stiel der Eispickel.
## Jede Fingerkette (Zeige-, Mittel-, Ring-, kleiner Finger) dreht sich um die Querachse
## der Hand (vom kleinen zum Zeigefinger), der Daumen legt sich darüber.

const FINGERS := ["Index", "Middle", "Ring", "Pinky"]

## Krümmung je Fingerglied in Grad (Grundglied, Mittelglied, Endglied).
@export var curl_degrees := Vector3(70.0, 80.0, 55.0)
## Daumen: Drehung zur Handfläche hin in Grad.
@export var thumb_degrees := -30.0
## Drehsinn der Krümmung (Handfläche liegt je nach Rig auf der anderen Seite).
@export var curl_sign := 1.0

## Gewünschte Lage der Hand (Welt) je Seite, 0 = links, 1 = rechts; ohne Eintrag bleibt
## die Hand, wie Animation und IK sie stellen.
var only_hand := -1  # -1 für beide Eispickel
var hand_world: Array = [null, null]


func set_hand_basis(side: int, basis) -> void:
	hand_world[side] = basis


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for i in 2:
		if only_hand >= 0 and i != only_hand:
			continue
		var side: String = ["Left", "Right"][i]
		var hand := sk.find_bone("mixamorig_%sHand" % side)
		if hand >= 0 and hand_world[i] != null:
			_set_global_basis(sk, hand, hand_world[i])
		var index := sk.find_bone("mixamorig_%sHandIndex1" % side)
		var pinky := sk.find_bone("mixamorig_%sHandPinky1" % side)
		if hand < 0 or index < 0 or pinky < 0:
			continue
		var across := (sk.get_bone_global_pose(index).origin - sk.get_bone_global_pose(pinky).origin).normalized()
		# Links und rechts sind gespiegelt: gleiche Krümmung braucht den umgekehrten Drehsinn
		var sign := curl_sign * (1.0 if side == "Left" else -1.0)
		for finger in FINGERS:
			for seg in 3:
				var bone := sk.find_bone("mixamorig_%sHand%s%d" % [side, finger, seg + 1])
				if bone < 0:
					break
				_rotate_global(sk, bone, across, deg_to_rad(curl_degrees[seg]) * sign * influence)
		var palm_dir := (sk.get_bone_global_pose(sk.find_bone("mixamorig_%sHandMiddle1" % side)).origin \
			- sk.get_bone_global_pose(hand).origin).normalized()
		for seg in 2:
			var thumb := sk.find_bone("mixamorig_%sHandThumb%d" % [side, seg + 2])
			if thumb >= 0:
				_rotate_global(sk, thumb, palm_dir, deg_to_rad(thumb_degrees) * sign * influence)


## Stellt die Drehung eines Knochens so, dass er im Weltraum die Lage "world" hat.
func _set_global_basis(sk: Skeleton3D, bone: int, world: Basis) -> void:
	var target := (sk.global_basis.orthonormalized().inverse() * world).orthonormalized()
	var parent := sk.get_bone_parent(bone)
	var parent_basis := sk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	var current := sk.get_bone_global_pose(bone).basis
	var local := (parent_basis.inverse() * target).orthonormalized()
	var w := influence
	var blended := sk.get_bone_pose_rotation(bone).slerp(local.get_rotation_quaternion(), w) if w < 1.0 else local.get_rotation_quaternion()
	sk.set_bone_pose_rotation(bone, blended)


## Dreht einen Knochen um eine Achse im Skelettraum (die Kinder drehen mit).
func _rotate_global(sk: Skeleton3D, bone: int, axis: Vector3, angle: float) -> void:
	var global := sk.get_bone_global_pose(bone)
	var local_axis := (global.basis.orthonormalized().inverse() * axis).normalized()
	var rot := sk.get_bone_pose_rotation(bone) * Quaternion(local_axis, angle)
	sk.set_bone_pose_rotation(bone, rot)
