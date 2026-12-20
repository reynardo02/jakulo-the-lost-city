extends SceneTree
## Baut scenes/level3/rescue_paths.tscn: Baros Käfig in der Krone, den geheimen Pfad zum Dorf
## (linke Felswand, Pfeilfallen) und den Gaspfad (rechte Felswand). Die Szene hängt als Knoten
## "Ausbau" in scenes/level_3.tscn, die Logik steht in scripts/level_3_rescue.gd.
## Aufruf:
##   godot --headless --path . -s res://tools/level3/build_rescue_paths.gd
##
## Koordinaten sind die von level_3.tscn (die Szene liegt dort im Ursprung):
##   Baum bei (0, -131), Kronenspitze 4 x 4 m bei (0, 18, -126.2), Lichtung x -22 .. 22.
##   Geheimer Pfad: Lücke in der linken Felswand bei z -132.4, dann drei Gänge:
##     A nach Westen bis x -44, B nach Süden (−z) bis z -152.4, C nach Westen bis x -64,
##     an dessen Ende eine Nische nach Norden mit dem Portal. Am Ende jedes Gangs steht eine
##     Pfeilfalle, die dem Spieler entgegenschießt.
##   Gaspfad: Lücke in der rechten Felswand bei z -146.2, Gang nach Osten bis x 46, dahinter
##     eine Grotte mit Münzen.

const OUT := "res://scenes/level3/rescue_paths.tscn"

const GROUND := "res://assets/terrain/ground_straight.glb"
const WALL := "res://scenes/level3/cliff_wall.tscn"   # Meshy-Felswand, 4,7 x 8 m, Felsseite +z
const CAGE := "res://assets/village/cage.glb"
const PUMA := "res://assets/animals/puma.glb"
const HEAD := "res://assets/ruins/statue_head.glb"
const PEDESTAL := "res://assets/ruins/ruin_pedestal.glb"
const VINE := "res://assets/nature/liana_long.glb"
const BUSH := "res://assets/nature/jungle/jungle_bush_dense.glb"
const FERN := "res://assets/nature/fern_large.glb"
const CHEST := "res://assets/props/field_chest.glb"
const BOULDER := "res://assets/nature/jungle_boulder.glb"
const MUSHROOMS := "res://assets/deco/mushrooms.glb"
const PORTAL := "res://scenes/ruins/magic_portal.tscn"
const NEXT := "res://scenes/forgotten_temple.tscn"   # Weg ins Dorf führt durch den Vergessenen Tempel

const SECRET_Z := -132.4
const A_END := -44.0
const B_END := -152.4
const C_END := -64.0
const NICHE_Z := -144.4   # Ende der Nische (sie geht von Gang C nach +z, 6 m tief)
const GAS_Z := -146.2
const GAS_END := 46.0
const HALF := 2.2          # halbe Gangbreite
const CAGE_POS := Vector3(4.4, 18.0, -125.6)

var level: Node3D
var _boxes := {}
var _i := 0
var _coins := 0
var _rock: StandardMaterial3D
var _wood: StandardMaterial3D
var _soil: StandardMaterial3D


func _initialize() -> void:
	_build.call_deferred()


func _build() -> void:
	await process_frame
	level = Node3D.new()
	level.name = "Ausbau"
	level.set_script(load("res://scripts/level_3_rescue.gd"))
	_rock = _mat(Color(0.42, 0.4, 0.36))
	_wood = _mat(Color(0.36, 0.25, 0.15))
	_soil = _mat(Color(0.2, 0.17, 0.12))
	_cage()
	_baro()
	_secret_path()
	_gas_path()
	_cutscenes()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	_save(level, OUT)
	level.free()
	print("Gespeichert: ", OUT)
	quit()


func _save(scene: Node, path: String) -> void:
	var uid := ResourceLoader.get_resource_uid(path) if ResourceLoader.exists(path) else ResourceUID.INVALID_ID
	var packed := PackedScene.new()
	var err := packed.pack(scene)
	assert(err == OK)
	ResourceSaver.save(packed, path)
	if uid != ResourceUID.INVALID_ID:
		ResourceSaver.set_uid(path, uid)


