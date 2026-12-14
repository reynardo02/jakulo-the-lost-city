extends Node3D
## Licht der getragenen Fackel. Das Licht folgt dem Spieler. Kein Brennstoff, sie geht nie von
## selbst aus und wird nicht nass. Ob sie brennt, steht in GameState (Ausrüstung wie die
## Trinkflasche: has_torch, torch_on). Taste "torch" schaltet an und aus.
## Level 4 und 5 legen einen Knoten an, Level 6 nicht.
## Eingeschaltet trägt der Spieler sie in der rechten Hand, immer senkrecht. Ausgeschaltet ist
## sie weggesteckt. Das Licht sitzt an der Flamme in der Hand.

signal lit_changed(is_on: bool)

@export var range_m: float = 16.0
@export var energy: float = 8.0
@export var light_color: Color = Color(1.0, 0.62, 0.28)
@export var height: float = 1.4
## Abfall zur Reichweite hin (OmniLight3D.omni_attenuation). Unter 1 trägt das Licht weiter
## an den Rand, sodass auch ein Gegner am Rand der Reichweite noch lesbar bleibt.
@export var attenuation: float = 0.5
@export_group("Fackel in der Hand")
@export var hand_bone: String = "mixamorig_RightHand"
@export var hand_scale: float = 0.38
## Griffpunkt relativ zum Handknochen (Meter, Knochenraum): etwa die Mitte der Handfläche.
@export var hand_offset: Vector3 = Vector3(0.0, 0.08, 0.02)
## Zusätzlich in Blickrichtung der Figur (z, vorwärts) und zur Seite (x), damit der senkrechte
## Stiel nicht durch den Unterarm geht.
@export var body_offset: Vector3 = Vector3(0.0, 0.0, 0.1)
## Wie weit der Griff vom Fußende des Stiels entfernt ist (Anteil der Stiellänge 1.2 m).
@export var grip_fraction: float = 0.3

## Nur lesen. Brennt die Fackel gerade (Besitz und an)?
var is_lit: bool:
	get:
		return GameState.is_torch_lit()

const TORCH_MODEL := preload("res://scenes/props/fackel.tscn")
## Oberkante der Flamme im Modell (Modellmeter), für die Lichtposition.
const MODEL_FLAME_Y := 1.5
const STICK_LENGTH := 1.2

var _light: OmniLight3D
var _player: Node3D
var _skeleton: Skeleton3D
var _hand: BoneAttachment3D
var _hand_model: Node3D
var _hand_flames: Array[Node3D] = []


func _ready() -> void:
	add_to_group("player_torch")
	# Nach dem Spieler und seiner Animation laufen, damit die Fackel nicht hinterherhinkt.
	process_priority = 100
	_light = OmniLight3D.new()
	_light.name = "Flame"
	_light.light_color = light_color
	_light.light_energy = energy
	_light.omni_range = range_m
	_light.omni_attenuation = attenuation
	_light.shadow_enabled = false
	_light.position.y = height
	add_child(_light)
	_light.visible = is_lit
	GameState.torch_changed.connect(_on_torch_changed)
	_follow()
	_update_hand()


## Der Knoten läuft dem Spieler nach, nicht umgekehrt. (Ein RemoteTransform3D an der
## Fackel hätte die Fackel-Transform auf den Spieler geschrieben und ihn zum Ursprung gezogen.)
func _process(_delta: float) -> void:
	_follow()


func _on_torch_changed(lit: bool) -> void:
	_light.visible = lit
	_update_hand()
	lit_changed.emit(lit)


func _exit_tree() -> void:
	# Die Handfackel hängt am Skelett des Spielers, nicht unter diesem Knoten.
	if is_instance_valid(_hand):
		_hand.queue_free()


func _follow() -> void:
	if not is_instance_valid(_player) or not _player.is_inside_tree():
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
		_update_hand()
	global_position = _player.global_position
	if is_instance_valid(_hand_model) and _hand_model.visible:
		_place_upright()
		_light.global_position = _hand_model.to_global(Vector3(0, MODEL_FLAME_Y, 0))
	else:
		_light.position = Vector3(0, height, 0)


## Senkrecht, unabhängig davon, wie die Animation die Hand gerade dreht. Nur die Lage des
## Griffs kommt von der Hand, die Drehung um die Hochachse von der Figur.
func _place_upright() -> void:
	var forward := _skeleton.global_basis.z
	forward.y = 0.0
	forward = forward.normalized() if forward.length() > 0.01 else Vector3.FORWARD
	var right := Vector3.UP.cross(forward).normalized()
	var grip := _hand.to_global(hand_offset) + forward * body_offset.z + right * body_offset.x
	var basis := Basis(right, Vector3.UP, forward).scaled(Vector3.ONE * hand_scale)
	var bottom := grip - Vector3.UP * STICK_LENGTH * grip_fraction * hand_scale
	_hand_model.global_transform = Transform3D(basis, bottom)


## Fackel in der Hand: sichtbar, solange sie ausgerüstet (eingeschaltet) ist.
func _update_hand() -> void:
	if not is_instance_valid(_hand_model):
		_build_hand()
	if not is_instance_valid(_hand_model):
		return
	_hand_model.visible = GameState.has_torch and GameState.torch_on
	var lit := GameState.is_torch_lit()
	for flame in _hand_flames:
		flame.visible = lit
	if _hand_model.visible:
		_place_upright()


func _build_hand() -> void:
	if not is_instance_valid(_player):
		return
	var skeletons := _player.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	var skeleton := skeletons[0] as Skeleton3D
	_skeleton = skeleton
	if skeleton.find_bone(hand_bone) < 0:
		push_warning("player_torch: Knochen %s fehlt" % hand_bone)
		return
	_hand = BoneAttachment3D.new()
	_hand.name = "FackelHand"
	_hand.bone_name = hand_bone
	skeleton.add_child(_hand)
	_hand_model = TORCH_MODEL.instantiate() as Node3D
	_hand_model.name = "Fackel"
	_hand_model.top_level = true
	_hand.add_child(_hand_model)
	_hand_flames.clear()
	for mesh in _hand_model.find_children("Flame*", "MeshInstance3D", true, false):
		_hand_flames.append(mesh)
