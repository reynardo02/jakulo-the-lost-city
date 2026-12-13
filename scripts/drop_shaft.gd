extends Area3D
## Meldet die Landung unter einem Schacht. Der Fall selbst ist Physik.
## damage 0: der Schacht tötet nicht (Pitfall-Unterwelt).

signal landed(body: Node3D)

@export var damage: int = 0

var _hurt_done := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	collision_layer = 0
	collision_mask = 2


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	if damage > 0 and not _hurt_done:
		_hurt_done = true
		GameState.hurt(body, "Hart gelandet.")
	landed.emit(body)
