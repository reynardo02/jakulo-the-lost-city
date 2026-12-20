extends Node
## Gasmaske des Häuptlings (GameState.GAS_MASK_ITEM). Hängt als Kind "Gasmaske" am Spieler.
##
## Ein Item zum Aufsetzen (Pauls Wünsche vom 20.12.): Taste "gas_mask" (M, Controller
## Create) hebt die Maske mit der linken Hand vors Gesicht, und dort hält er sie, bis man die
## Taste noch einmal drückt. Nur so schützt sie im Giftgas (is_masked()); die Gaszonen melden
## sich mit gas_enter()/gas_exit() und fragen is_masked() ab.
## Beine, Hüfte und die rechte Hand (Fackel) laufen normal weiter.
##
## Die Armbewegung ist die Meshy-Animation "Stand and Drink" (action 342, Hand führt einen
## Becher zum Mund), aufs Spielerskelett übertragen (linke Hand wie im Original, assets/character/anims/
## mask_raise.res). Beim Heben läuft sie von RAISE_FROM bis HOLD_AT, dann bleibt die Hand dort
## (mit leichtem Atmen). Die Maske sitzt beim Heben in der Hand und rastet oben am Kopf ein,
## damit sie beim Laufen genau vor dem Gesicht bleibt.

const MODEL := "res://assets/props/gas_mask.glb"
const ARM_ANIM := "res://assets/character/anims/mask_raise.res"
const POSE := preload("res://scripts/gas_mask_pose.gd")
const GRIP := preload("res://scripts/hand_grip.gd")
const SIDE := "Left"
const HAND := "mixamorig_LeftHand"
const HEAD := "mixamorig_Head"
## Ausschnitt der Animation: Hand unten bis Hand am Mund (Sekunden).
const RAISE_FROM := 2.1
const HOLD_AT := 4.3
const RAISE_TIME := 0.45        # Sekunden bis die Maske vor dem Gesicht ist
const LOWER_TIME := 0.35
## Lage der Maske vor dem Gesicht, vom Kopfknoten aus (m): nach vorn, nach oben.
const FACE_FORWARD := 0.09
const FACE_UP := 0.1
const MASK_HEIGHT := 0.27       # Größe der Maske (m, Riemen oben bis Filter unten)
## Punkt der Maske (Anteile ihrer Box), der vor den Augen auf dem Gesicht liegt: Mitte,
## Augenhöhe der Gläser, knapp hinter der Mitte (der Filter steht unten nach vorn heraus).
const MASK_ANCHOR := Vector3(0.5, 0.6, 0.44)
const BONES := {
	"mixamorig_Spine2": 0.25, "mixamorig_Neck": 0.3,
	"mixamorig_LeftShoulder": 1.0, "mixamorig_LeftArm": 1.0, "mixamorig_LeftForeArm": 1.0,
	"mixamorig_LeftHand": 1.0,
}

var raised := 0.0
## Vom Spieler aufgesetzt (Taste "gas_mask").
var worn := false
var _zones := 0
var _player: CharacterBody3D
var _skeleton: Skeleton3D
var _pose: SkeletonModifier3D
var _fist: SkeletonModifier3D
var _hand_slot: BoneAttachment3D
var _head_slot: BoneAttachment3D
var _in_hand: Node3D       # Lage der Maske in der Hand (Kind der Hand)
var _on_face: Node3D       # Lage vor dem Gesicht (Kind des Kopfs)
var _mask: Node3D          # das Modell, frei im Raum, folgt einer der beiden Lagen
var _breath := 0.0


## Spieler betritt eine Gaszone (scripts/sulfur_gas.gd, scripts/gas_zone.gd).
func gas_enter() -> void:
	_zones += 1


func gas_exit() -> void:
	_zones = maxi(_zones - 1, 0)


func in_gas() -> bool:
	return _zones > 0


## Hält die Maske gerade vors Gesicht (dann filtert sie).
func is_masked() -> bool:
	return raised >= 0.6


static func of(player: Node) -> Node:
	return player.get_node_or_null("Gasmaske") if player else null


func _ready() -> void:
	_player = get_parent() as CharacterBody3D
	_build.call_deferred()


func _build() -> void:
	var skeletons := _player.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	_skeleton = skeletons[0] as Skeleton3D
	var hand := _skeleton.find_bone(HAND)
	var head := _skeleton.find_bone(HEAD)
	if hand < 0 or head < 0:
		return
	_pose = POSE.new()
	_pose.name = "MaskenArm"
	_skeleton.add_child(_pose)
	if ResourceLoader.exists(ARM_ANIM):
		_pose.setup(_skeleton, load(ARM_ANIM) as Animation, BONES)
	_fist = GRIP.new()
	_fist.name = "MaskenGriff"
	_fist.only_hand = 0
	_fist.curl_degrees = Vector3(35, 45, 30)
	_fist.active = false
	_skeleton.add_child(_fist)

	_head_slot = BoneAttachment3D.new()
	_head_slot.name = "MaskeKopf"
	_head_slot.bone_name = HEAD
	_skeleton.add_child(_head_slot)
	_hand_slot = BoneAttachment3D.new()
	_hand_slot.name = "MaskeHand"
	_hand_slot.bone_name = HAND
	_skeleton.add_child(_hand_slot)
	_on_face = Node3D.new()
	_on_face.name = "VorDemGesicht"
	_head_slot.add_child(_on_face)
	_in_hand = Node3D.new()
	_in_hand.name = "InDerHand"
	_hand_slot.add_child(_in_hand)
	_on_face.transform = _face_offset(head)
	_in_hand.transform = _hand_offset(hand, head)

	_mask = Node3D.new()
	_mask.name = "Gasmaske"
	_mask.top_level = true
	_mask.visible = false
	add_child(_mask)
	var model: Node3D
	if ResourceLoader.exists(MODEL):
		model = (load(MODEL) as PackedScene).instantiate() as Node3D
		_fit(model)
	else:
		model = _fallback_model()
	_mask.add_child(model)
	_skeleton.skeleton_updated.connect(_follow)


