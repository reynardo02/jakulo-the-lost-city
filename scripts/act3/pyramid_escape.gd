extends "res://scripts/act3/city_part.gd"
## Level 9, Teil 3: die Flucht. Hinter dem Altar führt ein alter Gang 100 m weit nach oben ins
## Freie. Hinter Leo rückt eine Front nach: Staub und Geröll, beim Schatzjäger das Eis, das alles
## erstarren lässt. Unterwegs: Treppen, deren Stufen nach dem Betreten wegbrechen, Spalten,
## Steinschlag, stürzende Säulen (Rolle) und eine Wand für den Supersprung.
##
## Gelaufen wird nach -z. LEVELS beschreibt den Weg als Punkte (z, y); dazwischen ist es eben
## oder eine Treppe.

const Hall := preload("res://scripts/act3/guardian_hall.gd")
const WarnRing := preload("res://scripts/act3/warn_ring.gd")
const HISS := preload("res://assets/music/sounds/steam_hiss.wav")

const HALF := 3.2                   ## halbe Breite des Gangs
const HIGH := 6.4
const WAY := [[-80.0, -18.0], [-88.0, -18.0], [-106.0, -10.0], [-128.0, -10.0], [-128.0, -6.6], [-152.0, -6.6], [-174.0, 3.4], [-186.0, 3.4]]
const GAPS := [Vector2(-111.5, -114.3), Vector2(-119.5, -122.5)]
const LEDGE_Z := -128.0
const MID := Vector3(0, -6.6, -131.0)
const GOAL_Z := -184.0
const ROCKS := [-96.0, -107.0, -134.5, -158.0, -164.0, -170.0]   ## z, an denen ein Brocken fällt
const FALLERS := [-138.0, -143.5, -148.0]                                 ## z der stürzenden Säulen
const START_Z := -40.0
const CRUMBLE := 1.1                 ## s, so lange hält eine Stufe nach dem Betreten

signal reached

var running := false
var frozen := false                 ## Schatzjäger: Eis statt Geröll
var front_z := START_Z
var caught := 0
var _slabs: Array[Dictionary] = []
var _rocks_done := {}
var _columns: Array[Dictionary] = []
var _front := Node3D.new()
var _ice: Array[Dictionary] = []
var _delay := 0.0
var _ice_mat: ShaderMaterial
var _rumble := 0.0
var _hint := false
var _done := false


static func height(z: float) -> float:
	for i in WAY.size() - 1:
		var a: Array = WAY[i]
		var b: Array = WAY[i + 1]
		if a[0] == b[0]:
			continue
		if z <= a[0] and z >= b[0]:
			return lerpf(a[1], b[1], (z - a[0]) / (b[0] - a[0]))
	return WAY[0][1] if z > -80.0 else WAY[-1][1]


func build() -> void:
	for i in WAY.size() - 1:
		var a: Array = WAY[i]
		var b: Array = WAY[i + 1]
		if a[0] == b[0]:
			_block(Vector3(-HALF, a[1] - 1.0, a[0] - 1.2), Vector3(HALF, b[1], a[0]), _rock_mat)
		elif a[1] == b[1]:
			_flat(a[0], b[0], a[1])
		else:
			_crumbling_stairs(a[0], b[0], a[1], b[1])
	_build_shell()
	_build_columns()
	_build_exit()
	_build_front()
	for z in [-84.0, -109.0, -130.5, -150.5, -177.0]:
		for side in [-1, 1]:
			_brazier(Vector3(side * 2.6, height(z), z))


## Ebener Boden mit den Spalten aus GAPS.
func _flat(z0: float, z1: float, y: float) -> void:
	var from := z0
	for gap: Vector2 in GAPS:
		if gap.x < z0 and gap.y > z1:
			_slab(-HALF, HALF, from, gap.x, y, 1.4)
			from = gap.y
	_slab(-HALF, HALF, from, z1, y, 1.4)