# ---------- Hilfen (wie tools/green_path/build_green_path.gd) ----------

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


## Modell in einem Halter, Unterkante auf dem Halter, Höhe `height` m.
func _model(path: String, parent: Node, node_name: String, pos: Vector3, height: float,
		yaw := 0.0, strip := true) -> Node3D:
	var holder := _node("Node3D", node_name, parent, pos) as Node3D
	holder.rotation.y = yaw
	if strip:
		holder.set_script(load("res://scripts/strip_collision.gd"))
	var box := _box(path)
	var k := height / maxf(box.size.y, 0.001)
	var model := _scene(path, "Model", holder)
	model.scale = Vector3.ONE * k
	var c := box.get_center()
	model.position = Vector3(-c.x * k, -box.position.y * k, -c.z * k)
	return holder


func _deco(path: String, parent: Node, pos: Vector3, height: float, yaw := 0.0) -> Node3D:
	_i += 1
	return _model(path, parent, "%s%d" % [path.get_file().get_basename().capitalize().replace(" ", ""), _i],
		pos, height, yaw)


func _box_body(node_name: String, parent: Node, center: Vector3, size: Vector3, material: Material = null) -> StaticBody3D:
	var body := _node("StaticBody3D", node_name, parent, center) as StaticBody3D
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	_own(shape, body)
	if material:
		var mesh := BoxMesh.new()
		mesh.size = size
		mesh.material = material
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = mesh
		_own(mi, body)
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


func _hint(node_name: String, parent: Node, pos: Vector3, text: String, action := "", size := Vector3(4, 3, 3)) -> void:
	var hint := _area("res://scripts/hint_zone.gd", node_name, parent, pos, size, Vector3(0, 1.5, 0))
	hint.set("hint", text)
	hint.set("action", action)


func _checkpoint(id: String, parent: Node, pos: Vector3, yaw := 0.0) -> void:
	var cp := _scene("res://scenes/checkpoint.tscn", "Checkpoint_" + id, parent, pos, yaw)
	cp.set("checkpoint_id", id)


func _coin(parent: Node, pos: Vector3) -> void:
	_coins += 1
	var coin := _scene("res://scenes/coin.tscn", "Muenze%d" % _coins, parent, pos)
	coin.scale = Vector3.ONE * 2.0


func _note(note_id: String, parent: Node, pos: Vector3) -> void:
	var note := _scene("res://scenes/note_trigger.tscn", "Notiz_" + note_id, parent, pos)
	note.set("note_id", note_id)


func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	return m


func _puma(parent: Node, scale: float) -> void:
	# Wie im Grünen Pfad: Füße des GLB bei y = -0,525 (Maßstab 1)
	var model := _scene(PUMA, "Model", parent)
	model.scale = Vector3.ONE * scale
	model.position = Vector3(0, 0.525 * scale, 0)


# ---------- Käfig in der Krone ----------

