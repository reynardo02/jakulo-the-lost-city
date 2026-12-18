extends Node3D
## Schneegeier (Level 6). Solange der Spieler in `zone` ist, kreist er 6–8 m über ihm (gut
## zu sehen). Alle `throw_interval` Sekunden zielt er: Ein Schrei, am Boden erscheint ein
## roter Zielring dort, wo der Spieler gerade steht (plus `lead_time` Vorhalt), und der Geier
## fliegt über den Ring. Nach `aim_time` Sekunden lässt er den Schneeball fallen, der nach
## `warning_time` Sekunden im Ring einschlägt. Wer den Ring verlässt, weicht aus.
## Treffer: Stoß (`push_distance` m) und `stagger_time` s Taumeln, jeder `hits_per_life`-te
## Treffer kostet ein Leben (Paul, 14.12.: jeder). An einer Eiswand erscheint der Ring an der
## Wand. Der Kletterer weicht mit links/rechts aus (ice_wall.gd traverse); ein Treffer wirft
## ihn nur von der Wand, ohne ein Leben zu kosten (ice_wall.gd snowball_hit, Paul 14.12.).
## Deckung: Liegt Fels zwischen Spieler und Geier, wirft er nicht; trifft ein Ball unterwegs
## Fels oder Eis, zerplatzt er dort.
## Verlässt der Spieler die Zone, fliegt der Geier davon und kommt erst wieder, wenn er
## zurückkehrt.

const MODEL_GLB := "res://assets/level6/schneegeier.glb"
const FLAP_SHADER := preload("res://assets/level6/bird_flap.gdshader")
const SCREECH := preload("res://assets/music/sounds/bird_screech.wav")
const THUMP := preload("res://assets/music/sounds/snow_thump.wav")
const WORLD_MASK := 1
const PLAYER_MASK := 2
const KNOCK_HOP := 3.5          # player.gd knockback: Sprunggeschwindigkeit nach oben

@export var zone := AABB(Vector3(-5, 0, -60), Vector3(10, 30, 20))
@export var throw_interval := 4.0
## So lange (s) steht der Zielring, bevor der Ball fällt.
@export var aim_time := 2.0
## Flugzeit des Balls (s).
@export var warning_time := 0.8
## Vorhalt: Der Ring liegt dort, wo der Spieler nach dieser Zeit (s) wäre (0 = wo er steht).
@export var lead_time := 0.0
## Zeit bis zum ersten Wurf, nachdem der Spieler die Zone betreten hat.
@export var first_delay := 2.0
@export var height_min := 6.0
@export var height_max := 8.0
## Höhe über dem Zielring, aus der der Ball fällt.
@export var drop_height := 5.5
@export var circle_radius := 6.0
@export var start_angle := 0.0
@export var fly_speed := 7.0
@export var hit_radius := 1.1
@export var push_distance := 3.0
@export var stagger_time := 0.8
@export var hits_per_life := 1
## Spannweite des Modells (m).
@export var wingspan := 3.4
## Das Meshy-Modell steht aufrecht (Kopf oben, Bauch nach +z): um x kippen, damit es fliegt.
@export var model_pitch := 90.0

var active := false
var _player: CharacterBody3D
var _model: Node3D
var _flap_mats: Array[ShaderMaterial] = []
var _angle := 0.0
var _center := Vector3.ZERO
var _cooldown := 0.0
var _time := 0.0
var _flap := 0.0        # Phase des Flügelschlags
var _flap_boost := 0.0  # >0: kräftige Schläge (Wurf, Abflug)
var _ball: Dictionary = {}
var _aim: Dictionary = {}   # Zielring steht, Ball noch nicht unterwegs
var _screech: AudioStreamPlayer3D
var _away_pos := Vector3.ZERO
var _exclude: Array[RID] = []   # unsichtbare Passgrenzen sind keine Deckung
var _exclude_ready := false


func _ready() -> void:
	add_to_group("snowball_bird")
	_angle = start_angle
	_build_model()
	_screech = AudioStreamPlayer3D.new()
	_screech.stream = SCREECH
	_screech.unit_size = 18.0
	_screech.max_db = 3.0
	add_child(_screech)
	_away_pos = zone.get_center() + Vector3(0, 40, 0)
	global_position = _away_pos
	visible = false


