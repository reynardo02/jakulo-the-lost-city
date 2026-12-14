extends Node3D
## Brunnen. Steht der Spieler im Bereich (Area) und drückt "interact", wird die
## Trinkflasche im GameState wieder gefüllt (eine Ladung).
## Die Szene kann in jedem Level stehen. Der Füllstand liegt im GameState und gilt
## damit für alle Brunnen gleichzeitig.

signal refilled

@export var hint: String = "%s: Flasche auffüllen"

@onready var _area: Area3D = $Area
@onready var _water: MeshInstance3D = $Model/Water

var _player_near := false
var _bob := 0.0
var _water_y := 0.0


func _ready() -> void:
	add_to_group("brunnen")
	_water_y = _water.position.y
	_area.body_entered.connect(_on_body_entered)
	_area.body_exited.connect(_on_body_exited)
	GameState.input_device_changed.connect(func(_gamepad: bool) -> void: _show_hint())
	GameState.bottle_changed.connect(func(_full: bool) -> void: _show_hint())


func _process(delta: float) -> void:
	_bob += delta
	_water.position.y = _water_y + sin(_bob * 1.6) * 0.01


func _unhandled_input(event: InputEvent) -> void:
	if not _player_near or not event.is_action_pressed("interact"):
		return
	get_viewport().set_input_as_handled()
	if GameState.refill_bottle():
		refilled.emit()


func _show_hint() -> void:
	if not _player_near:
		return
	if not GameState.has_bottle:
		GameState.show_message("Ohne Trinkflasche bringt der Brunnen nichts.")
		return
	var text := hint % GameState.action_label("interact") if hint.contains("%s") else hint
	GameState.show_message(text)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_near = true
		_show_hint()


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_near = false
		GameState.show_message("")