func _cage() -> void:
	# Ast neben der Kronenspitze, auf dem der Käfig steht
	_box_body("KaefigAst", level, Vector3(3.9, 17.75, -125.6), Vector3(4.2, 0.5, 3.4), _wood)
	var prop := MeshInstance3D.new()
	prop.name = "KaefigAstStuetze"
	var prop_mesh := BoxMesh.new()
	prop_mesh.size = Vector3(0.7, 0.7, 5.4)
	prop_mesh.material = _wood
	prop.mesh = prop_mesh
	_own(prop, level)
	prop.position = Vector3(2.6, 16.6, -128.2)
	prop.rotation = Vector3(0.35, -0.45, 0)

	var cage := _node("Node3D", "Kaefig", level, CAGE_POS) as Node3D
	cage.rotation.y = -PI / 2.0     # Tür (lokal +z) zeigt zur Kronenspitze (−x)
	var model := _scene(CAGE, "Model", cage)
	model.scale = Vector3.ONE * 1.5
	model.position = Vector3(0, 1.27, 0)
	_box_body("Body", cage, Vector3(0, 1.4, 0), Vector3(2.7, 2.8, 2.7))
	# Seil vom Käfigdach hinauf in die Krone
	var rope := MeshInstance3D.new()
	rope.name = "Seil"
	var rope_mesh := CylinderMesh.new()
	rope_mesh.top_radius = 0.04
	rope_mesh.bottom_radius = 0.04
	rope_mesh.height = 9.0
	rope_mesh.material = _mat(Color(0.5, 0.42, 0.28))
	rope.mesh = rope_mesh
	_own(rope, cage)
	rope.position = Vector3(0, 2.7 + 4.5, 0)
	var caged := _node("Node3D", "BaroImKaefig", cage, Vector3(0, 0.12, 0)) as Node3D
	caged.set_script(load("res://scripts/baro.gd"))
	_puma(caged, 1.1)   # Kopf (+z) zur Tür, also zum Spieler
	var talk := _area("res://scripts/talk_zone.gd", "Riegel", cage, Vector3.ZERO, Vector3(5.2, 3.0, 5.2), Vector3(0, 1.5, 0))
	talk.set("prompt", "Käfig öffnen")


# ---------- Baro und seine Plätze ----------

func _baro() -> void:
	var baro := _node("Node3D", "Baro", level, Vector3(2.5, 0, -141)) as Node3D
	baro.set_script(load("res://scripts/baro.gd"))
	_puma(baro, 1.4)
	var spots := _node("Node3D", "BaroPlaetze", level)
	for entry in [
			["Ausstieg", Vector3(1.0, 18.0, -125.2)],
			["Sprungziel", Vector3(-3.0, 0.0, -121.5)],
			["Baumfuss", Vector3(-2.5, 0.0, -141.5)],
			["Vorhang", Vector3(-19.4, 0.0, SECRET_Z + 1.2)],
			["VorhangBlick", Vector3(-12.0, 0.0, -138.0)],
			["PfadInnen", Vector3(-30.0, 0.0, SECRET_Z)],
			# an der Ostseite der Nische, Blick hinaus in Gang C (Kopf frei, nicht vor dem Portal)
			["Ende", Vector3(C_END + 1.5, 0.0, NICHE_Z - 3.6)],
			["EndeBlick", Vector3(C_END + 1.5, 0.0, B_END - 8.0)]]:
		_node("Marker3D", entry[0], spots, entry[1])
	var start := _node("Marker3D", "SpielerBaumfuss", spots, Vector3(0, 0.3, -142)) as Node3D
	start.rotation.y = 0.0
	var crown := _node("Marker3D", "KronenStart", level, Vector3(-0.8, 18.3, -126.6)) as Node3D
	crown.rotation.y = -PI / 2.0


# ---------- Geheimer Pfad ----------

## Boden aus Kacheln (4 m) über ein Rechteck von a nach b (x, z jeweils Mitte der Kacheln).
func _floor(parent: Node, prefix: String, from: Vector2, to: Vector2) -> void:
	var nx := int(round(absf(to.x - from.x) / 4.0))
	var nz := int(round(absf(to.y - from.y) / 4.0))
	for ix in nx + 1:
		for iz in nz + 1:
			var x := from.x + signf(to.x - from.x) * 4.0 * ix
			var z := from.y + signf(to.y - from.y) * 4.0 * iz
			_scene(GROUND, "%s_%d_%d" % [prefix, int(-x), int(-z)], parent, Vector3(x, 0, z))


