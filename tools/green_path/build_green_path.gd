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
const ISLAND_B := Vector3(3.0, 0, -70)
const LAST_STRETCH := [["stone", Vector2(0.5, -77.0)], ["pad", Vector2(-1.5, -81.0)],
	["stone", Vector2(0.0, -85.0)], ["pad", Vector2(1.5, -89.0)]]
const BARO_ROCK := Vector3(-6.0, 0, -58.0)  # Felsen, über den nur Baro springt (Oberkante 1,5)
const PRINCESS_POS := Vector3(0, 0, -150)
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
	_blossom_path()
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


## Unsichtbare Wände um den ganzen Weg, außen eine Hecke aus Dschungelwürfeln.
func _bounds() -> void:
	var g := _node("StaticBody3D", "Spielgrenze", level)
	var length := START_Z + 6.0 - END_Z
	var mid := (START_Z + 6.0 + END_Z) * 0.5
	for entry in [["Links", Vector3(-HALF - 1.0, 15, mid), Vector3(2, 40, length)],
			["Rechts", Vector3(HALF + 1.0, 15, mid), Vector3(2, 40, length)],
			["Hinten", Vector3(0, 15, START_Z + 6.0), Vector3(2 * HALF + 4.0, 40, 2)],
			["Vorn", Vector3(0, 15, END_Z), Vector3(2 * HALF + 4.0, 40, 2)]]:
		var shape := CollisionShape3D.new()
		shape.name = entry[0]
		shape.position = entry[1]
		var box := BoxShape3D.new()
		box.size = entry[2]
		shape.shape = box
		_own(shape, g)
	var hedges := _node("Node3D", "Hecken", level)
	var packed := load(HEDGE) as PackedScene
	var n := 0
	var z := START_Z + 6.0
	while z > END_Z - 2.0:
		for x in [-HALF - 2.0, HALF + 2.0]:
			_hedge(hedges, packed, "Hecke%d" % n, x, z)
			n += 1
		z -= 4.0
	for x in [-10.0, -6.0, -2.0, 2.0, 6.0, 10.0]:
		_hedge(hedges, packed, "Hecke%d" % n, x, START_Z + 8.0)
		_hedge(hedges, packed, "Hecke%d" % (n + 1), x, END_Z - 2.0)
		n += 2


func _hedge(parent: Node, packed: PackedScene, node_name: String, x: float, z: float) -> void:
	var h := packed.instantiate() as Node3D
	h.name = node_name
	h.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3(1, 2.4, 1)), Vector3(x, -1.6, z))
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
	_island(g, "InselB", ISLAND_B, Vector2(3.5, 3.5), Vector4(0.8, 0.8, 0.4, 0.4), 22)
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
		for x in [-12.0, -8.0, -4.0, 0.0, 4.0, 8.0, 12.0]:
			_scene(GROUND, "Kachel%d" % n, meadow, Vector3(x, 0, z))
			n += 1
		z -= 4.0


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
	tree.transform = Transform3D(Basis(Vector3.UP, 0.8).orthonormalized(), Vector3(VINE.x - 7.5, -1, VINE.z))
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

	# Baros Felsen: zu weit weg für Menschen, ein Puma schafft es
	_model(BOULDER, parcours, "BarosFelsen", BARO_ROCK + Vector3(0, -2.0, 0), Vector3(3.2, 3.5, 3.0), 0.7)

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
	_model(STONE, body, "Model", Vector3(0, -1.0, 0), Vector3(2.5, 1.62, 2.4), p.x * 1.7)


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
	var spots := [Vector3(-5.5, 0, -114), Vector3(6.0, 0, -118), Vector3(-7.0, 0, -124), Vector3(4.5, 0, -129),
		Vector3(-4.0, 0, -134), Vector3(7.5, 0, -137), Vector3(-7.5, 0, -142), Vector3(5.0, 0, -144),
		Vector3(-6.0, 0, -157), Vector3(6.5, 0, -160)]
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
	# Die fünf blauen Falter
	var falter := _node("Node3D", "Falter", b)
	var starts := [0, 3, 5, 6, 9]
	for i in starts.size():
		var f := _node("Node3D", "Falter%d" % (i + 1), falter, _flower_spots[starts[i]]) as Node3D
		f.set_script(load("res://scripts/butterfly.gd"))
		f.set("butterfly_id", str(i + 1))
		f.set("anchors", _flower_spots)
	_hint("HinweisFalter", b, Vector3(0, 0, -110),
		"Blaue Falter! Sie fliegen auf, wenn man rennt oder springt.\nGeduckt (%s) anschleichen und mit BENUTZEN fangen.", "crouch")
	_coin(b, Vector3(-7.0, 1.0, -150))
	_coin(b, Vector3(7.0, 1.0, -128))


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
	_node("Marker3D", "P0", b, BARO_ROCK + Vector3(0, 1.5, 0))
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
	_cutscene(c, "PrinzessinAuftrag", 17.0,
		[[0.0, PRINCESS_POS + Vector3(2.4, 1.7, 3.6), pr], [17.0, PRINCESS_POS + Vector3(1.6, 1.55, 2.6), pr]],
		[[".", 0.2, "say", ["Prinzessin", "Halt, Fremder! Du stehst mitten in meinem Blütengarten."]],
		[".", 4.0, "say", ["Prinzessin", "Ich bin die Tochter des Häuptlings. Unser Dorf liegt hinter dem großen Baum."]],
		[".", 8.0, "say", ["Prinzessin", "Früher tanzten hier hunderte blaue Falter. Jetzt sind nur noch ein paar übrig."]],
		[".", 12.0, "say", ["Prinzessin", "Fang mir fünf, dann schenke ich dir etwas, das dich beschützt. Aber nicht rennen: anschleichen!"]]])

	_cutscene(c, "PrinzessinSchild", 15.0,
		[[0.0, PRINCESS_POS + Vector3(2.2, 1.7, 3.4), pr], [6.0, PRINCESS_POS + Vector3(2.0, 2.4, 4.8), pr + Vector3(0, 2.0, 0)],
		[15.0, PRINCESS_POS + Vector3(1.6, 1.55, 2.6), pr]],
		[[".", 0.2, "say", ["Prinzessin", "Fünf! Sieh nur, wie sie leuchten."]],
		["../..", 2.5, "release_butterflies", []],
		[".", 6.0, "say", ["Prinzessin", "Dieses Schild hat meiner Mutter gehört. Es hält Steine, Stiche und Hiebe ab, wenn sie von vorn kommen."]],
		[".", 10.5, "say", ["Prinzessin", "Das Portal hinter mir führt zum großen Baum. Und grüß Baro, wenn du ihn siehst."]]])


func _portal() -> void:
	var portal := _scene("res://scenes/ruins/magic_portal.tscn", "MagicPortal", level, Vector3(0, 0, PORTAL_Z))
	portal.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3(1.2, 1.8, 1.0)), Vector3(0, 0, PORTAL_Z))
	portal.set("next_scene", NEXT)
	portal.set("required_flag", "gp_shield")
	portal.set("locked_hint", "Das Portal ist verschlossen.\nDie Prinzessin wartet noch auf ihre Falter.")