## Meter je Einheit des Skeletts.
func _unit() -> float:
	return 1.0 / maxf(_skeleton.global_basis.get_scale().x, 0.0001)


## Achsen des Spielers im Raum des Skeletts: rechts, oben, vorn (Blickrichtung).
func _frame() -> Basis:
	var to_skeleton := _skeleton.global_basis.orthonormalized().inverse()
	var visuals := _player.get_node_or_null("visuals") as Node3D
	var forward_world: Vector3 = visuals.global_basis.z if visuals else _player.global_basis.z
	var forward := (to_skeleton * forward_world).normalized()
	var up := (to_skeleton * Vector3.UP).normalized()
	var right := up.cross(forward).normalized()
	up = forward.cross(right).normalized()
	return Basis(right, up, forward)


## Maske vor dem Gesicht, im Raum des Kopfknochens (Ruhepose).
func _face_offset(head: int) -> Transform3D:
	var head_rest := _skeleton.get_bone_global_rest(head)
	var f := _frame()
	var unit := _unit()
	var center := head_rest.origin + (f.z * FACE_FORWARD + f.y * FACE_UP) * unit
	var face := Transform3D(f.scaled(Vector3.ONE * unit), center)
	return head_rest.affine_inverse() * face


## Maske in der Hand, so dass sie im gehaltenen Bild (HOLD_AT) vor dem Gesicht liegt.
func _hand_offset(hand: int, head: int) -> Transform3D:
	var head_rest := _skeleton.get_bone_global_rest(head)
	var face := head_rest * _face_offset(head)
	if _pose.animation == null:
		return Transform3D.IDENTITY
	var hand_hold: Transform3D = _pose.animated_global_pose(_skeleton, hand, HOLD_AT)
	return hand_hold.affine_inverse() * face


## Modell so skalieren und verschieben, dass MASK_ANCHOR im Ursprung liegt und es
## MASK_HEIGHT hoch ist. Das GLB schaut mit der Filterseite nach +z.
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
	var k := MASK_HEIGHT / maxf(box.size.y, 0.001)
	model.scale = Vector3.ONE * k
	model.position = -(box.position + box.size * MASK_ANCHOR) * k


func _fallback_model() -> Node3D:
	var root := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.22, 0.14)
	var face := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.1
	sphere.height = 0.2
	sphere.material = mat
	face.mesh = sphere
	face.scale = Vector3(1, 1.1, 0.5)
	face.position.z = 0.03
	root.add_child(face)
	var filter := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.04
	cyl.bottom_radius = 0.045
	cyl.height = 0.07
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.55, 0.45, 0.25)
	metal.metallic = 0.8
	cyl.material = metal
	filter.mesh = cyl
	filter.rotation.x = PI * 0.5
	filter.position = Vector3(0, -0.05, 0.09)
	root.add_child(filter)
	return root


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("gas_mask") or not GameState.has_item(GameState.GAS_MASK_ITEM):
		return
	if not _player.is_physics_processing() or GameState.ui_just_closed():
		return
	get_viewport().set_input_as_handled()
	toggle()


## Maske aufsetzen oder absetzen.
func toggle() -> void:
	worn = not worn
	GameState.flash_message("Gasmaske auf" if worn else "Gasmaske ab", 1.0)


func _wants_mask() -> bool:
	if not worn or not GameState.has_item(GameState.GAS_MASK_ITEM):
		return false
	if not _player.is_physics_processing():
		return false   # Cutscene, Tod
	if _player.get("current_vine") != null:
		return false   # beide Hände an der Liane
	return true


func _physics_process(delta: float) -> void:
	var up := _wants_mask()
	raised = move_toward(raised, 1.0 if up else 0.0, delta / (RAISE_TIME if up else LOWER_TIME))
	if _pose == null:
		return
	_breath += delta
	var w := raised * raised * (3.0 - 2.0 * raised)
	# Arm: Meshy-Bewegung von unten bis zum Mund, oben leichtes Atmen
	_pose.time = lerpf(RAISE_FROM, HOLD_AT, w) + sin(_breath * 2.2) * 0.03 * w
	_pose.weight = clampf(w * 1.6, 0.0, 1.0)
	_fist.active = raised > 0.0
	_fist.influence = w
	_mask.visible = raised > 0.02


## Nach jedem Skelett-Update: Maske in der Hand, oben am Gesicht.
func _follow() -> void:
	if not _mask.visible:
		return
	var w := raised * raised * (3.0 - 2.0 * raised)
	var snap := clampf((w - 0.7) / 0.3, 0.0, 1.0)
	var a := _in_hand.global_transform
	var b := _on_face.global_transform
	var t := a.interpolate_with(b, snap)
	var grow := clampf(raised * 4.0, 0.05, 1.0)
	_mask.global_transform = Transform3D(t.basis.orthonormalized().scaled(Vector3.ONE * grow), t.origin)