## Felswand von a nach b (Bodenpunkte), Modelle alle 4 m plus eine Kollisionsbox. Die
## Felsseite des Modells (lokal +z) zeigt zu `inside`, also in den Gang.
func _wall(parent: Node, node_name: String, a: Vector2, b: Vector2, inside: Vector2) -> void:
	var d := b - a
	var length := d.length()
	var yaw := atan2(-d.y, d.x)   # Modell-x entlang der Wand
	var front := Vector2(sin(yaw), cos(yaw))
	var face_yaw := yaw if front.dot(inside - (a + b) / 2.0) > 0.0 else yaw + PI
	var n := maxi(1, int(ceil(length / 4.0)))
	for k in n:
		var t := (k + 0.5) / n
		var p := a.lerp(b, t)
		var wall := _scene(WALL, "%s%d" % [node_name, k], parent, Vector3(p.x, 0, p.y), face_yaw)
		if k % 2 == 1:
			wall.scale = Vector3(-1, 1, 1)   # gespiegelt, damit sich die Platten nicht sichtbar wiederholen
	var mid := (a + b) / 2.0
	var body := _box_body(node_name + "Kollision", parent, Vector3(mid.x, 4.0, mid.y), Vector3(length + 1.0, 8.0, 1.2))
	body.rotation.y = yaw
	# Erdstreifen am Wandfuß: deckt die Fuge zwischen Bodenkacheln und Fels ab (keine Kollision)
	var strip := MeshInstance3D.new()
	strip.name = node_name + "Fuss"
	var strip_mesh := BoxMesh.new()
	strip_mesh.size = Vector3(length + 0.6, 0.3, 2.0)
	strip_mesh.material = _soil
	strip.mesh = strip_mesh
	_own(strip, parent)
	strip.position = Vector3(mid.x, -0.13, mid.y)
	strip.rotation.y = yaw


func _trap(parent: Node, node_name: String, pos: Vector3, facing: Vector3, interval: float, delay: float) -> void:
	var trap := _node("Node3D", node_name, parent, pos) as Node3D
	trap.set_script(load("res://scripts/dart_trap.gd"))
	# Schussrichtung ist lokal −z: zur Gasse drehen
	trap.rotation.y = atan2(-facing.x, -facing.z)
	trap.set("interval", interval)
	trap.set("start_delay", delay)
	trap.set("range", 22.0)
	trap.set("active", false)
	_model(PEDESTAL, trap, "Sockel", Vector3(0, 0, 0.2), 0.9)
	_model(HEAD, trap, "Kopf", Vector3(0, 0.85, 0.15), 1.1, PI)


