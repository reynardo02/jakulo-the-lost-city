extends Node3D
## Tempelschlange (Level 7 und 8): liegt im hohen Gras oder in einem Krug. Kommt der Spieler
## nahe, zischt sie und richtet sich auf. Ein roter Ring zeigt, wohin sie beißt; wer drin
## bleibt, verliert ein Leben (Rolle und Schild helfen). Ein Treffer mit der Schlinge, ein Tritt
## oder der Wirbel verscheucht sie: Sie schlängelt davon und kommt nicht wieder.
## Der Körper ist ein Meshy-Modell mit eigenem Shader (Kopf heben, Biss). Auf der Flucht ersetzt
## es ein Schlauch, der jedes Bild neu aus Stützpunkten gebaut wird.

const WarnRing := preload("res://scripts/act3/warn_ring.gd")
const HISS := preload("res://assets/music/sounds/steam_hiss.wav")
const MODEL := preload("res://assets/props/level7/temple_snake.glb")
const SKIN := preload("res://assets/level7/snake.gdshader")
const MODEL_SCALE := 0.9
const ALERT := 4.2        ## m: ab hier richtet sie sich auf
const REACH := 2.6        ## m: weiter beißt sie nicht
const RING := 0.8
const RISE_TIME := 0.5
const WARN_TIME := 0.95
const STRIKE_TIME := 0.16
const REST_TIME := 1.3
const FLEE_TIME := 2.4
const RINGS := 30
const SIDES := 8

## Im Krug: Die Schlange ist unsichtbar, bis sie sich aufrichtet, und hebt den Kopf über den Rand.
@export var in_jar := false
## Richtung (Welt), in die sie flieht.
@export var flee_dir := Vector3.RIGHT
const JAR_HEIGHT := 0.85

var state := "hide"   # hide, rise, warn, strike, rest, flee, gone
var time := 0.0
var bites := 0        # für Tests
var _player: CharacterBody3D
var _target := Vector3.ZERO
var _ring: Node3D
var _raise := 0.0
var _strike := 0.0
var _mesh := ImmediateMesh.new()
var _body := MeshInstance3D.new()
var _head := Node3D.new()
var _tongue: MeshInstance3D
var _sound := AudioStreamPlayer3D.new()
var _yaw := 0.0
var _model: Node3D
var _skin: ShaderMaterial
var _phase := 0.0


func _ready() -> void:
	for group in ["sling_target", "kick_target", "spin_target"]:
		add_to_group(group)
	flee_dir = flee_dir.normalized()
	_body.mesh = _mesh
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.vertex_color_is_srgb = true
	skin.roughness = 0.45
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	_body.material_override = skin
	add_child(_body)
	add_child(_head)
	_build_head()
	_build_model()
	_sound.stream = HISS
	_sound.volume_db = -6.0
	_sound.pitch_scale = 1.5
	_sound.max_distance = 18.0
	add_child(_sound)
	if in_jar:
		_build_jar()
	_draw_body()
	_pose_model()


func can_be_hit() -> bool:
	return state in ["rise", "warn", "strike", "rest"] or (state == "hide" and not in_jar)


func can_be_kicked() -> bool:
	return can_be_hit()


func get_sling_point() -> Vector3:
	return _head.global_position


func get_sling_radius() -> float:
	return 0.8


func sling_hit() -> void:
	flee()


func kick_hit(_from: Vector3) -> void:
	flee()


func spin_hit(_from: Vector3) -> void:
	flee()


func flee() -> void:
	if state in ["flee", "gone"]:
		return
	_set_state("flee")
	_drop_ring()
	_sound.pitch_scale = 1.9
	_sound.play()


func _set_state(next: String) -> void:
	state = next
	time = 0.0


func _drop_ring() -> void:
	if is_instance_valid(_ring):
		_ring.queue_free()
	_ring = null