## Treppe aus einzelnen Platten. Wer drübergelaufen ist, dem brechen sie hinter den Füßen weg.
func _crumbling_stairs(z0: float, z1: float, y0: float, y1: float) -> void:
	var count := roundi(absf(z1 - z0) / 2.0)
	for i in count:
		var a := Vector2(lerpf(z0, z1, float(i) / count), lerpf(y0, y1, float(i) / count))
		var b := Vector2(lerpf(z0, z1, float(i + 1) / count), lerpf(y0, y1, float(i + 1) / count))
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		body.position = Vector3(0, (a.y + b.y) / 2, (a.x + b.x) / 2)
		add_child(body)
		var way := a.distance_to(b)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(HALF * 2, 0.5, way + 0.06)
		shape.shape = box
		shape.rotation.x = atan2(b.y - a.y, a.x - b.x)
		shape.position.y = -0.25
		body.add_child(shape)
		var steps := 4
		for k in steps:
			var z := (a.x - b.x) * (0.5 - (k + 0.5) / steps)
			var y := (b.y - a.y) * ((k + 0.5) / steps - 0.5) + 0.03
			_block(Vector3(-HALF, y - 0.7, z - 0.26), Vector3(HALF, y, z + 0.26), _step_mat(), false, body)
		_slabs.append({"body": body, "home": body.position, "time": -1.0, "gone": false, "from": a.x, "to": b.x, "tween": null})


var _steps_mat: ShaderMaterial


func _step_mat() -> ShaderMaterial:
	if _steps_mat == null:
		_steps_mat = _stone("floor", 6.0, Vector3(0.86, 0.66, 0.52), 0.0, true)
	return _steps_mat


## Wände, Decke und Pfeiler folgen dem Weg in Stücken von 4 m.
func _build_shell() -> void:
	_ice_mat = ShaderMaterial.new()
	_ice_mat.shader = ICE_SHADER
	var z := -80.4
	while z > GOAL_Z - 2.0:
		var next := z - 4.0
		var low := minf(height(z), height(next)) - 3.0
		var top := maxf(height(z), height(next)) + HIGH
		if z > LEDGE_Z and next <= LEDGE_Z:
			low = -13.0
			top = -6.6 + HIGH
		for side in [-1, 1]:
			_block(Vector3(side * HALF, low, next), Vector3(side * (HALF + 1.2), top + 0.6, z), _wall_mat)
			_block(Vector3(side * (HALF - 0.35), low + 1.0, next + 0.1), Vector3(side * HALF, top, next + 0.9), _wall_mat, false)
		_block(Vector3(-HALF - 1.2, top, next), Vector3(HALF + 1.2, top + 1.0, z), _rock_mat)
		_add_ice(z, next, low, top)
		z = next
	# Unter Spalten und Treppen ist es schwarz und tief
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.02, 0.015, 0.01)
	_block(Vector3(-HALF - 1.0, -29.0, GOAL_Z - 4.0), Vector3(HALF + 1.0, -28.0, -80.0), dark, false)


## Eiskruste je Wandstück, erst sichtbar, wenn die Front darüber hinweg ist.
func _add_ice(z: float, next: float, low: float, top: float) -> void:
	var holder := Node3D.new()
	add_child(holder)
	for side in [-1, 1]:
		_block(Vector3(side * (HALF - 0.5), low, next), Vector3(side * (HALF + 0.05), top, z), _ice_mat, false, holder)
	for i in 5:
		var spike := CylinderMesh.new()
		spike.top_radius = 0.22
		spike.bottom_radius = 0.0
		spike.height = rng.randf_range(0.8, 2.2)
		spike.radial_segments = 6
		_mesh_part(holder, spike, Vector3(rng.randf_range(-HALF, HALF), top - spike.height / 2, rng.randf_range(next, z)), _ice_mat)
	holder.hide()
	_ice.append({"node": holder, "z": next})


