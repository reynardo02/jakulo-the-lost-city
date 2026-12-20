extends Node3D
## Geheimgang im friedlichen Dorf (Pauls Wunsch vom 20.12.): ein langer, gewundener Felsgang
## vom Westrand des Dorfs bis zum Portal in die Schwefelklamm, voller grünem Giftnebel. Ohne
## aufgesetzte Gasmaske (Taste "gas_mask") stößt das Gas am Eingang zurück
## (scripts/gas_zone.gd); wer sie drinnen absetzt, hustet und verliert Leben
## (scripts/sulfur_gas.gd).
##
## Der Gang wird beim Start aus POINTS gebaut: Boden, Kollision als Wände entlang der
## Mittellinie (Ecken auf Gehrung), Felswände aus scenes/level3/cliff_wall.tscn, Nebel und
## Dschungel dahinter. Das Portal des Dorfs ("Geheimweg") wird ans Ende gesetzt.
## blocks(p) sagt dem Dorf, wo es keine Pflanzen setzen darf.

const CLIFF := preload("res://scenes/level3/cliff_wall.tscn")
const BUSH := preload("res://assets/nature/bush.glb")
const ROOTS := preload("res://assets/nature/roots.glb")
const BOULDER := preload("res://assets/nature/jungle_boulder.glb")
const TREE := preload("res://assets/nature/tree_large.glb")
const PALM := preload("res://assets/nature/palm.glb")
const FERN := preload("res://assets/nature/fern_large.glb")
const GAS_ZONE := preload("res://scripts/gas_zone.gd")
const SULFUR_GAS := preload("res://scripts/sulfur_gas.gd")
const HINT := preload("res://scripts/hint_zone.gd")
const PUFF := preload("res://scripts/steam_vent.gd")

## Mittellinie des Gangs (x, z), vom Dorf nach außen.
const POINTS: Array[Vector2] = [
	Vector2(-17.5, -10.0), Vector2(-32.0, -10.0), Vector2(-42.0, -19.0),
	Vector2(-56.0, -19.0), Vector2(-64.0, -9.0), Vector2(-76.0, -9.0),
]
const HALF_WIDTH := 2.3
const WALL_HEIGHT := 9.0
## Ab hier (Meter entlang des Gangs) beginnt der Nebel.
const GAS_FROM := 3.5

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 5150
	_build()


## Abstand eines Punkts (x, z) zur Mittellinie.
static func distance_to_path(p: Vector2) -> float:
	var best := INF
	for i in POINTS.size() - 1:
		var a := POINTS[i]
		var b := POINTS[i + 1]
		var t := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		best = minf(best, p.distance_to(a + (b - a) * t))
	return best


static func blocks(p: Vector3, size := 1.0) -> bool:
	# große Felsen reichen weiter in den Gang als kleine Pflanzen
	return p.x < -15.0 and distance_to_path(Vector2(p.x, p.z)) < HALF_WIDTH + 2.5 + size * 0.6


func _build() -> void:
	var village := get_parent()
	# Westwand des Dorfs: Lücke für den Gang
	var west := village.get_node_or_null("Boden/Rand3") as CollisionShape3D
	if west:
		west.disabled = true
	var body := StaticBody3D.new()
	body.name = "Waende"
	add_child(body)
	var gap := POINTS[0].y
	var half := HALF_WIDTH + 0.5
	_wall(body, Vector3(-20.5, 8, (gap - half - 22.0) * 0.5), Vector3(1, 18, gap - half + 22.0))
	_wall(body, Vector3(-20.5, 8, (gap + half + 22.0) * 0.5), Vector3(1, 18, 22.0 - gap - half))
	# Volumetrischer Nebel im Dorf erlauben (nur die Nebelkörper haben Dichte)
	var we := village.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we and we.environment:
		we.environment.volumetric_fog_enabled = true
		we.environment.volumetric_fog_density = 0.0
		we.environment.volumetric_fog_albedo = Color(0.55, 0.85, 0.35)
		we.environment.volumetric_fog_length = 40.0
	_floor(body)
	_walls(body)
	_gas()
	_jungle()
	_portal(village)


func _wall(body: StaticBody3D, pos: Vector3, size: Vector3, yaw := 0.0) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = pos
	shape.rotation.y = yaw
	body.add_child(shape)


