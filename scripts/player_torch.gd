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

## Nur lesen. Brennt die Fackel gerade (Besitz, an, nicht nass)?
var is_lit: bool:
	get:
		return GameState.is_torch_lit()

var _light: OmniLight3D
var _player: Node3D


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
	lit_changed.emit(lit)


func _follow() -> void:
	if not is_instance_valid(_player) or not _player.is_inside_tree():
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
	global_position = _player.global_position