## Säulen an der Wand, die quer in den Gang stürzen, sobald Leo kommt.
func _build_columns() -> void:
	for i in FALLERS.size():
		var side := 1.0 if i % 2 else -1.0
		var holder := Node3D.new()
		holder.position = Vector3(side * 2.7, height(FALLERS[i]), FALLERS[i])
		add_child(holder)
		var model := Node3D.new()
		holder.add_child(model)
		var shaft := CylinderMesh.new()
		shaft.top_radius = 0.42
		shaft.bottom_radius = 0.5
		shaft.height = 5.2
		_mesh_part(model, shaft, Vector3.UP * 2.6, _step_mat())
		for y in [0.2, 5.0]:
			_block(Vector3(-0.6, y - 0.2, -0.6), Vector3(0.6, y + 0.2, 0.6), _step_mat(), false, model)
		_columns.append({"node": model, "side": side, "z": FALLERS[i], "time": -1.0, "hit": false, "rings": []})


## Oben: der alte Ausgang auf halber Höhe der Pyramide, dahinter der Morgen.
func _build_exit() -> void:
	var y: float = WAY[-1][1]
	_slab(-HALF, HALF, GOAL_Z - 2.0, GOAL_Z - 9.0, y, 1.4)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.86, 0.62)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.78, 0.48)
	glow.emission_energy_multiplier = 1.6
	_block(Vector3(-HALF, y - 1.0, GOAL_Z - 5.0), Vector3(HALF, y + HIGH, GOAL_Z - 4.7), glow, false)
	for side in [-1, 1]:
		_block(Vector3(side * 2.2, y, GOAL_Z - 0.6), Vector3(side * HALF, y + HIGH, GOAL_Z + 0.4), _wall_mat)
	_block(Vector3(-HALF, y + 4.6, GOAL_Z - 0.6), Vector3(HALF, y + HIGH, GOAL_Z + 0.4), _wall_mat)
	_symbol("sonne", self, Vector3(0, y + 5.4, GOAL_Z + 0.45), 1.5, _gold_mat)
	light(Vector3(0, y + 2.6, GOAL_Z - 2.0), Color(1.0, 0.82, 0.58), 16.0, 4.0)


func _build_front() -> void:
	add_child(_front)
	_front.hide()
	var cloud := CPUParticles3D.new()
	cloud.name = "Wolke"
	cloud.amount = 90
	cloud.lifetime = 1.5
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cloud.emission_box_extents = Vector3(HALF, 2.6, 1.2)
	cloud.direction = Vector3(0, 0.3, -1)
	cloud.spread = 35.0
	cloud.initial_velocity_min = 1.5
	cloud.initial_velocity_max = 4.5
	cloud.gravity = Vector3(0, -0.6, 0)
	cloud.scale_amount_min = 0.7
	cloud.scale_amount_max = 1.7
	var puff := QuadMesh.new()
	puff.size = Vector2(2.2, 2.2)
	cloud.mesh = puff
	cloud.position.y = 2.6
	_front.add_child(cloud)
	var lamp := OmniLight3D.new()
	lamp.name = "Licht"
	lamp.omni_range = 9.0
	lamp.position = Vector3(0, 2.5, -1.0)
	_front.add_child(lamp)


func _dress_front() -> void:
	var tint := Color(0.75, 0.9, 1.0, 0.4) if frozen else Color(0.34, 0.26, 0.2, 0.5)
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	ramp.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	var spot := GradientTexture2D.new()
	spot.gradient = Gradient.new()
	spot.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(0.5, 0.0)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if frozen else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = tint
	mat.albedo_texture = spot
	var cloud := _front.get_node("Wolke") as CPUParticles3D
	(cloud.mesh as QuadMesh).material = mat
	cloud.color_ramp = ramp
	var lamp := _front.get_node("Licht") as OmniLight3D
	lamp.light_color = Color(0.6, 0.85, 1.0) if frozen else Color(1.0, 0.55, 0.3)
	lamp.light_energy = 3.0 if frozen else 0.8


# ---------- Ablauf ----------