func _physics_process(delta: float) -> void:
	_time += delta
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
		if _player == null:
			return
	var inside := zone.has_point(_player.global_position)
	if inside and not active:
		active = true
		visible = true
		_cooldown = first_delay
		_center = _clamped_center(_player.global_position)
	elif not inside and active:
		active = false
		_flap_boost = 2.0
	if active:
		if _aim.is_empty():
			_circle(delta)
		else:
			_update_aim(delta)
		_cooldown -= delta
		if _cooldown <= 0.0 and _ball.is_empty() and _aim.is_empty():
			_cooldown = throw_interval if _try_throw() else 0.5
	else:
		_cancel_aim()
		if visible:
			_fly_away(delta)
	if not _ball.is_empty():
		_update_ball(delta)
	_animate(delta)


# ---------- Flug ----------

func _clamped_center(p: Vector3) -> Vector3:
	var r := _radius()
	var lo := zone.position
	var hi := zone.end
	return Vector3(clampf(p.x, lo.x + r, hi.x - r), p.y, clampf(p.z, lo.z + r, hi.z - r))


## In schmalen Zonen (Pass) kleinere Kreise, damit der Geier nicht durch den Fels fliegt.
func _radius() -> float:
	return minf(circle_radius, maxf(1.0, minf(zone.size.x, zone.size.z) * 0.5 - 1.5))


func _circle(delta: float) -> void:
	var r := _radius()
	var focus := _player.global_position
	var wall := _climbed_wall() as Node3D
	if wall:
		# An der Eiswand kreist er vor der Wand, sonst verdeckt ihn die Wand.
		focus += wall.global_basis.z.normalized() * (r + 2.5)
	_center = _center.lerp(_clamped_center(focus), clampf(delta * 1.5, 0.0, 1.0))
	_angle += fly_speed / r * delta
	var height := lerpf(height_min, height_max, 0.5 + 0.5 * sin(_time * 0.37))
	var target := _center + Vector3(cos(_angle) * r, height, sin(_angle) * r)
	# Auf dem Weg herein (oder nach einem Ausweichen) nicht springen, sondern hinfliegen.
	var to := target - global_position
	var step := maxf(fly_speed * 2.5, to.length() * 3.0) * delta
	global_position = global_position + to.limit_length(step)
	var tangent := Vector3(-sin(_angle), 0, cos(_angle))
	_face(tangent, 22.0)


func _fly_away(delta: float) -> void:
	var to := _away_pos - global_position
	if to.length() < 1.0:
		visible = false
		return
	global_position += to.limit_length(fly_speed * 1.6 * delta)
	_face(Vector3(to.x, 0, to.z), 0.0)


## Blickrichtung (waagrecht) und Schräglage in der Kurve (Grad, nach innen).
func _face(dir: Vector3, bank_deg: float) -> void:
	if dir.length_squared() < 0.0001:
		return
	var yaw := atan2(dir.x, dir.z)
	rotation = Vector3(0, yaw, deg_to_rad(-bank_deg))


func _animate(delta: float) -> void:
	# Segeln mit gelegentlichen Schlägen; beim Wurf und Abflug kräftig.
	var gust := 0.5 + 0.5 * sin(_time * 0.9)
	var amount := 0.25 + 0.5 * pow(gust, 6.0)
	if _flap_boost > 0.0:
		_flap_boost -= delta
		amount = 1.0
	_flap += delta * lerpf(3.0, 6.5, amount)
	var wing := sin(_flap) * amount
	for mat in _flap_mats:
		mat.set_shader_parameter("flap", wing)
	if _model and _flap_mats.is_empty():
		# Ersatzmodell: Flügel sind eigene Knoten
		for side in [-1.0, 1.0]:
			var w := _model.get_node_or_null("Fluegel%s" % ("L" if side < 0.0 else "R")) as Node3D
			if w:
				w.rotation.z = side * wing * 0.6
	if _model:
		_model.position.y = -wing * 0.12


# ---------- Wurf ----------

