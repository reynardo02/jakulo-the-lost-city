extends Node3D
## James in der Schaltkammer: Modell, Animationen, Knüppel und die Bewegungen, die der
## Ablauf (switch_chamber.gd) braucht: gehen, sich umdrehen, ausholen und zuschlagen.
##
## Modell: assets/prolog/james.glb (Meshy-Rig mit Idle, Talk, Talk2, Walk, Jump; gebaut im
## Prolog-Thread). Fehlt es, steht das Modell des Spielers in dunklen Farben als Platzhalter da.
## Einen Knüppelschlag hat der Rig noch nicht. Der Schlag ist deshalb eine Pose, die
## ArmPose (unten) über die laufende Animation legt: Oberarm und Unterarm werden in
## Modellrichtung gedreht (hoch hinter den Kopf, dann nach vorn unten).

signal kicked(from: Vector3)

const MODEL := "res://assets/prolog/james.glb"
## Bogen und Köcher aus dem Prolog (an den Knochen "Spine", Szene schon auf cm skaliert).
const BOW_GEAR := "res://scenes/characters/james_bow_gear.tscn"
## Kampf-Animationen von Meshy (Swing, Run, Hit, Throw, Sneak, Push) für denselben Rig,
## gebaut mit tools/act2/build_james_fight_anims.gd. Nur für das echte Modell.
const FIGHT_ANIMS := "res://assets/prolog/james_fight_anims.res"
const FIGHT_LIBRARY := &"kampf"
## Achse des Handknochens, in die der Knüppel zeigt (am Hammerschlag ausprobiert).
static var CLUB_HAND_AXIS := Vector3(-1, 0, 0)
const FALLBACK := "res://assets/character/Meshy_AI_Adventure_Scout_All_Animations(1).glb"
const WALK_SPEED := 2.6
const RUN_SPEED := 4.2
## Meshy-Name -> Name im Platzhalter (Spielermodell, Mixamo).
const FALLBACK_ANIMS := {"Idle": "Idle_9", "Talk": "Idle_9", "Talk2": "Idle_9", "Walk": "Walking", "Run": "Running", "Jump": "Jump_with_Arms_Open"}
const FALLBACK_BONES := {"RightArm": "mixamorig_RightArm", "RightForeArm": "mixamorig_RightForeArm", "RightHand": "mixamorig_RightHand", "Spine": "mixamorig_Spine2"}

## Armhaltung im Modellraum (+z = Blickrichtung, -x = rechte Seite der Figur).
const POSE_REST := 0
const POSE_RAISED := 1   # Knüppel hoch hinter dem Kopf
const POSE_STRUCK := 2   # nach vorn unten durchgezogen
const POSE_THROW := 3    # Arm vorgestreckt, offene Hand (Sand)
const ARM_DIRS := {
	POSE_RAISED: [Vector3(-0.35, 0.92, -0.18), Vector3(-0.1, 0.35, -0.93)],
	POSE_STRUCK: [Vector3(-0.2, 0.05, 0.98), Vector3(-0.08, -0.62, 0.78)],
	POSE_THROW: [Vector3(-0.25, 0.2, 0.95), Vector3(-0.15, 0.3, 0.94)],
}

var anim: AnimationPlayer
var skeleton: Skeleton3D
var club: Node3D
var placeholder := false
var _current := ""
var _arm: ArmPose


func _ready() -> void:
	var path := MODEL if ResourceLoader.exists(MODEL) else FALLBACK
	placeholder = path == FALLBACK
	var model := (load(path) as PackedScene).instantiate() as Node3D
	model.name = "Modell"
	add_child(model)
	for body in model.find_children("*", "CollisionObject3D", true, false):
		body.free()
	# Beide Modelle sind schon in Metern (1,8 m), Füße auf y = 0.
	if placeholder:
		_darken(model)
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		anim = players[0]
		if not placeholder and ResourceLoader.exists(FIGHT_ANIMS) and not anim.has_animation_library(FIGHT_LIBRARY):
			anim.add_animation_library(FIGHT_LIBRARY, load(FIGHT_ANIMS) as AnimationLibrary)
		for clip in anim.get_animation_list():
			if clip in ["Idle", "Walk", "Talk", "Talk2", "Idle_9", "Walking", "Running"]:
				anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		skeleton = skeletons[0]
		_arm = ArmPose.new()
		_arm.name = "Knueppelarm"
		_arm.arm = skeleton.find_bone(_bone("RightArm"))
		_arm.fore_arm = skeleton.find_bone(_bone("RightForeArm"))
		_arm.hand = skeleton.find_bone(_bone("RightHand"))
		_arm.frame = self
		skeleton.add_child(_arm)
	if not placeholder and skeleton and ResourceLoader.exists(BOW_GEAR):
		var mount := BoneAttachment3D.new()
		mount.name = "Ruecken"
		mount.bone_name = "Spine"
		skeleton.add_child(mount)
		mount.add_child((load(BOW_GEAR) as PackedScene).instantiate())
	club = _make_club()
	club.visible = false
	if skeleton:
		skeleton.skeleton_updated.connect(_place_club)
	play("Idle")


