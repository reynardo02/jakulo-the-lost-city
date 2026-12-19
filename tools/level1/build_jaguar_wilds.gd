extends SceneTree
## Baut das Jaguar-Revier von Level 1: scenes/level1/jaguar_wilds.tscn.
## Liegt in level_1.tscn unter "Umgebung" (Node, also Weltkoordinaten) zwischen dem Ost-West-Pfad
## (endet bei x = 34) und der Ruine (dafür um 56 m nach +x verschoben, Tor jetzt bei x = 89).
## Aufbau: Zugang (x 34–46) mit Checkpoint, Lichtung (x 46–86, z -141 bis -93) mit Deckung
## (Baumstämme, Felsen, Bäume), Ausgang (x 86–90) zum Ruinentor. Mittelachse z = -117.
## Aufruf: godot --headless --path . -s res://tools/level1/build_jaguar_wilds.gd

const OUT := "res://scenes/level1/jaguar_wilds.tscn"
const AXIS_Z := -117.0

var GROUND: PackedScene
var HEDGE: PackedScene
var LOG: PackedScene
var ROCK: PackedScene
var ROCK_MOSS: PackedScene
var STUMP: PackedScene
var TREE_L: PackedScene
var TREE_M: PackedScene
var GIANT: PackedScene
var KAPOK: PackedScene
var PALM: PackedScene
var BUSH: PackedScene
var FERN: PackedScene
var MONSTERA: PackedScene
var HELICONIA: PackedScene
var LEAVES: PackedScene
var BAMBOO: PackedScene
var COIN: PackedScene
var CHECKPOINT: PackedScene
var HINT: PackedScene
var JAGUAR: PackedScene

var _root: Node3D
var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	_rng.seed = 1701
	GROUND = load("res://assets/terrain/ground_straight.glb")
	HEDGE = load("res://assets/terrain/Meshy_AI_Verdant_Jungle_Cube_1025140322_texture.glb")
	# Realistischere Meshy-Modelle (17.12.): Stamm mit Wurzelballen, Granitbrocken, Kapok-Stumpf
	LOG = load("res://assets/obstacle/fallen_jungle_log.glb")
	ROCK = load("res://assets/nature/jungle_boulder.glb")
	ROCK_MOSS = ROCK
	KAPOK = load("res://assets/nature/jungle/kapok_stump.glb")
	STUMP = load("res://assets/deco/tree_stump.glb")
	TREE_L = load("res://assets/nature/tree_large.glb")
	TREE_M = load("res://assets/nature/tree_medium.glb")
	GIANT = load("res://assets/nature/jungle/giant_tree.glb")
	PALM = load("res://assets/nature/palm.glb")
	BUSH = load("res://assets/nature/jungle/jungle_bush_dense.glb")
	FERN = load("res://assets/nature/fern_large.glb")
	MONSTERA = load("res://assets/nature/jungle/monstera.glb")
	HELICONIA = load("res://assets/nature/jungle/heliconia.glb")
	LEAVES = load("res://assets/nature/jungle/ground_leaves.glb")
	BAMBOO = load("res://assets/nature/jungle/bamboo_cluster.glb")
	COIN = load("res://scenes/coin.tscn")
	CHECKPOINT = load("res://scenes/checkpoint.tscn")
	HINT = load("res://scenes/village/hint_zone.tscn")
	JAGUAR = load("res://scenes/animals/jaguar.tscn")
	_root = Node3D.new()
	_root.name = "JaguarRevier"
	_ground()
	_walls()
	_cover()
	_dressing()
	_gameplay()
	var packed := PackedScene.new()
	var err := packed.pack(_root)
	if err != OK:
		push_error("pack: %d" % err)
	err = ResourceSaver.save(packed, OUT)
	print("gespeichert: ", OUT, " (", err, ")")
	quit()


func _group(name: String) -> Node3D:
	var n := Node3D.new()
	n.name = name
	_root.add_child(n)
	n.owner = _root
	return n


func _put(parent: Node, scene: PackedScene, name: String, pos: Vector3, yaw_deg := 0.0, scale := Vector3.ONE) -> Node3D:
	# Edit-State: Verbindungen aus der Szene (z. B. body_entered der Münze) nicht doppelt speichern.
	var n := scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	n.name = name
	n.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)).scaled(scale), pos)
	parent.add_child(n)
	n.owner = _root
	return n


# ---------- Boden ----------

