extends Node3D
## Spinne oder Felsbrocken an der Decke. Fällt, wenn der Spieler im Kreis darunter steht.
## Die Schlinge reißt den Faden. stays_down: der Brocken bleibt liegen (Level 5).

@export var drop_distance: float = 2.4
@export var trigger_radius: float = 1.2
@export var recover_time: float = 8.0
@export var note_id: String = "spider"
@export var stays_down: bool = false
@export var side_offset: Vector3 = Vector3(1.4, 0, 0)

var _down := false
var _cut := false
var _hurt_done := false
var _busy := false

@onready var _model: Node3D = $Model
@onready var _area: Area3D = $Area


func _ready() -> void:
	add_to_group("sling_target")
	_area.body_entered.connect(_on_body_entered)


func can_be_hit() -> bool:
	return not _cut and not _down


func get_sling_point() -> Vector3:
	return _model.global_position


func sling_hit() -> void:
	if _cut:
		return
	_cut = true
	_busy = true
	var tween := create_tween()
	tween.tween_property(_model, "position", _model.position + side_offset + Vector3(0, -drop_distance, 0), 0.45)
	tween.finished.connect(func() -> void: _area.set_deferred("monitoring", false))


func _on_body_entered(body: Node3D) -> void:
	if _cut or _down or _busy or not body.is_in_group("player"):
		return
	if note_id != "":
		GameState.unlock_note(note_id)
	_drop(body)


func _drop(body: Node3D) -> void:
	_busy = true
	_down = true
	_hurt_done = false
	var rest: Vector3 = _model.position
	var tween := create_tween()
	tween.tween_property(_model, "position", rest + Vector3(0, -drop_distance, 0), 0.35)
	tween.tween_callback(func() -> void: _try_hurt(body))
	if stays_down:
		tween.tween_property(_model, "position", rest + side_offset + Vector3(0, -drop_distance, 0), 0.3)
		tween.finished.connect(func() -> void:
			_area.set_deferred("monitoring", false)
			_busy = false
		)
		return
	tween.tween_interval(0.35)
	tween.tween_property(_model, "position", rest, 1.2)
	tween.tween_interval(recover_time)
	tween.finished.connect(func() -> void:
		_down = false
		_busy = false
	)


func _try_hurt(body: Node3D) -> void:
	if _hurt_done or _cut or not is_instance_valid(body):
		return
	var flat := body.global_position - global_position
	flat.y = 0.0
	if flat.length() > trigger_radius + 0.4:
		return
	_hurt_done = true
	GameState.hurt(body, "Autsch!")
	if body.has_method("knockback"):
		body.knockback(Vector3(flat.x, 0, flat.z).normalized() * 3.0)
