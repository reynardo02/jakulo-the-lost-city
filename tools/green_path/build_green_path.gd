extends SceneTree
## Baut das Level "Der Grüne Pfad" (Pauls Akt-1-Ablauf, 17.12.): scenes/green_path.tscn.
##   godot --headless --path . -s res://tools/green_path/build_green_path.gd
## Die Szene wird bei jedem Lauf komplett neu erzeugt.
##
## Der Weg führt wie in den anderen Leveln nach -Z.
##   Teil 1, der See (z -14 .. -92): Trittsteine, sinkende Seerosen, Insel A, Treibholz, Liane,
##   Insel B, noch einmal Steine und Seerosen. Baro, der sprechende Puma, zeigt den Weg.
##   Teil 2, der Blütenpfad (z -92 .. -172): Wiese voller Blumen, fünf blaue Falter, die
##   Prinzessin, dahinter das Portal zu Level 3.
## Ablauf und Cutscene-Endzustände: scripts/green_path_flow.gd.

const OUT := "res://scenes/green_path.tscn"
const NEXT := "res://scenes/level_3.tscn"

const WY := -0.4            # Wasseroberfläche
const HALF := 12.0          # halbe Breite des spielbaren Bereichs
const START_Z := 6.0
const LAKE_START := -14.0
const LAKE_END := -92.0
const END_Z := -174.0

const GROUND := "res://assets/terrain/ground_straight.glb"
const HEDGE := "res://assets/terrain/Meshy_AI_Verdant_Jungle_Cube_1025140322_texture.glb"
const STONE := "res://assets/deco/river_stone.glb"
const BOULDER := "res://assets/nature/jungle_boulder.glb"
const CLIFF := "res://assets/props/gorge_cliff.glb"
const PIT_WALL := "res://assets/props/pit_wall.glb"
const KAPOK := "res://assets/nature/jungle/kapok_stump.glb"
const FALLEN_LOG := "res://assets/obstacle/fallen_jungle_log.glb"
const LOG := "res://assets/deco/swamp_log.glb"
const VINE_MODEL := "res://assets/elements/Meshy_AI__1026211657_texture.glb"
const MANGROVE := "res://assets/level3/mangrove.glb"
const REEDS := "res://assets/level3/reeds.glb"
const PALM := "res://assets/nature/palm.glb"
const TREE_L := "res://assets/nature/tree_large.glb"
const TREE_M := "res://assets/nature/tree_medium.glb"
const FERN := "res://assets/nature/fern_large.glb"
const BANANA := "res://assets/nature/banana_plant.glb"
const MONSTERA := "res://assets/nature/jungle/monstera.glb"
const HELICONIA := "res://assets/nature/jungle/heliconia.glb"
const PARADISE := "res://assets/nature/jungle/bird_of_paradise.glb"
const BROMELIAD := "res://assets/nature/bromeliad.glb"
const FLOWERS := ["res://assets/nature/flower_purple.glb", "res://assets/nature/flower_red.glb", "res://assets/nature/flower_yellow.glb"]
const LILY_DECO := "res://assets/deco/lily_pad_realistic.glb"
const PUMA := "res://assets/animals/puma.glb"
const PRINCESS := "res://assets/character/princess.glb"
const SEA_SHADER := "res://assets/prolog/sea.gdshader"

# Trittsteine (Oberkante y = 0) und Seerosen (auf dem Wasser), in Wegreihenfolge
const STONES_A := [Vector2(1.0, -17.5), Vector2(-1.2, -21.5), Vector2(0.8, -25.5)]
const PADS_A := [Vector2(-0.5, -29.8), Vector2(1.2, -33.8), Vector2(-0.6, -37.8)]
const ISLAND_A := Vector3(0, 0, -45)
const LOG_Z := -52.0
const STONE_LOG := Vector2(5.0, -56.0)      # Stein nach dem Treibholz, Absprung zur Liane
const VINE := Vector3(5.0, 8.0, -61.5)
const ISLAND_B := Vector3(2.0, 0, -70)
const LAST_STRETCH := [["stone", Vector2(0.5, -77.0)], ["pad", Vector2(-1.5, -81.0)],
	["stone", Vector2(0.0, -85.0)], ["pad", Vector2(1.5, -89.0)]]
const BARO_ROCK := Vector3(-2.0, 0, -54.6)  # Felsen links, Baro springt drauf; Oberkante 0,2, begehbar
const VINE_LEFT := Vector3(-1.8, 8.0, -60.0)  # zweite Liane: vom Felsen zu Insel B
const PRINCESS_POS := Vector3(0, 0, -150)
const BOOK_RUIN := Vector3(-3.5, 0, -1.0)  # Ruine mit dem alten Buch am Startufer, links vom Weg
## Nebenwege im Blütenpfad (Mittellinie in x/z, Breite PATH_W). Dort sitzen je zwei Falter.
const SIDE_PATHS := [
	# erster Abschnitt geht gerade (quer) aus dem Hauptweg heraus, damit die Wände dicht an
	# die Seitenwand anschließen
	["NebenwegLinks", [Vector2(-12.5, -116.0), Vector2(-17.0, -116.0), Vector2(-21.0, -113.5), Vector2(-25.5, -117.0), Vector2(-27.5, -124.0), Vector2(-24.0, -131.5)]],
	["NebenwegRechts", [Vector2(12.5, -141.0), Vector2(17.0, -141.0), Vector2(21.0, -144.0), Vector2(25.0, -140.0), Vector2(29.5, -143.5), Vector2(29.0, -152.0)]],
]
const PATH_W := 4.6
## Gruben quer über den Blütenpfad: Mitte der fehlenden Kachelreihe (Kachel 4 m, Lücke ~2,6 m).
const PITS := [-106.0, -130.0, -158.0]
const PORTAL_Z := -166.0

var level: Node3D
var _boxes := {}
var _coins := 0
var _i := 0


func _initialize() -> void:
	_build.call_deferred()


func _build() -> void:
	await process_frame
	level = Node3D.new()
	level.name = "GruenerPfad"
	level.set_script(load("res://scripts/green_path_flow.gd"))
	# Nicht in den Baum hängen: sonst liefen _ready() der Level-Skripte schon beim Bauen.
	_environment()
	_player()
	_bounds()
	_ground()
	_lake()
	_lake_dressing()
	_book_ruin()
	_blossom_path()
	_side_paths()
	_pits()
	_baro()
	_princess()
	_triggers()
	_cutscenes()
	_portal()
	var amb := _node("Node3D", "JungleAmbience", level) as Node3D
	amb.set_script(load("res://scripts/jungle_ambience.gd"))
	_save(level, OUT)
	level.free()
	print("Grüner Pfad gespeichert: ", OUT)
	quit()


func _save(scene: Node, path: String) -> void:
	var uid := ResourceLoader.get_resource_uid(path) if ResourceLoader.exists(path) else ResourceUID.INVALID_ID
	var packed := PackedScene.new()
	var err := packed.pack(scene)
	assert(err == OK)
	ResourceSaver.save(packed, path)
	if uid != ResourceUID.INVALID_ID:
		ResourceSaver.set_uid(path, uid)


# ---------- Hilfen (wie tools/level2/build_monkey_gorge.gd) ----------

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


## Modell in einem Halter, Unterkante auf dem Halter. `size` (Breite x, Höhe y, Tiefe z) in
## Metern; eine 0 übernimmt den Maßstab der Höhe.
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


func _deco(path: String, parent: Node, pos: Vector3, height: float, yaw := 0.0) -> Node3D:
	_i += 1
	return _model(path, parent, "%s%d" % [path.get_file().get_basename().capitalize().replace(" ", ""), _i],
		pos, Vector3(0, height, 0), yaw)


func _box_body(node_name: String, parent: Node, center: Vector3, size: Vector3) -> StaticBody3D:
	var body := _node("StaticBody3D", node_name, parent, center) as StaticBody3D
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


func _hint(node_name: String, parent: Node, pos: Vector3, text: String, action := "", size := Vector3(20, 3, 2)) -> void:
	var hint := _area("res://scripts/hint_zone.gd", node_name, parent, pos, size, Vector3(0, 1.5, 0))
	hint.set("hint", text)
	hint.set("action", action)


func _checkpoint(id: String, parent: Node, pos: Vector3, model_x := 2.5) -> void:
	var cp := _scene("res://scenes/checkpoint.tscn", "Checkpoint_" + id, parent, pos)
	cp.set("checkpoint_id", id)
	level.set_editable_instance(cp, true)
	(cp.get_node("Model") as Node3D).position.x = model_x
	(cp.get_node("ActiveLight") as Node3D).position.x = model_x