func _ground() -> void:
	var g := _group("Boden")
	# Grashalme und Wildblumen wie auf dem Pfad davor (scripts/grass_field.gd, zur Laufzeit erzeugt).
	# Kurzes Gras auf der Lichtung, damit der rote Landering des Jaguars sichtbar bleibt.
	g.set_script(load("res://scripts/grass_field.gd"))
	g.set("blades_per_m2", 20.0)
	g.set("blade_height", Vector2(0.14, 0.34))
	g.set("random_seed", 4711)
	g.set("color_variation", 1.0)
	g.set("up_normal_blend", 0.65)
	g.set("flowers_per_m2", 0.5)
	var paths: Array[Vector4] = [Vector4(34, -117.5, 46, -117), Vector4(46, -117, 58, -116), Vector4(84, -117, 90, -117.5)]
	g.set("worn_paths", paths)
	g.set("path_half_width", 0.55)
	g.set("path_opacity", 0.24)
	g.set("path_grass_retention", 0.65)
	var i := 0
	# Zugang und Ausgang: wie der Ost-West-Pfad (Kachelreihen z -112 bis -123).
	for x in [36.0, 40.0, 44.0, 88.0]:
		for z in [-112.0, -116.0, -120.0, -123.0]:
			_put(g, GROUND, "Boden%d" % i, Vector3(x, 0, z))
			i += 1
	# Lichtung
	for xi in 11:
		for zi in 13:
			_put(g, GROUND, "Boden%d" % i, Vector3(48.0 + xi * 4.0, 0, -95.0 - zi * 4.0))
			i += 1


# ---------- Hecken (Spielgrenze) ----------

func _hedge(parent: Node, name: String, x: float, z: float) -> void:
	var n := HEDGE.instantiate() as Node3D
	n.name = name
	n.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3(1, 2, 1)), Vector3(x, -1.2, z))
	parent.add_child(n)
	n.owner = _root


func _walls() -> void:
	var w := _group("Hecken")
	var i := 0
	# Zugang und Ausgang: Nord- und Südwand
	for x in [36.0, 40.0, 44.0, 88.0]:
		_hedge(w, "Hecke%d" % i, x, -112.0)
		_hedge(w, "Hecke%d" % (i + 1), x, -123.5)
		i += 2
	# Lichtung: Nord- und Südseite
	for xi in 11:
		var x := 46.0 + xi * 4.0
		_hedge(w, "Hecke%d" % i, x, -93.0)
		_hedge(w, "Hecke%d" % (i + 1), x, -141.0)
		i += 2
	# West- und Ostseite mit Durchgang auf der Mittelachse
	for x in [46.0, 86.0]:
		for z in [-97.0, -101.0, -105.0, -109.0, -112.0, -123.5, -127.0, -131.0, -135.0, -139.0]:
			_hedge(w, "Hecke%d" % i, x, z)
			i += 1


# ---------- Deckung auf der Lichtung ----------

func _cover() -> void:
	var c := _group("Deckung")
	# Umgestürzte Stämme: blockieren den Sprung des Jaguars.
	_put(c, LOG, "Stamm1", Vector3(56, 0, -106), 25)
	_put(c, LOG, "Stamm2", Vector3(73, 0, -128), -35)
	_put(c, LOG, "Stamm3", Vector3(78, 0, -103), 70)
	_put(c, LOG, "Stamm4", Vector3(55, 0, -131), 80)
	_put(c, ROCK, "Fels1", Vector3(52, 0, -124), 0, Vector3.ONE * 1.25)
	_put(c, ROCK, "Fels2", Vector3(66, 0, -98), 40, Vector3.ONE * 1.4)
	_put(c, ROCK, "Fels3", Vector3(81, 0, -134), 110, Vector3.ONE * 1.35)
	_put(c, ROCK, "Fels4", Vector3(64, 0, -136), 200, Vector3.ONE * 1.15)
	_put(c, ROCK, "Fels5", Vector3(68, 0, -121), 15, Vector3.ONE * 1.05)
	_put(c, STUMP, "Stumpf1", Vector3(61, 0, -112), 0, Vector3.ONE * 1.3)
	_put(c, STUMP, "Stumpf2", Vector3(80, 0, -115), 60, Vector3.ONE * 1.2)
	_put(c, KAPOK, "Baum1", Vector3(59, 0, -125), 30, Vector3.ONE * 1.1)
	_put(c, TREE_M, "Baum2", Vector3(74, 0, -110), 140)
	_put(c, TREE_M, "Baum3", Vector3(50, 0, -98), 80)
	_put(c, KAPOK, "Baum4", Vector3(83, 0, -124), 200, Vector3.ONE * 0.95)


# ---------- Dschungel ringsum (nur Optik) ----------

