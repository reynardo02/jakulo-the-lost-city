extends "res://scripts/act3/city_part.gd"
## Hohe Terrassen von Jakulo (Level 8), im Osten und oben. Garten mit Jaguar, Supersprung auf die
## zweite Terrasse, schlafende Affen und ein Steinwächter, dann mit den Eispickeln auf den
## vereisten Aquädukt: zwei Eiswichte, zwei Lücken, eine letzte Eiswand zum Turm mit dem Siegel.
## Ein Steinaufzug bringt Leo zurück auf den Platz.

const Lift := preload("res://scripts/act3/stone_lift.gd")
const Wraith := preload("res://scripts/ice_wraith.gd")
const SleepingMonkey := preload("res://scripts/sleeping_monkey.gd")
const MonkeyAnimator := preload("res://scripts/monkey_animator.gd")
const MONKEY := preload("res://assets/level3/monkey/monkey_rigged.glb")
const JAGUAR := preload("res://scenes/animals/jaguar.tscn")

const LOW := 5.0
const HIGH := 8.7               ## 3,7 m höher: nur mit Supersprung
const TOP := 15.0               ## Rinne des Aquädukts
const TOWER := 20.0
const SEAL := Vector3(33.4, TOWER, -27.5)
const LIFT := Vector3(28.0, TOWER, -28.0)
const AXIS := -28.0             ## Mitte des Aquädukts

var hedge: Node3D
var jaguar: CharacterBody3D
var guard: CharacterBody3D
var wraiths: Array[Node3D] = []
var walls: Array[Node3D] = []
var lift: AnimatableBody3D
var seal: Node3D
var _ice: ShaderMaterial


func build() -> void:
	snow_color = Color(0.5, 0.56, 0.66)
	_ice = ShaderMaterial.new()
	_ice.shader = ICE_SHADER
	# In der Mittagssonne strahlte das Eis sonst reinweiß
	_ice.set_shader_parameter("deep_color", Color(0.1, 0.34, 0.5))
	_ice.set_shader_parameter("surface_color", Color(0.42, 0.62, 0.74))
	_ice.set_shader_parameter("glow", 0.05)
	_ice.set_shader_parameter("snow_color", Vector3(0.36, 0.42, 0.5))
	_garden()
	_upper()
	_aqueduct()
	_tower()
	for wall in walls:
		for mesh: MeshInstance3D in wall.find_children("*", "MeshInstance3D", true, false):
			if mesh.material_override is ShaderMaterial:
				mesh.material_override.set_shader_parameter("snow_color", _ice.get_shader_parameter("snow_color"))
	_jaguar()


# ---------- Garten ----------

