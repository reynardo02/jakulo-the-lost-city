extends Area3D
## Unter einem hohen Vorsprung (scenes/ledges/*.tscn): Ohne Supersprung ein Hinweis, dass dort oben
## etwas liegt; mit Supersprung, wie man hinaufkommt. Jeder Text erscheint nur einmal pro Spiel.

@export_multiline var hint_without := "Da oben glänzt etwas. Viel zu hoch, noch."
@export_multiline var hint_with := "Hoher Vorsprung: Schleichen (%s) und springen."


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	if GameState.has_item(GameState.SUPER_JUMP_ITEM):
		GameState.flash_message(hint_with % GameState.action_label("crouch"), 4.0)
	else:
		GameState.flash_message(hint_without, 4.0)
