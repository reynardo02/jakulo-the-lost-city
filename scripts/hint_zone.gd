extends Area3D
## Zeigt den Hinweis beim ersten Betreten kurz an.
## "%s" im Text wird durch die Taste der Aktion `action` ersetzt (passend zu Tastatur oder Controller).

@export_multiline var hint: String = ""
@export var action: String = ""


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		var text := hint % GameState.action_label(action) if hint.contains("%s") else hint
		GameState.flash_message(text, 4.0)
