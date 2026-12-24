extends Node3D
## Rollende Steinkugel (Tempeltreppe, Level 7). Folgt einem Weg aus Punkten (Boden), beschleunigt
## bis `top_speed` und zerspringt am Ende. Wer sie berührt, stirbt; Nischen neben dem Weg sind sicher.

signal crashed

const RUMBLE := preload("res://assets/music/sounds/rumble.wav")
const SLAM := preload("res://assets/music/sounds/wraith_slam.wav")

const MODEL := preload("res://assets/props/level7/stone_ball.glb")

@export var radius := 2.2
@export var top_speed := 7.0
@export var acceleration := 2.2

var path := PackedVector3Array()
var rolling := false
var travelled := 0.0
var speed := 0.0
var _length := 0.0
var _ball := Node3D.new()
var _player: CharacterBody3D
var _audio := AudioStreamPlayer3D.new()


func setup(points: PackedVector3Array) -> void:
	path = points
	_length = 0.0
	for i in points.size() - 1:
		_length += points[i].distance_to(points[i + 1])
	# Modell: 2 m Durchmesser, Ursprung unten. Liegt auf der Seite, damit die Schriftbänder mitrollen.
	var model := MODEL.instantiate() as Node3D
	model.position.y = -1.0
	var tilt := Node3D.new()
	tilt.rotation.z = PI / 2
	tilt.scale = Vector3.ONE * radius
	tilt.add_child(model)
	_ball.add_child(tilt)
	add_child(_ball)
	_audio.stream = RUMBLE
	_audio.volume_db = 4.0
	_audio.unit_size = 14.0
	_audio.finished.connect(func() -> void:
		if rolling:
			_audio.play())
	add_child(_audio)
	global_position = _at(0.0)


func start() -> void:
	if rolling:
		return
	rolling = true
	_audio.play()


## Mittelpunkt der Kugel nach `s` Metern Weg.
func _at(s: float) -> Vector3:
	var left := s
	for i in path.size() - 1:
		var part := path[i].distance_to(path[i + 1])
		if left <= part or i == path.size() - 2:
			return path[i].lerp(path[i + 1], clampf(left / part, 0.0, 1.0)) + Vector3.UP * radius
		left -= part
	return path[0] + Vector3.UP * radius


func _physics_process(delta: float) -> void:
	if not rolling:
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	speed = minf(top_speed, speed + acceleration * delta)
	var before := global_position
	travelled += speed * delta
	global_position = _at(travelled)
	var step := global_position - before
	_ball.rotate_x(-Vector2(step.z, step.y).length() / radius * signf(-step.z if step.z != 0.0 else 1.0))
	if _player and _player.is_physics_processing():
		var closest := _player.global_position + Vector3.UP * 0.8
		if closest.distance_to(global_position) < radius + 0.4:
			rolling = false
			_audio.stop()
			_player.knock_down(Vector3(0, 0, -5))
			GameState.player_died(_player, 0.9)
			return
	if travelled >= _length:
		rolling = false
		_audio.stop()
		_audio.stream = SLAM
		_audio.play()
		_ball.hide()
		crashed.emit()