## Los geht es, sobald Leo sich entschieden hat (oder nach dem Laden am Checkpoint).
func start(with_ice: bool, from_z := START_Z) -> void:
	frozen = with_ice
	running = true
	_dress_front()
	front_z = from_z
	_delay = 3.0
	_front.show()
	reset_slabs()


func speed() -> float:
	return 4.3 if frozen else 3.7


func tick(delta: float) -> void:
	if not running or not level.scene_free():
		return
	var p := player.global_position
	_move_front(p, delta)
	_crumble(p, delta)
	_rocks(p)
	_fall_columns(p, delta)
	_rumble -= delta
	if _rumble <= 0.0:
		_rumble = rng.randf_range(2.5, 4.5)
		level._shake(0.5)
		sound(p + Vector3(0, 4, 5), RUMBLE, -4.0)
	if not _hint and p.z < -122.8 and p.y < -8.0:
		_hint = true
		GameState.flash_event("Zu hoch! Ducken (%s) und springen: Supersprung!" % GameState.action_label("crouch"), 3.0)
	if p.z < GOAL_Z + 1.0 and p.y > 2.0 and not _done:
		_done = true
		running = false
		reached.emit()


func _move_front(p: Vector3, delta: float) -> void:
	if _delay > 0.0:
		_delay -= delta
	else:
		# An der Wand für den Supersprung wartet die Front ein Stück vor Leo
		var hold: bool = p.y < -8.0 and p.z < -122.0 and front_z < p.z + 7.0
		if not hold:
			front_z -= speed() * delta
	front_z = minf(front_z, p.z + 19.0)
	_front.position = Vector3(0, height(front_z), front_z)
	if frozen:
		for part in _ice:
			if part.z > front_z + 0.5 and not part.node.visible:
				part.node.show()
				if part.z < p.z + 14.0:
					sound(Vector3(0, height(part.z) + 2, part.z), HISS, -6.0)
	if p.z > front_z - 0.4:
		caught += 1
		front_z = p.z + 9.0
		_delay = 1.2
		GameState.hurt(player, "Das Eis greift nach dir!" if frozen else "Das Geröll holt dich ein!")
		player.velocity.z = -6.0