func _coin(parent: Node, pos: Vector3) -> void:
	_coins += 1
	var coin := _scene("res://scenes/coin.tscn", "Muenze%d" % _coins, parent, pos)
	coin.scale = Vector3.ONE * 2.0


func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m


# ---------- Umgebung ----------

func _environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.34, 0.56, 0.8)
	sky_mat.sky_horizon_color = Color(0.9, 0.86, 0.7)
	sky_mat.sky_curve = 0.12
	sky_mat.ground_bottom_color = Color(0.02, 0.03, 0.02)
	sky_mat.ground_horizon_color = Color(0.6, 0.64, 0.5)
	sky_mat.sun_angle_max = 25.0
	sky_mat.sun_curve = 0.1
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.62, 0.74, 0.8)
	env.ambient_light_energy = 0.6
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.ssao_radius = 1.5
	env.ssao_intensity = 2.0
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.1
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.78, 0.82, 0.68)
	env.fog_sun_scatter = 0.3
	env.fog_density = 0.5
	env.fog_sky_affect = 0.4
	env.fog_depth_begin = 12.0
	env.fog_depth_end = 110.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.08
	var world := _node("WorldEnvironment", "WorldEnvironment", level) as WorldEnvironment
	world.environment = env
	var sun := _node("DirectionalLight3D", "DirectionalLight3D", level, Vector3(0, 20, 0)) as DirectionalLight3D
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.light_color = Color(1, 0.86, 0.66)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 80.0
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY


func _player() -> void:
	var player := _scene("res://scenes/player.tscn", "Player", level, Vector3(0, 0.3, START_Z), PI)
	player.set("collision_layer", 3)


## Unsichtbare Wände um den ganzen Weg, außen eine unregelmäßige Hecke aus Dschungelwürfeln.
## Links und rechts bleiben Lücken für die Nebenwege.
func _bounds() -> void:
	var g := _node("StaticBody3D", "Spielgrenze", level)
	var top := START_Z + 6.0
	var gaps := _side_gaps()
	var n := 0
	for side in [-1.0, 1.0]:
		var from := top
		var cuts := []
		for gap in gaps:
			if signf(gap.x) == side:
				cuts.append(gap)
		cuts.sort_custom(func(a, b): return a.y > b.y)
		for gap in cuts:
			var gh := PATH_W * 0.5 + 0.5   # = Innenseite der Nebenweg-Wände
			_wall_shape(g, "Seite%d" % n, Vector3(side * (HALF + 1.0), 15, (from + gap.y + gh) * 0.5),
				Vector3(2, 40, from - (gap.y + gh)))
			n += 1
			from = gap.y - gh
		_wall_shape(g, "Seite%d" % n, Vector3(side * (HALF + 1.0), 15, (from + END_Z) * 0.5), Vector3(2, 40, from - END_Z))
		n += 1
	# Hinten und vorn genau an der Kachelkante, sonst fällt man in die Lücke zur Hecke und steckt fest
	_wall_shape(g, "Hinten", Vector3(0, 15, START_Z + 4.5), Vector3(2 * HALF + 4.0, 40, 1))
	_wall_shape(g, "Vorn", Vector3(0, 15, END_Z + 1.5), Vector3(2 * HALF + 4.0, 40, 1))

	var hedges := _node("Node3D", "Hecken", level)
	var packed := load(HEDGE) as PackedScene
	var rng := RandomNumberGenerator.new()
	rng.seed = 9090
	n = 0
	# Drei Reihen: dichte Dschungelwürfel, versetzt eine zweite Reihe, dahinter große Bäume.
	# Ganz außen eine dunkelgrüne Kulisse, damit nirgends Himmel oder Leere durchscheint.
	for side in [-1.0, 1.0]:
		for row in 2:
			var z := top + 1.0 + row * 1.3
			while z > END_Z - 3.0:
				var blocked := false
				for gap in gaps:
					if signf(gap.x) == side and absf(z - gap.y) < PATH_W * 0.5 + 2.4 + row * 1.5:
						blocked = true
				if not blocked:
					var x: float = side * (rng.randf_range(16.0, 17.0) if row == 0 else rng.randf_range(19.0, 20.5))
					_hedge_at(hedges, packed, "Hecke%d" % n, Vector2(x, z + rng.randf_range(-0.6, 0.6)), rng)
					n += 1
				z -= rng.randf_range(2.3, 2.9)
		var tz := top - 2.0
		while tz > END_Z:
			if not _near_side_path(side, tz, 8.0):
				_deco(TREE_L, hedges, Vector3(side * rng.randf_range(22.5, 24.5), 0, tz), rng.randf_range(10.0, 14.0), rng.randf() * TAU)
			tz -= rng.randf_range(6.0, 9.0)
	for row in 2:
		var x := -21.0 + row * 1.4
		while x < 21.0:
			_hedge_at(hedges, packed, "Hecke%d" % n, Vector2(x, top + 2.4 + row * 3.0 + rng.randf_range(0, 0.8)), rng)
			_hedge_at(hedges, packed, "Hecke%d" % (n + 1), Vector2(x, END_Z - 2.8 - row * 3.0 - rng.randf_range(0, 0.8)), rng)
			n += 2
			x += rng.randf_range(2.4, 3.0)
	_backdrop_main()


## Liegt z auf dieser Seite (side = ±1) in der Nähe eines Nebenwegs?
func _near_side_path(side: float, z: float, margin: float) -> bool:
	for entry in SIDE_PATHS:
		var pts: Array = entry[1]
		if signf((pts[0] as Vector2).x) != side:
			continue
		var lo := INF
		var hi := -INF
		for q in pts:
			lo = minf(lo, (q as Vector2).y)
			hi = maxf(hi, (q as Vector2).y)
		if z > lo - margin and z < hi + margin:
			return true
	return false


## Dunkelgrüne Kulisse hinter den Hecken (nur Bild, keine Kollision).
func _backdrop_panel(parent: Node, node_name: String, a: Vector2, b: Vector2) -> void:
	var mid := (a + b) * 0.5
	var mi := _node("MeshInstance3D", node_name, parent, Vector3(mid.x, 1.5, mid.y)) as MeshInstance3D
	mi.rotation.y = atan2((b - a).x, (b - a).y)
	var box := BoxMesh.new()
	box.size = Vector3(0.4, 10.0, (b - a).length() + 0.6)
	box.material = _backdrop_mat
	mi.mesh = box
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


var _backdrop_mat: StandardMaterial3D = null


func _backdrop_main() -> void:
	_backdrop_mat = _mat(Color(0.05, 0.1, 0.035))
	_backdrop_mat.roughness = 1.0
	var parent := _node("Node3D", "Kulisse", level)
	var top := START_Z + 6.0
	var bx := 26.0
	for side in [-1.0, 1.0]:
		# Seitenwand in Stücken, unterbrochen dort, wo ein Nebenweg nach außen geht
		var cuts := []
		for entry in SIDE_PATHS:
			var pts: Array = entry[1]
			if signf((pts[0] as Vector2).x) != side:
				continue
			var lo := INF
			var hi := -INF
			for q in pts:
				lo = minf(lo, (q as Vector2).y)
				hi = maxf(hi, (q as Vector2).y)
			cuts.append(Vector2(hi + 7.0, lo - 7.0))
		var from := top + 9.0
		var k := 0
		for c in cuts:
			_backdrop_panel(parent, "Seite%d_%d" % [int(side), k], Vector2(side * bx, from), Vector2(side * bx, c.x))
			# Querstücke bis zur Kulisse des Nebenwegs
			_backdrop_panel(parent, "Quer%d_%da" % [int(side), k], Vector2(side * bx, c.x), Vector2(side * (bx + 14.0), c.x))
			_backdrop_panel(parent, "Quer%d_%db" % [int(side), k], Vector2(side * bx, c.y), Vector2(side * (bx + 14.0), c.y))
			_backdrop_panel(parent, "Aussen%d_%d" % [int(side), k], Vector2(side * (bx + 14.0), c.x), Vector2(side * (bx + 14.0), c.y))
			from = c.y
			k += 1
		_backdrop_panel(parent, "Seite%d_%d" % [int(side), k], Vector2(side * bx, from), Vector2(side * bx, END_Z - 9.0))
	_backdrop_panel(parent, "Hinten", Vector2(-bx, top + 9.0), Vector2(bx, top + 9.0))
	_backdrop_panel(parent, "Vorn", Vector2(-bx, END_Z - 9.0), Vector2(bx, END_Z - 9.0))


## Eingänge der Nebenwege in der Seitenwand: (x der Wand, z der Mitte).
func _side_gaps() -> Array:
	var out := []
	for entry in SIDE_PATHS:
		var first: Vector2 = entry[1][0]
		out.append(Vector2(signf(first.x) * HALF, first.y))
	return out


