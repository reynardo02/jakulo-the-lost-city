extends Area3D
## Schiebt den Spieler. Geduckt bleibt nur ein kleiner Rest. Der Schub ist m/s, eine Frame lang.

@export var push: Vector3 = Vector3(6, 0, 0)
@export var crouch_factor: float = 0.15

var _player: Node3D


func _ready() -> void:
	add_to_group("wind_gust")
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(func(b: Node3D) -> void:
		if b.is_in_group("player"):
			_player = b
			if not GameState.has_note("pass"):
				GameState.unlock_note("pass")
	)
	body_exited.connect(func(b: Node3D) -> void:
		if b == _player:
			_player = null
	)


func _physics_process(_delta: float) -> void:
	if _player == null or not _player.has_method("add_push"):
		return
	var factor := crouch_factor if _player.get("is_sneaking") else 1.0
	_player.add_push(push * factor)