func _garden() -> void:
	_steps(Vector3(24.6, 0, -8.5), Vector3(34.0, LOW, -8.5), 5.0, 4.0)
	for z in [-11.6, -5.4]:
		_block(Vector3(24.6, -1, z - 0.5), Vector3(34.0, 5.0, z + 0.5), _wall_mat)
		_solid(Vector3(29.4, 7.0, z), Vector3(9.6, 5, 1.0))
	_block(Vector3(34, -0.5, -37), Vector3(60, LOW, 10), _wall_mat)
	var paths: Array[Rect2] = [Rect2(34, -10.6, 14, 4.2), Rect2(44, -22, 4, 28), Rect2(46, 1.5, 14, 4)]
	var lawn := Rect2(34.1, -36.9, 25.8, 46.8)
	_lawn(lawn, LOW + 0.03, paths)
	_grass(Rect2(34.6, -23.4, 24.8, 32.8), LOW, 6500, paths)
	# Rand: Brüstung nach Westen und Süden, hohe Mauer nach Osten zur zweiten Terrasse
	_parapet(Vector2(34.3, -36.5), Vector2(34.3, -31.4), LOW, 9.0)
	_parapet(Vector2(34.3, -23.6), Vector2(34.3, -11.2), LOW, 9.0)
	_parapet(Vector2(34.3, -5.8), Vector2(34.3, 9.6), LOW, 9.0)
	_parapet(Vector2(34.3, 9.6), Vector2(60, 9.6), LOW, 9.0)
	_parapet(Vector2(34.3, -36.6), Vector2(60, -36.6), LOW, 6.0)
	for z in [-34.0, -30.0]:
		_block(Vector3(34, LOW, z), Vector3(34.6, LOW + 1.0, z + 2.0), _wall_mat, false)
	# Beete, Bäume, ein Becken
	for p: Array in [[Rect2(37, -20.5, 5.5, 3.2), 6], [Rect2(50.5, -20.0, 5.5, 3.2), 6], [Rect2(37, 5.0, 5.0, 3.0), 5], [Rect2(36.4, -3.6, 3.2, 5.0), 5]]:
		_planter(p[0], LOW, p[1])
	_tree("nature/tree_medium", Vector3(39.5, LOW + 0.4, -18.9), 8.0)
	_tree("nature/tree_medium", Vector3(57.0, LOW, -8.0), 7.5)
	_tree("nature/palm", Vector3(38.2, LOW, 6.4), 7.0, 0.35)
	for p: Vector3 in [Vector3(51.5, LOW, -12.0), Vector3(41.0, LOW, -14.4), Vector3(53.8, LOW, 7.4)]:
		_pillar_stump(p)
	_paper(Vector3(42.2, LOW + 0.06, 1.8), 0.9)
	_note_area(Vector3(42.2, LOW, 1.8), "jakulo_gardens")
	_coin(Vector3(36.0, LOW, 8.0))
	_feather(Vector3(47.0, LOW + 0.06, 0.6), 0.4)
	# Hecke vor dem Aufgang: weicht erst, wenn der Jaguar aufgibt
	hedge = Node3D.new()
	hedge.name = "Hecke"
	add_child(hedge)
	if GameState.has_flag("l8_jaguar"):
		return
	_block(Vector3(53.4, LOW, -0.8), Vector3(54.4, LOW + 6.0, 9.6), null, true, hedge)
	for i in 10:
		var asset: String = ["nature/jungle/jungle_bush_dense", "nature/jungle/monstera", "nature/fern_large"][i % 3]
		prop(asset, Vector3(53.9 + rng.randf_range(-0.3, 0.3), LOW, -0.4 + i * 1.05), rng.randf_range(2.0, 2.7), rng.randf() * TAU, hedge)
	_block(Vector3(53.4, LOW, -1.6), Vector3(60, LOW + 2.4, -0.8), _wall_mat, false, hedge)
	_block(Vector3(53.4, LOW, -1.6), Vector3(60, LOW + 6.0, -0.8), null, true, hedge)


func _pillar_stump(pos: Vector3) -> void:
	prop("ruins/ruin_pillar_broken", pos, 2.2, rng.randf() * TAU)
	_solid(pos + Vector3.UP * 1.1, Vector3(1.1, 2.2, 1.1))


