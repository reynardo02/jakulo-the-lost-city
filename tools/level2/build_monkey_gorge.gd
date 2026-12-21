extends SceneTree
## Neuer Anfang von Level 2 (Akt-1-Plan, Pauls Wunsch vom 17.12.): ein kurzer Dschungelpfad,
## dann die Affenschlucht, dann der bisherige Weg zu den Krokodilen und zum Dorf.
##   godot --headless --path . -s res://tools/level2/build_monkey_gorge.gd
## Pfad und Schlucht werden bei jedem Lauf neu erzeugt.
##
## Die Affenschlucht (z = GORGE_END .. GORGE_START) ist ein schmaler Felsgang voller schlafender
## Affen. Man muss geduckt schleichen, über knackende Äste und eine Pfütze springen, ohne neben
## einem Affen zu landen.
##
## Der Weg führt wie im Rest des Levels nach -Z. Der alte Levelstart lag bei z = 2.

const L2 := "res://scenes/level_2.tscn"

const PATH_START := 112.0                     # Levelstart: Dschungelpfad z 112 .. 80,5
const GORGE_START := 80.5                     # Eingang der Schlucht
const GORGE_END := 6.0                        # Anschluss an den alten Levelanfang
const GORGE_TEMPO := 2.0                      # Affen hier werfen schneller (Paul, 17.12.: noch schneller)
const GORGE_LEAD := 0.9                       # Affen halten vor: geradeaus Wegrennen hilft nicht
const GORGE_THREAT := 1.8                     # kurzes Drohen, dann gleich der erste Stein
const HALF := 5.0                             # halbe begehbare Breite der Schlucht

const GROUND := "res://assets/terrain/ground_straight.glb"   # Grasboden wie am alten Levelanfang
const ROCK := "res://assets/props/gorge_cliff.glb"          # Meshy-Sandsteinfels (realistischer als cave_wall_rock)
const BOULDER := "res://assets/nature/jungle_boulder.glb"   # Meshy-Granitbrocken mit Moos
const ROCK_PLANTS := "res://assets/nature/rock_plants.glb"
const BRANCH := "res://assets/elements/Meshy_AI_Mossy_Fallen_Branch_1026211759_texture.glb"
const MONKEY := "res://assets/level3/monkey/monkey_rigged.glb"
const MONKEY_SCALE := 0.9
const FERN := "res://assets/nature/fern_large.glb"
const PALM := "res://assets/nature/palm.glb"

var level: Node3D
var _boxes := {}
var _coins := 0
var _rock_mat: StandardMaterial3D


func _initialize() -> void:
	_build.call_deferred()


func _build() -> void:
	await process_frame
	level = (load(L2) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_MAIN) as Node3D
	root.add_child(level)
	for old_name in ["Dschungelpfad", "Affenschlucht"]:
		var old := level.get_node_or_null(old_name)
		if old:
			level.remove_child(old)
			old.free()
	# Die alte Startwand von Level 2 versperrt jetzt den Weg aus der Schlucht
	var start_wall := level.get_node_or_null("Spielgrenze/Start")
	if start_wall:
		start_wall.get_parent().remove_child(start_wall)
		start_wall.free()
	_path()
	_gorge()
	# Spieler startet am Anfang des Pfads, Blick nach -Z
	(level.get_node("Player") as Node3D).position = Vector3(0, 0.3, PATH_START - 4.0)
	_save(level, L2)
	print("Level 2 gespeichert")
	quit()


func _save(scene: Node, path: String) -> void:
	var uid := ResourceLoader.get_resource_uid(path)
	var packed := PackedScene.new()
	var err := packed.pack(scene)
	assert(err == OK)
	ResourceSaver.save(packed, path)
	if uid != ResourceUID.INVALID_ID:
		ResourceSaver.set_uid(path, uid)


# ---------- Hilfen (wie tools/level3/build_level_3.gd) ----------

func _own(node: Node, parent: Node) -> Node:
	parent.add_child(node)
	node.owner = level
	return node


