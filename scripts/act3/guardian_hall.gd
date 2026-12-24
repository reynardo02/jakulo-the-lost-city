extends "res://scripts/act3/city_part.gd"
## Level 9, Teil 2: die Augenkammer. Runde Halle, 48 m weit, mit einem Boden aus einzelnen
## Steinfeldern über dunklem Wasser und einem Ring aus acht Säulen. Hier liegt der Steinjaguar,
## hier wird gekämpft, und hier bricht der Boden Feld für Feld weg (drop()).
##
## Felder: "m" Mitte (bleibt immer), "a0".."a7" innerer Ring (45 Grad), "b0".."b15" äußerer Ring
## (22,5 Grad, auf den ungeraden stehen die Säulen). Der Rand an der Wand bleibt immer stehen.
## Winkel in Grad: 0 = Eingang (z+), 180 = Altar und Ausgang zur Flucht (z-).

const Shapes := preload("res://scripts/act3/pyramid_descent.gd")
const SHAFT := preload("res://assets/cave/factory_stone/light_shaft.gdshader")
const SPLASH := preload("res://assets/music/sounds/stone_splash.wav")
const WarnRing := preload("res://scripts/act3/warn_ring.gd")

const FLOOR := -18.0
const CENTER := Vector3(0, FLOOR, -56.0)
const R := 24.0
const R_M := 5.5
const R_A := 11.5
const R_B := 19.0
const HIGH := 15.0
const PILLAR_R := 15.0
const PILLAR_HIGH := 6.0
const ALTAR := Vector3(0, FLOOR, -72.0)
const STATUE := Vector3(0, FLOOR, -76.6)
const JAMES_PILLAR := 13         ## Diese Säule stürzt auf James
const DOOR_Z := -80.0

signal field_dropped(id: String)

var fields := {}                  ## id -> {body, mat, gone, mid}
var pillars := {}                 ## Nummer -> Pillar
var column: Node3D                ## die gestürzte Säule über James
var eye: Node3D
var eye_light: OmniLight3D
var door: AnimatableBody3D
var heart_light: OmniLight3D
var shaft_mat: ShaderMaterial
var _rock_wait := 0.0


## Säule, auf der der Jaguar sitzen kann. Dynamit an ihrem Fuß bringt sie zum Einsturz, aber nur,
## solange er oben sitzt (sonst verpufft die Ladung).
class Pillar extends StaticBody3D:
	signal broken(number: int)
	var number := 0
	var guest: Node3D
	var gone := false
	var model: Node3D
	var stump: Node3D

	func _ready() -> void:
		add_to_group("blast_target")

	func can_be_blasted() -> bool:
		return not gone and guest != null

	func get_blast_point() -> Vector3:
		return global_position + Vector3.UP * 1.5

	func get_blast_radius() -> float:
		return 2.2

	func get_landing_point(from: Vector3) -> Vector3:
		var way := (from - global_position) * Vector3(1, 0, 1)
		return global_position + way.normalized() * 2.0 + Vector3.UP * 0.05

	func blast() -> void:
		if can_be_blasted():
			broken.emit(number)

	## Nur der Stumpf bleibt.
	func collapse() -> void:
		gone = true
		model.hide()
		stump.show()
		for shape in get_children():
			if shape is CollisionShape3D:
				((shape as CollisionShape3D).shape as BoxShape3D).size.y = 1.0
				(shape as CollisionShape3D).position.y = 0.5


static func ground(angle: float, radius: float) -> Vector3:
	var a := deg_to_rad(angle)
	return CENTER + Vector3(sin(a) * radius, 0, cos(a) * radius)


static func angle_of(p: Vector3) -> float:
	return fposmod(rad_to_deg(atan2(p.x - CENTER.x, p.z - CENTER.z)), 360.0)


static func radius_of(p: Vector3) -> float:
	return Vector2(p.x - CENTER.x, p.z - CENTER.z).length()


static func inside(p: Vector3) -> bool:
	return radius_of(p) < R + 0.5 and p.y < FLOOR + HIGH and p.y > FLOOR - 12.0


# ---------- Bau ----------

func build() -> void:
	_build_corridor()
	_build_floor()
	_build_walls()
	_build_pillars()
	_build_altar()
	_build_lights()
	_build_door()


