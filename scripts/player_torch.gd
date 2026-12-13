extends Node3D
## Licht der getragenen Fackel. Das Licht folgt dem Spieler (Position, nicht Drehung). Kein Brennstoff.
## Ob sie brennt, steht in GameState (Ausrüstung wie die Trinkflasche: has_torch, torch_on,
## torch_wet). Taste "torch" schaltet an und aus. Level 4 und 5 legen einen Knoten an, Level 6 nicht.
## Ausgerüstet (has_torch und torch_on, auch nass) trägt der Spieler die Fackel in der rechten Hand.
## Das Licht sitzt dann an der Flamme in der Hand.

signal lit_changed(is_on: bool)

@export var range_m: float = 7.0
@export var energy: float = 2.2
@export var light_color: Color = Color(1.0, 0.62, 0.28)
@export var height: float = 1.4
## Abfall zur Reichweite hin (OmniLight3D.omni_attenuation). Unter 1 trägt das Licht weiter
## an den Rand, sodass auch ein Gegner kurz vor 7 m noch lesbar bleibt.
@export var attenuation: float = 1.0
@export_group("Fackel in der Hand")
@export var hand_bone: String = "mixamorig_RightHand"
@export var hand_scale: float = 0.38
## Lage des Fackelfußes relativ zum Handknochen (Meter, Knochenraum).
@export var hand_offset: Vector3 = Vector3(-0.03, 0.09, 0.03)
## Drehung der Fackel im Knochenraum (Grad). Der Stiel des Modells zeigt entlang +Y.
@export var hand_rotation_deg: Vector3 = Vector3(0, 0, 135)
## Wie weit der Griff vom Fußende des Stiels entfernt ist (Anteil der Stiellänge 1.2 m).
@export var grip_fraction: float = 0.25

## Nur lesen. Brennt die Fackel gerade (Besitz, an, nicht nass)?
var is_lit: bool:
	get:
		return GameState.is_torch_lit()

const TORCH_MODEL := preload("res://assets/props/torch.glb")
## Oberkante der Flamme im Modell (Modellmeter), für die Lichtposition.
const MODEL_FLAME_Y := 1.5

var _light: OmniLight3D
var _player: Node3D
var _hand: BoneAttachment3D
var _hand_model: Node3D
var _hand_flames: Array[Node3D] = []


func _ready() -> void:
	add_to_group("player_torch")
	_light = OmniLight3D.new()
	_light.name = "Flame"
	_light.light_color = light_color
	_light.light_energy = energy
	_light.omni_range = range_m
	_light.omni_attenuation = attenuation
	_light.shadow_enabled = false
	_light.position.y = height
	add_child(_light)
	GameState.dry_torch()
	_light.visible = is_lit
	GameState.torch_changed.connect(_on_torch_changed)
	_follow()
	_update_hand()


## Der Knoten läuft dem Spieler nach, nicht umgekehrt. (Ein RemoteTransform3D an der
## Fackel hätte die Fackel-Transform auf den Spieler geschrieben und ihn zum Ursprung gezogen.)
func _process(_delta: float) -> void:
	_follow()


## Tropfwasser (douse_zone.gd).
func extinguish() -> void:
	GameState.douse_torch()


## Brennende Wandfackel (wall_torch.gd).
func relight() -> void:
	GameState.relight_torch()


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
		_light.global_position = _hand_model.to_global(Vector3(0, MODEL_FLAME_Y, 0))
	else:
		_light.position = Vector3(0, height, 0)


## Fackel in der Hand: sichtbar, solange sie ausgerüstet ist (auch nass, dann ohne Flamme).
func _update_hand() -> void:
	if not is_instance_valid(_hand_model):
		_build_hand()
	if not is_instance_valid(_hand_model):
		return
	_hand_model.visible = GameState.has_torch and (GameState.torch_on or GameState.torch_wet)
	var lit := GameState.is_torch_lit()
	for flame in _hand_flames:
		flame.visible = lit


func _build_hand() -> void:
	if not is_instance_valid(_player):
		return
	var skeletons := _player.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	var skeleton := skeletons[0] as Skeleton3D
	if skeleton.find_bone(hand_bone) < 0:
		push_warning("player_torch: Knochen %s fehlt" % hand_bone)
		return
	_hand = BoneAttachment3D.new()
	_hand.name = "FackelHand"
	_hand.bone_name = hand_bone
	skeleton.add_child(_hand)
	_hand_model = TORCH_MODEL.instantiate() as Node3D
	_hand_model.name = "Fackel"
	_hand_model.rotation_degrees = hand_rotation_deg
	_hand_model.scale = Vector3.ONE * hand_scale
	# Griffpunkt (grip_fraction der Stiellänge) auf hand_offset legen.
	var grip := _hand_model.basis * Vector3(0, 1.2 * grip_fraction, 0)
	_hand_model.position = hand_offset - grip
	_hand.add_child(_hand_model)
	_hand_flames.clear()
	for mesh in _hand_model.find_children("Flame*", "MeshInstance3D", true, false):
		_hand_flames.append(mesh)
