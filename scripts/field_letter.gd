extends Area3D
## Brief und Fundkiste verschwinden zusammen, auch beim erneuten Laden des Levels.
@export var note_id: String


func _ready() -> void:
	if GameState.has_note(note_id):
		_remove_pickup()
		return
	body_entered.connect(_collect)


func _collect(body: Node3D) -> void:
	if body.is_in_group("player") and GameState.unlock_note(note_id):
		_remove_pickup()


func _remove_pickup() -> void:
	hide()
	set_deferred("monitoring", false)
	queue_free()
