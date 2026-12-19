extends Node3D
## Pfeilfalle der feindlichen Dorfleute (Level 3, geheimer Pfad): ein Steinkopf, der in festem
## Takt Blasrohrpfeile entlang -Z (lokal) schießt. Man kommt nur durch, wenn man dem Pfeil mit
## erhobenem Schild entgegengeht: GameState.try_block() lässt ihn abprallen, sonst kostet er ein
## Leben (GameState.hurt) und schubst den Spieler ein Stück zurück.
##
## Die Falle schießt nur, solange der Spieler im Bereich `range` vor ihr ist, damit sie nicht
## das ganze Level lang klickt. `active = false` schaltet sie ab (z. B. vor der Befreiung).

@export var interval: float = 1.25        ## Sekunden zwischen zwei Pfeilen
@export var speed: float = 13.0           ## m/s
@export var range: float = 19.0           ## so weit fliegt ein Pfeil (m)
@export var start_delay: float = 0.0      ## Versatz, damit mehrere Fallen nicht im Gleichtakt schießen
@export var active: bool = true

const HIT_RADIUS := 0.55                  # Abstand zur Spielerachse, ab dem ein Pfeil trifft
const GRACE := 1.4                        # nach einem Treffer so lange kein zweiter
const PUSH := 5.0                         # m/s Rückstoß bei einem Treffer
const MUZZLE := Vector3(0, 1.35, -0.55)   # Mündung im Maul des Steinkopfs (lokal)
const SHOT_SOUND := preload("res://assets/music/sounds/tap.wav")
const BLOCK_SOUND := preload("res://assets/music/sounds/stone_hit.wav")

static var _grace_until := 0   # gemeinsam für alle Fallen

var _player: Node3D
var _timer := 0.0
var _darts: Array[Dictionary] = []
var _sound: AudioStreamPlayer3D
var _dart_mesh: Mesh
var _dart_mat: StandardMaterial3D


func _ready() -> void:
	_timer = start_delay
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = SHOT_SOUND
	_sound.unit_size = 5.0
	_sound.position = MUZZLE
	add_child(_sound)
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.012
	shaft.bottom_radius = 0.02
	shaft.height = 0.42
	shaft.radial_segments = 6
	shaft.rings = 1
	_dart_mesh = shaft
	_dart_mat = StandardMaterial3D.new()
	_dart_mat.albedo_color = Color(0.55, 0.42, 0.25)
	_dart_mat.emission_enabled = true
	_dart_mat.emission = Color(0.9, 0.25, 0.15)   # rote Federspitze, gut zu sehen
	_dart_mat.emission_energy_multiplier = 0.6


func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	_move_darts(delta)
	if not active or _player == null:
		return
	if not _player_in_lane():
		_timer = minf(_timer, 0.35)   # wer hereinkommt, sieht gleich den ersten Pfeil
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = interval
		_shoot()


## Liegt der Spieler im Schussbereich vor der Falle (Gasse von etwa 5 m Breite)?
func _player_in_lane() -> bool:
	var local := to_local(_player.global_position)
	return local.z < 0.5 and local.z > -range and absf(local.x) < 2.6 and absf(local.y) < 4.0


func _shoot() -> void:
	var dart := MeshInstance3D.new()
	dart.mesh = _dart_mesh
	dart.material_override = _dart_mat
	add_child(dart)
	dart.position = MUZZLE
	dart.rotation = Vector3(-PI / 2.0, 0, 0)   # Zylinder liegt entlang der Flugrichtung
	_darts.append({"node": dart, "dist": 0.0, "fall": false, "vel": Vector3.ZERO})
	_sound.pitch_scale = randf_range(1.6, 1.9)
	_sound.play()


func _move_darts(delta: float) -> void:
	for d in _darts.duplicate():
		var node := d.node as MeshInstance3D
		if d.fall:
			# abgeprallt: fällt trudelnd zu Boden
			d.vel += Vector3.DOWN * 9.8 * delta
			node.global_position += d.vel * delta
			node.rotate_x(delta * 9.0)
			if node.global_position.y < global_position.y - 0.2:
				node.queue_free()
				_darts.erase(d)
			continue
		var step := speed * delta
		node.position += Vector3(0, 0, -step)
		d.dist += step
		if _player != null and _hits_player(node.global_position):
			_on_hit(d)
			continue
		if d.dist > range:
			node.queue_free()
			_darts.erase(d)


func _hits_player(point: Vector3) -> bool:
	var p := _player.global_position
	var flat := Vector2(point.x - p.x, point.z - p.z).length()
	return flat < HIT_RADIUS and point.y > p.y - 0.1 and point.y < p.y + 2.0


func _on_hit(d: Dictionary) -> void:
	var node := d.node as MeshInstance3D
	var back := global_transform.basis.z.normalized()   # vom Spieler zurück zur Falle
	if GameState.try_block(_player, node.global_position + back * 0.6):
		d.fall = true
		d.vel = back * 2.0 + Vector3.UP * 2.5
		var thud := AudioStreamPlayer3D.new()
		thud.stream = BLOCK_SOUND
		thud.volume_db = -6.0
		add_child(thud)
		thud.global_position = node.global_position
		thud.play()
		thud.finished.connect(thud.queue_free)
		return
	node.queue_free()
	_darts.erase(d)
	if Time.get_ticks_msec() < _grace_until:
		return
	_grace_until = Time.get_ticks_msec() + int(GRACE * 1000.0)
	if _player.has_method("knockback"):
		_player.call("knockback", -back * PUSH)   # in Flugrichtung des Pfeils
	GameState.hurt(_player, "Ein Giftpfeil!\nSchild hoch und dem Pfeil entgegen!")