func _physics_process(delta: float) -> void:
	if state == "gone":
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
		if _player == null:
			return
	time += delta
	_phase += delta
	var to := _player.global_position - global_position
	var dist := Vector2(to.x, to.z).length()
	var near := dist < ALERT and absf(to.y) < 2.0
	match state:
		"hide":
			_raise = move_toward(_raise, 0.0, delta * 2.0)
			# Zwischenszenen und Dialoge: Spieler steht still, dann bleibt sie liegen.
			if near and _player.is_physics_processing():
				_set_state("rise")
				_sound.pitch_scale = 1.5
				_sound.play()
				GameState.unlock_note("snake")
		"rise":
			_raise = move_toward(_raise, 1.0, delta / RISE_TIME)
			_turn(to, delta)
			if time >= RISE_TIME:
				_begin_warn(to, dist)
		"warn":
			_turn(_target - global_position, delta)
			if is_instance_valid(_ring):
				_ring.grow(time / WARN_TIME)
			if time >= WARN_TIME:
				_set_state("strike")
		"strike":
			_strike = clampf(time / STRIKE_TIME, 0.0, 1.0)
			if time >= STRIKE_TIME:
				_bite()
				_drop_ring()
				_set_state("rest")
		"rest":
			_strike = move_toward(_strike, 0.0, delta * 3.0)
			_turn(to, delta)
			if time >= REST_TIME:
				if near:
					_begin_warn(to, dist)
				else:
					_set_state("hide")
		"flee":
			_raise = move_toward(_raise, 0.0, delta * 4.0)
			_strike = 0.0
			if time >= FLEE_TIME:
				_set_state("gone")
				_model.hide()
				_body.hide()
				_head.hide()
				return
	if dist < 30.0:
		_draw_body()
		_pose_model()


func _turn(to: Vector3, delta: float) -> void:
	_yaw = lerp_angle(_yaw, atan2(to.x, to.z), minf(1.0, delta * 7.0))


func _begin_warn(to: Vector3, dist: float) -> void:
	_set_state("warn")
	var flat := Vector3(to.x, 0, to.z)
	if dist > REACH:
		flat = flat.normalized() * REACH
	_target = global_position + flat + Vector3.UP * 0.05
	_drop_ring()
	_ring = WarnRing.make(RING)
	add_child(_ring)
	_ring.global_position = _target
	_sound.play()


func _bite() -> void:
	var flat := _player.global_position - _target
	if Vector2(flat.x, flat.z).length() > RING or absf(flat.y) > 1.0 or not _player.is_physics_processing():
		return
	if _player.is_dodging():
		return
	if GameState.try_block(_player, global_position):
		return
	bites += 1
	var away := _player.global_position - global_position
	away.y = 0.0
	_player.stagger(away.normalized() * 4.0, 0.35)
	GameState.hurt(_player, "Gebissen!")


# ---------- Körper ----------

## Punkt auf der Mittellinie (lokal), t = 0 Schwanz, 1 Kopf.
func _curve(t: float) -> Vector3:
	var base := JAR_HEIGHT * 0.35 if in_jar else 0.0
	var fwd := Vector3(sin(_yaw), 0, cos(_yaw))
	var side := Vector3(fwd.z, 0, -fwd.x)
	# Eingerollt: anderthalb Windungen, der Hals steigt aus der Mitte
	var a := t / 0.62 * TAU * 1.6
	var r := lerpf(0.4, 0.14, clampf(t / 0.62, 0, 1))
	if in_jar:
		r *= 0.5
	var coil := Vector3(cos(a) * r, base + 0.06 + 0.12 * t, sin(a) * r)
	if t > 0.62:
		var k := (t - 0.62) / 0.38
		var start := Vector3(cos(TAU * 1.6) * r, base + 0.13, sin(TAU * 1.6) * r)
		var top := base + lerpf(0.16, 0.82 if not in_jar else 1.05, _raise)
		var sway := side * sin(_phase * 2.6 + k * 2.0) * 0.07 * _raise
		var up := Vector3(0, top, 0) + fwd * (0.12 + 0.2 * _raise) + sway
		var bend := -fwd * 0.16 * sin(k * PI) * _raise
		coil = start.lerp(up, k) + bend
		if _strike > 0.0:
			var hit := to_local(_target) + Vector3.UP * 0.35
			coil = coil.lerp(start.lerp(hit, k), _strike)
	if state == "flee":
		# Schlängelt davon: Der Körper folgt dem Kopf auf einer Wellenlinie
		var s := time * 3.4 - (1.0 - t) * 1.9
		var cross := Vector3(flee_dir.z, 0, -flee_dir.x)
		var run := flee_dir * s + cross * sin(s * 5.0) * 0.16 + Vector3.UP * 0.06
		coil = coil.lerp(run, clampf(time * 3.0, 0.0, 1.0))
	return coil