func _secret_path() -> void:
	var p := _node("Node3D", "GeheimerPfad", level) as Node3D
	# Ranken vor der Lücke in der Felswand
	var curtain := _node("Node3D", "Ranken", p, Vector3(-22.4, 0, SECRET_Z)) as Node3D
	for k in 7:
		var z := -2.4 + k * 0.8
		_model(VINE, curtain, "Liane%d" % k, Vector3(0.1 * (k % 2), 0, z), 6.5 + 0.6 * (k % 3), k * 0.9)
	_model(BUSH, curtain, "BuschLinks", Vector3(0.6, 0, -1.6), 2.4, 0.4)
	_model(BUSH, curtain, "BuschRechts", Vector3(0.6, 0, 1.5), 2.6, 2.1)
	_model(FERN, curtain, "Farn", Vector3(1.1, 0, 0), 1.6, 1.0)
	_box_body("Sperre", curtain, Vector3(0, 3.0, 0), Vector3(1.0, 6.0, 5.4))
	_area("", "BaroZeigt", p, Vector3(-18.0, 0, SECRET_Z), Vector3(6.0, 4.0, 8.0), Vector3(0, 2, 0))

	# Boden: Gang A (Westen), B (Süden), C (Westen), Nische (Norden)
	_floor(p, "BodenA", Vector2(-24.0, SECRET_Z), Vector2(A_END, SECRET_Z))
	_floor(p, "BodenB", Vector2(A_END, SECRET_Z - 4.0), Vector2(A_END, B_END))
	_floor(p, "BodenC", Vector2(A_END - 4.0, B_END), Vector2(C_END, B_END))
	_floor(p, "BodenNische", Vector2(C_END, B_END + 4.0), Vector2(C_END, B_END + 8.0))

	# Wände (Bodenpunkte der Innenkanten plus halbe Wanddicke)
	var w := HALF + 0.4   # Wandmitte: Fels und Kollision schließen an den Boden an
	var walls := _node("Node3D", "Waende", p)
	var in_a := Vector2(-33.0, SECRET_Z)
	var in_b := Vector2(A_END, -142.4)
	var in_c := Vector2(-54.0, B_END)
	var in_n := Vector2(C_END, NICHE_Z - 2.0)
	_wall(walls, "A_Nord", Vector2(-22.8, SECRET_Z + w), Vector2(A_END - w, SECRET_Z + w), in_a)
	_wall(walls, "A_Sued", Vector2(-22.8, SECRET_Z - w), Vector2(A_END + w, SECRET_Z - w), in_a)
	_wall(walls, "B_West", Vector2(A_END - w, SECRET_Z + w), Vector2(A_END - w, B_END + w), in_b)
	_wall(walls, "B_Ost", Vector2(A_END + w, SECRET_Z - w), Vector2(A_END + w, B_END - w), in_b)
	_wall(walls, "C_Sued", Vector2(A_END + w, B_END - w), Vector2(C_END - w, B_END - w), in_c)
	_wall(walls, "C_Nord", Vector2(A_END - w, B_END + w), Vector2(C_END + w, B_END + w), in_c)
	_wall(walls, "C_West", Vector2(C_END - w, B_END - w), Vector2(C_END - w, NICHE_Z + 0.6), in_n)
	_wall(walls, "Nische_Ost", Vector2(C_END + w, B_END + w), Vector2(C_END + w, NICHE_Z + 0.6), in_n)
	_wall(walls, "Nische_Ende", Vector2(C_END - w, NICHE_Z + 0.6), Vector2(C_END + w, NICHE_Z + 0.6), in_n)

	# Pfeilfallen am Ende jedes Gangs, Blick zurück in den Gang
	var traps := _node("Node3D", "Fallen", p)
	_trap(traps, "FalleA", Vector3(A_END - 1.2, 0, SECRET_Z), Vector3(1, 0, 0), 1.4, 0.0)
	_trap(traps, "FalleB", Vector3(A_END, 0, B_END - 1.2), Vector3(0, 0, 1), 1.15, 0.4)
	_trap(traps, "FalleC", Vector3(C_END - 1.2, 0, B_END), Vector3(1, 0, 0), 0.95, 0.2)

	_hint("HinweisFallen", p, Vector3(-25.5, 0, SECRET_Z), "Pfeilfallen! %s halten und den Pfeilen entgegengehen.", "block")
	_checkpoint("l3_pfad", p, Vector3(-26.0, 0, SECRET_Z + 1.4), 0.0)
	_coin(p, Vector3(A_END, 1.0, SECRET_Z - 8.0))
	_coin(p, Vector3(-54.0, 1.0, B_END))

	# Portal in der Nische
	var portal := _scene(PORTAL, "MagicPortal", p)
	portal.transform = Transform3D(Basis.IDENTITY.scaled(Vector3(1.2, 1.8, 1.0)), Vector3(C_END, 0, NICHE_Z - 0.6))
	portal.set("next_scene", NEXT)
	portal.set("rock_half_width", 3.2)
	portal.set("required_flag", "l3_secret_open")
	portal.set("locked_hint", "Hier geht es nicht weiter – noch nicht.")
	_area("", "BaroAmEnde", p, Vector3(C_END, 0, B_END + 1.0), Vector3(4.4, 4.0, 3.0), Vector3(0, 2, 0))
	for k in 3:
		_deco(MUSHROOMS, p, Vector3(C_END + 1.7 - k * 1.7, 0, NICHE_Z - 0.2), 0.5, k)


# ---------- Gaspfad ----------

