extends BoneAttachment3D
## Das Modell ist Kind der Hand. Nur der Arm wird über IK geführt, damit die
## Griffstelle auch beim Laufen und bei einem Kameraschwenk in der Faust bleibt.
const GRIP := preload("res://scripts/hand_grip.gd")
var _ik: TwoBoneIK3D
var _fist: SkeletonModifier3D
var _wrist := Marker3D.new()
var _elbow := Marker3D.new()
var _left: bool
var _player: Node3D
var _wanted := false
var _feet := Vector2i(-1, -1)
var _swing := 0.0
var _crouch := 0.0
var prop: Node3D


func equip(player: Node3D, sk: Skeleton3D, left: bool, model: Node3D, grip_height: float, size: float) -> void:
	_player = player
	_left = left
	if not left:
		_feet = Vector2i(sk.find_bone("mixamorig_LeftFoot"), sk.find_bone("mixamorig_RightFoot"))
	var side := "Left" if left else "Right"
	name = "SchleuderHand" if left else "FackelHand"
	bone_name = "mixamorig_%sHand" % side
	_ik = TwoBoneIK3D.new()
	_ik.name = name + "IK"
	_ik.active = false
	sk.add_child(_ik)
	_ik.setting_count = 1
	_ik.add_child(_wrist)
	_ik.add_child(_elbow)
	_ik.set_root_bone_name(0, "mixamorig_%sArm" % side)
	_ik.set_middle_bone_name(0, "mixamorig_%sForeArm" % side)
	_ik.set_end_bone_name(0, bone_name)
	_ik.set_target_node(0, _ik.get_path_to(_wrist))
	_ik.set_pole_node(0, _ik.get_path_to(_elbow))
	_fist = GRIP.new()
	_fist.name = name + "Griff"
	_fist.active = false
	_fist.only_hand = 0 if left else 1
	_fist.curl_degrees = Vector3(66, 78, 52)
	sk.add_child(_fist)
	sk.add_child(self)
	prop = model
	add_child(prop)
	# Die lokale X-Achse des Handknochens verläuft entlang des Stiels.
	var thumb := Vector3.UP if left else Vector3.DOWN
	var hand := Basis(thumb, Vector3.BACK, thumb.cross(Vector3.BACK))
	prop.basis = hand.inverse().scaled(Vector3.ONE * size)
	prop.position = Vector3(0, 0.098, 0.033) - prop.basis.y * grip_height
	process_priority = 110
	show_item(false)


func show_item(on: bool) -> void:
	_wanted = on
	_process(0.0)


func _process(delta: float) -> void:
	# Die Fackel kann bereits vor Player._ready() aus dem Spielstand aktiv sein.
	var available: bool = (_wanted and _player.is_node_ready()
			and not (_player.arm_ik and _player.arm_ik.active)
			and not _player.current_vine and _player.action_anim.is_empty()
			and not _sling_in_hands())
	if prop.visible != available:
		prop.visible = available
		_ik.active = available
		_fist.active = available
	if not available:
		_swing = 0.0
		return
	var frame: Transform3D = _player.visuals.global_transform.orthonormalized()
	var forward := frame.basis.z
	if _left:
		var camera := get_viewport().get_camera_3d()
		if camera:
			forward = -camera.global_basis.z
			forward.y = 0
			forward = forward.normalized()
			if forward.length_squared() > 0.5:
				_player.visuals.global_rotation.y = atan2(forward.x, forward.z)
				frame = _player.visuals.global_transform.orthonormalized()
		_wrist.global_position = frame * Vector3(0.18, 1.31, 0.37)
		_elbow.global_position = frame * Vector3(0.48, 0.87, 0.04)
		_fist.set_hand_basis(0, Basis(Vector3.UP, frame.basis.z, Vector3.UP.cross(frame.basis.z)))
	else:
		_update_torch_pose(frame, delta)


## Beim Schleudern braucht der Spieler beide Hände (scripts/sling_hand.gd): Fackel weglegen.
func _sling_in_hands() -> bool:
	var sling := get_node_or_null("/root/Sling")
	return sling != null and sling.get("hands_busy") == true


func _update_torch_pose(frame: Transform3D, delta: float) -> void:
	# Der rechte Arm folgt dem linken Fuß der tatsächlichen Laufanimation.
	var stride := 0.0
	var velocity: Vector3 = _player.velocity
	var speed := Vector2(velocity.x, velocity.z).length()
	if _feet.x >= 0 and _feet.y >= 0 and _player.is_on_floor() and speed > 0.1:
		var sk := get_parent() as Skeleton3D
		var separation := sk.get_bone_global_pose(_feet.x).origin - sk.get_bone_global_pose(_feet.y).origin
		stride = clampf((sk.global_basis * separation).dot(frame.basis.z), -1.0, 1.0)
	_swing = lerpf(_swing, stride, 1.0 - exp(-18.0 * delta))
	_crouch = lerpf(_crouch, float(_player.is_sneaking), 1.0 - exp(-12.0 * delta))
	var lift := 0.045 * _swing + 0.025 * _swing * _swing - 0.24 * _crouch
	_wrist.global_position = frame * Vector3(-0.33, 1.10 + lift, 0.29 + 0.13 * _swing)
	_elbow.global_position = frame * Vector3(-0.51, 0.83 + lift, -0.02 + 0.08 * _swing)
	# Die Faust kippt leicht mit. Der Stiel bleibt fest im Griff.
	var tilt := frame.basis * Basis(Vector3.RIGHT, 0.035 - 0.12 * _swing)
	_fist.set_hand_basis(1, Basis(-tilt.y, tilt.z, -tilt.x))


func _exit_tree() -> void:
	for modifier in [_ik, _fist]:
		if is_instance_valid(modifier) and not modifier.is_queued_for_deletion():
			modifier.queue_free()