func _wall_shape(body: Node, node_name: String, pos: Vector3, size: Vector3, yaw := 0.0) -> void:
	var shape := CollisionShape3D.new()
	shape.name = node_name
	shape.position = pos
	shape.rotation.y = yaw
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	_own(shape, body)


## Ein Dschungelwürfel, beliebig gedreht, leicht gekippt und verschieden hoch: keine Reihe sieht gleich aus.
func _hedge_at(parent: Node, packed: PackedScene, node_name: String, p: Vector2, rng: RandomNumberGenerator) -> void:
	var h := packed.instantiate() as Node3D
	h.name = node_name
	var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.12, 0.12)) \
		* Basis.from_scale(Vector3(rng.randf_range(0.85, 1.25), rng.randf_range(1.7, 3.0), rng.randf_range(0.85, 1.25)))
	h.transform = Transform3D(basis, Vector3(p.x, rng.randf_range(-2.2, -1.2), p.y))
	_own(h, parent)


# ---------- Boden: Ufer, Inseln, Blütenwiese ----------

func _ground() -> void:
	var g := _node("Node3D", "Boden", level)
	g.set_script(load("res://scripts/grass_field.gd"))
	g.set("blades_per_m2", 26.0)
	g.set("blade_height", Vector2(0.16, 0.4))
	g.set("random_seed", 1712)
	g.set("color_variation", 1.0)
	g.set("up_normal_blend", 0.65)
	g.set("flowers_per_m2", 0.25)
	var paths: Array[Vector4] = [Vector4(0, START_Z, 0, LAKE_START + 1.0)]
	g.set("worn_paths", paths)
	g.set("path_half_width", 0.6)
	g.set("path_opacity", 0.3)
	g.set("path_grass_retention", 0.6)
	var n := 0
	# Startufer z +8 .. -14
	for x in [-12.0, -8.0, -4.0, 0.0, 4.0, 8.0, 12.0]:
		for z in [8.0, 4.0, 0.0, -4.0, -8.0, -12.0]:
			_scene(GROUND, "Kachel%d" % n, g, Vector3(x, 0, z))
			n += 1
	# Inseln im See
	_island(g, "InselA", ISLAND_A, Vector2(3.5, 4.0), Vector4(0.8, 0.8, 0.4, 0.4), 21)
	_island(g, "InselB", ISLAND_B, Vector2(4.5, 3.5), Vector4(0.8, 0.8, 0.4, 0.4), 22)
	# Gegenüber: Ufer und Blütenwiese z -92 .. -174 (eigene Gruppe mit vielen Blumen)
	var meadow := _node("Node3D", "Wiese", level)
	meadow.set_script(load("res://scripts/grass_field.gd"))
	meadow.set("blades_per_m2", 24.0)
	meadow.set("blade_height", Vector2(0.14, 0.36))
	meadow.set("random_seed", 1713)
	meadow.set("color_variation", 1.0)
	meadow.set("up_normal_blend", 0.65)
	meadow.set("flowers_per_m2", 2.2)
	meadow.set("flower_colors", PackedColorArray([Color(0.95, 0.35, 0.55), Color(1.0, 0.85, 0.3),
		Color(0.7, 0.5, 1.0), Color(1.0, 0.55, 0.25), Color(0.95, 0.95, 0.95)]))
	var meadow_paths: Array[Vector4] = [Vector4(0, LAKE_END, 0, PRINCESS_POS.z + 3.0),
		Vector4(0, PRINCESS_POS.z - 3.0, 0, PORTAL_Z)]
	meadow.set("worn_paths", meadow_paths)
	meadow.set("path_half_width", 0.7)
	meadow.set("path_opacity", 0.35)
	meadow.set("path_grass_retention", 0.5)
	var z := LAKE_END - 2.0
	while z > END_Z:
		if not PITS.has(z):   # Gruben: hier fehlt eine Kachelreihe
			for x in [-12.0, -8.0, -4.0, 0.0, 4.0, 8.0, 12.0]:
				_scene(GROUND, "Kachel%d" % n, meadow, Vector3(x, 0, z))
				n += 1
		z -= 4.0
	# Ufer: unregelmäßige Grasränder über der geraden Kachelkante, damit das Wasser
	# nicht wie mit dem Lineal gezogen aussieht (Oberkante knapp unter den Kacheln).
	var k := 0
	for x in [-10.0, -5.0, 0.0, 5.0, 10.0]:
		var shore := _node("Node3D", "UferStart%d" % k, g, Vector3(x + 0.3 * k - 0.6, -0.02, LAKE_START - 0.2)) as Node3D
		shore.set_script(load("res://scripts/swamp_island.gd"))
		shore.set("half_size", Vector2(2.6, 0.5))
		shore.set("max_bulge", Vector4(0.6, 0.6, 1.0 if absf(x) > 2.0 else 0.6, 0.0))
		shore.set("island_seed", 300 + k)
		var far := _node("Node3D", "UferZiel%d" % k, meadow, Vector3(x - 0.4 * k + 0.8, -0.02, LAKE_END - 0.2)) as Node3D
		far.set_script(load("res://scripts/swamp_island.gd"))
		far.set("half_size", Vector2(2.6, 0.5))
		far.set("max_bulge", Vector4(0.6, 0.6, 0.0, 1.0 if absf(x) > 2.0 else 0.5))
		far.set("island_seed", 320 + k)
		k += 1


## Das alte Buch (früher in der Ruine am Ende von Level 1) liegt auf einem Podest am Startufer,
## noch vor Baro. Lesen setzt "book_found": ab dann meldet das Buch neue Notizen, alles aus
## Level 1 und 2 steht schon drin (GameState.unlock_note schreibt vorher still mit).
func _book_ruin() -> void:
	var ruin := _node("Node3D", "BuchRuine", level, BOOK_RUIN) as Node3D
	ruin.rotation.y = PI / 2.0   # lokal -z zeigt vom Weg weg (-x): Mauerreste hinter dem Podest
	var pedestal := _scene("res://scenes/ruins/ruin_pedestal.tscn", "Pedestal", ruin)
	pedestal.scale = Vector3(1.0, 1.17, 1.0)
	_scene("res://scenes/ruins/ruin_wall_corner_ruin.tscn", "WallCornerRuin", ruin, Vector3(-1.2, 0, -2.0), PI / 2.0)
	_scene("res://scenes/ruins/ruin_pillar_broken.tscn", "PillarBroken", ruin, Vector3(2.2, 0, -1.6))
	_scene("res://scenes/ruins/ruin_column_fallen.tscn", "ColumnFallen", ruin, Vector3(2.6, 0, -2.2), 0.4)
	var book := _scene("res://assets/props/old_book.glb", "old_book", ruin, Vector3(0, 1.48, 0))
	book.scale = Vector3(0.5, 0.1, 0.5)
	_scene("res://scenes/book_interaction.tscn", "BookInteraction", ruin)


func _island(parent: Node, node_name: String, center: Vector3, half: Vector2, bulge: Vector4, seed_value: int) -> void:
	var island := _node("Node3D", node_name, parent, center) as Node3D
	island.set_script(load("res://scripts/swamp_island.gd"))
	island.set("half_size", half)
	island.set("max_bulge", bulge)
	island.set("island_seed", seed_value)


# ---------- Der See ----------

