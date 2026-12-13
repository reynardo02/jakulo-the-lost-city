extends Node
## Kurze Zeile, einmal pro Flag. Überspringbar, ohne Kamerafahrt.
## Die große Cutscene-Politur bleibt ein local-todo.

@export var once_flag: String = ""
@export_multiline var line: String = ""
@export var note_id: String = ""
@export var speaker: String = ""


func _ready() -> void:
	if once_flag != "" and GameState.has_flag(once_flag):
		return
	var area := get_node_or_null("Area") as Area3D
	if area:
		area.body_entered.connect(_on_body)
	else:
		_show()


func _on_body(body: Node3D) -> void:
	if body.is_in_group("player"):
		_show()


func _show() -> void:
	if once_flag != "" and GameState.has_flag(once_flag):
		return
	if once_flag != "":
		GameState.set_flag(once_flag)
	if note_id != "":
		GameState.unlock_note(note_id)
	var text := line
	if speaker != "":
		text = "%s: %s" % [speaker, line]
	if text != "":
		GameState.flash_message(text, 4.5)