func _try_throw() -> bool:
	var head := _player.global_position + Vector3(0, 1.6, 0)
	if _blocked(head, global_position):
		return false   # Deckung: Fels zwischen Spieler und Geier
	var wall := _climbed_wall()
	var target: Vector3
	var normal := Vector3.UP
	if wall:
		target = _player.global_position + Vector3(0, 1.2, 0)
		normal = (wall as Node3D).global_basis.z.normalized()
	else:
		var v := _player.velocity
		target = _player.global_position + Vector3(v.x, 0, v.z) * lead_time
		var hit := _ray(target + Vector3(0, 3, 0), target + Vector3(0, -8, 0), WORLD_MASK)
		if hit:
			target = hit.position
			normal = hit.normal
	# Von hier fällt der Ball: über dem Ring, an der Wand schräg davor.
	var drop := target + Vector3(0, drop_height, 0)
	if wall:
		drop = target + normal * 4.0 + Vector3(0, 2.5, 0)
	_aim = {"target": target, "drop": drop, "wall": wall, "t": 0.0,
		"marker": _make_marker(target, normal)}
	_screech.pitch_scale = randf_range(0.92, 1.08)
	_screech.play()
	_flap_boost = 0.8
	return true


## Während der Ring steht: der Geier fliegt über den Ring und kreist dort eng.
func _update_aim(delta: float) -> void:
	_aim.t += delta
	var t: float = _aim.t
	var marker := _aim.marker as Node3D
	if is_instance_valid(marker):
		var k := clampf(t / aim_time, 0.0, 1.0)
		# pulsiert schneller, je näher der Abwurf
		var pulse := 0.5 + 0.5 * sin(t * lerpf(6.0, 18.0, k))
		var mat := (marker.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D
		mat.albedo_color.a = lerpf(0.55, 0.95, pulse)
		var fill := (marker.get_child(1) as MeshInstance3D).material_override as StandardMaterial3D
		fill.albedo_color.a = 0.12 + 0.3 * k
	_angle += fly_speed / 1.6 * delta
	var hover: Vector3 = (_aim.drop as Vector3) + Vector3(cos(_angle) * 1.6, 0.6, sin(_angle) * 1.6)
	var to := hover - global_position
	global_position += to.limit_length(maxf(fly_speed * 2.0, to.length() * 2.5) * delta)
	_face(Vector3(-sin(_angle), 0, cos(_angle)), 28.0)
	if t >= aim_time:
		_launch()


func _launch() -> void:
	var from := global_position + Vector3(0, -0.4, 0)
	var ball := _make_ball()
	ball.global_position = from
	_ball = {"node": ball, "from": from, "to": _aim.target, "t": 0.0, "last": from,
		"wall": _aim.wall, "marker": _aim.marker}
	_aim = {}
	_flap_boost = 0.6


func _cancel_aim() -> void:
	if _aim.is_empty():
		return
	if is_instance_valid(_aim.marker):
		(_aim.marker as Node).queue_free()
	_aim = {}


func _update_ball(delta: float) -> void:
	var node: Node3D = _ball.node
	_ball.t = minf(1.0, _ball.t + delta / warning_time)
	var t: float = _ball.t
	# leicht beschleunigt, wie geworfen und fallend
	var s := t * (0.6 + 0.4 * t)
	var pos: Vector3 = (_ball.from as Vector3).lerp(_ball.to, s)
	node.global_position = pos
	node.rotate_x(delta * 8.0)
	var hit := _ray(_ball.last, pos, WORLD_MASK | PLAYER_MASK)
	_ball.last = pos
	if hit:
		if hit.collider == _player:
			_splat(hit.position, true)
		else:
			_splat(hit.position, _near_player(hit.position, _ball.wall != null))
		return
	if t >= 1.0:
		_splat(pos, _near_player(pos, _ball.wall != null))


## An der Wand zählt genau der Ring: Wer seitlich hinausgegriffen hat, ist sicher.
func _near_player(point: Vector3, on_wall := false) -> bool:
	var body := _player.global_position + Vector3(0, 1.2 if on_wall else 0.9, 0)
	return body.distance_to(point) <= hit_radius + (0.1 if on_wall else 0.9)


func _splat(point: Vector3, hits: bool) -> void:
	var node: Node3D = _ball.node
	var dir: Vector3 = (_ball.to as Vector3) - (_ball.from as Vector3)
	var wall: Node = _ball.wall
	if is_instance_valid(_ball.marker):
		(_ball.marker as Node).queue_free()
	node.queue_free()
	_ball = {}
	_burst(point)
	if hits:
		_hit_player(dir, wall)


func _hit_player(dir: Vector3, wall: Node) -> void:
	if _player.has_method("is_dodging") and _player.is_dodging():
		return   # unter dem Ball weggerollt
	if not (is_instance_valid(wall) and wall.get("is_climbing")) and GameState.try_block(_player, _player.global_position - dir):
		return   # Schneeball prallt am Schild ab
	var flat := Vector3(dir.x, 0, dir.z)
	if flat.length() < 0.5:
		flat = _player.global_position - global_position
		flat.y = 0.0
	if flat.length() < 0.01:
		flat = Vector3.BACK
	# knockback: Hüpfer mit KNOCK_HOP nach oben, in der Luftzeit legt er push_distance zurück
	var air := 2.0 * KNOCK_HOP / maxf(_player.get_gravity().length(), 0.1)
	var push := flat.normalized() * push_distance / air
	if wall and is_instance_valid(wall) and wall.get("is_climbing"):
		# an der Wand: nur herunterwerfen, kein Leben
		wall.snowball_hit(push)
		return
	if _player.has_method("stagger"):
		_player.stagger(push, stagger_time)
	var hits: int = _player.get_meta("snowball_hits", 0) + 1
	if hits >= hits_per_life:
		hits = 0
		GameState.hurt(_player, "Schneeball! Ein Leben weg.")
	else:
		GameState.flash_message("Schneeball! (%d/%d)" % [hits, hits_per_life], 1.2)
	_player.set_meta("snowball_hits", hits)


func _climbed_wall() -> Node:
	for wall in get_tree().get_nodes_in_group("ice_wall"):
		if wall.get("is_climbing"):
			return wall
	return null


func _blocked(a: Vector3, b: Vector3) -> bool:
	return not _ray(a, b, WORLD_MASK).is_empty()


func _ray(a: Vector3, b: Vector3, mask: int) -> Dictionary:
	if not _exclude_ready:
		_exclude_ready = true
		var level := get_tree().current_scene if get_tree().current_scene else get_parent()
		for node in level.find_children("Passgrenze", "CollisionObject3D", true, false):
			_exclude.append((node as CollisionObject3D).get_rid())
	var query := PhysicsRayQueryParameters3D.create(a, b, mask, _exclude)
	query.collide_with_areas = false
	return get_world_3d().direct_space_state.intersect_ray(query)


## Zielt sofort (z. B. für Tests). false, wenn schon ein Wurf läuft oder Deckung ist.
func throw_now() -> bool:
	if not _ball.is_empty() or not _aim.is_empty():
		return false
	return _try_throw()


## Ring steht oder Ball fliegt.
func ball_in_flight() -> bool:
	return not _ball.is_empty() or not _aim.is_empty()


func is_aiming() -> bool:
	return not _aim.is_empty()


# ---------- Optik ----------

func _make_ball() -> Node3D:
	var mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.28
	sphere.height = 0.5
	sphere.radial_segments = 12
	sphere.rings = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.97, 1.0)
	mat.roughness = 0.9
	sphere.material = mat
	mesh.mesh = sphere
	mesh.top_level = true
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	return mesh