## Vom Fuß der Treppe in die Halle.
func _build_corridor() -> void:
	var z0 := -24.4
	var z1 := CENTER.z + R - 0.6
	_block(Vector3(-3.2, FLOOR - 0.8, z0), Vector3(3.2, FLOOR, z1 - 0.6), _floor_mat)
	for side in [-1, 1]:
		_block(Vector3(side * 2.6, FLOOR - 0.5, z0), Vector3(side * 3.8, FLOOR + 5.0, z1), _wall_mat)
		_block(Vector3(side * 2.2, FLOOR, z0 - 3.2), Vector3(side * 2.7, FLOOR + 4.6, z0 - 2.2), _wall_mat, false)
	_block(Vector3(-3.8, FLOOR + 4.4, z0), Vector3(3.8, FLOOR + 5.4, z1), _rock_mat)
	_symbol("auge", self, Vector3(0, FLOOR + 5.6, z1 - 1.1), 1.8, _gold_mat, Vector3(0, PI, 0))


func _build_floor() -> void:
	_add_field("m", 0.0, 360.0, 0.0, R_M)
	for i in 8:
		_add_field("a%d" % i, i * 45.0 - 22.5, i * 45.0 + 22.5, R_M, R_A)
	for i in 16:
		_add_field("b%d" % i, i * 22.5 - 11.25, i * 22.5 + 11.25, R_A, R_B)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Shapes.ring_block(st, 0, 360, R_B, R + 0.6, FLOOR, FLOOR - 1.6, 7.5, CENTER)
	_ring_body(st.commit(), _floor_mat)
	var water := _water(Rect2(CENTER.x - R, CENTER.z - R, R * 2, R * 2), FLOOR - 4.6, Vector2(0.06, 0.03), 0.2)
	var dark := water.material_override as ShaderMaterial
	dark.set_shader_parameter("deep", Color(0.02, 0.07, 0.08))
	dark.set_shader_parameter("shallow", Color(0.05, 0.13, 0.13))


