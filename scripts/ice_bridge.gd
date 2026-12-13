extends AnimatableBody3D
## Hält crack_time lang, sobald jemand drauf steht, dann kippt sie weg.
## Schleichen zählt mit. Darunter fängt ein Schneebrett den Sturz.

signal collapsed

@export var crack_time: float = 3.5
@export var fall_offset: Vector3 = Vector3(0, -4.5, 0)

var _time := 0.0
var _loaded := false
var _broken := false
var _cracks: Node3D


func _ready() -> void:
	add_to_group("ice_bridge")
	_cracks = get_node_or_null("Cracks") as Node3D
	if _cracks:
		_cracks.visible = true
	$Area.body_entered.connect(func(b: Node3D) -> void:
		if b.is_in_group("player"):
			_loaded = true
	)
	$Area.body_exited.connect(func(b: Node3D) -> void:
		if b.is_in_group("player"):
			_loaded = false
	)


func _physics_process(delta: float) -> void:
	if _broken or not _loaded:
		return
	_time += delta
	if _time >= crack_time:
		collapse()


func collapse() -> void:
	if _broken:
		return
	_broken = true
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player and _loaded:
		GameState.hurt(player, "Das Eis bricht!")
	for shape in find_children("*", "CollisionShape3D", true, false):
		(shape as CollisionShape3D).set_deferred("disabled", true)
	var tween := create_tween()
	tween.tween_property(self, "position", position + fall_offset, 0.6)
	collapsed.emit()