## Roter Zielring (Radius = hit_radius) mit blassem Innenfeld, flach auf Boden oder Wand.
func _make_marker(point: Vector3, normal: Vector3) -> Node3D:
	var marker := Node3D.new()
	marker.top_level = true
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = hit_radius - 0.12
	torus.outer_radius = hit_radius
	torus.rings = 32
	torus.ring_segments = 6
	ring.mesh = torus
	ring.scale = Vector3(1, 0.25, 1)
	ring.material_override = _marker_material(Color(1.0, 0.25, 0.12, 0.8))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.add_child(ring)
	var fill := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = hit_radius - 0.1
	disc.bottom_radius = hit_radius - 0.1
	disc.height = 0.01
	disc.radial_segments = 32
	fill.mesh = disc
	fill.material_override = _marker_material(Color(1.0, 0.35, 0.2, 0.12))
	fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.add_child(fill)
	add_child(marker)
	var up := normal.normalized()
	var side := up.cross(Vector3.FORWARD)
	if side.length_squared() < 0.01:
		side = up.cross(Vector3.RIGHT)
	side = side.normalized()
	marker.global_transform = Transform3D(Basis(side, up, side.cross(up)), point + up * 0.06)
	return marker


func _marker_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _burst(point: Vector3) -> void:
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.amount = 28
	particles.lifetime = 0.9
	particles.explosiveness = 0.95
	particles.direction = Vector3.UP
	particles.spread = 70.0
	particles.initial_velocity_min = 1.5
	particles.initial_velocity_max = 3.5
	particles.gravity = Vector3(0, -9.0, 0)
	particles.scale_amount_min = 0.6
	particles.scale_amount_max = 1.4
	var mesh := SphereMesh.new()
	mesh.radius = 0.06
	mesh.height = 0.12
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.96, 0.98, 1.0)
	mat.roughness = 0.9
	mesh.material = mat
	particles.mesh = mesh
	particles.top_level = true
	add_child(particles)
	particles.global_position = point
	particles.emitting = true
	var sound := AudioStreamPlayer3D.new()
	sound.stream = THUMP
	sound.unit_size = 8.0
	sound.top_level = true
	add_child(sound)
	sound.global_position = point
	sound.play()
	get_tree().create_timer(1.3).timeout.connect(func() -> void:
		particles.queue_free()
		sound.queue_free())