func _gas_path() -> void:
	var g := _node("Node3D", "Gaspfad", level) as Node3D
	_floor(g, "Boden", Vector2(24.0, GAS_Z), Vector2(GAS_END - 4.0, GAS_Z))
	# Grotte: 12 x 12 m
	_floor(g, "Grotte", Vector2(GAS_END, GAS_Z + 4.0), Vector2(GAS_END + 8.0, GAS_Z - 4.0))
	var w := HALF + 0.4   # Wandmitte: Fels und Kollision schließen an den Boden an
	var walls := _node("Node3D", "Waende", g)
	var gx0 := GAS_END - 2.0 - 0.6
	var gx1 := GAS_END + 10.0 + 0.6
	var gz0 := GAS_Z - 6.0 - 0.6
	var gz1 := GAS_Z + 6.0 + 0.6
	var in_g := Vector2(34.0, GAS_Z)
	var in_r := Vector2(GAS_END + 4.0, GAS_Z)
	_wall(walls, "Nord", Vector2(22.8, GAS_Z - w), Vector2(gx0, GAS_Z - w), in_g)
	_wall(walls, "Sued", Vector2(22.8, GAS_Z + w), Vector2(gx0, GAS_Z + w), in_g)
	_wall(walls, "GrotteWestNord", Vector2(gx0, GAS_Z - w), Vector2(gx0, gz0), in_r)
	_wall(walls, "GrotteWestSued", Vector2(gx0, GAS_Z + w), Vector2(gx0, gz1), in_r)
	_wall(walls, "GrotteNord", Vector2(gx0, gz0), Vector2(gx1, gz0), in_r)
	_wall(walls, "GrotteSued", Vector2(gx0, gz1), Vector2(gx1, gz1), in_r)
	_wall(walls, "GrotteOst", Vector2(gx1, gz0), Vector2(gx1, gz1), in_r)

	# Gas: grüne Schwaden über dem ganzen Gang und in der Grotte
	# Rückstoß zeigt lokal +z: so gedreht, dass +z zur Lichtung (−x) zeigt. Das Gas reicht vom
	# Eingang (x 25) bis in die Grotte.
	var zone := _area("res://scripts/gas_zone.gd", "Gas", g, Vector3(37.0, 0, GAS_Z), Vector3(2 * HALF + 0.4, 6.0, 24.0), Vector3(0, 3, 0))
	zone.rotation.y = -PI / 2.0
	_gas_cloud(g, "Schwaden", Vector3(36.0, 0, GAS_Z), Vector3(10.0, 1.2, HALF))
	_gas_cloud(g, "SchwadenGrotte", Vector3(GAS_END + 4.0, 0, GAS_Z), Vector3(5.0, 1.2, 5.0))
	_gas_cloud(g, "SchwadenEingang", Vector3(25.5, 0, GAS_Z), Vector3(1.6, 1.0, HALF))
	_note("gas_path", g, Vector3(23.0, 0, GAS_Z))
	_hint("HinweisGas", g, Vector3(21.0, 0, GAS_Z), "Grünes Gas zwischen den Felsen …\nOhne Gasmaske kommst du hier nicht durch.", "", Vector3(3, 3, 5))
	for k in 2:
		_deco(BOULDER, g, Vector3(30.0 + k * 9.0, 0, GAS_Z + (1.5 if k == 0 else -1.6)), 0.9, k * 1.7)

	# Grotte: Kiste und Münzen
	_model(CHEST, g, "Kiste", Vector3(GAS_END + 8.0, 0, GAS_Z), 0.9, -PI / 2.0)
	for k in 8:
		var a := TAU * k / 8.0
		_coin(g, Vector3(GAS_END + 4.0 + cos(a) * 2.4, 1.0, GAS_Z + sin(a) * 2.4))
	var light := _node("OmniLight3D", "GrottenLicht", g, Vector3(GAS_END + 4.0, 3.0, GAS_Z)) as OmniLight3D
	light.light_color = Color(0.55, 1.0, 0.45)
	light.light_energy = 1.2
	light.omni_range = 9.0


