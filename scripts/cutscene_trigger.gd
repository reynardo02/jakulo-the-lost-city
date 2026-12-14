extends Area3D
## Startet einmal eine Cutscene (cutscene.gd), sobald der Spieler den Bereich betritt.
## Läuft nicht erneut: weder nach einem Tod (Flag bleibt) noch nach einem Game Over
## (das setzt Flags auf den Levelanfang zurück, die Notiz `note_id` bleibt aber).

@export var cutscene: NodePath
@export var once_flag: String = ""
@export var note_id: String = ""


func _ready() -> void:
	if _seen():
		return
	body_entered.connect(_on_body_entered)


func _seen() -> bool:
	return (once_flag != "" and GameState.has_flag(once_flag)) \
		or (note_id != "" and GameState.has_note(note_id))


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player") or _seen():
		return
	body_entered.disconnect(_on_body_entered)
	if once_flag != "":
		GameState.set_flag(once_flag)
	var scene := get_node_or_null(cutscene)
	if scene == null:
		_unlock_note()
		return
	# Notiz erst danach, ihr Hinweis soll nicht über den Untertiteln stehen.
	scene.connect("finished", _unlock_note, CONNECT_ONE_SHOT)
	scene.call("play")


func _unlock_note() -> void:
	if note_id != "":
		GameState.unlock_note(note_id)