func _ring_body(mesh: ArrayMesh, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var faces := mesh.create_trimesh_shape()
	faces.backface_collision = true
	shape.shape = faces
	body.add_child(shape)
	if mat:
		_mesh_part(body, mesh, Vector3.ZERO, mat)
	add_child(body)
	return body


## Ein Feld: Platte mit schmaler Fuge, darunter ein Pfeiler bis ins Wasser.
func _add_field(id: String, a0: float, a1: float, r0: float, r1: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var full := a1 - a0 > 359.0
	var gap := 0.0 if full else rad_to_deg(0.05 / r1)
	var edge := 0.0 if r0 == 0.0 else 0.05
	Shapes.ring_block(st, a0 + gap, a1 - gap, r0 + edge, r1 - 0.05, 0.0, -0.9, 5.7, Vector3.ZERO)
	var mid := 0.0 if full else (a0 + a1) / 2
	var foot := Vector3.ZERO if full else ground(mid, (r0 + r1) / 2) - CENTER
	var body := AnimatableBody3D.new()
	body.name = "Feld_" + id
	body.sync_to_physics = false
	body.position = CENTER
	add_child(body)
	# Bewegte Steine nehmen ihr Muster mit
	var mat := _stone("floor", 6.0, FLOOR_TINT, 0.0, true)
	_mesh_part(body, st.commit(), Vector3.ZERO, mat)
	var wide := 3.0 if full else 1.7
	_block(foot + Vector3(-wide / 2, -6.0, -wide / 2), foot + Vector3(wide / 2, -0.85, wide / 2), _rock_mat, false, body)
	var points := PackedVector3Array()
	var steps := 24 if full else 5
	for i in steps + 1:
		var a := deg_to_rad(lerpf(a0, a1, float(i) / steps))
		for r: float in [r0, r1]:
			for y in [0.0, -0.9]:
				points.append(Vector3(sin(a) * r, y, cos(a) * r))
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	var shape := CollisionShape3D.new()
	shape.shape = hull
	body.add_child(shape)
	fields[id] = {"body": body, "mat": mat, "gone": false, "mid": CENTER + foot}


const FLOOR_TINT := Vector3(0.8, 0.68, 0.58)


func _build_walls() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := func(angle: float, y: float, r := R) -> Vector3:
		var p := ground(angle, r)
		p.y = y
		return p
	for i in 72:
		var a0 := i * 5.0
		var mid := a0 + 2.5
		var rows: Array[Vector2] = [Vector2(FLOOR - 7.0, FLOOR + HIGH)]
		# Eingang und Ausgang: 5,2 m breit
		if mid < 7.0 or mid > 353.0 or absf(mid - 180.0) < 7.0:
			rows = [Vector2(FLOOR - 7.0, FLOOR), Vector2(FLOOR + 4.4, FLOOR + HIGH)]
		for row in rows:
			var y := row.x
			while y < row.y - 0.01:
				var y1 := minf(y + 5.0, row.y)
				Shapes.quad(st, rim.call(a0, y), rim.call(a0 + 5.0, y), rim.call(a0 + 5.0, y1), rim.call(a0, y1), CENTER - rim.call(mid, FLOOR))
				y = y1
	for y in [FLOOR + 5.6, FLOOR + 10.6]:
		Shapes.ring_block(st, 0, 360, R - 0.45, R + 0.1, y + 0.5, y, 10.0, CENTER)
	_ring_body(st.commit(), _wall_mat)
	# Kuppel in drei Stufen mit einem Loch, durch das Licht fällt
	var dome := SurfaceTool.new()
	dome.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: Array in [[17.0, R + 0.5, 0.0], [10.0, 17.6, 2.6], [3.2, 10.6, 5.0]]:
		Shapes.ring_block(dome, 0, 360, ring[0], ring[1], FLOOR + HIGH + ring[2] + 3.0, FLOOR + HIGH + ring[2], 10.0, CENTER)
	_ring_body(dome.commit(), _rock_mat)
	# Halbsäulen und die Reliefs der Klamm-Tafel an der Wand
	for i in 16:
		var angle := i * 22.5 + 11.25
		var holder := Node3D.new()
		holder.position = ground(angle, R)
		holder.rotation.y = deg_to_rad(angle) + PI
		add_child(holder)
		_block(Vector3(-0.6, 0, -0.3), Vector3(0.6, HIGH, 0.55), _wall_mat, false, holder)
		_block(Vector3(-0.85, 0, -0.3), Vector3(0.85, 0.9, 0.75), _wall_mat, false, holder)
		_block(Vector3(-0.85, 5.0, -0.3), Vector3(0.85, 5.8, 0.75), _wall_mat, false, holder)
	for angle in [45.0, 90.0, 135.0, 225.0, 270.0, 315.0]:
		_symbol("auge" if int(angle) % 90 else "sonne", self, ground(angle, R - 0.08) + Vector3.UP * 7.9, 2.6, _gold_mat, Vector3(0, deg_to_rad(angle) + PI, 0))


func _build_pillars() -> void:
	for i in 8:
		var number := i * 2 + 1
		var pillar := Pillar.new()
		pillar.name = "Saeule_%d" % number
		pillar.number = number
		pillar.position = ground(number * 22.5, PILLAR_R)
		pillar.rotation.y = deg_to_rad(number * 22.5) + PI
		add_child(pillar)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.1, PILLAR_HIGH, 2.1)
		shape.shape = box
		shape.position.y = PILLAR_HIGH / 2
		pillar.add_child(shape)
		pillar.model = Node3D.new()
		pillar.add_child(pillar.model)
		prop("props/level9/hall_pillar", Vector3.ZERO, PILLAR_HIGH - 0.4, 0.0, pillar.model)
		_block(Vector3(-1.5, PILLAR_HIGH - 0.45, -1.5), Vector3(1.5, PILLAR_HIGH, 1.5), _wall_mat, false, pillar.model)
		pillar.stump = Node3D.new()
		pillar.add_child(pillar.stump)
		_rubble_pile(pillar.stump, Vector3.ZERO, 7, 0.7 if number == JAMES_PILLAR else 1.0)
		pillar.stump.hide()
		pillars[number] = pillar
	# Die gestürzte Säule: liegt vom Fuß nach außen bis auf den Rand
	column = Node3D.new()
	column.name = "Gestuerzt"
	column.position = ground(JAMES_PILLAR * 22.5, PILLAR_R - 1.2)
	column.rotation.y = deg_to_rad(JAMES_PILLAR * 22.5)
	add_child(column)
	var tilt := Node3D.new()
	tilt.position.y = 0.55
	tilt.rotation.x = PI / 2 - 0.03
	column.add_child(tilt)
	prop("props/level9/hall_pillar", Vector3.ZERO, 6.6, 0.0, tilt).scale *= Vector3(0.6, 1.0, 0.6)
	var body := StaticBody3D.new()
	body.name = "Sperre"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.3, 1.3, 6.4)
	shape.shape = box
	shape.position = Vector3(0, 0.65, 3.3)
	body.add_child(shape)
	column.add_child(body)
	column.hide()
	_set_solid(body, false)


