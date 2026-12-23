extends Node3D
## Druckplatten-Pfeilfalle für den Gang der Schaltkammer. Tritt der Spieler auf die helle
## Platte, klickt sie, sinkt ein und nach kurzer Warnung schießen Pfeile aus Löchern in der
## Wand quer über den Gang. Ausweichen: rollen, springen, schnell weiter oder den Schild zur
## Wand halten. Ein Treffer kostet ein Leben. Danach spannt sich die Falle neu.
## Lokal: Platte im Ursprung, die Pfeile kommen von lokal -x (Wand bei -wall) und fliegen nach +x.

@export var wall := 2.35          ## Abstand der Wand zur Gangmitte (m)
@export var plate_size := 1.6
@export var active := true
@export var push := 3.0           ## Rückstoß beim Treffer (Fallenhalle in Level 7: klein, sonst landet man auf der nächsten Platte)

const WARN := 0.45                ## Klick -> Schuss
const REARM := 2.2
const SPEED := 15.0
const HIT_RADIUS := 0.5
const SHOTS := [Vector3(0, 0.55, -0.8), Vector3(0, 1.25, 0.0), Vector3(0, 0.55, 0.8), Vector3(0, 1.25, -1.6), Vector3(0, 1.25, 1.6)]
const CLICK := preload("res://assets/music/sounds/tap.wav")
const SHOT := preload("res://assets/music/sounds/stone_whoosh.wav")
const BLOCK := preload("res://assets/music/sounds/stone_hit.wav")
const GLOW := Color(1.0, 0.22, 0.05)

var _player: Node3D
var _slab: Node3D
var _plain_slab: MeshInstance3D
var _armed := true
var _darts: Array[Dictionary] = []
var _holes: Array[OmniLight3D] = []
var _dart_mesh: CylinderMesh
var _dart_mat: StandardMaterial3D
var _hit_this_volley := false
## Für Tests: wie oft die Falle ausgelöst hat.
var fired := 0


func _ready() -> void:
	_slab = Node3D.new()
	_slab.name = "Platte"
	add_child(_slab)
	_plain_slab = MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(plate_size, 0.05, plate_size)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("a8986c")
	mat.emission_enabled = true
	mat.emission = Color("2a2310")
	mesh.material = mat
	_plain_slab.mesh = mesh
	_plain_slab.position.y = 0.025
	_slab.add_child(_plain_slab)
	var hole_mesh := CylinderMesh.new()
	hole_mesh.top_radius = 0.07
	hole_mesh.bottom_radius = 0.07
	hole_mesh.height = 0.06
	var hole_mat := StandardMaterial3D.new()
	hole_mat.albedo_color = Color(0.04, 0.03, 0.02)
	hole_mesh.material = hole_mat
	for shot: Vector3 in SHOTS:
		var hole := MeshInstance3D.new()
		hole.mesh = hole_mesh
		hole.position = Vector3(-wall + 0.02, shot.y, shot.z)
		hole.rotation.z = PI / 2
		add_child(hole)
		var glow := OmniLight3D.new()
		glow.position = Vector3(-wall + 0.25, shot.y, shot.z)
		glow.light_color = GLOW
		glow.omni_range = 1.4
		glow.light_energy = 0.0
		add_child(glow)
		_holes.append(glow)
	_dart_mesh = CylinderMesh.new()
	_dart_mesh.top_radius = 0.0
	_dart_mesh.bottom_radius = 0.04
	_dart_mesh.height = 0.7
	_dart_mesh.radial_segments = 6
	_dart_mat = StandardMaterial3D.new()
	_dart_mat.albedo_color = Color(0.5, 0.36, 0.2)
	_dart_mat.emission_enabled = true
	_dart_mat.emission = GLOW
	_dart_mat.emission_energy_multiplier = 4.0


func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	_move_darts(delta)
	if not active or not _armed or _player == null:
		return
	var local := to_local(_player.global_position)
	if absf(local.x) < plate_size / 2 + 0.1 and absf(local.z) < plate_size / 2 + 0.1 and absf(local.y) < 0.6:
		trigger()


## Eigenes Modell für die Platte: `dress` bekommt den Halter (sinkt beim Auslösen) und die
## Kantenlänge. Die schlichte Platte verschwindet dann.
func dress(dress_call: Callable) -> void:
	dress_call.call(_slab, plate_size)
	_plain_slab.hide()


## Klick, Platte sinkt, Löcher glühen auf, dann die Pfeile.
func trigger() -> void:
	if not _armed:
		return
	_armed = false
	fired += 1
	_hit_this_volley = false
	_play(CLICK, Vector3.ZERO, 0.0)
	_slab.position.y = -0.045
	for glow in _holes:
		create_tween().tween_property(glow, "light_energy", 2.5, WARN)
	await get_tree().create_timer(WARN, false).timeout
	if not is_inside_tree():
		return
	_play(SHOT, Vector3(-wall, 1.0, 0), -2.0)
	for i in SHOTS.size():
		_holes[i].light_energy = 0.0
		_spawn(SHOTS[i])
	await get_tree().create_timer(REARM, false).timeout
	if not is_inside_tree():
		return
	_slab.position.y = 0.0
	_armed = true


func _spawn(shot: Vector3) -> void:
	var dart := MeshInstance3D.new()
	dart.mesh = _dart_mesh
	dart.material_override = _dart_mat
	dart.rotation.z = -PI / 2   # Spitze nach +x
	dart.position = Vector3(-wall + 0.1, shot.y, shot.z)
	dart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dart)
	_darts.append({"node": dart, "fall": false, "vel": Vector3.ZERO})


func _move_darts(delta: float) -> void:
	for d in _darts.duplicate():
		var node := d.node as Node3D
		if d.fall:
			d.vel += Vector3.DOWN * 9.8 * delta
			node.position += d.vel * delta
			node.rotate_x(delta * 8.0)
			if node.position.y < 0.0:
				node.queue_free()
				_darts.erase(d)
			continue
		node.position.x += SPEED * delta
		if _player and not _hit_this_volley and _hits(node.global_position):
			_on_hit(d)
			continue
		if node.position.x > wall:
			node.queue_free()
			_darts.erase(d)


func _hits(point: Vector3) -> bool:
	var p := _player.global_position
	return Vector2(point.x - p.x, point.z - p.z).length() < HIT_RADIUS and point.y > p.y - 0.1 and point.y < p.y + 1.9 \
		and not (_player.has_method("is_dodging") and _player.call("is_dodging"))


func _on_hit(d: Dictionary) -> void:
	var node := d.node as Node3D
	var from := node.global_position - global_transform.basis.x * 0.6
	if GameState.try_block(_player, from):
		d.fall = true
		d.vel = Vector3(-2.0, 2.5, 0)
		_play(BLOCK, node.position, -6.0)
		return
	_hit_this_volley = true
	node.queue_free()
	_darts.erase(d)
	if _player.has_method("stagger"):
		_player.call("stagger", global_transform.basis.x * push, 0.3)
	GameState.hurt(_player, "Ein Pfeil aus der Wand!")


func _play(stream: AudioStream, pos: Vector3, volume: float) -> void:
	var sound := AudioStreamPlayer3D.new()
	sound.stream = stream
	sound.volume_db = volume
	sound.position = pos
	add_child(sound)
	sound.play()
	sound.finished.connect(sound.queue_free)
