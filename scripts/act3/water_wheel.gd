extends Node3D
## Wasserrad als Aufzug (Level 8, Hohe Terrassen). Dreht sich, sobald Wasser darauf fällt
## (`running`), und trägt sechs Tritte im Kreis. Die Tritte bleiben waagerecht: unten aufsteigen,
## oben auf den Aquädukt hinübergehen. Von unten ist ein Tritt durchlässig, er drückt also
## niemanden in den Boden.

const STEPS := 6
const TURN := 0.34          ## rad/s, eine halbe Runde dauert gut neun Sekunden
const LAP := preload("res://assets/music/sounds/water_flow.wav")

var radius := 3.2
var running := false
var speed := 0.0
var angle := 0.0
var steps: Array[AnimatableBody3D] = []
var _shapes: Array[CollisionShape3D] = []
var _rim := Node3D.new()
var _player: Node3D
var _audio := AudioStreamPlayer3D.new()


## `model`: fertiges Rad in der xy-Ebene mit Durchmesser 1 oder null für ein einfaches aus Holz.
func setup(size: Vector3, wood: Material, model: Node3D) -> void:
	add_child(_rim)
	_rim.position.z = -size.z / 2 - 0.2
	if model:
		model.scale = Vector3.ONE * radius * 2.06
		_rim.add_child(model)
	else:
		_simple_wheel(wood)
	for i in STEPS:
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		var box := BoxShape3D.new()
		box.size = Vector3(size.x, size.y, size.z)
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.position.y = -size.y / 2
		body.add_child(shape)
		var cube := BoxMesh.new()
		cube.size = box.size
		_part(body, cube, Vector3(0, -size.y / 2, 0), wood)
		var rail := BoxMesh.new()
		rail.size = Vector3(0.12, 0.12, size.z + 0.4)
		_part(body, rail, Vector3(0, -size.y - 0.05, -0.1), wood)
		add_child(body)
		steps.append(body)
		_shapes.append(shape)
	var loop := LAP.duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = int(loop.get_length() * loop.mix_rate)
	_audio.stream = loop
	_audio.bus = &"Sounds"
	_audio.volume_db = -6.0
	_audio.max_distance = 26.0
	add_child(_audio)
	_place()


func _simple_wheel(wood: Material) -> void:
	for wide: float in [radius, radius * 0.8]:
		var ring := TorusMesh.new()
		ring.inner_radius = wide - 0.16
		ring.outer_radius = wide + 0.04
		ring.rings = 40
		_part(_rim, ring, Vector3.ZERO, wood, Vector3(PI / 2, 0, 0))
	var spoke := BoxMesh.new()
	spoke.size = Vector3(radius * 2, 0.2, 0.16)
	for i in 4:
		_part(_rim, spoke, Vector3.ZERO, wood, Vector3(0, 0, i * PI / 4))


func _part(parent: Node3D, mesh: Mesh, at: Vector3, mat: Material, turn := Vector3.ZERO) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.rotation = turn
	node.material_override = mat
	parent.add_child(node)


func _physics_process(delta: float) -> void:
	speed = move_toward(speed, TURN if running else 0.0, delta * 0.15)
	if running and not _audio.playing:
		_audio.play()
	if speed <= 0.0:
		return
	angle = fposmod(angle + speed * delta, TAU)
	_place()


func _place() -> void:
	if _player == null and is_inside_tree():
		_player = get_tree().get_first_node_in_group("player") as Node3D
	_rim.rotation.z = angle
	for i in steps.size():
		var a := angle + TAU * i / STEPS
		steps[i].position = Vector3(cos(a), sin(a), 0) * radius
		if _player:
			_shapes[i].disabled = _player.global_position.y < steps[i].global_position.y - 0.3