func _lake() -> void:
	var lake := _node("Node3D", "See", level)
	# Wasser: klar und türkis, nicht so trüb wie der Sumpf in Level 3
	var water := _node("MeshInstance3D", "Wasser", lake, Vector3(0, WY, (LAKE_START + LAKE_END) * 0.5)) as MeshInstance3D
	var plane := PlaneMesh.new()
	plane.size = Vector2(2 * HALF + 12.0, LAKE_START - LAKE_END + 14.0)
	plane.subdivide_width = 30
	plane.subdivide_depth = 80
	water.mesh = plane
	var mat := ShaderMaterial.new()
	mat.shader = load(SEA_SHADER)
	mat.set_shader_parameter("calm_color", Color(0.05, 0.27, 0.3))
	mat.set_shader_parameter("wave_height", 0.06)
	mat.set_shader_parameter("roughness", 0.08)
	mat.set_shader_parameter("self_light", 0.12)
	mat.set_shader_parameter("ripple_strength", 0.55)
	mat.set_shader_parameter("shallow_color", Color(0.3, 0.65, 0.6))
	mat.set_shader_parameter("clarity", 2.2)
	mat.set_shader_parameter("shore_foam", 0.6)
	mat.set_shader_parameter("shore_foam_width", 0.25)
	water.material_override = mat
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Seegrund, damit unter der Oberfläche nicht der Himmel durchscheint
	var bed := _node("MeshInstance3D", "Seegrund", lake, Vector3(0, -3.0, (LAKE_START + LAKE_END) * 0.5)) as MeshInstance3D
	var bed_plane := PlaneMesh.new()
	bed_plane.size = plane.size
	bed_plane.material = _mat(Color(0.12, 0.16, 0.1))
	bed.mesh = bed_plane
	# Wer ins Wasser fällt, ist ein Leben los (wie im Sumpf)
	var kill := _area("res://scripts/kill_zone.gd", "KillZone", lake,
		Vector3(0, WY - 2.3, (LAKE_START + LAKE_END) * 0.5), Vector3(2 * HALF + 4.0, 4.0, LAKE_START - LAKE_END - 0.6))
	kill.name = "KillZone"
	_area("res://scripts/kill_zone.gd", "KillZoneTief", level, Vector3(0, -14, -80), Vector3(80, 4, 260))

	var parcours := _node("Node3D", "Parcours", lake)
	var n := 0
	for p in STONES_A:
		_stone(parcours, "Stein%d" % n, p)
		n += 1
	for i in PADS_A.size():
		_pad(parcours, "Seerose%d" % i, PADS_A[i])
	_checkpoint("gp_insel_a", parcours, ISLAND_A + Vector3(0, 0, 1.5), 2.2)
	_coin(parcours, ISLAND_A + Vector3(-2.0, 1.0, -2.0))

	# Treibholz: fährt quer, man fährt mit bis zum Stein rechts
	var log_body := _node("AnimatableBody3D", "Treibholz", parcours, Vector3(-5.0, WY, LOG_Z)) as AnimatableBody3D
	log_body.set_script(load("res://scripts/drifting_log.gd"))
	log_body.set("travel", Vector3(10, 0, 0))
	log_body.set("speed", 1.6)
	var log_shape := CollisionShape3D.new()
	log_shape.name = "Shape"
	var log_box := BoxShape3D.new()
	log_box.size = Vector3(4, 0.5, 1.5)
	log_shape.shape = log_box
	_own(log_shape, log_body)
	_model(LOG, log_body, "Model", Vector3(0, -0.4, 0), Vector3(4.3, 0.75, 1.6))
	_stone(parcours, "SteinTreibholz", STONE_LOG)
	_coin(parcours, Vector3(0, 1.4, LOG_Z))

	# Liane über die breite Stelle, Baum daneben wie in Level 3
	var vine := _node("Node3D", "Liane", parcours, VINE) as Node3D
	vine.set_script(load("res://scripts/vine.gd"))
	vine.set("length", 6.5)
	var ranke := _scene(VINE_MODEL, "Ranke", vine)
	ranke.transform = Transform3D(Basis.from_scale(Vector3(1, 3.25, 1)), Vector3(0.00172, -6.5, -0.002062))
	var tree := _node("Node3D", "LianenBaum", parcours, Vector3(VINE.x - 7.5, -1, VINE.z)) as Node3D
	# Stamm links neben beiden Lianen (die Krone reicht über beide)
	tree.transform = Transform3D(Basis(Vector3.UP, 0.8).orthonormalized(), Vector3(-5.5, -1, VINE.z - 1.0))
	var mangrove := _scene(MANGROVE, "Model", tree)
	mangrove.transform = Transform3D(Basis.from_scale(Vector3.ONE * 7.832035), Vector3(0.10831756, 5.718404, -0.04134488))
	_coin(parcours, VINE + Vector3(0, -5.0, -2.5))

	_checkpoint("gp_insel_b", parcours, ISLAND_B + Vector3(0, 0, 1.5), -2.2)
	n = 0
	for entry in LAST_STRETCH:
		if entry[0] == "stone":
			_stone(parcours, "SteinB%d" % n, entry[1])
		else:
			_pad(parcours, "SeeroseB%d" % n, entry[1])
		n += 1
	_coin(parcours, Vector3(0.0, 1.0, -85.0))

	# Baros Felsen links: auch der Spieler kann darauf (weiter Sprung von Insel A oder vom
	# Treibholz), von dort geht es mit der linken Liane zu Insel B.
	var rock := _node("StaticBody3D", "BarosFelsen", parcours, BARO_ROCK + Vector3(0, -1.3, 0)) as StaticBody3D
	var rock_shape := CollisionShape3D.new()
	rock_shape.name = "Shape"
	var rock_cyl := CylinderShape3D.new()
	rock_cyl.radius = 1.35
	rock_cyl.height = 3.0
	rock_shape.shape = rock_cyl
	_own(rock_shape, rock)
	_model(BOULDER, rock, "Model", Vector3(0, -1.3, 0), Vector3(3.1, 2.6, 2.9), 0.7)
	var vine_l := _node("Node3D", "LianeLinks", parcours, VINE_LEFT) as Node3D
	vine_l.set_script(load("res://scripts/vine.gd"))
	vine_l.set("length", 6.5)
	var ranke_l := _scene(VINE_MODEL, "Ranke", vine_l)
	ranke_l.transform = Transform3D(Basis.from_scale(Vector3(1, 3.25, 1)), Vector3(0.00172, -6.5, -0.002062))
	_coin(parcours, BARO_ROCK + Vector3(0, 1.2, 0))

	_hint("HinweisSee", lake, Vector3(0, 0, LAKE_START + 3.0),
		"Graue Steine tragen. Seerosen sinken, wenn man stehen bleibt.\nIm Laufen zweimal %s: weiter Sprung.", "jump")


func _stone(parent: Node, node_name: String, p: Vector2) -> void:
	var body := _node("StaticBody3D", node_name, parent, Vector3(p.x, -0.6, p.y)) as StaticBody3D
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.1
	cyl.height = 1.2
	shape.shape = cyl
	_own(shape, body)
	# Echter Fels (Meshy) statt glattem Kiesel: jeder Stein anders gedreht, gekippt und groß.
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.y * 37.0 + p.x * 101.0)
	var holder := _model(BOULDER, body, "Model", Vector3(0, -1.05 + rng.randf_range(-0.05, 0.08), 0),
		Vector3(rng.randf_range(2.4, 2.9), rng.randf_range(1.6, 1.85), rng.randf_range(2.3, 2.8)), rng.randf() * TAU)
	holder.rotation.x = rng.randf_range(-0.06, 0.06)
	holder.rotation.z = rng.randf_range(-0.06, 0.06)


func _pad(parent: Node, node_name: String, p: Vector2) -> void:
	_scene("res://scenes/lily_pad.tscn", node_name, parent, Vector3(p.x, WY, p.y))


