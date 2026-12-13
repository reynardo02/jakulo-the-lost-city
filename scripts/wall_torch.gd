extends Node3D
## Wandfackel. Benutzen zündet sie. Eine brennende Fackel zündet die getragene wieder an.
## Wer noch keine Fackel hat (GameState.has_torch), nimmt an einer brennenden per Benutzen eine mit.

signal lit

@export var starts_lit: bool = false
@export var hint: String = "%s: Fackel anzünden"
@export var take_hint: String = "%s: Fackel nehmen"
@export var range_m: float = 11.0
@export var energy: float = 1.6

var is_lit := false

var _player_near := false
var _light: OmniLight3D

@onready var _area: Area3D = $Area
@onready var _flame: Node3D = $Flame


func _ready() -> void:
	add_to_group("torch_source")
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.55, 0.22)
	_light.light_energy = energy
	_light.omni_range = range_m
	_light.shadow_enabled = false
	_light.position = Vector3(0, 1.35, 0)
	add_child(_light)
	_light.set_script(load("res://scripts/flicker_light.gd"))
	_area.body_entered.connect(_on_body_entered)
	_area.body_exited.connect(_on_body_exited)
	if starts_lit:
		_set_lit(false)
	else:
		_flame.visible = false
		_light.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not _player_near or not event.is_action_pressed("interact"):
		return
	get_viewport().set_input_as_handled()
	if not is_lit:
		_set_lit(true)
		if not GameState.has_note("torch"):
			GameState.unlock_note("torch")
	elif not GameState.has_torch:
		_take_torch()
		return
	_relight_carried()


func _set_lit(announce: bool) -> void:
	if is_lit:
		return
	is_lit = true
	_flame.visible = true
	_light.visible = true
	lit.emit()
	if announce:
		GameState.flash_message("Fackel brennt.", 1.2)


func _take_torch() -> void:
	if not GameState.grant_torch():
		return
	if not GameState.has_note("torch"):
		GameState.unlock_note("torch")
	GameState.flash_message("Fackel genommen. %s: an / aus" % GameState.action_label("torch"), 2.4)


func _relight_carried() -> void:
	if not is_lit:
		return
	for node in get_tree().get_nodes_in_group("player_torch"):
		if node.has_method("relight"):
			node.relight()


func _show_hint() -> void:
	if not _player_near:
		return
	var template := ""
	if not is_lit:
		template = hint
	elif not GameState.has_torch:
		template = take_hint
	else:
		return
	var text := template % GameState.action_label("interact") if template.contains("%s") else template
	GameState.show_message(text)


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	_player_near = true
	_show_hint()
	_relight_carried()


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_near = false
		if not is_lit or not GameState.has_torch:
			GameState.show_message("")
