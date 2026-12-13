extends Area3D
## Löscht die getragene Fackel einmal pro Betreten.

@export var message: String = "Das Wasser löscht die Flamme."

var _inside := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	collision_layer = 0
	collision_mask = 2


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player") or _inside:
		return
	_inside = true
	var any := false
	for node in get_tree().get_nodes_in_group("player_torch"):
		if node.has_method("extinguish") and node.get("is_lit"):
			node.extinguish()
			any = true
	if any and message != "":
		GameState.flash_message(message, 1.6)


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_inside = false
