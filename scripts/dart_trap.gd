extends Node3D
## Pfeilfalle der feindlichen Dorfleute (Level 3, geheimer Pfad): ein Steinkopf, der in festem
## Takt Blasrohrpfeile entlang -Z (lokal) schießt. Man kommt nur durch, wenn man dem Pfeil mit
## erhobenem Schild entgegengeht: GameState.try_block() lässt ihn abprallen, sonst kostet er ein
## Leben (GameState.hurt) und schubst den Spieler ein Stück zurück.
##
## Die Pfeile fliegen nicht stur geradeaus: Jeder zielt auf die Seite der Gasse, auf der der
## Spieler gerade ist (mit etwas Streuung), und schwankt im Flug leicht hin und her. Am Rand
## der Gasse vorbeilaufen hilft also nicht, nur der Schild.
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
const AIM_SPREAD := 0.35                  # Streuung beim Zielen (m, seitlich)
const SWAY := 0.16                        # Schwanken im Flug (m)
const SWAY_FREQ := 1.6                    # Schwankungen pro Meter Flug (Bogenmaß)
const MAX_SIDE := 2.0
const MIN_DIST := 3.2                     # näher als das schießt die Falle nicht                     # weiter seitlich fliegt kein Pfeil (halbe Gasse)
## Pfeil-Modell (Meshy), Spitze zeigt nach lokal -z. Fehlt es, gibt es einen einfachen Stab.
const DART_MODEL := "res://assets/traps/dart.glb"
const DART_SCALE := 0.24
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
	# Direkt vor der Falle (Ecke des Gangs) schießt sie nicht mehr: Dort biegt man schon ab.
	return local.z < -MIN_DIST and local.z > -range and absf(local.x) < 2.6 and absf(local.y) < 4.0


func _make_dart() -> Node3D:
	var holder := Node3D.new()
	if ResourceLoader.exists(DART_MODEL):
		var model := (load(DART_MODEL) as PackedScene).instantiate() as Node3D
		# Das GLB liegt entlang x (1,9 m, Spitze bei -x): auf 0,45 m bringen, Spitze nach -z
		model.scale = Vector3.ONE * DART_SCALE
		model.rotation.y = -PI / 2.0
		holder.add_child(model)
	else:
		var shaft := MeshInstance3D.new()
		shaft.mesh = _dart_mesh
		shaft.material_override = _dart_mat
		shaft.rotation = Vector3(-PI / 2.0, 0, 0)   # Zylinder liegt entlang der Flugrichtung
		holder.add_child(shaft)
	return holder


func _shoot() -> void:
	var dart := _make_dart()
	add_child(dart)
	dart.position = MUZZLE
	# Ziel: die Seite der Gasse, auf der der Spieler gerade steht, plus etwas Streuung
	var aim := 0.0
	var reach := range
	var height := MUZZLE.y
	if _player:
		var local := to_local(_player.global_position)
		aim = clampf(local.x + randf_range(-AIM_SPREAD, AIM_SPREAD), -MAX_SIDE, MAX_SIDE)
		reach = maxf(-local.z, 2.0)
		height = local.y + randf_range(0.9, 1.4)   # Brust bis Kopf
	_darts.append({"node": dart, "dist": 0.0, "fall": false, "vel": Vector3.ZERO,
		"aim": aim, "reach": reach, "height": height, "phase": randf() * TAU})
	_sound.pitch_scale = randf_range(1.6, 1.9)
	_sound.play()


func _move_darts(delta: float) -> void:
	for d in _darts.duplicate():
		var node := d.node as Node3D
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
		d.dist += step
		node.position = _dart_point(d, d.dist)
		var ahead := _dart_point(d, d.dist + 0.3)
		node.look_at(to_global(ahead), Vector3.UP)
		if _player != null and _hits_player(node.global_position):
			_on_hit(d)
			continue
		if d.dist > range:
			node.queue_free()
			_darts.erase(d)


## Ort eines Pfeils nach `dist` Metern Flug (lokal): gerade Linie von der Mündung zum Ziel
## (seitlich und in der Höhe), danach weiter in derselben Richtung, dazu ein leichtes Schwanken.
func _dart_point(d: Dictionary, dist: float) -> Vector3:
	var k := dist / maxf(d.reach, 0.1)
	var side: float = d.aim * k + sin(dist * SWAY_FREQ + d.phase) * SWAY * minf(dist / 3.0, 1.0)
	var up: float = lerpf(MUZZLE.y, d.height, k)
	return Vector3(clampf(side, -MAX_SIDE - 0.3, MAX_SIDE + 0.3), up, MUZZLE.z - dist)


func _hits_player(point: Vector3) -> bool:
	var p := _player.global_position
	var flat := Vector2(point.x - p.x, point.z - p.z).length()
	return flat < HIT_RADIUS and point.y > p.y - 0.1 and point.y < p.y + 2.0


func _on_hit(d: Dictionary) -> void:
	var node := d.node as Node3D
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
