extends Area3D
## Einmalige Belohnung am Ende von Level 2: gibt die Trinkflasche (voll).
## Kein Heiltrank. Liegt nicht noch einmal da, wenn man sie schon besitzt.
## Mit `required_flag` erscheint sie erst, wenn das Flag gesetzt ist (Befreiung).

@export var message: String = "Trinkflasche erhalten! Q / L2 zum Trinken"
@export var required_flag: String = ""
@export var spin_speed: float = 0.8

var _collected := false

@onready var _visual: Node3D = $Visual


func _ready() -> void:
	add_to_group("bottle_reward")
	if GameState.has_bottle:
		queue_free()
		return
	body_entered.connect(_on_body_entered)
	if required_flag != "":
		GameState.flag_set.connect(_on_flag_set)
	_update_available()


func _process(delta: float) -> void:
	if _collected or not visible:
		return
	_visual.rotate_y(spin_speed * delta)


func _update_available() -> void:
	var open := required_flag == "" or GameState.has_flag(required_flag)
	visible = open
	set_deferred("monitoring", open)


func _on_flag_set(id: String) -> void:
	if id == required_flag:
		_update_available()


func _on_body_entered(body: Node3D) -> void:
	if _collected or not body.is_in_group("player"):
		return
	if required_flag != "" and not GameState.has_flag(required_flag):
		return
	if not GameState.grant_bottle():
		queue_free()
		return
	_collected = true
	set_deferred("monitoring", false)
	if message != "":
		GameState.flash_message(message, 3.0)
	queue_free()