func _draw_body() -> void:
	var sunk := in_jar and _raise < 0.02 and state != "flee"
	_body.visible = not sunk
	_head.visible = not sunk
	if sunk:
		return
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	var points: Array[Vector3] = []
	for i in RINGS + 1:
		points.append(_curve(float(i) / RINGS))
	for i in RINGS + 1:
		var t := float(i) / RINGS
		var dir := (points[mini(i + 1, RINGS)] - points[maxi(i - 1, 0)]).normalized()
		var side := dir.cross(Vector3.UP)
		side = side.normalized() if side.length() > 0.05 else Vector3.RIGHT
		var up := side.cross(dir).normalized()
		var radius := 0.062 * smoothstep(0.0, 0.35, t) * lerpf(1.0, 0.72, smoothstep(0.7, 1.0, t)) + 0.006
		var ring: Array[Vector3] = []
		for j in SIDES:
			var a := TAU * j / SIDES
			ring.append(side * cos(a) * radius + up * sin(a) * radius * 0.85)
		rings.append(ring)
	for i in RINGS:
		for j in SIDES:
			var n := (j + 1) % SIDES
			for v: Array in [[i, j], [i + 1, j], [i, n], [i, n], [i + 1, j], [i + 1, n]]:
				var offset: Vector3 = rings[v[0]][v[1]]
				_mesh.surface_set_normal(offset.normalized())
				_mesh.surface_set_color(_skin_color(v[0], v[1]))
				_mesh.surface_add_vertex(points[v[0]] + offset)
	_mesh.surface_end()
	_head.position = points[RINGS]
	var look := points[RINGS] - points[RINGS - 2]
	if state != "flee":
		look = look.normalized() * 0.35 + Vector3(sin(_yaw), -0.1, cos(_yaw))
	if look.length() > 0.01 and absf(look.normalized().y) < 0.99:
		_head.basis = Basis.looking_at(look, Vector3.UP, true)
	_tongue.visible = fmod(_phase, 0.9) < 0.22


func _skin_color(ring: int, side: int) -> Color:
	if side in [5, 6, 7]:
		return Color(0.72, 0.76, 0.5)    # Bauch
	var band := ring % 4
	if band == 0 or (band == 1 and side == 2):
		return Color(0.16, 0.13, 0.09)    # dunkle Rauten auf dem Rücken, wie das Modell
	return Color(0.42, 0.47, 0.25)


## Liegend und beim Angriff zeigt sie das Meshy-Modell, der Schlauch dient nur der Flucht.
func _build_model() -> void:
	_model = MODEL.instantiate() as Node3D
	_skin = ShaderMaterial.new()
	_skin.shader = SKIN
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		var from := mesh.mesh.surface_get_material(0) as BaseMaterial3D
		_skin.set_shader_parameter("albedo_tex", from.albedo_texture)
		_skin.set_shader_parameter("normal_tex", from.normal_texture)
		_skin.set_shader_parameter("orm_tex", from.roughness_texture)
		mesh.material_override = _skin
		mesh.extra_cull_margin = 3.0
	_skin.set_shader_parameter("only_neck", in_jar)
	_model.scale = Vector3.ONE * MODEL_SCALE
	add_child(_model)