func _lake_dressing() -> void:
	var d := _node("Node3D", "SeeDeko", level)
	# Schilf und Seerosen am Rand, Palmen und Bäume an den Ufern und auf den Inseln
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for side in [-1.0, 1.0]:
		var z := LAKE_START - 2.0
		while z > LAKE_END + 2.0:
			_deco(REEDS, d, Vector3(side * rng.randf_range(9.0, 11.5), WY - 0.3, z), rng.randf_range(1.4, 2.2), rng.randf() * TAU)
			if rng.randf() < 0.6:
				_model(LILY_DECO, d, "SeeroseDeko%d" % _i, Vector3(side * rng.randf_range(5.5, 9.0), WY + 0.02, z + rng.randf_range(-1.5, 1.5)),
					Vector3(rng.randf_range(1.0, 1.8), 0.08, 0), rng.randf() * TAU)
				_i += 1
			z -= rng.randf_range(4.0, 6.5)
	for p in [Vector3(-8, 0, -10), Vector3(8.5, 0, -6), Vector3(-9, 0, 2), Vector3(9, 0, 5)]:
		_deco(PALM, d, p, rng.randf_range(7.0, 9.0), rng.randf() * TAU)
	# Seeufer links und rechts: Felsen, Uferbäume und umgestürzte Stämme in unregelmäßigen
	# Abständen, halb im Wasser. Sie brechen die gerade Kante (nur Kulisse, ohne Kollision).
	for side in [-1.0, 1.0]:
		var z := LAKE_START - rng.randf_range(1.0, 4.0)
		while z > LAKE_END + 3.0:
			var roll := rng.randf()
			var x: float = side * rng.randf_range(10.6, 13.0)
			if roll < 0.45:
				var s := rng.randf_range(1.6, 3.4)
				var rock := _model(BOULDER, d, "UferFels%d" % _i, Vector3(x, WY - s * 0.35, z),
					Vector3(s * rng.randf_range(0.9, 1.5), s, s * rng.randf_range(0.9, 1.4)), rng.randf() * TAU)
				rock.rotation.z = rng.randf_range(-0.2, 0.2)
				_i += 1
			elif roll < 0.62:   # Gruppe aus zwei, drei Brocken
				for c in rng.randi_range(2, 3):
					var s2 := rng.randf_range(1.0, 2.2)
					_model(BOULDER, d, "UferBrocken%d" % _i, Vector3(x + rng.randf_range(-1.2, 1.2), WY - s2 * 0.4, z + rng.randf_range(-1.5, 1.5)),
						Vector3(s2 * rng.randf_range(0.9, 1.4), s2, 0), rng.randf() * TAU)
					_i += 1
			elif roll < 0.78:
				_deco(KAPOK, d, Vector3(side * rng.randf_range(12.0, 13.5), WY - 0.6, z), rng.randf_range(3.5, 5.5), rng.randf() * TAU)
			elif roll < 0.9:
				var log_deco := _model(FALLEN_LOG, d, "UferStamm%d" % _i, Vector3(x - side * 1.0, WY - 0.7, z),
					Vector3(rng.randf_range(5.0, 7.0), 0, 0), side * rng.randf_range(0.3, 0.9) + (PI if rng.randf() < 0.5 else 0.0))
				log_deco.rotation.z = rng.randf_range(-0.12, 0.12)
				_i += 1
			else:
				_deco(MANGROVE, d, Vector3(side * rng.randf_range(12.0, 13.5), -1.0, z), rng.randf_range(6.0, 9.0), rng.randf() * TAU)
			if rng.randf() < 0.7:
				_deco([FERN, MONSTERA, BANANA][rng.randi() % 3], d, Vector3(side * rng.randf_range(12.5, 14.0), WY + 0.1, z + rng.randf_range(-1.5, 1.5)),
					rng.randf_range(1.2, 2.4), rng.randf() * TAU)
			z -= rng.randf_range(2.5, 6.0)
	for p in [Vector3(-6, 0, 4), Vector3(6, 0, -2), Vector3(-5, 0, -8)]:
		_deco(FERN, d, p, 1.2, rng.randf() * TAU)
	# Insel A und B
	_deco(PALM, d, ISLAND_A + Vector3(-2.6, 0, -2.5), 7.5, 1.0)
	_deco(BANANA, d, ISLAND_A + Vector3(2.8, 0, -3.0), 2.4, 2.0)
	_deco(FERN, d, ISLAND_A + Vector3(-2.8, 0, 2.6), 1.1, 0.5)
	_deco(PALM, d, ISLAND_B + Vector3(2.8, 0, -2.6), 8.0, 2.4)
	_deco(MONSTERA, d, ISLAND_B + Vector3(-2.8, 0, -2.4), 1.6, 0.3)
	_deco(FERN, d, ISLAND_B + Vector3(2.9, 0, 2.6), 1.1, 1.5)
	# Ufer gegenüber
	for p in [Vector3(-9, 0, -95), Vector3(9, 0, -97), Vector3(-8.5, 0, -104), Vector3(8.8, 0, -108)]:
		_deco(PALM, d, p, rng.randf_range(7.0, 9.0), rng.randf() * TAU)


# ---------- Blütenpfad ----------

## Blütenstauden am Pfad; auf ihnen sitzen die Falter (ANCHORS in der Höhe der Blüten).
var _flower_spots: PackedVector3Array = PackedVector3Array()


func _blossom_path() -> void:
	var b := _node("Node3D", "Bluetenpfad", level)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	_checkpoint("gp_ufer", b, Vector3(0, 0, LAKE_END - 4.0), 3.0)
	# große Blütenstauden links und rechts, die Falter sitzen darauf
	var spots := [Vector3(-5.5, 0, -114), Vector3(6.0, 0, -118), Vector3(-7.0, 0, -124), Vector3(4.5, 0, -124.5),
		Vector3(-4.0, 0, -136), Vector3(7.5, 0, -137), Vector3(-7.5, 0, -142), Vector3(5.0, 0, -146),
		Vector3(-6.0, 0, -163), Vector3(6.5, 0, -163)]
	var kinds := [HELICONIA, PARADISE, BROMELIAD]
	for i in spots.size():
		var p: Vector3 = spots[i]
		var kind: String = kinds[i % kinds.size()]
		var h := 1.6 if kind != BROMELIAD else 0.9
		_deco(kind, b, p, h, rng.randf() * TAU)
		for k in 3:
			var off := Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.2, 1.2))
			_deco(FLOWERS[(i + k) % 3], b, p + off, rng.randf_range(0.5, 0.8), rng.randf() * TAU)
		_flower_spots.append(p + Vector3(0, h * 0.85, 0))
	# Büsche und Bäume am Rand
	var z := LAKE_END - 8.0
	while z > END_Z + 4.0:
		for side in [-1.0, 1.0]:
			var near_gap := false
			for gap in _side_gaps():
				if signf(gap.x) == side and absf(z - gap.y) < 5.0:
					near_gap = true
			if near_gap or PITS.any(func(pz): return absf(z - pz) < 2.6):
				continue
			if rng.randf() < 0.55:
				_deco([BANANA, MONSTERA, FERN][rng.randi() % 3], b, Vector3(side * rng.randf_range(9.0, 10.5), 0, z), rng.randf_range(1.4, 2.6), rng.randf() * TAU)
			if rng.randf() < 0.3:
				_deco([TREE_M, PALM][rng.randi() % 2], b, Vector3(side * 10.5, 0, z + 2.0), rng.randf_range(6.0, 9.0), rng.randf() * TAU)
		z -= 5.0
	# Kleine Blumeninseln überall auf der Wiese
	for i in 40:
		var p := Vector3(rng.randf_range(-8.5, 8.5), 0, rng.randf_range(-112.0, -170.0))
		if absf(p.x) < 1.4:
			continue
		_deco(FLOWERS[i % 3], b, p, rng.randf_range(0.4, 0.7), rng.randf() * TAU)
	# Ein Falter am Hauptweg (er fliegt nur zwischen den Blüten am Weg hin und her),
	# die anderen vier sitzen in den Nebenwegen (_side_paths).
	var falter := _node("Node3D", "Falter", b)
	# Paul (18.12.): der fünfte Falter sitzt nahe bei der Prinzessin und fliegt nur zwischen
	# den Blüten vor ihr hin und her (zwischen zweiter und dritter Grube)
	var near_princess := PackedVector3Array([_flower_spots[4], _flower_spots[5], _flower_spots[6], _flower_spots[7]])
	var f := _node("Node3D", "Falter1", falter, _flower_spots[7]) as Node3D
	f.set_script(load("res://scripts/butterfly.gd"))
	f.set("butterfly_id", "1")
	f.set("anchors", near_princess)
	_hint("HinweisFalter", b, Vector3(0, 0, -112),
		"Blaue Falter! Sie fliegen auf, wenn man rennt oder springt.\nGeduckt (%s) anschleichen und mit BENUTZEN fangen.\nDie meisten verstecken sich in den Nebenwegen.", "crouch")
	_coin(b, Vector3(-7.0, 1.0, -150))
	_checkpoint("gp_wiese", b, Vector3(0, 0, -135.0), 3.0)


# ---------- Nebenwege ----------