func _bone(meshy_name: String) -> String:
	return FALLBACK_BONES[meshy_name] if placeholder else meshy_name


## Tritt des Spielers (kick_attack.gd, nur solange James in der Gruppe "kick_target" ist).
func kick_hit(from: Vector3) -> void:
	kicked.emit(from)


## Spielt eine Animation (Meshy-Name). Gibt es sie nicht, bleibt die alte.
func play(clip: String, blend := 0.25) -> void:
	if anim == null:
		return
	var real: String = FALLBACK_ANIMS.get(clip, clip) if placeholder else clip
	if not anim.has_animation(real) and anim.has_animation("%s/%s" % [FIGHT_LIBRARY, clip]):
		real = "%s/%s" % [FIGHT_LIBRARY, clip]
	if clip == "Run" and not anim.has_animation(real):
		real = "Walk"
	if not anim.has_animation(real) or _current == real:
		return
	_current = real
	anim.play(real, blend)


## true, wenn der Rig die Meshy-Animation hat (sonst nimmt switch_chamber.gd die Armhaltung).
func has_clip(clip: String) -> bool:
	return anim != null and not placeholder and anim.has_animation("%s/%s" % [FIGHT_LIBRARY, clip])


## Spielt eine Animation von vorn ab `from` (Sekunden), auch wenn sie schon läuft.
func play_from(clip: String, from := 0.0, blend := 0.15) -> void:
	_current = ""
	play(clip, blend)
	if anim and from > 0.0:
		anim.seek(from, true)


## Dreht James (Modellfront +z) zum Punkt.
func face(target: Vector3) -> void:
	var flat := target - global_position
	flat.y = 0.0
	if flat.length() > 0.05:
		global_rotation.y = atan2(flat.x, flat.z)


## Weicher Blickwechsel für die Kampfsteuerung.
func turn_toward(target: Vector3, delta: float, speed := 6.0) -> void:
	var flat := target - global_position
	if Vector2(flat.x, flat.z).length() < 0.05:
		return
	global_rotation.y = lerp_angle(global_rotation.y, atan2(flat.x, flat.z), 1.0 - exp(-speed * delta))


## Armhaltung setzen; time = 0 springt sofort hin.
func pose(which: int, time := 0.2) -> Tween:
	if _arm == null:
		return null
	if _arm.motion:
		_arm.motion.kill()
	if which == POSE_REST:
		_arm.motion = create_tween()
		_arm.motion.tween_property(_arm, "weight", 0.0, time)
		return _arm.motion
	var dirs: Array = ARM_DIRS[which]
	_arm.from_upper = _arm.upper_dir
	_arm.from_lower = _arm.lower_dir
	if _arm.weight < 0.01:
		_arm.from_upper = dirs[0]
		_arm.from_lower = dirs[1]
	_arm.to_upper = dirs[0]
	_arm.to_lower = dirs[1]
	_arm.blend = 0.0
	_arm.motion = create_tween().set_parallel()
	_arm.motion.tween_property(_arm, "blend", 1.0, maxf(time, 0.01)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN if which == POSE_STRUCK else Tween.EASE_OUT)
	_arm.motion.tween_property(_arm, "weight", 1.0, maxf(time * 0.6, 0.01))
	return _arm.motion


