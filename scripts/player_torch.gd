extends Node3D
## Getragene Fackel. Das Licht folgt dem Spieler. Kein Brennstoff.
## Level 4 und 5 legen einen Knoten an, Level 6 nicht.

signal lit_changed(is_on: bool)

@export var range_m: float = 7.0
@export var energy: float = 2.2
@export var light_color: Color = Color(1.0, 0.62, 0.28)
@export var height: float = 1.4

var is_lit := true

var _light: OmniLight3D
var _remote: RemoteTransform3D


func _ready() -> void:
	add_to_group("player_torch")
	_light = OmniLight3D.new()
	_light.name = "Flame"
	_light.light_color = light_color
	_light.light_energy = energy
	_light.omni_range = range_m
	_light.shadow_enabled = false
	_light.position.y = height
	add_child(_light)
	_remote = RemoteTransform3D.new()
	_remote.name = "Follow"
	add_child(_remote)
	_attach()


func _process(_delta: float) -> void:
	if _remote.remote_path.is_empty():
		_attach()


func extinguish() -> void:
	if not is_lit:
		return
	is_lit = false
	_light.visible = false
	lit_changed.emit(false)


func relight() -> void:
	if is_lit:
		return
	is_lit = true
	_light.visible = true
	lit_changed.emit(true)


func _attach() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	_remote.remote_path = _remote.get_path_to(player)
	_remote.use_global_coordinates = true