func _dir(i: int) -> Vector2:
	return (POINTS[i + 1] - POINTS[i]).normalized()


## Linke Normale (x, z) einer Richtung.
func _left(d: Vector2) -> Vector2:
	return Vector2(d.y, -d.x)


## Eckpunkt der Wand auf einer Seite (+1 links, -1 rechts) am Punkt i, auf Gehrung.
func _corner(i: int, side: float, offset: float) -> Vector2:
	var n: Vector2
	if i == 0:
		n = _left(_dir(0))
	elif i == POINTS.size() - 1:
		n = _left(_dir(i - 1))
	else:
		var n0 := _left(_dir(i - 1))
		var n1 := _left(_dir(i))
		var m := (n0 + n1).normalized()
		return POINTS[i] + m * side * offset / maxf(m.dot(n0), 0.3)
	return POINTS[i] + n * side * offset


func _floor(body: StaticBody3D) -> void:
	var trail: Array[Vector4] = []
	for i in POINTS.size() - 1:
		var a := POINTS[i]
		var b := POINTS[i + 1]
		var len := a.distance_to(b) + HALF_WIDTH * 2.0
		var mid := (a + b) * 0.5
		var yaw := atan2(b.x - a.x, b.y - a.y)
		_wall(body, Vector3(mid.x, -0.5, mid.y), Vector3(HALF_WIDTH * 2.0 + 2.0, 1.0, len), yaw)
		trail.append(Vector4(a.x, a.y, b.x, b.y))
	# Eine durchgehende Grasfläche mit demselben Material wie im Dorf.
	var meadow := get_parent().get_node("Boden/Wiese") as MeshInstance3D
	var mat := meadow.get_active_material(0).duplicate() as ShaderMaterial
	mat.set_shader_parameter("trail", trail)
	meadow.material_override = mat
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(56, 50)
	ground.mesh = plane
	ground.material_override = mat
	ground.position = Vector3(-meadow.mesh.get_aabb().size.x * 0.5 - plane.size.x * 0.5, 0, -12)
	add_child(ground)
	# Abschluss hinter dem Portal
	var end := POINTS[POINTS.size() - 1] + _dir(POINTS.size() - 2) * 2.5
	var yaw_end := atan2(_dir(POINTS.size() - 2).x, _dir(POINTS.size() - 2).y)
	_wall(body, Vector3(end.x, 8, end.y), Vector3(HALF_WIDTH * 2.0 + 2.0, 18, 1.0), yaw_end)


func _walls(body: StaticBody3D) -> void:
	for side: float in [1.0, -1.0]:
		for i in POINTS.size() - 1:
			var a := _corner(i, side, HALF_WIDTH + 0.5)
			var b := _corner(i + 1, side, HALF_WIDTH + 0.5)
			if i == 0:
				a -= _dir(0) * 0.6   # bis in die Dorfwand
			var mid := (a + b) * 0.5
			var yaw := atan2(b.x - a.x, b.y - a.y)
			_wall(body, Vector3(mid.x, WALL_HEIGHT * 0.5 - 1.0, mid.y), Vector3(1.0, WALL_HEIGHT + 2.0, a.distance_to(b) + 1.0), yaw)
			# Felswände, Felsseite zur Gangmitte
			var len := a.distance_to(b)
			var steps := maxi(1, int(ceil(len / 2.85)))
			var inward := -_left(_dir(i)) * side
			for k in steps + 1:
				var p := a.lerp(b, float(k) / steps) - inward * _rng.randf_range(0.1, 0.5)
				var rock := CLIFF.instantiate() as Node3D
				var h := _rng.randf_range(6.5, 9.0)
				rock.scale = Vector3(_rng.randf_range(1.05, 1.24), h / 8.0, 1.0)
				rock.position = Vector3(p.x, -0.6, p.y)
				rock.rotation.y = atan2(inward.x, inward.y) + _rng.randf_range(-0.2, 0.2)
				add_child(rock)
				if _rng.randf() < 0.65:
					# Überhängendes Blattwerk in den Felsspalten.
					var leaves := BUSH.instantiate() as Node3D
					rock.add_child(leaves)
					leaves.position = Vector3(_rng.randf_range(-1.3, 1.3), _rng.randf_range(3.2, 6.8), 0.38)
					leaves.rotation.x = _rng.randf_range(1.7, 2.45)
					leaves.scale = Vector3.ONE * _rng.randf_range(0.65, 1.2)
				if k < steps:
					_verge(a.lerp(b, (k + _rng.randf_range(0.25, 0.75)) / steps), inward, i + k)
	# Die Rückseite des Portals verdeckt den Blick ins Leere.
	var back := CLIFF.instantiate() as Node3D
	var end := POINTS[-1] + _dir(POINTS.size() - 2) * 3.0
	back.position = Vector3(end.x, -0.5, end.y)
	back.rotation.y = PI / 2
	back.scale.x = 2.0
	add_child(back)