## Zwei verwinkelte Wege links und rechts vom Blütenpfad, dicht umwachsen. In jedem sitzen
## zwei Falter, die nur zwischen den Blüten ihres Weges hin und her fliegen.
func _side_paths() -> void:
	var root_node := _node("Node3D", "Nebenwege", level)
	var meadow := level.get_node("Wiese")
	var packed := load(HEDGE) as PackedScene
	var falter := level.get_node("Bluetenpfad/Falter")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var butterfly := 2
	for entry in SIDE_PATHS:
		var name_str: String = entry[0]
		var pts: Array = entry[1]
		var node := _node("Node3D", name_str, root_node) as Node3D
		# Waldboden unter dem ganzen Bereich (dunkles Laub), darauf der grasige Weg
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for q in pts:
			lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
			hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
		lo -= Vector2(6, 6)
		hi += Vector2(6, 6)
		# Der Waldboden bleibt außerhalb des Hauptwegs, sonst läge er als Brücke über den Gruben
		if (pts[0] as Vector2).x < 0.0:
			hi.x = minf(hi.x, -HALF - 0.5)
		else:
			lo.x = maxf(lo.x, HALF + 0.5)
		var floor_center := Vector3((lo.x + hi.x) * 0.5, -0.06, (lo.y + hi.y) * 0.5)
		var floor_mesh := _node("MeshInstance3D", "Waldboden", node, floor_center) as MeshInstance3D
		var plane := PlaneMesh.new()
		plane.size = hi - lo
		plane.material = load("res://assets/terrain/materials/grass_ground.tres")
		floor_mesh.mesh = plane
		_box_body("WaldbodenKollision", node, floor_center - Vector3(0, 0.5, 0), Vector3(plane.size.x, 1.0, plane.size.y))
		# Weg aus organischen Grasflächen, eine je Abschnitt und eine an jeder Biegung
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var c: Vector2 = pts[i + 1]
			var mid := (a + c) * 0.5
			var seg := c - a
			var isl := _node("Node3D", "%sWeg%d" % [name_str, i], meadow, Vector3(mid.x, -0.01 * (i % 2), mid.y)) as Node3D
			isl.rotation.y = atan2(seg.x, seg.y)
			isl.set_script(load("res://scripts/swamp_island.gd"))
			isl.set("half_size", Vector2(PATH_W * 0.5 - 0.5, seg.length() * 0.5))
			isl.set("max_bulge", Vector4(0.5, 0.5, 0.6, 0.6))
			isl.set("island_seed", 700 + i + butterfly * 10)
			isl.set("dry", true)
		for i in range(1, pts.size()):
			var q: Vector2 = pts[i]
			var last := i == pts.size() - 1
			var corner := _node("Node3D", "%sBiegung%d" % [name_str, i], meadow, Vector3(q.x, -0.005, q.y)) as Node3D
			corner.rotation.y = rng.randf() * TAU
			corner.set_script(load("res://scripts/swamp_island.gd"))
			var r := PATH_W * (0.62 if last else 0.38)
			corner.set("half_size", Vector2(r, r))
			corner.set("max_bulge", Vector4(0.5, 0.5, 0.5, 0.5))
			corner.set("island_seed", 760 + i + butterfly * 10)
			corner.set("dry", true)
		# Unsichtbare Wände entlang beider Ränder, am Ende eine Querwand
		var walls := _node("StaticBody3D", "Waende", node)
		var half_w := PATH_W * 0.5 + 1.0
		for side in [-1.0, 1.0]:
			var line := _offset_line(pts, side * half_w)
			for i in line.size() - 1:
				var a: Vector2 = line[i]
				var c: Vector2 = line[i + 1]
				var seg := c - a
				var mid := (a + c) * 0.5
				_wall_shape(walls, "Wand%d_%d" % [int(side), i], Vector3(mid.x, 15, mid.y), Vector3(1.0, 40, seg.length() + 1.0), atan2(seg.x, seg.y))
			# Dichter Dschungel dahinter
			for row in 2:
				var outer := _offset_line(pts, side * (half_w + 4.3 + row * 3.0))   # Würfel ragen bis 3,8 m
				for i in outer.size() - 1:
					var a: Vector2 = outer[i]
					var c: Vector2 = outer[i + 1]
					var steps := maxi(2, int(ceilf((c - a).length() / 2.3)) + 1)
					for s in steps + 1:
						var q := a.lerp(c, (s + rng.randf_range(-0.2, 0.2)) / steps)
						if absf(q.x) < HALF + 4.0:   # nicht in den Hauptweg hineinragen
							continue
						_hedge_at(node, packed, "Hecke%d" % _i, q + Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4)), rng)
						_i += 1
		var end_a: Vector2 = pts[pts.size() - 2]
		var end_b: Vector2 = pts[pts.size() - 1]
		var dir := (end_b - end_a).normalized()
		var cap := end_b + dir * (PATH_W * 0.62 + 1.0)
		_wall_shape(walls, "Ende", Vector3(cap.x, 15, cap.y), Vector3(2 * half_w + 2.0, 40, 1.0), atan2(dir.x, dir.y))
		var cap_hedge := cap + dir * 2.6
		_hedge_at(node, packed, "HeckeEnde", cap_hedge, rng)
		_hedge_at(node, packed, "HeckeEnde2", cap_hedge + Vector2(dir.y, -dir.x) * 3.5, rng)
		_hedge_at(node, packed, "HeckeEnde3", cap_hedge - Vector2(dir.y, -dir.x) * 3.5, rng)
		# Bäume, die über den Weg ragen, Farn und Blüten am Rand
		for i in range(1, pts.size()):
			var q: Vector2 = pts[i]
			var side := 1.0 if i % 2 == 0 else -1.0
			var seg_dir := ((pts[i] as Vector2) - (pts[i - 1] as Vector2)).normalized()
			var normal := Vector2(-seg_dir.y, seg_dir.x) * side
			_deco([TREE_M, PALM, TREE_L][i % 3], node, Vector3(q.x + normal.x * (half_w + 0.8), 0, q.y + normal.y * (half_w + 0.8)),
				rng.randf_range(6.0, 9.0), rng.randf() * TAU)
			_deco([FERN, MONSTERA][i % 2], node, Vector3(q.x - normal.x * (half_w - 0.3), 0, q.y - normal.y * (half_w - 0.3)),
				rng.randf_range(1.2, 1.8), rng.randf() * TAU)
		# Blütenstauden für die Falter: an jeder Biegung am Wegrand
		var anchors := PackedVector3Array()
		var kinds := [HELICONIA, PARADISE, HELICONIA, PARADISE]
		for i in range(1, pts.size()):
			var q: Vector2 = pts[i]
			var seg_dir := ((pts[i] as Vector2) - (pts[i - 1] as Vector2)).normalized()
			var normal := Vector2(-seg_dir.y, seg_dir.x) * (1.0 if i % 2 == 1 else -1.0)
			var spot := Vector3(q.x + normal.x * (PATH_W * 0.5 - 0.4), 0, q.y + normal.y * (PATH_W * 0.5 - 0.4))
			_deco(kinds[(i - 1) % kinds.size()], node, spot, 1.6, rng.randf() * TAU)
			for k in 2:
				var off := Vector3(rng.randf_range(-0.9, 0.9), 0, rng.randf_range(-0.9, 0.9))
				_deco(FLOWERS[(i + k) % 3], node, spot + off, rng.randf_range(0.5, 0.8), rng.randf() * TAU)
			anchors.append(spot + Vector3(0, 1.6 * 0.85, 0))
		for start in [1, 3]:
			var bf := _node("Node3D", "Falter%d" % butterfly, falter, anchors[start]) as Node3D
			bf.set_script(load("res://scripts/butterfly.gd"))
			bf.set("butterfly_id", str(butterfly))
			bf.set("anchors", anchors)
			butterfly += 1
		var tip: Vector2 = pts[pts.size() - 1]
		_coin(node, Vector3(tip.x, 1.0, tip.y))


## Polylinie um `dist` seitlich versetzt (Gehrung an den Ecken), x/z.
func _offset_line(pts: Array, dist: float) -> Array:
	var out := []
	for i in pts.size():
		var n_prev := Vector2.ZERO
		var n_next := Vector2.ZERO
		if i > 0:
			var d := ((pts[i] as Vector2) - (pts[i - 1] as Vector2)).normalized()
			n_prev = Vector2(-d.y, d.x)
		if i < pts.size() - 1:
			var d2 := ((pts[i + 1] as Vector2) - (pts[i] as Vector2)).normalized()
			n_next = Vector2(-d2.y, d2.x)
		var n := (n_prev + n_next).normalized() if i > 0 and i < pts.size() - 1 else (n_next if i == 0 else n_prev)
		var ref := n_next if i < pts.size() - 1 else n_prev
		out.append((pts[i] as Vector2) + n * dist / maxf(n.dot(ref), 0.5))
	return out


# ---------- Gruben ----------