func _jaguar() -> void:
	if GameState.has_flag("l8_jaguar"):
		return
	jaguar = JAGUAR.instantiate()
	jaguar.name = "Jaguar"
	jaguar.notice_radius = 12.0
	jaguar.territory_center = Vector3(46, LOW, -6)
	jaguar.territory_radius = 10.5
	jaguar.stalk_speed = 8.0
	jaguar.max_height_diff = 2.4
	jaguar.leave_point = Vector3(57.0, LOW, -20.0)
	jaguar.cleared_flag = "l8_jaguar"
	jaguar.flee_message = "Der Jaguar gibt auf. Der Aufgang zur oberen Terrasse ist frei!"
	jaguar.position = Vector3(50, LOW + 0.2, -8)
	add_child(jaguar)
	jaguar.gave_up.connect(func() -> void:
		for body: StaticBody3D in hedge.find_children("*", "StaticBody3D", true, false):
			body.collision_layer = 0
		var fall := create_tween()
		fall.tween_property(hedge, "position:y", -4.5, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fall.tween_callback(hedge.hide))


# ---------- Zweite Terrasse ----------

func _upper() -> void:
	_block(Vector3(60, -0.5, -37), Vector3(84, HIGH, 10), _wall_mat)
	var paths: Array[Rect2] = [Rect2(60, 0, 8, 5), Rect2(65, -23, 4, 27)]
	_lawn(Rect2(60.1, -36.9, 23.8, 46.8), HIGH + 0.03, paths)
	_grass(Rect2(60.6, -23.0, 22.8, 32.4), HIGH, 5500, paths)
	# Brüstung zum Garten, offen nur über dem Aufgang
	_parapet(Vector2(60.3, -36.5), Vector2(60.3, -0.6), HIGH, 5.0)
	_parapet(Vector2(60.3, 6.4), Vector2(60.3, 9.6), HIGH, 5.0)
	_parapet(Vector2(60.3, 9.6), Vector2(83.6, 9.6), HIGH, 9.0)
	_parapet(Vector2(83.6, 9.6), Vector2(83.6, -36.6), HIGH, 9.0)
	_parapet(Vector2(60.3, -36.6), Vector2(83.6, -36.6), HIGH, 5.0)
	_block(Vector3(58.8, LOW, -0.6), Vector3(60.05, LOW + 0.35, 6.4), _floor_mat)
	_symbol("sonne", self, Vector3(59.93, LOW + 2.0, 3.0), 1.4, _gold_mat, Vector3(0, -PI / 2, 0))
	for p: Array in [[Rect2(73.5, 3.0, 6, 3.2), 6], [Rect2(74, -14.0, 4, 6), 7], [Rect2(61.6, -14, 2.4, 5), 5]]:
		_planter(p[0], HIGH, p[1])
	_tree("nature/tree_medium", Vector3(76, HIGH + 0.4, -11), 8.5)
	_tree("nature/palm", Vector3(80.5, HIGH, 7.0), 7.0, 0.35)
	for p: Array in [[Vector3(70.6, HIGH, -3.4), -PI / 2], [Vector3(63.0, HIGH, -7.0), PI / 2]]:
		_monkey(p[0], p[1])
	# Zerbrochener Pfeiler mit dem Juwel obenauf: noch ein Supersprung
	_block(Vector3(79.4, HIGH, -4.4), Vector3(82.4, HIGH + 3.6, -1.4), _wall_mat)
	_block(Vector3(79.2, HIGH + 3.35, -4.6), Vector3(82.6, HIGH + 3.62, -1.2), _floor_mat, false)
	_jewel(Vector3(80.9, HIGH + 3.65, -2.9), "jewel_l8_3")
	_coin(Vector3(81.6, HIGH, -23.2))
	guard = StoneGuard.new()
	guard.name = "WaechterTerrasse"
	guard.flag_name = "l8_guard_terrace"
	guard.leash = 13.0
	guard.position = Vector3(70.5, HIGH + 0.05, -17.6)
	guard.rotation.y = -0.5
	add_child(guard)
	if _has_model("city_house"):
		_house(Vector3(80.9, HIGH, -18.6), -PI / 2, 5.4)


func _monkey(pos: Vector3, yaw: float) -> void:
	var monkey := Node3D.new()
	monkey.set_script(SleepingMonkey)
	monkey.position = pos
	monkey.rotation.y = yaw
	monkey.hear_radius = 5.5
	monkey.throw_range = 13.0
	monkey.tempo = 1.8
	monkey.lead = 0.8
	monkey.threat_speed = 1.7
	var holder := Node3D.new()
	holder.name = "Model"
	holder.set_script(MonkeyAnimator)
	holder.start_animation = &"sleep"
	var model := MONKEY.instantiate() as Node3D
	model.scale = Vector3.ONE * 0.9
	model.rotation.y = PI
	holder.add_child(model)
	monkey.add_child(holder)
	add_child(monkey)


# ---------- Aquädukt ----------

func _aqueduct() -> void:
	# Rinne: Steinboden, Eis darin, niedrige Ränder. Lücken zum Springen.
	for part: Array in [[62.6, 84.0], [48.6, 59.2], [37.0, 45.2]]:
		_channel(part[0], part[1])
	# Meshy-Bögen tragen die Rinne, sonst schlichte Pfeiler
	var arches := _has_model("aqueduct_arch")
	for part: Array in [[37.0, 45.2], [48.6, 59.2], [62.6, 69.0], [75.0, 83.6]] if arches else []:
		var foot := HIGH if part[0] > 60.0 else LOW
		var wide: float = part[1] - part[0]
		_fitted(load(MODELS + "aqueduct_arch.glb"), AABB(Vector3(-wide / 2, 0, -2.1), Vector3(wide, TOP - 0.85 - foot, 4.2)), Vector3((part[0] + part[1]) / 2, foot, AXIS), 0.0)
		for x: float in [part[0] + wide * 0.12, part[1] - wide * 0.12]:
			_solid(Vector3(x, (foot + TOP) / 2 - 0.5, AXIS), Vector3(wide * 0.22, TOP - 1.0 - foot, 3.8))
	var spots := [] if arches else [81.0, 70.0, 63.5, 57.0, 50.5, 43.0, 38.8]
	for x: float in spots:
		var foot := HIGH if x > 60.0 else LOW
		_block(Vector3(x - 1.0, foot - 0.2, AXIS - 1.9), Vector3(x + 1.0, TOP - 1.2, AXIS + 1.9), _wall_mat)
		_block(Vector3(x - 1.3, TOP - 1.9, AXIS - 2.3), Vector3(x + 1.3, TOP - 1.1, AXIS + 2.3), _wall_mat, false)
	# Eiswand vom Garten hinauf
	walls.append(_ice_wall(Vector3(72.0, HIGH, AXIS + 3.3), TOP - HIGH + 0.05, 6.0))
	_block(Vector3(69.0, HIGH, AXIS + 0.9), Vector3(75.0, TOP, AXIS + 2.4), _wall_mat)
	# Eiszapfen unter der Rinne
	var cone := CylinderMesh.new()
	cone.top_radius = 0.16
	cone.bottom_radius = 0.0
	cone.height = 1.0
	cone.radial_segments = 7
	for i in 46:
		var x := rng.randf_range(37.5, 83.5)
		if x > 59.2 and x < 62.6 or x > 45.2 and x < 48.6:
			continue
		var long := rng.randf_range(0.5, 1.7)
		_mesh_part(self, cone, Vector3(x, TOP - 0.65 - long / 2, AXIS + (2.35 if i % 2 else -2.35)), _ice, Vector3.ZERO, Vector3(1, long, 1))
	for i in 2:
		_wraith("l8_wicht_%d" % (i + 1), Vector3([66.2, 53.6][i], TOP, AXIS))
	_coin(Vector3(82.4, TOP, AXIS))


func _channel(x0: float, x1: float) -> void:
	_block(Vector3(x0, TOP - 0.9, AXIS - 2.4), Vector3(x1, TOP, AXIS + 2.4), _wall_mat)
	_block(Vector3(x0 + 0.1, TOP - 0.02, AXIS - 1.8), Vector3(x1 - 0.1, TOP + 0.05, AXIS + 1.8), _ice, false)
	for side in [-1, 1]:
		var z: float = AXIS + side * 2.15
		if side > 0 and x0 < 72.0 and x1 > 72.0:
			_block(Vector3(x0, TOP, z - 0.25), Vector3(68.8, TOP + 0.55, z + 0.25), _wall_mat)
			_block(Vector3(75.2, TOP, z - 0.25), Vector3(x1, TOP + 0.55, z + 0.25), _wall_mat)
		else:
			_block(Vector3(x0, TOP, z - 0.25), Vector3(x1, TOP + 0.55, z + 0.25), _wall_mat)
	if x1 > 83.0:
		_block(Vector3(83.5, TOP, AXIS - 2.4), Vector3(84.1, TOP + 2.6, AXIS + 2.4), _wall_mat)
	var snow := StandardMaterial3D.new()
	snow.albedo_color = snow_color
	var lump := SphereMesh.new()
	for i in int((x1 - x0) / 2.2):
		_mesh_part(self, lump, Vector3(rng.randf_range(x0 + 0.6, x1 - 0.6), TOP, AXIS + (1.75 if i % 2 else -1.75)), snow, Vector3.ZERO, Vector3(rng.randf_range(1.0, 2.0), 0.4, 0.7))


## Eiswicht in einer schmalen Eissäule in der Rinne.
func _wraith(flag: String, at: Vector3) -> void:
	if GameState.has_flag(flag):
		return
	var column := StaticBody3D.new()
	column.name = "Saeule_" + flag
	column.position = at
	add_child(column)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.4, 2.6, 1.4)
	shape.shape = box
	shape.position.y = 1.3
	column.add_child(shape)
	var cube := BoxMesh.new()
	cube.size = box.size
	_mesh_part(column, cube, Vector3(0, 1.3, 0), _ice, Vector3(0, 0.2, 0))
	var wraith := CharacterBody3D.new()
	wraith.set_script(Wraith)
	wraith.name = "Eiswicht_" + flag
	wraith.column = NodePath("../" + String(column.name))
	wraith.wake_radius = 7.5
	wraith.leash = 9.0
	wraith.coin_reward = 0
	wraith.position = at + Vector3.UP * 0.1
	var body := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.45
	capsule.height = 1.8
	body.shape = capsule
	body.position.y = 0.9
	wraith.add_child(body)
	add_child(wraith)
	wraith.defeated.connect(func() -> void: GameState.set_flag(flag))
	wraiths.append(wraith)