func _verge(edge: Vector2, inward: Vector2, index: int) -> void:
	var p := edge + inward * _rng.randf_range(0.25, 0.65)
	var plant := BUSH.instantiate() as Node3D
	plant.position = Vector3(p.x, 0, p.y)
	plant.rotation.y = atan2(inward.x, inward.y) + _rng.randf_range(-0.4, 0.4)
	plant.scale = Vector3.ONE * _rng.randf_range(0.55, 1.15)
	add_child(plant)
	var accent := (ROOTS if index % 3 == 0 else BOULDER).instantiate() as Node3D
	var q := p + _left(inward) * 1.05 + inward * 0.28
	accent.position = Vector3(q.x, -0.06, q.y)
	accent.scale = Vector3.ONE * _rng.randf_range(0.28, 0.61)
	accent.rotation.y = _rng.randf() * TAU
	add_child(accent)


func _segment_frame(i: int) -> Array:
	var a := POINTS[i]
	var b := POINTS[i + 1]
	return [(a + b) * 0.5, a.distance_to(b), atan2(b.x - a.x, b.y - a.y)]


func _gas() -> void:
	# Hinweis kurz vor dem Gang, noch im Dorf
	var hint := Area3D.new()
	hint.name = "HinweisGeheimgang"
	hint.set_script(HINT)
	hint.set("hint", "Der Geheimgang ist voller Giftnebel. Setz die Gasmaske auf (%s).")
	hint.set("action", "gas_mask")
	hint.collision_layer = 0
	hint.collision_mask = 2
	_box_shape(hint, Vector3(3.0, 3.0, 6.0))
	hint.position = Vector3(-16.0, 1.5, -10.0)
	add_child(hint)
	# Gas: Eingang stößt ohne Maske zurück (lokal +Z zeigt ins Dorf = +x), drinnen kostet es Leben
	var d0 := _dir(0)
	var entry := Area3D.new()
	entry.name = "GasEingang"
	entry.set_script(GAS_ZONE)
	entry.set("no_mask_text", "Giftnebel! Ohne Gasmaske kommst du hier nicht durch. Frag den Häuptling.")
	_box_shape(entry, Vector3(HALF_WIDTH * 2.0 + 1.0, 4.0, 3.0))
	var start := POINTS[0] + d0 * (GAS_FROM + 1.5)
	entry.position = Vector3(start.x, 1.5, start.y)
	entry.rotation.y = atan2(-d0.x, -d0.y)
	add_child(entry)
	var fog_mat := FogMaterial.new()
	fog_mat.density = 0.044
	fog_mat.albedo = Color(0.45, 0.82, 0.28)
	fog_mat.emission = Color(0.02, 0.07, 0.0)
	fog_mat.height_falloff = 0.5
	fog_mat.edge_fade = 0.25
	for i in POINTS.size() - 1:
		var f: Array = _segment_frame(i)
		var mid: Vector2 = f[0]
		var len: float = f[1]
		var yaw: float = f[2]
		var from := GAS_FROM if i == 0 else 0.0
		var center := mid + _dir(i) * from * 0.5
		var gas := Area3D.new()
		gas.name = "Giftnebel%d" % i
		gas.set_script(SULFUR_GAS)
		_box_shape(gas, Vector3(HALF_WIDTH * 2.0 + 1.0, 5.0, len - from + HALF_WIDTH))
		gas.position = Vector3(center.x, 2.0, center.y)
		gas.rotation.y = yaw
		add_child(gas)
		var fv := FogVolume.new()
		fv.size = Vector3(HALF_WIDTH * 2.0 + 1.5, 3.4, len - from + HALF_WIDTH * 2.0)
		fv.material = fog_mat
		fv.position = Vector3(center.x, 0.52, center.y)
		fv.rotation.y = yaw
		add_child(fv)
		var p := GPUParticles3D.new()
		p.amount = int(len * 2.5)
		p.lifetime = 8.0
		p.preprocess = 8.0
		var m := ParticleProcessMaterial.new()
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		m.emission_box_extents = Vector3(HALF_WIDTH, 0.6, (len - from) * 0.5)
		m.direction = Vector3(0.3, 0.2, 0)
		m.spread = 180.0
		m.initial_velocity_min = 0.1
		m.initial_velocity_max = 0.3
		m.gravity = Vector3.ZERO
		m.scale_min = 0.6
		m.scale_max = 1.2
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
		grad.colors = PackedColorArray([Color(0.5, 0.85, 0.3, 0.0), Color(0.5, 0.85, 0.3, 0.16), Color(0.5, 0.85, 0.3, 0.0)])
		var gt := GradientTexture1D.new()
		gt.gradient = grad
		m.color_ramp = gt
		p.process_material = m
		var quad := QuadMesh.new()
		quad.size = Vector2(2.6, 1.65)
		quad.material = PUFF.puff_material()
		p.draw_pass_1 = quad
		p.visibility_aabb = AABB(Vector3(-6, -2, -len), Vector3(12, 8, len * 2.0))
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.position = Vector3(center.x, 0.52, center.y)
		p.rotation.y = yaw
		add_child(p)
		var light := OmniLight3D.new()
		light.light_color = Color(0.55, 0.9, 0.35)
		light.omni_range = len * 0.6 + 3.0
		light.light_energy = 0.28
		light.position = Vector3(mid.x, 2.5, mid.y)
		add_child(light)


