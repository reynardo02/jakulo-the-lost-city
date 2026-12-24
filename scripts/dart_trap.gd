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
const MIN_DIST := 3.2                     # näher als das schießt die Falle nicht
## Damit man die Pfeile im dunklen Pfad gut sieht: leuchtende Spitze, Leuchtspur, kleines Licht
## am Pfeil und ein kurzes Aufglühen im Maul des Steinkopfs, bevor er schießt.
const GLOW_COLOR := Color(1.0, 0.22, 0.05)    # leuchtendes Rot-Orange
const TRAIL_LENGTH := 2.4
const STUCK_TIME := 1.6                   # so lange steckt ein Pfeil in der Wand
const WARN_TIME := 0.35                   # so lange glüht das Maul vor dem Schuss auf
## Pfeil-Modell (Meshy), Spitze zeigt nach lokal -z. Fehlt es, gibt es einen einfachen Stab.
const DART_MODEL := "res://assets/traps/dart.glb"
const DART_SCALE := 0.3
const SHOT_SOUND := preload("res://assets/music/sounds/tap.wav")
const BLOCK_SOUND := preload("res://assets/music/sounds/stone_hit.wav")

static var _grace_until := 0   # gemeinsam für alle Fallen
## Pfeil-Modell einmal laden und festhalten: Sonst gibt Godot es frei, sobald kein Pfeil mehr
## fliegt, und lädt es beim nächsten Schuss neu von der Platte (über 100 ms Ruckeln).
static var _dart_scene: PackedScene

var _player: Node3D
var _timer := 0.0
var _darts: Array[Dictionary] = []
var _sound: AudioStreamPlayer3D
var _dart_mesh: Mesh
var _dart_mat: StandardMaterial3D
var _tip_mesh: SphereMesh
var _tip_mat: StandardMaterial3D
var _trail_mesh: CylinderMesh
var _trail_mat: StandardMaterial3D
var _warn_light: OmniLight3D
var _warn_glow: MeshInstance3D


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
	_tip_mesh = SphereMesh.new()
	_tip_mesh.radius = 0.11
	_tip_mesh.height = 0.22
	_tip_mesh.radial_segments = 8
	_tip_mesh.rings = 4
	_tip_mat = StandardMaterial3D.new()
	_tip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tip_mat.albedo_color = Color(1.0, 0.75, 0.3)
	_trail_mesh = CylinderMesh.new()
	_trail_mesh.top_radius = 0.0
	_trail_mesh.bottom_radius = 0.08
	_trail_mesh.height = TRAIL_LENGTH
	_trail_mesh.radial_segments = 6
	_trail_mesh.rings = 1
	_trail_mat = StandardMaterial3D.new()
	_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_trail_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail_mat.albedo_color = Color(GLOW_COLOR, 0.8)
	_warn_light = OmniLight3D.new()
	_warn_light.light_color = GLOW_COLOR
	_warn_light.omni_range = 3.0
	_warn_light.light_energy = 0.0
	_warn_light.position = MUZZLE + Vector3(0, 0, -0.2)
	add_child(_warn_light)
	_warn_glow = MeshInstance3D.new()
	_warn_glow.name = "Maulglut"
	_warn_glow.mesh = _tip_mesh
	_warn_glow.material_override = _tip_mat
	_warn_glow.position = MUZZLE
	_warn_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_warn_glow.visible = false
	add_child(_warn_glow)


func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	_move_darts(delta)
	if not active or _player == null:
		_set_warning(0.0)
		return
	if not _player_in_lane():
		_timer = minf(_timer, 0.35)   # wer hereinkommt, sieht gleich den ersten Pfeil
		_set_warning(0.0)
		return
	_timer -= delta
	# Vorwarnung: das Maul glüht auf, kurz bevor der Pfeil kommt
	_set_warning(clampf(1.0 - _timer / WARN_TIME, 0.0, 1.0))
	if _timer <= 0.0:
		_timer = interval
		_set_warning(0.0)
		_shoot()