## Quer über den Blütenpfad fehlt je eine Kachelreihe. Die Ränder sind unregelmäßige
## Grasböschungen, die Lücke ist 2,6 bis 3,2 m breit: mit Anlauf springen, wer hineinfällt,
## verliert ein Leben.
func _pits() -> void:
	var pits := _node("Node3D", "Gruben", level)
	# Echte Felstextur (dieselben PBR-Bilder wie die Höhlen in Level 4), weltbezogen projiziert
	var ground := _pbr_mat("rocky_terrain", 0.5, Color(0.22, 0.19, 0.15))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	var n := 0
	for zc in PITS:
		var z: float = zc
		var pit := _node("Node3D", "Grube%d" % n, pits, Vector3(0, 0, z)) as Node3D
		# Kante: Felsband 0,5 m breit vor der Kachelkante (begehbar), darunter die Wand.
		# Lücke dazwischen 3 m. Keine Grasinseln mehr (deren Halme hingen sichtbar in der Grube).
		var rock_mat := (load("res://assets/cave/cave_rock.tres") as ShaderMaterial).duplicate() as ShaderMaterial
		rock_mat.set_shader_parameter("wet_strength", 0.0)       # trockener Fels, kein Glanz
		rock_mat.set_shader_parameter("moss_strength", 1.0)
		rock_mat.set_shader_parameter("tile_size", 1.6)
		rock_mat.set_shader_parameter("macro_contrast", 0.45)
		rock_mat.set_shader_parameter("normal_strength", 1.0)
		rock_mat.set_shader_parameter("tint", Color(0.78, 0.7, 0.6))
		for k in 2:
			var s := 1.0 if k == 0 else -1.0
			var wall := _box_body("Wand%d" % k, pit, Vector3(0, -3.3, s * 1.75), Vector3(30, 6.6, 0.5))
			wall.set_meta("footstep_surface", "stone")
			# Sichtbare Wand: zerklüftete Felsfläche (Rauschen) mit der Höhlenfels-Textur aus Level 4
			var wm := MeshInstance3D.new()
			wm.name = "Fels"
			wm.mesh = _rock_face_mesh(30.0, 6.4, 900 + n * 2 + k)
			wm.material_override = rock_mat
			wm.position = Vector3(0, 3.1, -s * 0.25 + s * 0.7)   # zurückgesetzt: sichtbar erst unter der Meshy-Wand
			wm.rotation.y = 0.0 if s > 0 else PI
			_own(wm, wall)
			# Meshy-Grubenwand (Erde, Felsschichten, Wurzeln, Farn an der Kante), Stück an Stück
			var px := -14.0
			var piece := 0
			while px < 14.5:
				var sc := rng.randf_range(0.9, 1.1)
				var w := _model(PIT_WALL, pit, "Wand%d_%d" % [k, piece],
					Vector3(px, -4.2 * sc + rng.randf_range(-0.05, 0.0), s * (1.5 + 0.29 * sc)),
					Vector3(4.0 * sc, 4.19 * sc, 0.58 * sc), (PI if s > 0 else 0.0) + rng.randf_range(-0.06, 0.06))
				px += 3.5 * sc
				piece += 1
		var bottom := _node("MeshInstance3D", "Grund", pit, Vector3(0, -6.0, 0)) as MeshInstance3D
		var bottom_mesh := BoxMesh.new()
		bottom_mesh.size = Vector3(30, 0.4, 3.6)
		bottom_mesh.material = ground
		bottom.mesh = bottom_mesh
		# ein paar Felsbrocken und Wurzelstämme unten, damit die Grube nicht leer aussieht
		for k in 4:
			_model(BOULDER, pit, "Brocken%d" % k, Vector3(rng.randf_range(-10, 10), -5.9, rng.randf_range(-0.8, 0.8)),
				Vector3(rng.randf_range(1.0, 1.8), rng.randf_range(0.8, 1.4), 0), rng.randf() * TAU)
		# Steine und Farn an den Rändern brechen die gerade Kante (außerhalb der Sprungbahn)
		for k in 6:
			var rx := rng.randf_range(3.0, 11.5) * (1.0 if k % 2 == 0 else -1.0)
			var rz := (2.3 if k < 3 else -2.3) + rng.randf_range(-0.2, 0.4) * (1.0 if k < 3 else -1.0)
			if k % 3 == 2:
				_deco(FERN, pit, Vector3(rx, 0, rz), rng.randf_range(0.9, 1.4), rng.randf() * TAU)
			else:
				_model(BOULDER, pit, "Randstein%d" % k, Vector3(rx, -0.35, rz),
					Vector3(rng.randf_range(0.9, 1.5), rng.randf_range(0.6, 0.9), 0), rng.randf() * TAU)
		var kill := _area("res://scripts/kill_zone.gd", "KillZone", pit, Vector3(0, -3.0, 0), Vector3(30, 3.0, 3.6))
		kill.name = "KillZone"
		n += 1
	_hint("HinweisGrube", pits, Vector3(0, 0, -100.0), "Eine Grube! Mit Anlauf (%s) hinüberspringen.", "jump")
	_coin(pits, Vector3(0, 1.8, -130.0))


## Felswand als Gitter (x quer, y nach unten), nach -z (in die Grube) unregelmäßig ausgebeult.
## Oben knickt sie zur begehbaren Felskante um (0,5 m, Oberseite y = 0).
func _rock_face_mesh(width: float, depth: float, seed_value: int) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.7
	noise.fractal_octaves = 4
	var cell := 0.25
	var nx := int(width / cell) + 1
	var rows: Array[float] = [0.5, 0.25, 0.02]   # Kante oben (z rückwärts, y = 0)
	var ny := int(depth / cell) + 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid: Array = []
	for j in ny + rows.size():
		var row := PackedVector3Array()
		for i in nx:
			var x := -width * 0.5 + i * cell
			var p: Vector3
			if j < rows.size():
				var e := noise.get_noise_2d(x * 1.3, 40.0 + j) * 0.06
				p = Vector3(x, e, rows[j])
			else:
				var y := -(j - rows.size() + 1) * cell
				var amp := clampf(-y / 0.6, 0.0, 1.0) * 0.5
				var bump := (noise.get_noise_2d(x, y * 1.6) * 0.5 + 0.5) * amp
				var ledge := maxf(0.0, noise.get_noise_2d(x * 0.35, y * 4.0)) * amp * 0.8   # waagrechte Schichten
				p = Vector3(x + noise.get_noise_2d(y, x) * 0.08, y + noise.get_noise_2d(x * 2.0, y) * 0.06, -(bump + ledge))
			row.append(p)
		grid.append(row)
	for j in grid.size() - 1:
		for i in nx - 1:
			var a: Vector3 = grid[j][i]
			var b: Vector3 = grid[j][i + 1]
			var c: Vector3 = grid[j + 1][i]
			var d: Vector3 = grid[j + 1][i + 1]
			st.add_vertex(a)
			st.add_vertex(c)
			st.add_vertex(b)
			st.add_vertex(b)
			st.add_vertex(c)
			st.add_vertex(d)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