func _dressing() -> void:
	var d := _group("Dschungel")
	var i := 0
	# Hohe Bäume außen um die Lichtung
	for xi in 7:
		var x := 47.0 + xi * 6.5
		for side in [-1.0, 1.0]:
			var z: float = AXIS_Z + side * (29.0 + _rng.randf_range(0.0, 3.0))
			var scene: PackedScene = TREE_L if (xi + int(side)) % 3 != 0 else PALM
			_put(d, scene, "Rand%d" % i, Vector3(x + _rng.randf_range(-1.5, 1.5), 0, z), _rng.randf_range(0, 360))
			i += 1
	for z in [-99.0, -108.0, -128.0, -137.0]:
		for x in [41.0, 91.5]:
			if x > 90.0 and z > -110.0:
				continue  # dort stehen schon die Bäume der Ruine
			_put(d, TREE_L, "Rand%d" % i, Vector3(x, 0, z), _rng.randf_range(0, 360))
			i += 1
	_put(d, GIANT, "Riese1", Vector3(52, 0, -150), 20)
	_put(d, GIANT, "Riese2", Vector3(80, 0, -84), 200)
	_put(d, GIANT, "Riese3", Vector3(38, 0, -137), 90)
	# Unterholz an den Hecken entlang (ohne Kollision)
	var plants: Array[PackedScene] = [BUSH, FERN, MONSTERA, HELICONIA, BAMBOO, LEAVES]
	var spots: Array[Vector3] = []
	for xi in 10:
		spots.append(Vector3(49.0 + xi * 4.0, 0, -95.8))
		spots.append(Vector3(49.5 + xi * 4.0, 0, -138.4))
	for z in [-98.0, -103.0, -108.0, -126.0, -131.0, -136.0]:
		spots.append(Vector3(48.8, 0, z))
		spots.append(Vector3(83.3, 0, z))
	for x in [37.0, 42.0, 87.5]:
		spots.append(Vector3(x, 0, -114.6))
		spots.append(Vector3(x, 0, -121.0))
	for p in spots:
		var scene := plants[_rng.randi() % plants.size()]
		_put(d, scene, "Pflanze%d" % i, p + Vector3(_rng.randf_range(-0.6, 0.6), 0, _rng.randf_range(-0.4, 0.4)), _rng.randf_range(0, 360))
		i += 1
	# Ein paar Pflanzen und bemooste Steine auf der Lichtung
	for p in [Vector3(57, 0, -117), Vector3(70, 0, -132), Vector3(77, 0, -97), Vector3(63, 0, -104), Vector3(83, 0, -108)]:
		_put(d, [FERN, LEAVES, HELICONIA][i % 3], "Pflanze%d" % i, p, _rng.randf_range(0, 360))
		i += 1
	for p in [Vector3(53, 0, -114), Vector3(71, 0, -116), Vector3(79, 0, -126)]:
		_put(d, ROCK_MOSS, "Stein%d" % i, p, _rng.randf_range(0, 360), Vector3.ONE * 0.6)
		i += 1


# ---------- Checkpoint, Hinweis, Münzen, Jaguar ----------

func _gameplay() -> void:
	var g := _group("Spiel")
	var cp := _put(g, CHECKPOINT, "CheckpointVorJaguar", Vector3(39, 0, AXIS_Z), 90)
	cp.scale = Vector3.ONE
	var hint := _put(g, HINT, "HinweisJaguar", Vector3(47.5, 0, AXIS_Z), 90)
	hint.set("hint", "Der Jaguar bewacht den Tempel.\nRolle dreimal mit %s, sobald der rote Ring erscheint.")
	hint.set("action", "dodge")
	var coins := [Vector3(52, 1.2, -101), Vector3(80, 1.2, -98), Vector3(60, 1.2, -137), Vector3(77.5, 1.2, -135),
		Vector3(66, 1.2, -117), Vector3(76, 1.2, -121), Vector3(58, 1.2, -110)]
	for i in coins.size():
		# Größe wie die übrigen Münzen in Level 1
		_put(g, COIN, "Muenze%d" % i, coins[i], 0, Vector3.ONE * 2.0)
	var gate := StaticBody3D.new()
	gate.name = "Tempelsperre"
	gate.position = Vector3(86, 0, -117.75)
	g.add_child(gate)
	gate.owner = _root
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	shape.position.y = 4.0
	var box := BoxShape3D.new()
	box.size = Vector3(3.8, 12, 16)
	shape.shape = box
	gate.add_child(shape)
	shape.owner = _root
	_hedge(gate, "Hecke0", 0, -1.95)
	_hedge(gate, "Hecke1", 0, 1.95)
	var jaguar := _put(g, JAGUAR, "Jaguar", Vector3(72, 0.1, -100))
	jaguar.set("territory_center", Vector3(66, 0, AXIS_Z))
	jaguar.set("territory_radius", 20.0)
	jaguar.set("leave_point", Vector3(66, 0.1, -150))