## Vorwarnung 0..1: Licht und Glut im Maul.
func _set_warning(amount: float) -> void:
	_warn_light.light_energy = amount * 3.0
	_warn_glow.visible = amount > 0.05
	_warn_glow.scale = Vector3.ONE * (0.4 + amount * 0.8)


## Liegt der Spieler im Schussbereich vor der Falle (Gasse von etwa 5 m Breite)?
func _player_in_lane() -> bool:
	var local := to_local(_player.global_position)
	# Direkt vor der Falle (Ecke des Gangs) schießt sie nicht mehr: Dort biegt man schon ab.
	return local.z < -MIN_DIST and local.z > -range and absf(local.x) < 2.6 and absf(local.y) < 4.0


func _make_dart() -> Node3D:
	var holder := Node3D.new()
	if _dart_scene == null and ResourceLoader.exists(DART_MODEL):
		_dart_scene = load(DART_MODEL) as PackedScene
	if _dart_scene:
		var model := _dart_scene.instantiate() as Node3D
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
	_add_glow(holder)
	return holder


## Leuchtende Spitze vorn, Leuchtspur nach hinten und ein kleines Licht, das Boden und Wände
## mitfärbt: so sieht man den Pfeil auch im Halbdunkel schon von Weitem kommen.
func _add_glow(holder: Node3D) -> void:
	var tip := MeshInstance3D.new()
	tip.name = "Leuchtspitze"
	tip.mesh = _tip_mesh
	tip.material_override = _tip_mat
	tip.position = Vector3(0, 0, -0.28)
	tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(tip)
	var trail := MeshInstance3D.new()
	trail.name = "Leuchtspur"
	trail.mesh = _trail_mesh
	trail.material_override = _trail_mat
	# Zylinder liegt entlang y: kippen, dicke Seite am Pfeil, Spitze zeigt nach hinten (+z)
	trail.rotation = Vector3(PI / 2.0, 0, 0)
	trail.position = Vector3(0, 0, TRAIL_LENGTH / 2.0)
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(trail)
	var light := OmniLight3D.new()
	light.name = "Pfeillicht"
	light.light_color = GLOW_COLOR
	light.light_energy = 2.5
	light.omni_range = 3.5
	holder.add_child(light)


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
			if not d.get("dimmed", false):
				d.dimmed = true
				for child in node.get_children():
					if child.name in [&"Leuchtspur", &"Pfeillicht"]:
						child.queue_free()
			d.vel += Vector3.DOWN * 9.8 * delta
			node.global_position += d.vel * delta
			node.rotate_x(delta * 9.0)
			if node.global_position.y < global_position.y - 0.2:
				node.queue_free()
				_darts.erase(d)
			continue
		if d.has("stuck"):
			d.stuck -= delta
			if d.stuck <= 0.0:
				node.queue_free()
				_darts.erase(d)
			continue
		var step := speed * delta
		d.dist += step
		node.position = _dart_point(d, d.dist)
		var ahead := _dart_point(d, d.dist + 0.3)
		node.look_at(to_global(ahead), Vector3.UP)
		if _hits_wall(d, to_global(ahead)):
			continue
		if _player != null and _hits_player(node.global_position):
			_on_hit(d)
			continue
		if d.dist > range:
			node.queue_free()
			_darts.erase(d)


## Fels und Mauern halten den Pfeil auf: Er bleibt kurz stecken. Geprüft wird von der letzten
## Spitze bis zur neuen, damit auch schnelle Pfeile nicht durch dünne Wände rutschen.
func _hits_wall(d: Dictionary, tip: Vector3) -> bool:
	var from: Vector3 = d.get("tip", to_global(MUZZLE))
	d.tip = tip
	var query := PhysicsRayQueryParameters3D.create(from, tip, 1)
	if _player is CollisionObject3D:
		query.exclude = [(_player as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	var node := d.node as Node3D
	node.global_position = hit.position - (tip - from).normalized() * 0.2
	for child in node.get_children():
		if child.name in [&"Leuchtspur", &"Pfeillicht", &"Leuchtspitze"]:
			child.queue_free()
	d.stuck = STUCK_TIME
	_sound.pitch_scale = randf_range(0.8, 1.0)
	_sound.play()
	return true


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
