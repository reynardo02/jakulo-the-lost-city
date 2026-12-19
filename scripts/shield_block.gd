extends Node
## Schild der Prinzessin (Grüner Pfad). Hängt als Kind "Schild" am Spieler.
##
## Aktion "block" (X, Controller L1) gedrückt halten hebt das Schild vor den Körper, sobald
## man es hat (GameState.SHIELD_ITEM). Dann geht der Spieler langsam und kann nicht springen.
## Gegner fragen vor ihrem Treffer GameState.try_block(spieler, von) ab: kommt der Treffer
## von vorn, prallt er ab (block_impact: kleiner Rückstoß, dumpfer Schlag).
##
## L1 + R1 am Controller ist Schleichen (Pauls Belegung vom 16.12.): Solange R1 ("dynamite")
## mit gedrückt ist, blockt das Schild nicht.
##
## Den Schild sieht man nur, solange man ihn trägt, also beim Blocken. Dann liegt er am linken
## Unterarm (BoneAttachment), die linke Faust hält den Griff hinter dem Buckel, und der linke
## Arm spielt die Meshy-Haltung "Block1" (scripts/shield_arm_pose.gd): Unterarm quer vor der
## Brust, Schild vor Oberkörper und Gesicht. Beine und rechter Arm laufen normal weiter.

const MODEL := "res://assets/props/shield.glb"
const ARM_ANIM := "res://assets/character/anims/shield_block.res"
const ARM_POSE := preload("res://scripts/shield_arm_pose.gd")
const GRIP := preload("res://scripts/hand_grip.gd")
const FOREARM := "mixamorig_LeftForeArm"
const HAND := "mixamorig_LeftHand"
const DIAMETER := 0.62          # Meter
const SPEED_FACTOR := 0.4       # Anteil der normalen Laufgeschwindigkeit beim Blocken
const RAISE_TIME := 0.16        # Sekunden bis das Schild oben ist
const IMPACT_PUSH := 2.2        # m/s Rückstoß bei einem geblockten Treffer
const THUD := preload("res://assets/music/sounds/stone_hit.wav")
## Lage des Schilds zum Unterarm in der Block-Haltung: Mitte so weit vom Ellbogen zum
## Handgelenk (Anteil) und so weit vor dem Arm (m). Dort liegt die Faust am Griff.
const GRIP_ALONG := 0.95
const GRIP_FRONT := 0.125

var blocking := false

var _player: CharacterBody3D
var _skeleton: Skeleton3D
var _attachment: BoneAttachment3D
var _holder: Node3D
var _anchor: Node3D        # Griffpunkt am Unterarm, dort sitzt die Schildmitte
var _arm: SkeletonModifier3D
var _fist: SkeletonModifier3D
var _raise := 0.0
var _sound: AudioStreamPlayer3D


func _ready() -> void:
	_player = get_parent() as CharacterBody3D
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = THUD
	_sound.volume_db = -4.0
	add_child(_sound)
	_build_model.call_deferred()


func _build_model() -> void:
	var skeletons := _player.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	_skeleton = skeletons[0] as Skeleton3D
	var forearm := _skeleton.find_bone(FOREARM)
	if forearm < 0 or _skeleton.find_bone(HAND) < 0:
		return
	# Linker Arm: Meshy-Block-Haltung, danach die Faust um den Griff
	_arm = ARM_POSE.new()
	_arm.name = "SchildArm"
	_skeleton.add_child(_arm)
	_fist = GRIP.new()
	_fist.name = "SchildFaust"
	_fist.only_hand = 0
	_fist.curl_degrees = Vector3(72, 85, 55)
	_fist.active = false
	_skeleton.add_child(_fist)
	if ResourceLoader.exists(ARM_ANIM):
		_arm.setup(_skeleton, load(ARM_ANIM) as Animation)
	# Schild am Unterarm
	_attachment = BoneAttachment3D.new()
	_attachment.name = "SchildArmHalter"
	_attachment.bone_name = FOREARM
	_skeleton.add_child(_attachment)
	_anchor = Node3D.new()
	_anchor.name = "Griff"
	_attachment.add_child(_anchor)
	_holder = Node3D.new()
	_holder.name = "Schild"
	_anchor.add_child(_holder)
	var model: Node3D
	if ResourceLoader.exists(MODEL):
		model = (load(MODEL) as PackedScene).instantiate() as Node3D
		_fit(model)
	else:
		model = _fallback_model()
	_holder.add_child(model)
	_anchor.transform = _grip_offset(forearm)
	_holder.visible = false


