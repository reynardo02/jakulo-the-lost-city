extends Node3D
## Licht der getragenen Fackel. Das Licht folgt dem Spieler (Position, nicht Drehung). Kein Brennstoff.
## Ob sie brennt, steht in GameState (Ausrüstung wie die Trinkflasche: has_torch, torch_on,
## torch_wet). Taste "torch" schaltet an und aus. Level 4 und 5 legen einen Knoten an, Level 6 nicht.

signal lit_changed(is_on: bool)

@export var range_m: float = 7.0
@export var energy: float = 2.2
@export var light_color: Color = Color(1.0, 0.62, 0.28)
@export var height: float = 1.4
## Abfall zur Reichweite hin (OmniLight3D.omni_attenuation). Unter 1 trägt das Licht weiter
## an den Rand, sodass auch ein Gegner kurz vor 7 m noch lesbar bleibt.
@export var attenuation: float = 1.0

@export_group("In der Hand")
## Die Fackel als Modell in der rechten Hand der Spielfigur. Sichtbar, solange sie
## ausgerüstet ist (an, oder nass und damit dunkel). Ausgeschaltet steckt sie weg.
@export var show_in_hand: bool = true
@export var hand_bone: String = "mixamorig_RightHand"
## Länge des Stabs in der Hand (in torch.glb ist der Stab 1,2 m lang, Ursprung unten,
## darüber sitzt die Flamme als eigener Knoten "Flame").
@export var hand_length: float = 0.5
## Griff: Anteil der Stablänge vom unteren Ende bis zur Hand.
@export var grip_ratio: float = 0.3
## Abstand Handgelenk -> Handfläche entlang der Finger.
@export var palm_offset: float = 0.08
## Die Spitze neigt sich so weit in Blickrichtung.
@export var forward_tilt_deg: float = 18.0

## Nur lesen. Brennt die Fackel gerade (Besitz, an, nicht nass)?
var is_lit: bool:
	get:
		return GameState.is_torch_lit()

var _light: OmniLight3D
var _player: Node3D

const TORCH_GLB := "res://assets/props/torch.glb"
const MODEL_STICK_LENGTH := 1.2

var _skeleton: Skeleton3D
var _hand_idx := -1
var _hand_model: Node3D
var _hand_flame: Node3D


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
	_update_hand_visibility()


## Der Knoten läuft dem Spieler nach, nicht umgekehrt. (Ein RemoteTransform3D an der
## Fackel hätte die Fackel-Transform auf den Spieler geschrieben und ihn zum Ursprung gezogen.)
func _process(_delta: float) -> void:
	_follow()
	if show_in_hand and _hand_model == null:
		_build_hand_model()


## Tropfwasser (douse_zone.gd).
func extinguish() -> void:
	GameState.douse_torch()


## Brennende Wandfackel (wall_torch.gd).
func relight() -> void:
	GameState.relight_torch()


func _on_torch_changed(lit: bool) -> void:
	_light.visible = lit
	_update_hand_visibility()
	lit_changed.emit(lit)


func _exit_tree() -> void:
	# Das Modell hängt am Skelett des Spielers, nicht unter diesem Knoten.
	if is_instance_valid(_hand_model):
		_hand_model.queue_free()


# ---------- Fackel in der Hand ----------

## Ausgerüstet heißt: an, oder durch Tropfwasser nass (dann dunkel in der Hand).
func _is_in_hand() -> bool:
	return GameState.has_torch and (GameState.torch_on or GameState.torch_wet)


func _update_hand_visibility() -> void:
	if not is_instance_valid(_hand_model):
		return
	_hand_model.visible = _is_in_hand()
	_hand_flame.visible = is_lit
	if _hand_model.visible:
		_place_hand_model()


## Hängt die Fackel einmal an das Skelett des Spielers. Die Lage wird nach jedem
## Skelett-Update gesetzt (Griff an der Handfläche, Stab aufrecht und leicht nach vorn),
## damit sie bei jeder Animation in der Hand bleibt, ohne mit dem Handgelenk zu kippen.
func _build_hand_model() -> void:
	if not is_instance_valid(_player):
		return
	var skeletons := _player.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		show_in_hand = false
		return
	_skeleton = skeletons[0]
	_hand_idx = _skeleton.find_bone(hand_bone)
	var scene := load(TORCH_GLB) as PackedScene
	if _hand_idx < 0 or scene == null:
		push_warning("Spielerfackel: Handknochen oder Fackel-Modell fehlt, keine Fackel in der Hand.")
		show_in_hand = false
		return
	_hand_model = Node3D.new()
	_hand_model.name = "FackelInHand"
	_hand_model.top_level = true
	var model := scene.instantiate() as Node3D
	model.name = "Modell"
	model.scale = Vector3.ONE * (hand_length / MODEL_STICK_LENGTH)
	model.position.y = -hand_length * grip_ratio
	_hand_model.add_child(model)
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hand_flame = model.get_node_or_null("Flame") as Node3D
	if _hand_flame == null:
		_hand_flame = Node3D.new()
		model.add_child(_hand_flame)
	_skeleton.add_child(_hand_model)
	_skeleton.skeleton_updated.connect(_place_hand_model)
	_update_hand_visibility()


func _place_hand_model() -> void:
	if not is_instance_valid(_hand_model) or not _hand_model.visible:
		return
	var hand := _skeleton.global_transform * _skeleton.get_bone_global_pose(_hand_idx)
	var grip := hand.origin + hand.basis.y.normalized() * palm_offset
	var forward := Vector3.FORWARD
	var visuals := _player.get_node_or_null("visuals") as Node3D
	if visuals:
		forward = visuals.global_basis.z
	forward.y = 0.0
	forward = forward.normalized() if forward.length_squared() > 0.0001 else Vector3.FORWARD
	var up := (Vector3.UP + forward * tan(deg_to_rad(forward_tilt_deg))).normalized()
	var z := forward - up * forward.dot(up)
	z = z.normalized()
	_hand_model.global_transform = Transform3D(Basis(up.cross(z), up, z), grip)


func _follow() -> void:
	if not is_instance_valid(_player) or not _player.is_inside_tree():
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
	global_position = _player.global_position