func _build_model() -> void:
	var scene: PackedScene = load(MODEL_GLB) if ResourceLoader.exists(MODEL_GLB) else null
	if scene:
		_model = scene.instantiate()
		var meshes := _model.find_children("*", "MeshInstance3D", true, false)
		var box := AABB()
		var first := true
		for node in meshes:
			var mi := node as MeshInstance3D
			var b := mi.get_aabb()
			box = b if first else box.merge(b)
			first = false
		var span := maxf(box.size.x, 0.01)
		var k := wingspan / span
		_model.scale = Vector3.ONE * k
		_model.rotation_degrees.x = model_pitch
		var up_axis := (Basis.from_euler(_model.rotation).inverse() * Vector3.UP).normalized()
		for node in meshes:
			var mi := node as MeshInstance3D
			for i in mi.mesh.get_surface_count():
				var src := mi.get_active_material(i) as BaseMaterial3D
				var mat := ShaderMaterial.new()
				mat.shader = FLAP_SHADER
				mat.set_shader_parameter("half_span", span * 0.5)
				mat.set_shader_parameter("body_half", span * 0.09)
				mat.set_shader_parameter("lift", span * 0.16)
				mat.set_shader_parameter("up_axis", up_axis)
				if src:
					mat.set_shader_parameter("albedo_tex", src.albedo_texture)
					mat.set_shader_parameter("use_tex", src.albedo_texture != null)
					mat.set_shader_parameter("tint", src.albedo_color)
					mat.set_shader_parameter("normal_tex", src.normal_texture)
					mat.set_shader_parameter("use_normal", src.normal_enabled and src.normal_texture != null)
				mi.set_surface_override_material(i, mat)
				_flap_mats.append(mat)
	else:
		_model = _fallback_model()
	_model.name = "Modell"
	add_child(_model)


## Einfacher Geier aus Grundformen, solange das Meshy-Modell fehlt.
func _fallback_model() -> Node3D:
	var root := Node3D.new()
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.9, 0.92, 0.95)
	white.roughness = 0.9
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.25
	capsule.height = 1.1
	capsule.material = white
	body.mesh = capsule
	body.rotation_degrees.x = 90.0
	root.add_child(body)
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.name = "Fluegel%s" % ("L" if side < 0.0 else "R")
		pivot.position = Vector3(side * 0.2, 0.05, 0)
		var wing := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(wingspan * 0.45, 0.05, 0.55)
		box.material = white
		wing.mesh = box
		wing.position = Vector3(side * wingspan * 0.225, 0, 0)
		pivot.add_child(wing)
		root.add_child(pivot)
	return root