func _gas_cloud(parent: Node, node_name: String, center: Vector3, extents: Vector3) -> void:
	var particles := _node("GPUParticles3D", node_name, parent, center + Vector3(0, 1.2, 0)) as GPUParticles3D
	var area := extents.x * extents.z
	particles.amount = clampi(int(area * 6.0), 24, 160)
	particles.lifetime = 6.0
	particles.preprocess = 6.0
	particles.visibility_aabb = AABB(-extents - Vector3(2, 2, 2), (extents + Vector3(2, 2, 2)) * 2.0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.05
	pm.initial_velocity_max = 0.25
	pm.gravity = Vector3(0, 0.02, 0)
	pm.scale_min = 1.6
	pm.scale_max = 3.0
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.0))
	curve.add_point(Vector2(0.25, 1.0))
	curve.add_point(Vector2(0.75, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	var alpha := CurveTexture.new()
	alpha.curve = curve
	pm.alpha_curve = alpha
	particles.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(1.6, 1.6)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.45, 0.85, 0.25, 0.28)
	m.albedo_texture = _puff_texture()
	m.disable_receive_shadows = true
	quad.material = m
	particles.draw_pass_1 = quad


var _puff: GradientTexture2D

func _puff_texture() -> GradientTexture2D:
	if _puff:
		return _puff
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	_puff = GradientTexture2D.new()
	_puff.gradient = grad
	_puff.fill = GradientTexture2D.FILL_RADIAL
	_puff.fill_from = Vector2(0.5, 0.5)
	_puff.fill_to = Vector2(1.0, 0.5)
	_puff.width = 64
	_puff.height = 64
	return _puff


# ---------- Cutscenes ----------

## Kamera-Schlüssel [Zeit, Position, Blickziel], Aufrufe [Pfad, Zeit, Methode, Argumente].
## Pfade relativ zur Cutscene ("../.." ist die Szenenwurzel mit level_3_rescue.gd).
func _cutscene(parent: Node, node_name: String, length: float, camera_keys: Array, calls: Array) -> Node3D:
	var holder := _node("Node3D", node_name, parent) as Node3D
	holder.set_script(load("res://scripts/cutscene.gd"))
	var camera := _node("Camera3D", "Camera", holder, camera_keys[0][1]) as Camera3D
	camera.fov = 55.0
	var anim := Animation.new()
	anim.length = length
	var pos_track := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(pos_track, "Camera:position")
	var rot_track := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(rot_track, "Camera:quaternion")
	for key in camera_keys:
		var basis := Basis.looking_at((key[2] as Vector3) - (key[1] as Vector3))
		anim.track_insert_key(pos_track, key[0], key[1])
		anim.track_insert_key(rot_track, key[0], basis.get_rotation_quaternion())
	camera.quaternion = Basis.looking_at((camera_keys[0][2] as Vector3) - (camera_keys[0][1] as Vector3)).get_rotation_quaternion()
	var method_tracks := {}
	for entry in calls:
		if not method_tracks.has(entry[0]):
			var track := anim.add_track(Animation.TYPE_METHOD)
			anim.track_set_path(track, NodePath(entry[0]))
			method_tracks[entry[0]] = track
		anim.track_insert_key(method_tracks[entry[0]], entry[1], {"method": StringName(entry[2]), "args": entry[3]})
	var library := AnimationLibrary.new()
	library.add_animation(&"cutscene", anim)
	var player := _node("AnimationPlayer", "AnimationPlayer", holder) as AnimationPlayer
	player.add_animation_library(&"", library)
	return holder


func _cutscenes() -> void:
	var c := _node("Node", "Cutscenes", level)
	var root := "../.."
	var cage_head := CAGE_POS + Vector3(0, 1.0, 0)
	var cam_a := Vector3(-2.4, 19.6, -122.4)
	_cutscene(c, "BaroRuf", 13.0,
		[[0.0, Vector3(-1.0, 19.4, -121.0), Vector3(0, 18.6, -125.6)],
		[2.5, cam_a, cage_head],
		[13.0, cam_a + Vector3(1.2, -0.3, -0.6), cage_head]],
		[[".", 0.2, "say", ["", "Die Schleusen schließen sich. Das Wasser sinkt."]],
		[".", 2.8, "say", ["Baro", "Psst! Hier drüben! Ja, im Käfig. Nein, ich mache hier keinen Urlaub."]],
		[".", 6.8, "say", ["Baro", "Die Dorfleute haben mich geschnappt, als ich ihren Weg zum Dorf ausgekundschaftet habe."]],
		[".", 10.2, "say", ["Baro", "Mach den Riegel auf, dann zeige ich dir einen Pfad, den kein Mensch kennt!"]]])

	var out := Vector3(1.0, 18.0, -125.2)
	var cam_b := Vector3(-2.8, 19.8, -121.6)
	_cutscene(c, "BaroBefreiung", 19.0,
		[[0.0, cam_b, cage_head],
		[3.0, cam_b + Vector3(0.6, 0.2, 0.0), out + Vector3(0, 0.8, 0)],
		[11.5, cam_b + Vector3(0.2, 0.0, -0.4), out + Vector3(0, 0.8, 0)],
		[13.0, Vector3(-1.5, 20.5, -119.0), Vector3(-3.0, 4.0, -121.5)],
		[14.0, Vector3(-9.0, 3.2, -146.0), Vector3(-2.5, 0.9, -141.5)],
		[19.0, Vector3(-8.5, 3.0, -147.5), Vector3(-17.0, 1.0, -132.0)]],
		[[".", 0.2, "say", ["", "Der Riegel springt auf."]],
		[root, 0.4, "lift_cage", []],
		[root, 1.8, "baro_out", []],
		[".", 3.0, "say", ["Baro", "Frei! Ich könnte dich küssen. Mache ich aber nicht, Pumas küssen nicht."]],
		[".", 7.2, "say", ["Baro", "Die Dorfleute haben einen geheimen Pfad zu ihrem Dorf, hinter den Ranken in der Felswand."]],
		[".", 11.2, "say", ["Baro", "Wir sehen uns unten. Ich nehme die Abkürzung!"]],
		[root, 11.4, "baro_jump_down", []],
		[root, 13.9, "to_tree_base", []],
		[".", 14.2, "say", ["Baro", "Ta-daa! Kein Kratzer. Komm, hier entlang!"]],
		[root, 15.4, "baro_to_curtain", []]])

	var v := Vector3(-19.4, 0, SECRET_Z + 1.2)
	_cutscene(c, "GeheimerPfad", 15.0,
		[[0.0, Vector3(-14.5, 2.2, SECRET_Z + 5.5), v + Vector3(-1.0, 1.0, -1.0)],
		[6.0, Vector3(-15.0, 2.0, SECRET_Z + 4.0), Vector3(-22.4, 1.6, SECRET_Z)],
		[15.0, Vector3(-17.0, 2.4, SECRET_Z + 2.0), Vector3(-30.0, 1.0, SECRET_Z)]],
		[[".", 0.2, "say", ["Baro", "Hier! Riechst du das? Nein? Pumanasen sind eben besser."]],
		["../../Baro", 0.2, "face", [Vector3(-22.4, 0, SECRET_Z)]],
		[".", 3.4, "say", ["Baro", "Hinter den Ranken beginnt der Pfad der Dorfleute. Er führt zum Dorf der Prinzessin."]],
		[root, 4.0, "open_curtain", []],
		[".", 7.6, "say", ["Baro", "Aber Vorsicht: Sie schützen ihn mit Pfeilfallen. Halte den Schild hoch und geh den Pfeilen entgegen."]],
		[".", 11.6, "say", ["Baro", "Ich nehme den Weg oben über die Felsen und warte am Ende auf dich."]],
		[root, 12.0, "baro_into_path", []]])
