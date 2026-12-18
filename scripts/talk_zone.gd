extends Area3D
## Bereich vor einer Figur, mit der man sprechen kann (z. B. die Prinzessin im Grünen Pfad).
## Steht der Spieler darin, erscheint "<Taste>: <prompt>". BENUTZEN sendet `talked`; was dann
## passiert (Cutscene, Meldung), entscheidet das Level-Skript.

signal talked

@export var prompt: String = "Sprechen"

var enabled := true
var _near := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(func(body: Node3D) -> void:
		if body.is_in_group("player"):
			_near = true
			_show())
	body_exited.connect(func(body: Node3D) -> void:
		if body.is_in_group("player"):
			_near = false
			GameState.show_message(""))
	GameState.input_device_changed.connect(func(_gamepad: bool) -> void: _show())


func _show() -> void:
	if _near and enabled:
		GameState.show_message("%s: %s" % [GameState.action_label("interact"), prompt])


func _unhandled_input(event: InputEvent) -> void:
	if not _near or not enabled or not event.is_action_pressed("interact"):
		return
	var player := get_tree().get_first_node_in_group("player")
	if player and not player.is_physics_processing():
		return   # läuft schon eine Cutscene
	get_viewport().set_input_as_handled()
	GameState.show_message("")
	talked.emit()


## Nach einer Cutscene den Hinweis wieder zeigen, falls der Spieler noch davor steht.
func refresh() -> void:
	_show()