# ---------- Turm mit Siegel und Aufzug ----------

func _tower() -> void:
	_block(Vector3(30.6, 5.0, AXIS - 2.9), Vector3(36.6, TOWER, AXIS + 3.6), _wall_mat)
	_block(Vector3(30.4, -0.5, AXIS - 2.7), Vector3(36.4, 5.0, AXIS + 3.4), _wall_mat)
	_block(Vector3(30.3, TOWER - 1.0, AXIS - 3.2), Vector3(36.7, TOWER - 0.4, AXIS + 3.9), _wall_mat, false)
	walls.append(_ice_wall(Vector3(37.3, TOP, AXIS), TOWER - TOP + 0.05, 4.4, PI / 2))
	_parapet(Vector2(30.9, AXIS - 2.7), Vector2(36.4, AXIS - 2.7), TOWER, 4.0)
	_parapet(Vector2(30.9, AXIS + 3.4), Vector2(36.4, AXIS + 3.4), TOWER, 4.0)
	_block(SEAL + Vector3(-0.8, 0, -0.8), SEAL + Vector3(0.8, 0.35, 0.8), _wall_mat)
	_block(SEAL + Vector3(-0.5, 0.35, -0.5), SEAL + Vector3(0.5, 1.0, 0.5), _wall_mat)
	seal = _seal_disc(self, SEAL + Vector3(0, 1.55, 0), 1.0)
	seal.rotation.y = PI / 2
	seal.visible = not GameState.has_flag("l8_seal_terrace")
	light(SEAL + Vector3(0.4, 2.6, 0), GOLD, 7.0, 1.2)
	_feather(Vector3(35.4, TOWER + 0.06, -30.0), 2.4)
	# Schacht: Aufzug zwischen Turm und Platz, unten ein Durchgang in der Platzmauer
	_block(Vector3(25.2, -0.6, -31.0), Vector3(30.6, 0.0, -25.0), _floor_mat)
	_block(Vector3(25.2, 0, -30.6), Vector3(30.6, TOWER, -30.0), _wall_mat)
	_block(Vector3(25.2, 0, -26.0), Vector3(30.6, TOWER, -25.4), _wall_mat)
	_block(Vector3(25.2, 3.6, -30.0), Vector3(25.8, TOWER, -26.0), _wall_mat)
	_block(Vector3(30.0, 0, -30.0), Vector3(30.6, TOWER, -26.0), _wall_mat)
	for a: Array in [[-30.6, -30.0], [-26.0, -25.4]]:
		_block(Vector3(25.2, TOWER, a[0]), Vector3(30.6, TOWER + 1.1, a[1]), _wall_mat)
		_solid(Vector3(27.9, TOWER + 2.5, (a[0] + a[1]) / 2), Vector3(5.4, 5, 0.6))
	_block(Vector3(25.2, TOWER, -30.0), Vector3(25.8, TOWER + 1.1, -26.0), _wall_mat)
	_solid(Vector3(25.5, TOWER + 2.5, -28.0), Vector3(0.6, 5, 4.0))
	lift = Lift.new()
	lift.name = "Aufzug"
	add_child(lift)
	lift.setup(LIFT, 0.0, Vector2(4.1, 3.9), _floor_mat, "l8_lift")
	_symbol("sonne", lift, Vector3(0, 0.03, 0), 1.8, _gold_mat, Vector3(-PI / 2, 0, 0))
	light(Vector3(28.0, 2.6, -28.0), GOLD, 6.0, 0.8)