## PBR-Material aus assets/cave/textures/<name>_*_1k.jpg, Triplanar in Weltkoordinaten.
func _pbr_mat(tex_name: String, scale: float, tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var base := "res://assets/cave/textures/" + tex_name
	m.albedo_texture = load(base + "_diffuse_1k.jpg")
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = load(base + "_nor_gl_1k.jpg")
	m.roughness_texture = load(base + "_rough_1k.jpg")
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	return m


# ---------- Figuren ----------

func _baro() -> void:
	var baro := _node("Node3D", "Baro", level, Vector3(3, 0, -11)) as Node3D
	baro.set_script(load("res://scripts/baro.gd"))
	if ResourceLoader.exists(PUMA):
		# Wie der Jaguar: Modell 1,4-fach, Füße des GLB bei y = -0,525
		var model := _scene(PUMA, "Model", baro)
		model.scale = Vector3.ONE * 1.4
		model.position = Vector3(0, 0.735, 0)
	else:
		_placeholder(baro, Color(0.72, 0.55, 0.36), Vector3(0.5, 0.8, 1.6))
	var spots := _node("Node3D", "BaroPlaetze", level)
	for entry in [["Start", Vector3(3, 0, -11)], ["InselA", ISLAND_A + Vector3(2.0, 0, -2.0)],
			["InselB", ISLAND_B + Vector3(1.5, 0, -1.5)], ["InselBBlick", ISLAND_B + Vector3(0, 0, 4.0)],
			["Ufer", Vector3(3, 0, LAKE_END - 3.0)], ["UferBlick", Vector3(0, 0, LAKE_END + 2.0)],
			["Weg", Vector3(-9, 0, LAKE_END - 18.0)]]:
		_node("Marker3D", entry[0], spots, entry[1])
	var routes := _node("Node3D", "BaroWege", level)
	var a := _node("Node3D", "ZurInselA", routes)
	var k := 0
	for p in STONES_A:
		_node("Marker3D", "P%d" % k, a, Vector3(p.x, 0, p.y))
		k += 1
	for p in PADS_A:
		_node("Marker3D", "P%d" % k, a, Vector3(p.x, WY + 0.1, p.y))
		k += 1
	var b := _node("Node3D", "ZurInselB", routes)
	_node("Marker3D", "P0", b, BARO_ROCK + Vector3(0, 0.2, 0))
	var c := _node("Node3D", "ZumUfer", routes)
	k = 0
	for entry in LAST_STRETCH:
		var p: Vector2 = entry[1]
		_node("Marker3D", "P%d" % k, c, Vector3(p.x, 0.0 if entry[0] == "stone" else WY + 0.1, p.y))
		k += 1


func _princess() -> void:
	var princess := _node("Node3D", "Prinzessin", level, PRINCESS_POS) as Node3D
	if ResourceLoader.exists(PRINCESS):
		# Meshy-Rig: Skelett mit Maßstab 0,01, Figur schon in Metern (1,55 m), Füße bei 0
		var model := _scene(PRINCESS, "Model", princess)
		model.scale = Vector3.ONE * 1.05
	else:
		_placeholder(princess, Color(0.3, 0.6, 0.35), Vector3(0.45, 1.62, 0.35))
	var talk := _area("res://scripts/talk_zone.gd", "Sprechen", princess, Vector3(0, 0, 1.5), Vector3(4, 3, 3.5), Vector3(0, 1.5, 0))
	talk.set("prompt", "Mit der Prinzessin sprechen")
	# Hier steht der Spieler während der Gespräche (links vor ihr, die Kamera schaut von rechts)
	var stand := _node("Marker3D", "Spielerplatz", princess, Vector3(-1.1, 0, 2.0)) as Marker3D
	stand.rotation.y = -0.5
	# Kleiner Garten: Steinkreis aus Blütenstauden um die Prinzessin
	var g := _node("Node3D", "Garten", level)
	for i in 6:
		var a := PI * 0.15 + i * PI * 0.14
		var p := PRINCESS_POS + Vector3(cos(a + PI) * 3.6, 0, -sin(a) * 3.0 - 0.5)
		_deco([HELICONIA, PARADISE][i % 2], g, p, 1.3, a)
	_deco(TREE_L, g, PRINCESS_POS + Vector3(-6.5, 0, -4.0), 11.0, 0.4)
	_deco(TREE_L, g, PRINCESS_POS + Vector3(6.5, 0, -5.0), 10.0, 2.1)


func _placeholder(parent: Node, color: Color, size: Vector3) -> void:
	var mesh := _node("MeshInstance3D", "Platzhalter", parent, Vector3(0, size.y * 0.5, 0)) as MeshInstance3D
	var box := BoxMesh.new()
	box.size = size
	box.material = _mat(color)
	mesh.mesh = box


func _triggers() -> void:
	var t := _node("Node3D", "Ausloeser", level)
	_area("", "BaroTreffen", t, Vector3(0, 0, -5.0), Vector3(20, 4, 3), Vector3(0, 2, 0))
	_area("", "BaroInsel", t, ISLAND_A + Vector3(0, 0, 2.5), Vector3(8, 4, 3), Vector3(0, 2, 0))
	_area("", "BaroSturz", t, ISLAND_B + Vector3(0, 0, 2.0), Vector3(8, 4, 3), Vector3(0, 2, 0))
	_area("", "BaroAbschied", t, Vector3(0, 0, LAKE_END - 1.0), Vector3(20, 4, 3), Vector3(0, 2, 0))


# ---------- Cutscenes ----------

## Wie _cutscene in tools/act2/build_act2.gd: Kamera-Schlüssel [Zeit, Position, Blickziel],
## Aufrufe [Pfad, Zeit, Methode, Argumente]. Pfade relativ zur Cutscene.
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
	var baro := "../../Baro"
	var start := Vector3(3, 0, -11)
	var head := start + Vector3(0, 0.9, 0)
	_cutscene(c, "BaroTreffen", 16.5,
		[[0.0, Vector3(-1.5, 1.7, -4.5), head], [8.0, Vector3(0.2, 1.4, -7.0), head], [16.5, Vector3(-2.5, 2.2, -6.0), head + Vector3(-2, 0, -6)]],
		[[".", 0.2, "say", ["Baro", "Psst! Ja, du! Keine Angst, ich beiße nicht. Meistens."]],
		[baro, 0.2, "face", [Vector3(0, 0, -4)]],
		[".", 4.0, "say", ["Baro", "Ich bin Baro. Früher war ich ein Mensch, bis mich ein Zauber in diesen Pelz gesteckt hat."]],
		[".", 8.5, "say", ["Baro", "Über den See finde ich den Weg im Schlaf. Graue Steine tragen, Seerosen sinken, wenn man trödelt."]],
		[".", 12.5, "say", ["Baro", "Folge mir! Und wenn ich ins Wasser falle: Das war Absicht."]],
		[baro, 13.0, "face", [Vector3(1.0, 0, -17.5)]]])

	var ib := ISLAND_B + Vector3(1.5, 0, -1.5)
	var stone: Vector2 = LAST_STRETCH[0][1]
	_cutscene(c, "BaroSturz", 12.0,
		[[0.0, ISLAND_B + Vector3(-3.0, 2.2, 4.5), ib + Vector3(0, 0.8, 0)],
		[3.0, ISLAND_B + Vector3(-4.0, 2.6, 2.0), ib + Vector3(-1.0, 0.0, -4.0)],
		[12.0, ISLAND_B + Vector3(-3.5, 2.0, 3.5), ib + Vector3(0, 0.8, 0)]],
		[[".", 0.2, "say", ["Baro", "Schau genau hin. So springt ein echter Puma!"]],
		[baro, 2.4, "flop", [Vector3(stone.x, 0, stone.y), ib, WY]],
		[".", 3.5, "say", ["", "PLATSCH!"]],
		[".", 5.0, "say", ["Baro", "Blubb … alles in Ordnung … ich wollte nur die Wassertemperatur prüfen!"]],
		[".", 8.6, "say", ["Baro", "Pumas hassen Wasser. Menschen übrigens auch, wenn sie im Pelz stecken."]]])

	var shore := Vector3(3, 0, LAKE_END - 3.0)
	_cutscene(c, "BaroAbschied", 14.0,
		[[0.0, Vector3(-1.5, 1.8, LAKE_END + 3.0), shore + Vector3(0, 0.9, 0)],
		[10.5, Vector3(0.5, 1.6, LAKE_END + 1.0), shore + Vector3(0, 0.9, 0)],
		[14.0, Vector3(0.5, 2.4, LAKE_END + 2.0), Vector3(-9, 0.5, LAKE_END - 18.0)]],
		[[".", 0.2, "say", ["Baro", "Geschafft, und du bist kaum nass geworden! Ab hier wird es bunt: der Blütenpfad."]],
		[baro, 0.2, "face", [Vector3(0, 0, LAKE_END + 2.0)]],
		[".", 4.2, "say", ["Baro", "Da hinten wartet die Prinzessin, die Tochter des Häuptlings. Sei höflich zu ihr."]],
		[".", 8.0, "say", ["Baro", "Ich laufe voraus und suche den Weg zu ihrem Dorf. Was soll schon schiefgehen?"]],
		[baro, 11.0, "run_off", [Vector3(-9, 0, LAKE_END - 18.0), 2.6]],
		[".", 11.5, "clear_text", []]])

	var pr := PRINCESS_POS + Vector3(0, 1.45, 0)
	_cutscene(c, "PrinzessinAuftrag", 26.0,
		[[0.0, PRINCESS_POS + Vector3(2.4, 1.7, 3.6), pr], [26.0, PRINCESS_POS + Vector3(1.6, 1.55, 2.6), pr]],
		[[".", 0.2, "say", ["Prinzessin", "Halt, Fremder! Du stehst mitten in meinem Blütengarten."]],
		[".", 4.0, "say", ["Prinzessin", "Ich bin die Tochter des Häuptlings. Unser Dorf liegt hinter dem großen Baum."]],
		[".", 8.0, "say", ["Prinzessin", "Kannst du ein Geheimnis bewahren? Ich bin auf einer geheimen Mission. Mein Vater darf nichts davon wissen."]],
		[".", 13.0, "say", ["Prinzessin", "Fremde haben Leute aus unserem Dorf gefangen. Ich will sie heimlich befreien, und die blauen Falter leuchten mir den Weg."]],
		[".", 18.0, "say", ["Prinzessin", "Früher tanzten hier hunderte. Die letzten verstecken sich in den Seitenwegen links und rechts."]],
		[".", 22.0, "say", ["Prinzessin", "Wenn du mir bei meiner Mission hilfst und fünf fängst, schenke ich dir den Schild. Aber nicht rennen: anschleichen!"]]])

	_cutscene(c, "PrinzessinSchild", 15.0,
		[[0.0, PRINCESS_POS + Vector3(2.2, 1.7, 3.4), pr], [6.0, PRINCESS_POS + Vector3(2.0, 2.4, 4.8), pr + Vector3(0, 2.0, 0)],
		[15.0, PRINCESS_POS + Vector3(1.6, 1.55, 2.6), pr]],
		[[".", 0.2, "say", ["Prinzessin", "Fünf! Sieh nur, wie sie leuchten."]],
		["../..", 2.5, "release_butterflies", []],
		[".", 6.0, "say", ["Prinzessin", "Dieser Schild hat meiner Mutter gehört. Es hält Steine, Stiche und Hiebe ab, wenn sie von vorn kommen."]],
		[".", 10.5, "say", ["Prinzessin", "Das Portal hinter mir führt zum großen Baum. Und grüß Baro, wenn du ihn siehst."]]])


func _portal() -> void:
	var portal := _scene("res://scenes/ruins/magic_portal.tscn", "MagicPortal", level, Vector3(0, 0, PORTAL_Z))
	portal.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3(1.2, 1.8, 1.0)), Vector3(0, 0, PORTAL_Z))
	portal.set("next_scene", NEXT)
	portal.set("required_flag", "gp_shield")
	portal.set("locked_hint", "Das Portal ist verschlossen.\nDie Prinzessin wartet noch auf ihre Falter.")