func _rubble_pile(parent: Node3D, pos: Vector3, amount: int, size: float) -> void:
	var cube := BoxMesh.new()
	for i in amount:
		var a := TAU * i / amount + rng.randf() * 0.5
		var far := rng.randf_range(0.0, 1.3) * size
		_mesh_part(parent, cube, pos + Vector3(cos(a) * far, 0.25 * size, sin(a) * far), _rock_mat,
			Vector3(rng.randf() * 0.6, rng.randf() * TAU, rng.randf() * 0.6), Vector3.ONE * rng.randf_range(0.45, 0.95) * size)


func _set_solid(body: Node, on: bool) -> void:
	for shape: CollisionShape3D in body.find_children("*", "CollisionShape3D", true, false):
		shape.set_deferred("disabled", not on)


func _build_altar() -> void:
	prop("props/level9/eye_altar", ALTAR, 1.5, 0.0)
	_solid(ALTAR + Vector3.UP * 0.6, Vector3(1.6, 1.2, 1.6))
	eye = Node3D.new()
	eye.name = "Auge"
	eye.position = eye_home()
	add_child(eye)
	var model := prop("props/level9/golden_eye", Vector3.ZERO, 0.66, 0.0, eye)
	model.position = Vector3.ZERO
	dress_eye(model)
	eye_light = OmniLight3D.new()
	eye_light.light_color = Color(1.0, 0.72, 0.3)
	eye_light.omni_range = 11.0
	eye_light.light_energy = 2.6
	eye_light.position.y = 0.5
	eye.add_child(eye_light)
	if not GameState.has_flag("jewel_l9_2"):
		_jewel(ground(171.0, 21.8) + Vector3(0, 0.1, 0), "jewel_l9_2")


## Der Bernstein in der Mitte leuchtet von innen (Textur aus tools/meshy/eye_glow.py), das Gold kaum.
## Meshy hat die Kugel flach gebaut, darum wird sie in der Tiefe gestreckt (Blick nach +z).
static func dress_eye(model: Node3D) -> void:
	model.scale.z *= 1.3
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for s in mesh.mesh.get_surface_count():
			var mat := mesh.mesh.surface_get_material(s).duplicate() as StandardMaterial3D
			mat.metallic = 0.75
			mat.emission_enabled = true
			mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			mat.emission_texture = load("res://assets/props/level9/golden_eye_glow.jpg")
			mat.emission = Color(1.0, 0.82, 0.55)
			mat.emission_energy_multiplier = 1.9
			mesh.set_surface_override_material(s, mat)


static func eye_home() -> Vector3:
	return ALTAR + Vector3(0, 1.75, 0)


## Das Auge liegt nach dem Kampf in der Mitte der Halle.
static func eye_middle() -> Vector3:
	return CENTER + Vector3(0, 0.42, 0)


