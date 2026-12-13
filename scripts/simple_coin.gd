extends Area3D
## Münze ohne GLB. Dieselbe Spielregel wie scripts/coin.gd.

var _taken := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	collision_layer = 0
	collision_mask = 2


func _process(delta: float) -> void:
	rotate_y(2.0 * delta)


func _on_body_entered(body: Node3D) -> void:
	if _taken or not body.is_in_group("player"):
		return
	_taken = true
	GameState.add_coin()
	queue_free()
