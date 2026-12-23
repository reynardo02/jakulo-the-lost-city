extends Node3D
## Seilwinde (Akt 3): Solange der Spieler davor steht und Benutzen HÄLT (`cranking`), dreht sich
## die Trommel und `progress` steigt von 0 auf 1. Lässt er los, rauscht die Last zurück, außer der
## Sperrzahn (`pawl`) sitzt im Zahnrad. Das Level hängt Gitter oder Plattform an `changed`.
## Steht in der Gruppe "hold_interact", damit Dreieck am Controller gehalten werden kann.

signal changed(progress: float)
signal finished
signal dropped

const TICK := preload("res://assets/music/sounds/tap.wav")
const CRASH := preload("res://assets/music/sounds/stone_hit.wav")

const MODEL := preload("res://assets/props/level7/winch.glb")
const MODEL_SCALE := 1.2

@export var raise_time := 4.0
@export var fall_time := 0.6
@export var pawl := false

var progress := 0.0
var cranking := false
var player_near := false
var done := false
var _drum: Node3D
var _pawl_mesh: Node3D
var _tick := 0.0
var _audio := AudioStreamPlayer3D.new()


func _ready() -> void:
	add_to_group("hold_interact")
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.28, 0.25, 0.22)
	iron.metallic = 0.7
	iron.roughness = 0.5
	# Meshy-Modell, in Gestell und Trommel getrennt (tools/blender/split_level7_props.py)
	var model := MODEL.instantiate() as Node3D
	model.scale = Vector3.ONE * MODEL_SCALE
	add_child(model)
	_drum = model.find_child("Trommel") as Node3D
	_pawl_mesh = make_pawl(iron)
	_pawl_mesh.position = Vector3(0.81, 1.42, 0.02)
	_pawl_mesh.rotation.x = 0.35
	add_child(_pawl_mesh)
	_pawl_mesh.visible = pawl
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 1.2, 0.8)
	shape.shape = box
	shape.position.y = 0.6
	body.add_child(shape)
	add_child(body)
	_audio.position.y = 1.0
	add_child(_audio)


## Eiserner Sperrzahn: kurzer Haken mit Öse.
static func make_pawl(mat: Material) -> Node3D:
	var holder := Node3D.new()
	var arm := MeshInstance3D.new()
	var bar := PrismMesh.new()
	bar.size = Vector3(0.16, 0.42, 0.09)
	arm.mesh = bar
	arm.material_override = mat
	arm.rotation.z = PI
	holder.add_child(arm)
	var eye := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.05
	ring.outer_radius = 0.11
	eye.mesh = ring
	eye.material_override = mat
	eye.rotation.x = PI / 2
	eye.position.y = 0.28
	holder.add_child(eye)
	return holder


func set_pawl(on: bool) -> void:
	pawl = on
	_pawl_mesh.visible = on


func set_progress(value: float) -> void:
	progress = value
	done = value >= 1.0
	changed.emit(progress)


func wants_hold() -> bool:
	return player_near and not done


func _physics_process(delta: float) -> void:
	if done:
		return
	var before := progress
	if cranking:
		progress = minf(1.0, progress + delta / raise_time)
	elif not pawl:
		progress = maxf(0.0, progress - delta / fall_time)
	if progress == before:
		return
	_drum.rotation.x -= (progress - before) * TAU * 3.0
	_tick += absf(progress - before)
	if _tick > 0.045:
		_tick = 0.0
		_audio.stream = TICK
		_audio.pitch_scale = 0.75 if cranking else 1.3
		_audio.volume_db = -4.0
		_audio.play()
	changed.emit(progress)
	if progress >= 1.0 and pawl:
		done = true
		finished.emit()
	elif progress <= 0.0:
		_audio.stream = CRASH
		_audio.pitch_scale = 0.8
		_audio.volume_db = 2.0
		_audio.play()
		dropped.emit()