func _crumble(p: Vector3, delta: float) -> void:
	for slab in _slabs:
		if slab.gone:
			continue
		var body := slab.body as Node3D
		if slab.time < 0.0:
			if p.z < slab.from and p.z >= slab.to and absf(p.y - height(p.z)) < 0.7:
				slab.time = 0.0
			elif front_z < slab.to:
				slab.time = 0.5
			continue
		slab.time += delta
		body.position = slab.home + Vector3(rng.randf_range(-0.03, 0.03), 0, rng.randf_range(-0.03, 0.03))
		if slab.time > CRUMBLE:
			slab.gone = true
			for shape: CollisionShape3D in body.find_children("*", "CollisionShape3D", true, false):
				shape.set_deferred("disabled", true)
			sound(slab.home, STONE, -6.0)
			Hall.burst(self, slab.home, 8, 2.0, Color(0.5, 0.4, 0.3))
			var tween := body.create_tween()
			tween.tween_property(body, "position:y", slab.home.y - 16.0, 1.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			tween.tween_callback(body.hide)
			slab.tween = tween


## Nach einem Sturz stehen alle Stufen wieder.
func reset_slabs() -> void:
	for slab in _slabs:
		slab.time = -1.0
		slab.gone = false
		var body := slab.body as Node3D
		if slab.tween and slab.tween.is_valid():
			slab.tween.kill()
		body.position = slab.home
		body.show()
		for shape: CollisionShape3D in body.find_children("*", "CollisionShape3D", true, false):
			shape.set_deferred("disabled", false)


func _rocks(p: Vector3) -> void:
	for z: float in ROCKS:
		if _rocks_done.has(z) or p.z > z + 5.5 or p.z < z - 1.0:
			continue
		_rocks_done[z] = true
		_drop_rock(Vector3(clampf(p.x, -1.8, 1.8), height(z), z))


func _drop_rock(target: Vector3) -> void:
	var ring := WarnRing.make(1.4)
	add_child(ring)
	ring.global_position = target + Vector3.UP * 0.12
	var rock := Node3D.new()
	add_child(rock)
	rock.global_position = target + Vector3.UP * (HIGH + 1.0)
	var cube := BoxMesh.new()
	for i in 4:
		_mesh_part(rock, cube, Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.2, 0.7), rng.randf_range(-0.5, 0.5)), _rock_mat,
			Vector3(rng.randf(), rng.randf() * TAU, rng.randf()), Vector3.ONE * rng.randf_range(0.6, 1.0))
	var tween := rock.create_tween().set_parallel()
	tween.tween_method(ring.grow, 0.0, 1.0, 0.95)
	tween.tween_property(rock, "global_position:y", target.y, 0.45).set_delay(0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.chain().tween_callback(func() -> void:
		ring.queue_free()
		sound(target, STONE, 2.0)
		Hall.burst(self, target, 14, 3.0, Color(0.5, 0.4, 0.3))
		_hit(target, 1.5, "Ein Felsbrocken!")
		rock.queue_free())


func _hit(at: Vector3, radius: float, text: String) -> void:
	var away := (player.global_position - at) * Vector3(1, 0, 1)
	if away.length() > radius or absf(player.global_position.y - at.y) > 1.5 or player.is_dodging() or not level.scene_free():
		return
	GameState.hurt(player, text)
	player.knockback(Vector3(0, 0, 2.0))


func _fall_columns(p: Vector3, delta: float) -> void:
	for column in _columns:
		var model := column.node as Node3D
		if column.time < 0.0:
			if p.z < column.z + 6.0 and p.y > -8.0:
				column.time = 0.0
				sound(Vector3(0, p.y + 2.0, column.z), RUMBLE, 0.0)
				if GameState.first_hint("l9_roll"):
					GameState.flash_event("Die Säule stürzt! Rolle darunter durch (%s)." % GameState.action_label("dodge"), 2.0)
			continue
		if column.time > 2.0:
			continue
		column.time += delta
		# 0,9 s Kippen, dann liegt sie quer. Wer dann darunter steht und nicht rollt, wird getroffen.
		var k := clampf(column.time / 1.0, 0.0, 1.0)
		model.rotation.z = column.side * PI / 2 * k * k * 0.93
		if k >= 1.0 and not column.hit:
			column.hit = true
			sound(Vector3(0, p.y, column.z), STONE, 4.0)
			level._shake(0.3)
			Hall.burst(self, Vector3(0, height(column.z) + 0.4, column.z), 20, 3.0, Color(0.5, 0.4, 0.3))
			if absf(p.z - column.z) < 0.95 and not player.is_dodging() and p.y < height(column.z) + 1.2:
				GameState.hurt(player, "Die Säule erwischt dich!")
				player.knockback(Vector3(0, 0, -2.5))
			# Zerbricht beim Aufprall, der Weg bleibt frei
			model.create_tween().tween_property(model, "position:y", -1.6, 0.5).set_delay(0.25)


func checkpoints() -> Array:
	return [["l9_flucht2", MID, 2.6, MID + Vector3.UP * 0.15]] if running else []


func safe_points() -> Array[Vector3]:
	return [Vector3(0, -18, -84), Vector3(0, -10, -109), Vector3(0, -10, -117), Vector3(0, -10, -125), MID, Vector3(0, -6.6, -150), Vector3(0, 3.4, -177)]


func fallen(p: Vector3) -> String:
	if p.z > -80.0 or p.y > height(p.z) - 4.0:
		return ""
	# Die Stufen stehen wieder, und die Front lässt Leo Luft
	reset_slabs()
	front_z = maxf(front_z, p.z + 14.0)
	_delay = 1.5
	return "In die Spalte gestürzt!"