func _box_shape(area: Area3D, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	area.add_child(shape)


## Dschungel oben auf und hinter den Felswänden, damit der Gang nicht im Leeren liegt.
func _jungle() -> void:
	for i in POINTS.size() - 1:
		var a := POINTS[i]
		var b := POINTS[i + 1]
		var len := a.distance_to(b)
		var t := 0.0
		while t < len:
			for side: float in [1.0, -1.0]:
				var p := a + _dir(i) * t + _left(_dir(i)) * side * _rng.randf_range(HALF_WIDTH + 4.0, HALF_WIDTH + 9.0)
				if distance_to_path(p) < HALF_WIDTH + 3.5:
					continue
				var tree := (TREE if _rng.randf() < 0.6 else PALM).instantiate() as Node3D
				tree.position = Vector3(p.x, 0, p.y)
				tree.rotation.y = _rng.randf() * TAU
				tree.scale = Vector3.ONE * _rng.randf_range(1.6, 2.4)
				add_child(tree)
				var fern := FERN.instantiate() as Node3D
				fern.position = Vector3(p.x + 1.5, 0, p.y)
				fern.scale = Vector3.ONE * 1.2
				add_child(fern)
			t += _rng.randf_range(4.0, 6.0)


## Das Portal des Dorfs ans Ende des Gangs, mit der Vorderseite zum Gang.
func _portal(village: Node) -> void:
	var portal := village.get_node_or_null("Geheimweg") as Node3D
	if portal == null:
		return
	var last := POINTS.size() - 1
	var d := _dir(last - 1)
	var end := POINTS[last] - d * 0.5
	# Vorderseite des Portals (+z, wie im Dorf und im Tempel mit 180° gedreht) zum Gang
	var basis := Basis.looking_at(Vector3(d.x, 0, d.y))
	portal.global_transform = Transform3D(basis.scaled(Vector3(1.2, 1.8, 1.0)), Vector3(end.x, 0, end.y))
	var mist := village.get_node_or_null("Bodennebel") as GPUParticles3D
	if mist:
		mist.amount = 7
		var fog_quad := mist.draw_pass_1.duplicate() as QuadMesh
		var fog_material := fog_quad.material.duplicate() as StandardMaterial3D
		fog_material.proximity_fade_enabled = true
		fog_material.proximity_fade_distance = 0.85
		fog_quad.material = fog_material
		mist.draw_pass_1 = fog_quad
		mist.position = Vector3(-19.5, 0.22, -10.0)


## Länge des Gangs in Metern.
static func length() -> float:
	var total := 0.0
	for i in POINTS.size() - 1:
		total += POINTS[i].distance_to(POINTS[i + 1])
	return total