func _place_club() -> void:
	if club.visible and _arm.hand >= 0:
		# Der Knüppel steckt in der Faust und zeigt quer zum Unterarm nach "oben".
		var hand := skeleton.global_transform * skeleton.get_bone_global_pose(_arm.hand)
		var elbow := skeleton.global_transform * skeleton.get_bone_global_pose(_arm.fore_arm)
		var along := (hand.origin - elbow.origin).normalized()
		var axis: Vector3
		if _arm.weight > 0.01:
			var side := global_basis.x.normalized()
			axis = (along.cross(side).normalized() * 0.85 + along * 0.5).normalized()
		else:
			# Mit Meshy-Animation: der Knüppel folgt der Hand (Achse aus dem Handknochen).
			var hand_axis: Vector3 = hand.basis * CLUB_HAND_AXIS
			axis = (hand_axis.normalized() * 0.85 + along * 0.5).normalized()
		if axis.cross(along).length() < 0.01:
			axis = global_basis.y
		club.global_position = hand.origin + along * 0.06
		club.global_basis = Basis(axis.cross(along).normalized(), axis, along).orthonormalized()


func _make_club() -> Node3D:
	var holder := Node3D.new()
	holder.name = "Knueppel"
	add_child(holder)
	holder.top_level = true
	var wood := StandardMaterial3D.new()
	wood.albedo_texture = preload("res://assets/cave/textures/wood_planks_diffuse_1k.jpg")
	wood.albedo_color = Color(0.55, 0.38, 0.24)
	wood.roughness = 0.9
	var shaft := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.065
	mesh.bottom_radius = 0.028
	mesh.height = 0.7
	mesh.radial_segments = 10
	mesh.material = wood
	shaft.mesh = mesh
	shaft.position.y = 0.25
	holder.add_child(shaft)
	var knot := MeshInstance3D.new()
	var head := SphereMesh.new()
	head.radius = 0.085
	head.height = 0.15
	head.material = wood
	knot.mesh = head
	knot.position.y = 0.58
	holder.add_child(knot)
	return holder


# Platzhalter: dunkle Jacke, damit man ihn nicht mit dem Spieler verwechselt.
func _darken(model: Node3D) -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			if source == null:
				continue
			var tinted := source.duplicate() as BaseMaterial3D
			tinted.albedo_color = Color(0.55, 0.32, 0.3)
			mesh.set_surface_override_material(surface, tinted)


## Legt eine Armhaltung über die laufende Animation: Oberarm und Unterarm zeigen in die
## gewünschte Richtung (Modellraum), die Hand bleibt, wie die Animation sie dreht.
class ArmPose extends SkeletonModifier3D:
	var arm := -1
	var fore_arm := -1
	var hand := -1
	var weight := 0.0
	var blend := 1.0
	var from_upper := Vector3.UP
	var from_lower := Vector3.UP
	var to_upper := Vector3.UP
	var to_lower := Vector3.UP
	var upper_dir := Vector3.UP
	var lower_dir := Vector3.UP
	var motion: Tween
	var frame: Node3D

	func _process_modification() -> void:
		var sk := get_skeleton()
		if sk == null or arm < 0 or fore_arm < 0 or hand < 0 or weight <= 0.001:
			return
		upper_dir = from_upper.slerp(to_upper, blend).normalized()
		lower_dir = from_lower.slerp(to_lower, blend).normalized()
		# Richtungen gelten für James (+z vorn); das Skelett kann im GLB gedreht sein.
		var to_skeleton := sk.global_basis.inverse() * frame.global_basis
		_aim(sk, arm, fore_arm, (to_skeleton * upper_dir).normalized())
		_aim(sk, fore_arm, hand, (to_skeleton * lower_dir).normalized())

	func _aim(sk: Skeleton3D, bone: int, child: int, want: Vector3) -> void:
		var global := sk.get_bone_global_pose(bone)
		var tip := sk.get_bone_global_pose(child).origin
		var now := (tip - global.origin).normalized()
		var target := now.slerp(want, weight).normalized()
		if now.cross(target).length() < 0.0001:
			return
		var turn := Basis(Quaternion(now, target))
		var parent := sk.get_bone_parent(bone)
		var parent_global := sk.get_bone_global_pose(parent) if parent >= 0 else Transform3D.IDENTITY
		var new_basis := turn * global.basis
		sk.set_bone_pose_rotation(bone, (parent_global.basis.inverse() * new_basis).get_rotation_quaternion())