# ---------- Ablauf ----------

func tick(_delta: float) -> void:
	if not level.scene_free():
		return
	var p := player.global_position
	if not GameState.has_flag("l8_james_terrace") and p.y > LOW - 0.5 and p.x > 36.0 and p.x < 60.0 and p.y < 7.0:
		level.james_far("l8_james_terrace", Vector3(44.6, TOP + 0.55, AXIS + 2.15), Vector3(38.6, TOP + 0.55, AXIS + 2.15), Vector3(47.5, LOW + 2.4, -8.0), "terrace")
	if absf(p.y - HIGH) > 1.0 and p.x > 55.0 and p.x < 59.5 and p.z > -0.5 and p.z < 6.0 and p.y < LOW + 0.5:
		if GameState.first_hint("l8_super"):
			GameState.flash_event("Zu hoch. Supersprung: ducken, dann springen.", 3.5)


func checkpoints() -> Array:
	return [["l8_terrasse", Vector3(36.5, LOW, -8.5), 3.4, Vector3(36.8, LOW + 0.15, -8.5)],
		["l8_terrasse2", Vector3(62, HIGH, 2.6), 3.2, Vector3(62.4, HIGH + 0.15, 2.6)],
		["l8_aquaedukt", Vector3(73.5, TOP, AXIS), 3.4, Vector3(74.0, TOP + 0.2, AXIS)]]


func _spots() -> Array[Spot]:
	var list: Array[Spot] = []
	if not GameState.has_flag("l8_seal_terrace"):
		list.append(_spot(SEAL, 2.2, "Sonnensiegel nehmen", func() -> void: level.take_seal(2, seal, Vector3(35.2, TOWER + 0.15, -27.0))))
	if not lift.moving:
		var on := Vector3(LIFT.x, lift.position.y, LIFT.z)
		var text := "Aufzug nach unten" if lift.at_top else "Aufzug nach oben"
		list.append(_spot(on, 1.9, text, lift.ride))
		if GameState.has_flag("l8_lift"):
			var other := Vector3(LIFT.x + (-3.0 if lift.at_top else 3.2), 0.0 if lift.at_top else TOWER, LIFT.z)
			list.append(_spot(other, 1.8, "Aufzug rufen", lift.ride))
	return list
