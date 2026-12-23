extends Node3D
## Pfeilwand: Aus drei Lochreihen fliegen fast ohne Pause Pfeile nach lokal +z. Jeder Pfeil fliegt
## bis zum ersten Hindernis, eine davorgeschobene Kiste fängt sie also ab.

const SHOT := preload("res://assets/music/sounds/stone_whoosh.wav")
const TOCK := preload("res://assets/music/sounds/tap.wav")
const SPEED := 13.0
const HOLES := [Vector3(-0.5, 0.45, 0), Vector3(0.5, 0.45, 0), Vector3(0, 0.85, 0), Vector3(-0.5, 1.2, 0), Vector3(0.5, 1.2, 0)]

@export var interval := 0.24
@export var reach := 4.0

var hits := 0
var blocked := 0
var _wait := 0.0
var _volleys := 0
var _darts: Array[MeshInstance3D] = []
var _hit_lock := 0.0
var _mesh := CylinderMesh.new()
var _audio := AudioStreamPlayer3D.new()
var _player: CharacterBody3D


func _ready() -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.03, 0.02, 0.02)
	var hole := CylinderMesh.new()
	hole.top_radius = 0.075
	hole.bottom_radius = 0.075
	hole.height = 0.04
	hole.material = dark
	for at: Vector3 in HOLES:
		var node := MeshInstance3D.new()
		node.mesh = hole
		node.position = at
		node.rotation.x = PI / 2
		add_child(node)
	_mesh.top_radius = 0.0
	_mesh.bottom_radius = 0.035
	_mesh.height = 0.6
	_mesh.radial_segments = 6
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.5, 0.36, 0.2)
	wood.emission_enabled = true
	wood.emission = Color(1.0, 0.25, 0.05)
	wood.emission_energy_multiplier = 1.4
	_mesh.material = wood
	_audio.max_distance = 16.0
	_audio.volume_db = -14.0
	add_child(_audio)


func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
		return
	_hit_lock -= delta
	# Weit weg ruht die Wand.
	if _player.global_position.distance_to(global_position) < 16.0:
		_wait -= delta
		if _wait <= 0.0:
			_wait = interval
			_volley()
	for dart: MeshInstance3D in _darts.duplicate():
		_fly(dart, delta)


func _volley() -> void:
	_volleys += 1
	if _volleys % 3 == 1:
		_audio.stream = SHOT
		_audio.play()
	for at: Vector3 in HOLES:
		var dart := MeshInstance3D.new()
		dart.mesh = _mesh
		dart.rotation.x = PI / 2
		dart.position = at + Vector3(0, 0, 0.05)
		dart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(dart)
		_darts.append(dart)


func _fly(dart: MeshInstance3D, delta: float) -> void:
	var from := dart.global_position
	var to := from + global_basis.z.normalized() * SPEED * delta
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		blocked += 1
		_drop(dart)
		return
	dart.global_position = to
	if dart.position.z > reach:
		_drop(dart)
		return
	var p := _player.global_position
	if _hit_lock <= 0.0 and Vector2(to.x - p.x, to.z - p.z).length() < 0.42 and to.y > p.y and to.y < p.y + 1.8 \
			and not _player.is_dodging():
		_drop(dart)
		if GameState.try_block(_player, global_position):
			_hit_lock = 0.3
			return
		_hit_lock = 1.2
		hits += 1
		_player.stagger(global_basis.z.normalized() * 2.0, 0.3)
		GameState.hurt(_player, "Ein Pfeil aus der Wand!")


func _drop(dart: MeshInstance3D) -> void:
	_darts.erase(dart)
	dart.queue_free()