func _pose_model() -> void:
	var fleeing := state in ["flee", "gone"]
	_model.visible = not fleeing and not (in_jar and _raise < 0.02)
	_body.visible = _body.visible and fleeing
	_head.visible = _head.visible and fleeing
	if not _model.visible:
		return
	_model.rotation.y = _yaw
	if in_jar:
		# Nur Hals und Kopf, mittig aus der Öffnung
		_model.position = _model.basis * Vector3(-0.03, 0, -0.1) + Vector3.UP * lerpf(0.0, 0.52, _raise)
	_skin.set_shader_parameter("raise", 1.0 if in_jar else _raise)
	_skin.set_shader_parameter("sway", sin(_phase * 2.6) * 0.05 * _raise)
	var bite := Vector3.ZERO
	if _strike > 0.0:
		var head := Vector3(sin(_yaw) * 0.25, 0.75 + _model.position.y, cos(_yaw) * 0.25)
		bite = _model.basis.inverse() * ((to_local(_target) + Vector3.UP * 0.35 - head) * _strike)
	_skin.set_shader_parameter("strike", bite)


func _build_head() -> void:
	_ball(Vector3(0, 0.01, 0.05), Vector3(0.085, 0.055, 0.12), Color(0.24, 0.3, 0.1))
	_ball(Vector3(0, -0.015, 0.06), Vector3(0.07, 0.035, 0.105), Color(0.7, 0.64, 0.4))
	for side in [-1, 1]:
		var eye := _ball(Vector3(side * 0.062, 0.035, 0.085), Vector3.ONE * 0.017, Color(1.0, 0.72, 0.1))
		(eye.material_override as StandardMaterial3D).emission_enabled = true
		(eye.material_override as StandardMaterial3D).emission = Color(0.8, 0.45, 0.05)
	_tongue = _ball(Vector3(0, -0.01, 0.2), Vector3(0.008, 0.004, 0.06), Color(0.75, 0.05, 0.08))


func _ball(pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 14
	mesh.rings = 8
	node.mesh = mesh
	node.scale = size
	node.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.4
	node.material_override = mat
	_head.add_child(node)
	return node


## Tonkrug als Drehkörper, offen, mit dunklem Band.
func _build_jar() -> void:
	var profile := [Vector2(0.18, 0), Vector2(0.3, 0.12), Vector2(0.36, 0.36), Vector2(0.31, 0.58),
		Vector2(0.2, 0.72), Vector2(0.21, 0.79), Vector2(0.26, JAR_HEIGHT), Vector2(0.22, JAR_HEIGHT - 0.01),
		Vector2(0.17, 0.74), Vector2(0.26, 0.55), Vector2(0.28, 0.3), Vector2(0.0, 0.24)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := 20
	for i in profile.size() - 1:
		for j in around:
			var a0 := TAU * j / around
			var a1 := TAU * (j + 1) / around
			var p: Array[Vector3] = []
			for v: Array in [[profile[i], a0], [profile[i], a1], [profile[i + 1], a0], [profile[i + 1], a1]]:
				p.append(Vector3(v[0].x * cos(v[1]), v[0].y, v[0].x * sin(v[1])))
			st.set_color(Color(0.24, 0.12, 0.07) if i in [2, 5] else Color(0.58, 0.31, 0.17))
			for k in [0, 1, 2, 1, 3, 2]:
				st.add_vertex(p[k])
	st.generate_normals()
	var jar := MeshInstance3D.new()
	jar.mesh = st.commit()
	var clay := StandardMaterial3D.new()
	clay.vertex_color_use_as_albedo = true
	clay.vertex_color_is_srgb = true
	clay.roughness = 0.9
	clay.cull_mode = BaseMaterial3D.CULL_DISABLED
	jar.material_override = clay
	add_child(jar)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var tube := CylinderShape3D.new()
	tube.radius = 0.36
	tube.height = JAR_HEIGHT
	shape.shape = tube
	shape.position.y = JAR_HEIGHT / 2
	body.add_child(shape)
	add_child(body)
