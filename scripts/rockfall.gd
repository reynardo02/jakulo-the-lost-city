extends Node3D
## Steinschlag in der Schwefelklamm. Solange der Spieler im Bereich `zone` steht (Rechteck
## um diesen Knoten: halbe Breite x, halbe Tiefe z), lösen sich in festem Takt Brocken aus der
## Felswand. Wo einer landen wird, zeigt ein roter Ring am Boden (dort, wo der Spieler gleich
## sein wird). Nach `warn_time` schlägt er ein: Wer noch im Ring steht, wird umgeworfen und
## verliert ein Leben. Ausweichen: zur Seite laufen oder rollen.
## Das Felsmodell setzt der Builder über `rock_scene` (Meshy-Schwefelbrocken).

@export var zone := Vector2(6.0, 25.0)
@export var interval := 1.55
@export var warn_time := 1.05
@export var ring_radius := 1.8
@export var rock_size := 1.55
@export var rock_scene: PackedScene

const FALL_TIME := 0.55
const LIE_TIME := 2.5
const DROP_HEIGHT := 16.0
const RUMBLE := preload("res://assets/music/sounds/rumble.wav")
const IMPACT := preload("res://assets/music/sounds/stone_hit_2.wav")

var _next := 0.6
var _drops: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("rockfall")
	_rng.seed = int(absf(global_position.z) * 31.0) + 7


func _player() -> CharacterBody3D:
	var list := get_tree().get_nodes_in_group("player")
	return list[0] as CharacterBody3D if not list.is_empty() else null


func _inside(p: Vector3) -> bool:
	var local := p - global_position
	return absf(local.x) <= zone.x and absf(local.z) <= zone.y


func _physics_process(delta: float) -> void:
	var player := _player()
	if player and _inside(player.global_position) and player.is_physics_processing():
		_next -= delta
		if _next <= 0.0:
			_next = interval * _rng.randf_range(0.85, 1.15)
			_spawn(player)
	for i in range(_drops.size() - 1, -1, -1):
		if not _update_drop(_drops[i], delta, player):
			_drops.remove_at(i)


func _spawn(player: CharacterBody3D) -> void:
	var v := player.velocity
	v.y = 0.0
	# Beim Warnsignal festlegen. Geradeaus sprinten führt direkt in den Einschlag.
	var target := player.global_position + v * warn_time
	var local := target - global_position
	local.x = clampf(local.x, -zone.x + 0.8, zone.x - 0.8)
	local.z = clampf(local.z, -zone.y, zone.y)
	target = global_position + local
	target.y = _ground_y(target, player.global_position.y)
	var drop := {"t": 0.0, "at": target, "hit": false}
	drop.ring = _make_ring(target)
	_dust(target + Vector3.UP*2.6, true)
	drop.rock = _make_rock()
	(drop.rock as Node3D).visible = false
	var rumble := AudioStreamPlayer3D.new()
	rumble.stream = RUMBLE
	rumble.unit_size = 8.0
	rumble.volume_db = -3.0
	add_child(rumble)
	rumble.global_position = target + Vector3.UP * 6.0
	rumble.play()
	rumble.finished.connect(rumble.queue_free)
	_drops.append(drop)


func _ground_y(p: Vector3, fallback: float) -> float:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 4.0, p + Vector3.DOWN * 6.0, 1)
	var hit := space.intersect_ray(q)
	return (hit.position as Vector3).y if hit else fallback


