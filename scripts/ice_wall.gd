extends Node3D
## Eispickel: Benutzen zieht den Spieler an den Griffen hoch. Kein freier Kletter-Controller.

signal climbed

@export var required_item: String = "ice_axe"
@export var holds: Array[NodePath] = []
@export var climb_time: float = 1.4
@export var hint: String = "%s: mit dem Eispickel hoch"

var _near := false
var _done := false

@onready var _area: Area3D = $Area


func _ready() -> void:
	add_to_group("ice_wall")
	_area.body_entered.connect(func(b: Node3D) -> void:
		if b.is_in_group("player"):
			_near = true
			_show()
	)
	_area.body_exited.connect(func(b: Node3D) -> void:
		if b.is_in_group("player"):
			_near = false
			GameState.show_message("")
	)


func _unhandled_input(event: InputEvent) -> void:
	if _done or not _near or not event.is_action_pressed("interact"):
		return
	get_viewport().set_input_as_handled()
	if not GameState.has_item(required_item):
		GameState.flash_message("Dafür brauchst du den Eispickel.", 1.6)
		return
	_climb()


func _climb() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or holds.is_empty():
		return
	_done = true
	GameState.show_message("")
	player.set_physics_process(false)
	var tween := create_tween()
	var step := climb_time / float(holds.size())
	for path in holds:
		var mark := get_node_or_null(path) as Node3D
		if mark == null:
			continue
		tween.tween_property(player, "global_position", mark.global_position, step)
	tween.finished.connect(func() -> void:
		if is_instance_valid(player):
			player.set_physics_process(true)
		climbed.emit()
		if not GameState.has_note("ice_axe"):
			GameState.unlock_note("ice_axe")
	)


func _show() -> void:
	if _done:
		return
	var text := hint % GameState.action_label("interact") if hint.contains("%s") else hint
	GameState.show_message(text)
