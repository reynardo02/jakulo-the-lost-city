extends Area3D
## Macht die getragene Fackel einmal pro Betreten nass (GameState.douse_torch).
## Eine brennende Wandfackel zündet sie wieder an.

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
	# Auch eine ausgeschaltete Fackel wird nass, sonst ließe sich das Wasser umgehen.
	if not GameState.has_torch or GameState.torch_wet:
		return
	var was_lit := GameState.douse_torch()
	if was_lit and message != "":
		GameState.flash_message(message, 1.6)
	elif not was_lit:
		GameState.flash_message("Die Fackel wird nass.", 1.6)


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_inside = false