## Griffpunkt im Raum des Unterarmknochens, ausgerechnet in der Block-Haltung: kurz vor dem
## Handgelenk und etwas vor dem Arm. Weil er am Knochen hängt, bleibt die Faust immer am
## Griff; die Drehung stellt _physics_process jedes Bild nach vorn.
func _grip_offset(forearm: int) -> Transform3D:
	var anim: Animation = _arm.animation
	if anim == null:
		return Transform3D(Basis.IDENTITY.scaled(Vector3.ONE / _skeleton_scale()), Vector3.ZERO)
	var elbow: Transform3D = _arm.animated_global_pose(_skeleton, forearm, 0.0)
	var wrist: Transform3D = _arm.animated_global_pose(_skeleton, _skeleton.find_bone(HAND), 0.0)
	var to_skeleton := _skeleton.global_basis.orthonormalized().inverse()
	var visuals := _player.get_node_or_null("visuals") as Node3D
	var forward_world: Vector3 = visuals.global_basis.z if visuals else _player.global_basis.z
	var forward := (to_skeleton * forward_world).normalized()
	var up := (to_skeleton * Vector3.UP).normalized()
	var right := up.cross(forward).normalized()
	up = forward.cross(right).normalized()
	var unit := 1.0 / _skeleton_scale()
	var center := elbow.origin.lerp(wrist.origin, GRIP_ALONG) + forward * GRIP_FRONT * unit
	var shield := Transform3D(Basis(right, up, forward).scaled(Vector3.ONE * unit), center)
	return elbow.affine_inverse() * shield


## Meter je Einheit des Skeletts (Meshy-Figuren sind oft skaliert importiert).
func _skeleton_scale() -> float:
	return maxf(_skeleton.global_basis.get_scale().x, 0.0001)


## Meshy-Modell: Vorderseite zeigt nach +z, Mitte auf den Halter, Durchmesser DIAMETER.
func _fit(model: Node3D) -> void:
	var box := AABB()
	var first := true
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var b := mi.transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first:
		return
	# Die Scheibe ist so breit wie das Modell; die Federn hängen unten heraus.
	var k := DIAMETER / box.size.x
	model.scale = Vector3.ONE * k
	var disc_center := Vector3(box.get_center().x, box.end.y - box.size.x * 0.5, box.get_center().z)
	model.position = -disc_center * k


func _fallback_model() -> Node3D:
	var mesh := MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.top_radius = DIAMETER * 0.5
	disk.bottom_radius = DIAMETER * 0.5
	disk.height = 0.05
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.36, 0.18)
	disk.material = mat
	mesh.mesh = disk
	mesh.rotation.x = PI * 0.5
	return mesh


func _physics_process(delta: float) -> void:
	blocking = _wants_block()
	_raise = move_toward(_raise, 1.0 if blocking else 0.0, delta / RAISE_TIME)
	if _arm == null:
		return
	# Weiches Hochnehmen: langsam los, schnell oben
	var w := _raise * _raise * (3.0 - 2.0 * _raise)
	_arm.weight = w
	_arm.advance(delta)
	_fist.active = _raise > 0.0
	_fist.influence = w
	# Sichtbar nur, solange er getragen wird. Beim Hochnehmen wächst er kurz aus der Hand.
	_holder.visible = _raise > 0.0
	if _holder.visible:
		# Vorderseite in Blickrichtung, oben bleibt oben, leicht nach hinten gekippt wie
		# gegen einen Schlag von vorn. Mitte am Griffpunkt des Unterarms.
		var visuals := _player.get_node_or_null("visuals") as Node3D
		var forward: Vector3 = (visuals.global_basis.z if visuals else _player.global_basis.z)
		forward = Vector3(forward.x, 0.0, forward.z).normalized() \
			+ Vector3.UP * 0.12
		var basis := Basis.looking_at(-forward.normalized(), Vector3.UP)
		var size := clampf(_raise * 2.5, 0.0, 1.0)
		_holder.global_transform = Transform3D(basis.scaled(Vector3.ONE * maxf(size, 0.01)),
			_anchor.global_position)


func _wants_block() -> bool:
	if not GameState.has_item(GameState.SHIELD_ITEM):
		return false
	if not _player.is_physics_processing():
		return false   # Cutscene, Tod
	if not Input.is_action_pressed("block") or Input.is_action_pressed("dynamite"):
		return false
	if _player.get("current_vine") != null or _player.get("is_sneaking"):
		return false
	var sling := get_node_or_null("/root/Sling")
	if sling and sling.get("hands_busy"):
		return false   # beide Hände an der Schleuder
	if _player.has_method("is_knocked_down") and _player.call("is_knocked_down"):
		return false
	return _player.is_on_floor()


## Geblockter Treffer: dumpfer Schlag und ein kleiner Schub weg von der Quelle.
func impact(away: Vector3) -> void:
	_sound.pitch_scale = randf_range(0.85, 1.0)
	_sound.play()
	_player.call("add_push", away * IMPACT_PUSH * 4.0)