func _update_drop(drop: Dictionary, delta: float, player: CharacterBody3D) -> bool:
	drop.t += delta
	var t: float = drop.t
	var at: Vector3 = drop.at
	var rock := drop.rock as Node3D
	if t < warn_time:
		var ring := drop.ring as MeshInstance3D
		var pulse := 1.0 + 0.08 * sin(t * 18.0)
		ring.scale = Vector3(pulse, 0.15, pulse)
		var fall_start := warn_time - FALL_TIME
		if t >= fall_start:
			rock.visible = true
			var k := (t - fall_start) / FALL_TIME
			rock.global_position = at + Vector3.UP * (DROP_HEIGHT * (1.0 - k * k))
			rock.rotate_x(delta * 5.0)
		return true
	if not drop.hit:
		drop.hit = true
		(drop.ring as Node).queue_free()
		drop.ring = null
		rock.global_position = at + Vector3.UP * (rock_size * 0.15)
		_impact(at, player)
	if t > warn_time + LIE_TIME:
		rock.global_position.y -= delta * 1.2
		if t > warn_time + LIE_TIME + 1.2:
			rock.queue_free()
			return false
	return true


func _impact(at: Vector3, player: CharacterBody3D) -> void:
	var s := AudioStreamPlayer3D.new()
	s.stream = IMPACT
	s.unit_size = 8.0
	add_child(s)
	s.global_position = at
	s.play()
	s.finished.connect(s.queue_free)
	_dust(at)
	if player == null:
		return
	var d := player.global_position - at
	if Vector2(d.x, d.z).length() > ring_radius + 0.1 or absf(d.y) > 2.0:
		return
	if player.has_method("is_dodging") and player.call("is_dodging"):
		return
	var out := Vector3(d.x, 0, d.z)
	if out.length() < 0.05:
		out = Vector3.BACK
	if player.has_method("knock_down"):
		player.call("knock_down", out.normalized() * 4.0 + Vector3.UP * 1.5)
	GameState.hurt(player, "Steinschlag!")


func _dust(at: Vector3, warning := false) -> void:
	var p := GPUParticles3D.new()
	p.amount = 24
	p.lifetime = 1.4
	p.one_shot = true
	p.explosiveness = 0.9
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.UP
	m.spread = 70.0
	m.initial_velocity_min = 1.5
	m.initial_velocity_max = 3.5
	m.gravity = Vector3(0, -1.0, 0)
	m.damping_min = 2.0
	m.damping_max = 3.0
	var grad := Gradient.new()
	grad.set_color(0, Color(0.78, 0.72, 0.5, 0.6))
	grad.set_color(1, Color(0.78, 0.72, 0.5, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	m.color_ramp = gt
	p.process_material = m
	var quad := QuadMesh.new()
	quad.size = Vector2(1.2, 1.2)
	quad.material = preload("res://scripts/steam_vent.gd").puff_material()
	p.draw_pass_1 = quad
	if warning:
		p.lifetime = 0.68
		m.gravity = Vector3.DOWN*12
		m.direction = Vector3.DOWN
		m.spread = 22
		quad.size = Vector2(0.52,0.52)
		var pebble := SphereMesh.new()
		pebble.radius = 0.055
		pebble.height = 0.085
		pebble.rings = 3
		pebble.radial_segments = 6
		var stone := StandardMaterial3D.new()
		stone.albedo_color = Color("69513b")
		pebble.material = stone
		p.draw_passes = 2
		p.draw_pass_2 = pebble
	add_child(p)
	p.global_position = at + Vector3.UP * 0.3
	p.emitting = true
	p.finished.connect(p.queue_free)


func _make_ring(at: Vector3) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = ring_radius - 0.25
	torus.outer_radius = ring_radius
	torus.rings = 32
	torus.ring_segments = 6
	ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.15, 0.1, 0.8)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.top_level = true
	add_child(ring)
	ring.global_position = at + Vector3.UP * 0.12
	ring.scale = Vector3(1, 0.15, 1)
	return ring


func _make_rock() -> Node3D:
	var rock: Node3D
	if rock_scene:
		rock = rock_scene.instantiate() as Node3D
	else:
		var mi := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.5
		sphere.height = 0.85
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.62, 0.55, 0.3)
		sphere.material = mat
		mi.mesh = sphere
		rock = mi
	rock.top_level = true
	add_child(rock)
	rock.scale = Vector3.ONE * rock_size
	rock.rotation = Vector3(_rng.randf() * TAU, _rng.randf() * TAU, 0)
	return rock
