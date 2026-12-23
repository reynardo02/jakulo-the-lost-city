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

@export var raise_time := 4.0
@export var fall_time := 0.6
@export var pawl := false

var progress := 0.0
var cranking := false
var player_near := false
var done := false
var _drum := Node3D.new()
var _pawl_mesh: Node3D
var _tick := 0.0
var _audio := AudioStreamPlayer3D.new()


func _ready() -> void:
	add_to_group("hold_interact")
	var wood := StandardMaterial3D.new()
	wood.albedo_texture = preload("res://assets/cave/textures/wood_planks_diffuse_1k.jpg")
	wood.normal_enabled = true
	wood.normal_texture = preload("res://assets/cave/textures/wood_planks_nor_gl_1k.jpg")
	wood.uv1_triplanar = true
	wood.uv1_scale = Vector3.ONE * 0.8
	wood.albedo_color = Color(0.72, 0.58, 0.44)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.28, 0.25, 0.22)
	iron.metallic = 0.7
	iron.roughness = 0.5
	var rope := StandardMaterial3D.new()
	rope.albedo_color = Color(0.62, 0.5, 0.32)
	rope.roughness = 1.0
	# Gestell: zwei Böcke, dazwischen die Trommel
	for side in [-1, 1]:
		for lean in [-1, 1]:
			_box(self, Vector3(side * 0.62, 0.55, lean * 0.22), Vector3(0.14, 1.25, 0.14), wood, Vector3(-lean * 0.33, 0, 0))
		_box(self, Vector3(side * 0.62, 0.08, 0), Vector3(0.18, 0.16, 1.1), wood)
	_drum.position.y = 1.0
	add_child(_drum)
	_cylinder(_drum, Vector3.ZERO, 0.2, 1.1, wood)
	for i in 7:
		_cylinder(_drum, Vector3(-0.27 + i * 0.09, 0, 0), 0.245, 0.085, rope)
	_cylinder(_drum, Vector3(0.44, 0, 0), 0.33, 0.07, iron)
	for i in 14:   # Zähne des Sperrrads
		var a := TAU * i / 14
		_box(_drum, Vector3(0.44, sin(a) * 0.35, cos(a) * 0.35), Vector3(0.07, 0.07, 0.07), iron, Vector3(-a, 0, 0))
	for side in [-1, 1]:   # Kurbeln an beiden Enden
		_box(_drum, Vector3(side * 0.78, 0.2, 0), Vector3(0.06, 0.46, 0.08), iron)
		_cylinder(_drum, Vector3(side * 0.92, 0.4, 0), 0.04, 0.26, wood)
		_cylinder(_drum, Vector3(side * 0.7, 0, 0), 0.05, 0.22, iron)
	_pawl_mesh = make_pawl(iron)
	_pawl_mesh.position = Vector3(0.44, 1.42, 0.02)
	_pawl_mesh.rotation.x = 0.35
	add_child(_pawl_mesh)
	_pawl_mesh.visible = pawl
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.5, 1.2, 0.7)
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


func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, turn := Vector3.ZERO) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_add(parent, mesh, pos, mat, turn)


func _cylinder(parent: Node3D, pos: Vector3, radius: float, length: float, mat: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 20
	_add(parent, mesh, pos, mat, Vector3(0, 0, PI / 2))


func _add(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, turn: Vector3) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	node.rotation = turn
	parent.add_child(node)