func _build_lights() -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 2.8
	cone.bottom_radius = 5.4
	cone.height = HIGH + 6.0
	cone.cap_top = false
	cone.cap_bottom = false
	shaft_mat = ShaderMaterial.new()
	shaft_mat.shader = SHAFT
	shaft_mat.set_shader_parameter("color", Color(1.0, 0.8, 0.5))
	shaft_mat.set_shader_parameter("strength", 0.2)
	_mesh_part(self, cone, CENTER + Vector3.UP * (HIGH + 6.0) / 2, shaft_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sun := SpotLight3D.new()
	sun.position = CENTER + Vector3.UP * (HIGH + 7.0)
	sun.rotation.x = -PI / 2
	sun.light_color = Color(1.0, 0.85, 0.62)
	sun.light_energy = 9.0
	sun.spot_range = 30.0
	sun.spot_angle = 34.0
	sun.shadow_enabled = true
	add_child(sun)
	heart_light = light(CENTER + Vector3.UP * 7.0, Color("ffc48a"), 30.0, 1.1)
	heart_light.omni_attenuation = 0.7
	for angle in [22.0, 67.5, 112.5, 158.0, 202.0, 247.5, 292.5, 338.0]:
		_brazier(ground(angle, R - 1.5))


## Der Ausgang hinter dem Altar bleibt bis zur Entscheidung zu.
func _build_door() -> void:
	door = _stone_door(Vector3(0, FLOOR, DOOR_Z), 6.4, 4.5, true)


# ---------- Boden ----------

## Risse, Staub, Glut in den Fugen, dann stürzt das Feld ins Wasser.
func drop(id: String, warning := 1.2) -> void:
	var field: Dictionary = fields[id]
	if field.gone:
		return
	field.gone = true
	var body: AnimatableBody3D = field.body
	var mat: ShaderMaterial = field.mat
	sound(field.mid, STONE, -2.0)
	dust(field.mid + Vector3.UP * 0.1, 14, 1.4)
	var tween := body.create_tween()
	tween.tween_method(func(k: float) -> void:
		mat.set_shader_parameter("tint", FLOOR_TINT.lerp(Vector3(1.9, 0.5, 0.25), 0.5 - 0.5 * cos(k * TAU * 2.5)))
		body.position = CENTER + Vector3(randf_range(-0.03, 0.03), -0.06 * k, randf_range(-0.03, 0.03)), 0.0, 1.0, warning)
	tween.tween_callback(func() -> void:
		_set_solid(body, false)
		sound(field.mid, RUMBLE, -2.0)
		field_dropped.emit(id))
	tween.tween_property(body, "position:y", CENTER.y - 7.5, 1.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(func() -> void:
		body.hide()
		sound(field.mid + Vector3.DOWN * 4.0, SPLASH, 0.0))


## Beim Laden: Feld ist schon weg.
func drop_now(id: String) -> void:
	var field: Dictionary = fields[id]
	field.gone = true
	(field.body as Node3D).hide()
	_set_solid(field.body, false)


## Welches Feld liegt unter `p`? "rand" für den Rand, "" außerhalb.
static func field_at(p: Vector3) -> String:
	var r := radius_of(p)
	var angle := angle_of(p)
	if r < R_M:
		return "m"
	if r < R_A:
		return "a%d" % (int(floor((angle + 22.5) / 45.0)) % 8)
	if r < R_B:
		return "b%d" % (int(floor((angle + 11.25) / 22.5)) % 16)
	return "rand" if r < R + 0.5 else ""


func holds(p: Vector3) -> bool:
	var id := field_at(p)
	return id == "rand" or (fields.has(id) and not fields[id].gone)


## Nächster Punkt mit Boden (für Sprungziele der Gegner).
func firm(p: Vector3) -> Vector3:
	p.y = FLOOR
	var angle := angle_of(p)
	var r := minf(radius_of(p), R - 2.0)
	if holds(ground(angle, r)):
		return ground(angle, r)
	for way in [R_A - 1.2, R_B + 1.6, R_M - 1.0]:
		if holds(ground(angle, way)):
			return ground(angle, way)
	return CENTER


## Rückkehr nach einem Sturz ins Wasser.
func safe_points() -> Array[Vector3]:
	var list: Array[Vector3] = [Vector3(0, FLOOR, -28.0)]
	for i in 16:
		list.append(ground(i * 22.5, R_B + 1.7))
	for id: String in fields:
		if not fields[id].gone and not (id.begins_with("b") and int(id.substr(1)) % 2):
			list.append(fields[id].mid)
	return list


func fallen(p: Vector3) -> String:
	return "Ins eiskalte Wasser gestürzt!" if inside(p) and p.y < FLOOR - 2.4 else ""


# ---------- Säulen ----------

## Säule, auf die der Jaguar als Nächstes springt: gut sichtbar, nicht zu nah am Spieler.
func pick_pillar(from: Vector3, not_number := -1) -> Pillar:
	var best: Pillar
	var best_score := INF
	for number: int in pillars:
		var pillar: Pillar = pillars[number]
		if pillar.gone or number == not_number:
			continue
		var d := pillar.global_position.distance_to(from)
		var score := absf(d - 13.0) + rng.randf() * 3.0
		if score < best_score:
			best_score = score
			best = pillar
	return best


func break_pillar(number: int, animated := true) -> void:
	var pillar: Pillar = pillars[number]
	pillar.guest = null
	if animated:
		sound(pillar.global_position, RUMBLE, 4.0)
		for h in [1.0, 3.0, 5.0]:
			dust(pillar.global_position + Vector3.UP * h, 22, 4.0)
	pillar.collapse()


## James' Säule kippt auf ihn (`k` 0 bis 1), danach liegt sie als `column` da.
func topple(animated: bool) -> void:
	var pillar: Pillar = pillars[JAMES_PILLAR]
	if animated:
		sound(pillar.global_position, RUMBLE, 5.0)
		var tween := create_tween()
		tween.tween_property(pillar.model, "rotation:x", -PI / 2 + 0.12, 0.9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		await tween.finished
		sound(pillar.global_position, STONE, 6.0)
		dust(ground(JAMES_PILLAR * 22.5, 18.0) + Vector3.UP * 0.4, 40, 4.0)
	pillar.collapse()
	column.show()
	_set_solid(column.get_node("Sperre"), true)


## Wie weit die Säule von James heruntergeschoben ist (0 bis 1).
func push_column(k: float) -> void:
	column.position = ground(JAMES_PILLAR * 22.5, PILLAR_R - 1.2) + side_of_column() * 2.3 * k
	column.rotation.y = deg_to_rad(JAMES_PILLAR * 22.5) + 0.12 * k


static func side_of_column() -> Vector3:
	var a := deg_to_rad(JAMES_PILLAR * 22.5)
	return Vector3(cos(a), 0, -sin(a))


## James liegt auf dem Bauch quer unter der Säule: Sie drückt ihm auf die Beine, der Oberkörper
## schaut an der Seite heraus (der Punkt ist seine Hüfte).
static func james_spot() -> Vector3:
	return ground(JAMES_PILLAR * 22.5, 17.2) - side_of_column() * 0.62


## James stemmt sich gegen die Säule: Sie ruckt, Staub rieselt.
func strain_column() -> void:
	if not visible or not column.visible:
		return
	sound(james_spot(), STONE, -16.0)
	dust(james_spot() + side_of_column() * 0.35 + Vector3.UP * 0.55, 7, 1.1)
	var tween := create_tween()
	for k in [1.0, -0.6, 0.8, -0.4, 0.0]:
		tween.tween_property(column, "rotation:z", deg_to_rad(0.5) * k, 0.14)


## Hier steht Leo zum Schieben: auf James' Seite, neben ihm.
static func push_spot() -> Vector3:
	return ground(JAMES_PILLAR * 22.5, 18.7) - side_of_column() * 1.05


# ---------- Steinschlag ----------

## Ein Brocken aus der Kuppel auf `target`, erst mit rotem Ring.
func falling_rock(target: Vector3, warning := 1.2, radius := 1.5) -> void:
	target = firm(target)
	var ring := WarnRing.make(radius)
	add_child(ring)
	ring.global_position = target + Vector3.UP * 0.08
	var rock := Node3D.new()
	add_child(rock)
	rock.global_position = target + Vector3.UP * 14.0
	_rubble_pile(rock, Vector3.ZERO, 5, 0.8)
	var tween := rock.create_tween().set_parallel()
	tween.tween_method(ring.grow, 0.0, 1.0, warning)
	tween.tween_property(rock, "global_position:y", target.y, 0.5).set_delay(warning - 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(rock, "rotation:x", 2.0, warning)
	tween.chain().tween_callback(func() -> void:
		ring.queue_free()
		rock.queue_free()
		sound(target, STONE, 1.0)
		dust(target, 18, 3.0)
		var to := player.global_position - target
		if Vector2(to.x, to.z).length() < radius + 0.2 and absf(to.y) < 1.6 and level.scene_free() \
				and not player.is_dodging() and not GameState.try_block(player, target + Vector3.UP * 3.0):
			GameState.hurt(player, "Ein Stein aus der Kuppel!")
			player.knockback((to * Vector3(1, 0, 1)).normalized() * 3.0))


func dust(at: Vector3, amount: int, speed: float) -> void:
	burst(self, at, amount, speed, Color(0.52, 0.4, 0.3))


## Einmalige Wolke aus Steinstücken.
static func burst(parent: Node, at: Vector3, amount: int, speed: float, color: Color, size := 0.16) -> void:
	var cloud := CPUParticles3D.new()
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	cube.material = mat
	cloud.mesh = cube
	cloud.one_shot = true
	cloud.amount = amount
	cloud.lifetime = 1.2
	cloud.explosiveness = 1.0
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	cloud.emission_sphere_radius = 0.7
	cloud.direction = Vector3.UP
	cloud.spread = 80.0
	cloud.initial_velocity_min = speed * 0.4
	cloud.initial_velocity_max = speed
	cloud.angular_velocity_max = 360.0
	cloud.scale_amount_min = 0.5
	cloud.scale_amount_max = 1.8
	parent.add_child(cloud)
	cloud.global_position = at
	cloud.emitting = true
	cloud.finished.connect(cloud.queue_free)