func _node(type_name: String, node_name: String, parent: Node, pos := Vector3.ZERO) -> Node:
	var node: Node = ClassDB.instantiate(type_name)
	node.name = node_name
	if node is Node3D:
		(node as Node3D).position = pos
	return _own(node, parent)


func _scene(path: String, node_name: String, parent: Node, pos := Vector3.ZERO, yaw := 0.0) -> Node3D:
	var node := (load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	node.name = node_name
	node.position = pos
	node.rotation.y = yaw
	return _own(node, parent) as Node3D


func _box(path: String) -> AABB:
	if _boxes.has(path):
		return _boxes[path]
	var probe := (load(path) as PackedScene).instantiate() as Node3D
	root.add_child(probe)
	var box := AABB()
	var first := true
	for m in probe.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
		box = b if first else box.merge(b)
		first = false
	probe.free()
	_boxes[path] = box
	return box


## Modell in einem Halter, Unterkante auf dem Halter. `size` ist (Breite x, Höhe y, Tiefe z) in
## Metern; eine 0 übernimmt den Maßstab der Höhe (gleichmäßig skaliert).
func _model(path: String, parent: Node, node_name: String, pos: Vector3, size: Vector3,
		yaw := 0.0, strip := true) -> Node3D:
	var holder := _node("Node3D", node_name, parent, pos) as Node3D
	holder.rotation.y = yaw
	if strip:
		holder.set_script(load("res://scripts/strip_collision.gd"))
	var box := _box(path)
	var ky := size.y / maxf(box.size.y, 0.001)
	var k := Vector3(size.x / box.size.x if size.x > 0 else ky, ky, size.z / box.size.z if size.z > 0 else ky)
	var model := _scene(path, "Model", holder)
	model.scale = k
	var c := box.get_center()
	model.position = Vector3(-c.x * k.x, -box.position.y * k.y, -c.z * k.z)
	return holder


func _box_body(node_name: String, parent: Node, center: Vector3, size: Vector3, yaw := 0.0) -> StaticBody3D:
	var body := _node("StaticBody3D", node_name, parent, center) as StaticBody3D
	body.rotation.y = yaw
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	_own(shape, body)
	return body


func _area(script_path: String, node_name: String, parent: Node, pos: Vector3, size: Vector3,
		offset := Vector3.ZERO) -> Area3D:
	var area := _node("Area3D", node_name, parent, pos) as Area3D
	area.collision_layer = 0
	area.collision_mask = 2
	if script_path != "":
		area.set_script(load(script_path))
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	shape.position = offset
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	_own(shape, area)
	return area


func _hint(node_name: String, parent: Node, pos: Vector3, text: String, action := "", size := Vector3(12, 3, 2)) -> void:
	var hint := _area("res://scripts/hint_zone.gd", node_name, parent, pos, size, Vector3(0, 1.5, 0))
	hint.set("hint", text)
	hint.set("action", action)


func _checkpoint(id: String, parent: Node, pos: Vector3) -> void:
	var cp := _scene("res://scenes/checkpoint.tscn", "Checkpoint_" + id, parent, pos)
	cp.set("checkpoint_id", id)


func _coin(parent: Node, pos: Vector3) -> void:
	_coins += 1
	var coin := _scene("res://scenes/coin.tscn", "Muenze%d" % _coins, parent, pos)
	coin.scale = Vector3.ONE * 2.0


## Schlafender Affe; yaw dreht ihn zum Weg hin (0 = Blick nach +z).
func _sleeper(parent: Node, node_name: String, pos: Vector3, yaw: float, hear: float) -> Node3D:
	var monkey := _node("Node3D", node_name, parent, pos) as Node3D
	monkey.rotation.y = yaw
	monkey.set_script(load("res://scripts/sleeping_monkey.gd"))
	monkey.set("hear_radius", hear)
	monkey.set("throw_range", 14.0)
	monkey.set("tempo", GORGE_TEMPO)
	monkey.set("lead", GORGE_LEAD)
	monkey.set("threat_speed", GORGE_THREAT)
	var holder := _node("Node3D", "Model", monkey) as Node3D
	holder.set_script(load("res://scripts/monkey_animator.gd"))
	holder.set("start_animation", &"sleep")
	var model := _scene(MONKEY, "Monkey", holder)
	model.scale = Vector3.ONE * MONKEY_SCALE
	model.rotation.y = PI   # das Meshy-Modell blickt nach -Z, die Skripte erwarten +Z
	return monkey


## Affe auf einem Felsabsatz an der Wand (side -1 links, +1 rechts), blickt zur Mitte.
func _ledge_sleeper(parent: Node, node_name: String, side: float, z: float, height: float, hear: float) -> void:
	var x := side * (HALF + 0.2)
	var ledge := _box_body(node_name + "_Absatz", parent, Vector3(x, height - 0.35, z), Vector3(2.6, 0.7, 2.6))
	_model(ROCK, ledge, "Fels", Vector3(0, -0.35 - height + 0.2, 0), Vector3(3.0, height + 0.2, 2.8), side * PI / 2.0 + 0.3)
	_sleeper(parent, node_name, Vector3(x - side * 0.3, height, z), -side * PI / 2.0, hear)


## Trockener Ast quer über dem Weg (Länge in x), hell gefärbt. Betreten knackt laut.
func _dry_branch(parent: Node, node_name: String, pos: Vector3, length: float, radius: float) -> void:
	var zone := _area("res://scripts/noise_zone.gd", node_name, parent, pos, Vector3(length, 0.5, 0.7), Vector3(0, 0.25, 0))
	zone.set("message", "Knack!")
	zone.set("noise_radius", radius)
	var box := _box(BRANCH)
	var holder := _node("Node3D", "Model", zone) as Node3D
	var k := length / box.size.x
	var model := _scene(BRANCH, "Ast", holder)
	model.scale = Vector3(k, 0.5, 0.5)
	model.position = Vector3(-box.get_center().x * k, -box.position.y * 0.5, -box.get_center().z * 0.5)
	_paint_dry(model)


## Hell und trocken färben (wie in Level 3 gedacht). Damit die Farbe im Modell gespeichert
## wird, müssen die Kinder der Modell-Instanz bearbeitbar sein.
func _paint_dry(model: Node) -> void:
	# Die Holztextur bleibt sichtbar, wird aber ausgebleicht (graubeige statt moosgrün) und
	# leuchtet ganz leicht, damit man den Ast im Schatten der Schlucht noch erkennt.
	level.set_editable_instance(model, true)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var source := (mi as MeshInstance3D).mesh.surface_get_material(0) as BaseMaterial3D
		var dry := StandardMaterial3D.new()
		if source and source.albedo_texture:
			dry.albedo_texture = source.albedo_texture
			dry.normal_enabled = source.normal_enabled
			dry.normal_texture = source.normal_texture
		dry.albedo_color = Color(1.0, 0.86, 0.66)
		dry.roughness = 1.0
		dry.emission_enabled = true
		dry.emission = Color(0.42, 0.36, 0.26)
		dry.emission_energy_multiplier = 0.35
		(mi as MeshInstance3D).material_override = dry


# ---------- Dschungelpfad ----------

const JUNGLE_BOX := "res://assets/terrain/Meshy_AI_Verdant_Jungle_Cube_1025140322_texture.glb"
const TREE := "res://assets/nature/jungle/giant_tree.glb"
const BANANA := "res://assets/nature/banana_plant.glb"


## Kurzer Pfad durch dichten Dschungel bis zum Eingang der Schlucht. Seiten und Ende sind
## Dschungelwürfel wie im Rest von Level 2 (mit eigener Kollision).
func _path() -> void:
	var p := _node("Node3D", "Dschungelpfad", level) as Node3D
	level.move_child(p, level.get_node("Umgebung").get_index() + 1)
	var floor_node := _node("Node3D", "Boden", p) as Node3D
	floor_node.set_script(load("res://scripts/grass_field.gd"))
	floor_node.set("blades_per_m2", 20.0)
	floor_node.set("random_seed", 2413)
	floor_node.set("clearing", Rect2(-7.3, 92.4, 5.2, 7.6))
	floor_node.set("worn_paths", [Vector4(0, 113, -0.65, 103), Vector4(-0.65, 103, 0.55, 92), Vector4(0.55, 92, 0, 81)] as Array[Vector4])
	floor_node.set("path_half_width", 0.85)
	floor_node.set("path_opacity", 0.32)
	floor_node.set("path_grass_retention", 0.32)
	var z := GORGE_START + 3.5
	while z < PATH_START + 6.0:
		for x in [-6.0, -2.0, 2.0, 6.0]:
			_scene(GROUND, "Boden_%d_%d" % [int(x), int(z)], floor_node, Vector3(x, 0, z))
		z += 4.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1712
	var walls := _node("Node3D", "Dschungelwand", p) as Node3D
	# links und rechts: der Pfad schwingt leicht, die Würfel stehen versetzt
	var i := 0
	z = GORGE_START + 2.0
	while z < PATH_START + 4.0:
		for side: float in [-1.0, 1.0]:
			var box := _scene(JUNGLE_BOX, "Wuerfel%d" % i, walls, Vector3(side * rng.randf_range(4.6, 5.4), -1.2, z))
			if side < 0 and z >= 94 and z < 104:
				box.position.x = -9.75 if z < 96 else (-9.35 if z < 101 else -6.6)
			box.scale = Vector3(1, rng.randf_range(2.0, 2.6), 1)
			box.rotation.y = rng.randf() * TAU
			i += 1
		z += 4.0
	for x in [-6.0, -2.0, 2.0, 6.0]:
		var box := _scene(JUNGLE_BOX, "Wuerfel%d" % i, walls, Vector3(x, -1.2, PATH_START + 4.0))
		box.scale = Vector3(1, 2.5, 1)
		i += 1
	# eine unsichtbare Wand hinten, falls man über die Würfel springt
	_box_body("Ende", p, Vector3(0, 6, PATH_START + 5.5), Vector3(16, 12, 1))
	_box_body("SeiteLinks", p, Vector3(-6.5, 6, (GORGE_START + PATH_START) / 2.0 + 2.0), Vector3(1, 12, PATH_START - GORGE_START + 4.0))
	_box_body("SeiteRechts", p, Vector3(6.5, 6, (GORGE_START + PATH_START) / 2.0 + 2.0), Vector3(1, 12, PATH_START - GORGE_START + 4.0))
	# Bäume und Pflanzen
	var deco := _node("Node3D", "Deko", p) as Node3D
	for k in 6:
		var side := -1.0 if k % 2 == 0 else 1.0
		_model(TREE, deco, "Baum%d" % k, Vector3(side * rng.randf_range(8.0, 11.0), 0, GORGE_START + 5.0 + k * 5.5),
			Vector3(0, rng.randf_range(12.0, 16.0), 0), rng.randf() * TAU)
	z = GORGE_START + 4.0
	i = 0
	while z < PATH_START:
		var side := -1.0 if i % 2 == 0 else 1.0
		var path := FERN if i % 3 != 0 else BANANA
		_model(path, deco, "Pflanze%d" % i, Vector3(side * rng.randf_range(2.8, 3.8), 0, z),
			Vector3(0, rng.randf_range(0.8, 1.6), 0), rng.randf() * TAU)
		z += rng.randf_range(2.0, 3.5)
		i += 1
	_hint("HinweisPfad", p, Vector3(0, 0, GORGE_START + 6.0),
		"Vorne wird es eng. Hörst du das Schnarchen?\nGeduckt schleichen: %s", "crouch")


# ---------- Die Affenschlucht ----------

func _gorge() -> void:
	# Die Dschungelwand hinter dem alten Levelstart (z = 9) versperrt jetzt den Ausgang
	for box in level.get_node("Umgebung/Jungle").get_children():
		if box is Node3D and box.name.begins_with("junglebox") and box.position.z > 7.5 and absf(box.position.x) < 6.0:
			box.get_parent().remove_child(box)
			box.free()
	var g := _node("Node3D", "Affenschlucht", level) as Node3D
	level.move_child(g, level.get_node("Umgebung").get_index() + 1)
	_floor(g)
	_walls(g)
	# Kein Sprinten in der Schlucht (Paul, 17.12.): durchrennen soll nicht alle Steine umgehen
	var no_sprint := _area("res://scripts/no_sprint_zone.gd", "KeinSprint", g, Vector3(0, 0, (GORGE_START + GORGE_END) / 2.0),
		Vector3(HALF * 2.0 + 2.0, 6.0, GORGE_START - GORGE_END), Vector3(0, 3.0, 0))
	no_sprint.set("message", "In der Affenschlucht kannst du nicht sprinten - zu eng und zu laut.")
	_monkeys(g)
	_dressing(g)


func _floor(g: Node3D) -> void:
	var floor_node := _node("Node3D", "Boden", g) as Node3D
	floor_node.set_script(load("res://scripts/grass_field.gd"))
	floor_node.set("blades_per_m2", 14.0)
	floor_node.set("random_seed", 2412)
	# wie die Jaguar-Lichtung in Level 1: fleckige Grasfarbe, Halme wie der Boden beleuchtet
	floor_node.set("color_variation", 1.0)
	floor_node.set("up_normal_blend", 0.65)
	floor_node.set("flowers_per_m2", 0.12)
	var puddle_z := 31.0
	# schlammiger Rand um die Pfütze: dort wächst kein Gras (ausgetretener "Pfad" quer)
	floor_node.set("worn_paths", [Vector4(-HALF - 1.0, puddle_z, HALF + 1.0, puddle_z)] as Array[Vector4])
	floor_node.set("path_half_width", 1.75)
	floor_node.set("path_opacity", 0.9)
	# Grasboden (4 x 4 m) wie am alten Levelanfang; dessen Kacheln bei z = 4 schließen an
	var z := GORGE_END + 2.0
	while z < GORGE_START + 2.0:
		for x in [-6.0, -2.0, 2.0, 6.0]:
			_scene(GROUND, "Boden_%d_%d" % [int(x), int(z)], floor_node, Vector3(x, 0, z))
		z += 4.0
	# Pfütze quer über den Weg: unregelmäßiger Rand, spiegelndes Schlammwasser, platscht laut
	var water := MeshInstance3D.new()
	water.name = "Pfuetze"
	water.mesh = _puddle_mesh(HALF + 0.8, 1.4, 7)
	water.position = Vector3(0, 0.04, puddle_z)
	_own(water, g)
	var splash := _area("res://scripts/noise_zone.gd", "Pfuetze_Platschen", g, Vector3(0, 0.0, puddle_z), Vector3(HALF * 2.0 + 1.0, 0.8, 2.6))
	splash.set("once", false)
	splash.set("noise_radius", 10.0)
	splash.set("pitch", 1.3)
	splash.set("message", "Platsch!")
	splash.set_meta("footstep_surface", "water")


## Flache Wasserfläche mit welligem Rand (fast rechteckig, damit die Platsch-Zone passt).
func _puddle_mesh(half_x: float, half_z: float, seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 48
	var rim: Array[Vector3] = []
	var wobble: Array[float] = []
	for i in steps:
		wobble.append(rng.randf_range(0.86, 1.08))
	for i in steps:
		var a := TAU * i / steps
		var c := cos(a)
		var s := sin(a)
		# Superellipse (n = 4): breite, flache Form quer über den Weg
		var r := pow(pow(absf(c), 4.0) + pow(absf(s), 4.0), -0.25)
		var w := (wobble[i] + wobble[(i + 1) % steps] + wobble[i - 1]) / 3.0   # weich
		rim.append(Vector3(c * r * half_x * w, 0, s * r * half_z * w))
	st.set_normal(Vector3.UP)
	for i in steps:
		var a := rim[i]
		var b := rim[(i + 1) % steps]
		for p in [Vector3.ZERO, b, a]:
			st.set_uv(Vector2(p.x, p.z) * 0.25)
			st.add_vertex(p)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.11, 0.1, 0.06)    # schlammiges Wasser
	mat.roughness = 0.04
	mat.metallic = 0.15
	mat.metallic_specular = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	return mesh


## Felswände links und rechts: große Felsbrocken (sichtbar) und eine glatte Kollisionswand.
func _walls(g: Node3D) -> void:
	var walls := _node("Node3D", "Waende", g) as Node3D
	var length := GORGE_START - GORGE_END + 2.0
	var mid := (GORGE_START + GORGE_END) / 2.0
	for side: float in [-1.0, 1.0]:
		var label := "Links" if side < 0 else "Rechts"
		_box_body("Wand" + label, walls, Vector3(side * (HALF + 1.0), 6.0, mid), Vector3(2.0, 12.0, length))
		var rng := RandomNumberGenerator.new()
		rng.seed = 4711 if side < 0 else 815
		var z := GORGE_END - 2.0
		var i := 0
		while z < GORGE_START + 3.0:
			var w := rng.randf_range(5.5, 7.5)
			var h := rng.randf_range(6.5, 9.0)
			var d := rng.randf_range(3.5, 5.0)
			var x := side * (HALF + 0.6 + d * 0.35 + rng.randf_range(0.0, 0.5))
			var yaw := side * PI / 2.0 + rng.randf_range(-0.25, 0.25)
			_model(ROCK, walls, "Fels%s%d" % [label, i], Vector3(x, -0.3, z), Vector3(w, h, d), yaw)
			# obere Reihe zurückgesetzt: die Schlucht wirkt tiefer
			if i % 2 == 0:
				_model(ROCK, walls, "FelsOben%s%d" % [label, i], Vector3(x + side * 2.5, h - 1.5, z + 1.5),
					Vector3(w, rng.randf_range(3.0, 5.0), d), yaw + 0.4)
			z += w * 0.6
			i += 1
	# Eingang und Ausgang: je ein Felsrahmen, damit die Schlucht nicht offen aufhört
	for end in [[GORGE_START + 1.0, "Eingang"], [GORGE_END - 1.0, "Ausgang"]]:
		for side: float in [-1.0, 1.0]:
			_model(ROCK, walls, "%s%s" % [end[1], "Links" if side < 0 else "Rechts"],
				Vector3(side * (HALF + 3.5), -0.3, end[0]), Vector3(5.0, 10.0, 4.0), side * 0.4)


func _monkeys(g: Node3D) -> void:
	var m := _node("Node3D", "Affen", g) as Node3D
	var e := -PI / 2.0   # Blick nach +x (zum Weg, wenn der Affe links sitzt)
	var w := PI / 2.0    # Blick nach -x

	_hint("HinweisSchlucht", g, Vector3(0, 0, GORGE_START - 1.0),
		"Die Affenschlucht. Überall schlafen Affen.\nGeduckt schleichen (%s) – nicht rennen, nicht platschen.", "crouch")

	# Abschnitt A: ein enger Durchgang zwischen zwei Affen, dann ein Felsbrocken mitten im Weg
	_sleeper(m, "Affe01", Vector3(-3.2, 0, 73.0), w, 5.5)
	_sleeper(m, "Affe02", Vector3(3.2, 0, 69.5), e, 5.5)
	var boulder := _box_body("Brocken1", g, Vector3(0, 0.8, 63.5), Vector3(2.6, 1.6, 2.2))
	_model(BOULDER, boulder, "Model", Vector3(0, -0.8, 0), Vector3(3.0, 1.9, 2.6), 0.6)
	_sleeper(m, "Affe03", Vector3(-4.2, 0, 60.0), w, 5.0)
	_ledge_sleeper(m, "Affe04", 1.0, 62.0, 2.2, 6.0)
	_coin(g, Vector3(0, 2.6, 63.5))   # auf dem Brocken: Hochspringen ist laut

	# Abschnitt B: ein langer trockener Ast quer durch die ganze Schlucht. Drüberspringen,
	# aber nicht neben einem Affen landen.
	_hint("HinweisAst", g, Vector3(0, 0, 57.5), "Ein trockener Ast quer über den Weg.\nIn der Mitte drüberspringen, weit weg von den Affen.", "")
	_dry_branch(g, "TrockenerAst1", Vector3(0, 0, 54.5), HALF * 2.0, 9.0)
	_sleeper(m, "Affe05", Vector3(-4.3, 0, 49.5), w, 5.0)
	_sleeper(m, "Affe06", Vector3(4.3, 0, 46.5), e, 5.0)
	_coin(g, Vector3(-3.6, 1.0, 44.5))
	_checkpoint("l2_schlucht", g, Vector3(0, 0, 41.0))

	# Abschnitt C: Pfütze (z 29,7 .. 32,3) – drüberspringen. Landung leise genug weg von Affe08.
	_sleeper(m, "Affe07", Vector3(-4.0, 0, 36.5), w, 5.5)
	_ledge_sleeper(m, "Affe08", -1.0, 27.0, 2.4, 6.0)
	_sleeper(m, "Affe09", Vector3(4.3, 0, 24.0), e, 5.0)
	_coin(g, Vector3(3.5, 1.0, 34.5))

	# Abschnitt D: die Bande. Affen zu beiden Seiten und ein Ast in der Mitte, den man
	# umgehen muss – direkt an den Affen vorbei, nur geduckt.
	_hint("HinweisBande", g, Vector3(0, 0, 21.5), "Eine ganze Bande. Um den Ast herum, ganz leise.", "")
	_sleeper(m, "Affe10", Vector3(-3.4, 0, 18.5), w, 5.5)
	_sleeper(m, "Affe11", Vector3(3.4, 0, 16.0), e, 5.5)
	_dry_branch(g, "TrockenerAst2", Vector3(0, 0, 14.5), 3.0, 8.0)
	_sleeper(m, "Affe12", Vector3(-3.4, 0, 12.0), w, 5.5)
	_sleeper(m, "Affe13", Vector3(3.4, 0, 9.5), e, 5.5)
	_ledge_sleeper(m, "Affe14", 1.0, 20.5, 2.6, 6.5)
	_ledge_sleeper(m, "Affe15", -1.0, 9.0, 2.6, 6.5)
	_coin(g, Vector3(0, 1.0, 11.0))


func _dressing(g: Node3D) -> void:
	var d := _node("Node3D", "Deko", g) as Node3D
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	# Farne und Felspflanzen am Wandfuß
	var z := GORGE_END + 1.0
	var i := 0
	while z < GORGE_START:
		var side := -1.0 if i % 2 == 0 else 1.0
		var path := FERN if i % 3 != 0 else BOULDER   # kleine Granitbrocken statt Low-Poly-Steine
		_model(path, d, "Pflanze%d" % i, Vector3(side * rng.randf_range(HALF - 0.4, HALF + 0.2), 0, z),
			Vector3(0, rng.randf_range(0.6, 1.1), 0), rng.randf() * TAU)
		z += rng.randf_range(2.5, 4.5)
		i += 1
	# Palmen oben am Schluchtrand
	for k in 6:
		var side := -1.0 if k % 2 == 0 else 1.0
		_model(PALM, d, "Palme%d" % k, Vector3(side * rng.randf_range(9.0, 12.0), 0.0, GORGE_END + 8.0 + k * 12.0),
			Vector3(0, rng.randf_range(7.0, 9.0), 0), rng.randf() * TAU)
