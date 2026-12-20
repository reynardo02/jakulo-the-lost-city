extends SceneTree
## Baut das Level "Der vergessene Tempel" (Pauls Akt-1-Ablauf, nach Level 3 und vor dem Dorf):
## scenes/forgotten_temple.tscn.
##   godot --headless --path . -s res://tools/temple/build_forgotten_temple.gd
## Die Szene wird bei jedem Lauf komplett neu erzeugt.
##
## Der Weg führt wie in den anderen Leveln nach -Z (Pauls Skizze vom 19.12., nicht 1:1):
##   Abschnitt 1, Tempelhof (z +6 .. -78): Ruinen im Maya-Stil, in der Mitte die Gorillamutter mit
##   ihrem Kind. Das Kind hüpft dem Spieler durch den ganzen Hof nach und springt ihn an; erwischt
##   es ihn, stürmt die Mutter los und stößt ihn um (Pauls Wunsch vom 19.12. abends).
##   Abschnitt 2, Abgrund (z -78 .. -148): schwebende Steinplattformen und zwei Lianen um eine
##   riesige Menschenstatue, die aus der Tiefe ragt.
##   Abschnitt 3, Grasebene (z -148 .. -262): offene Dschungelwiese mit einigen Tempelruinen und
##   zwei Jaguaren, die einen jagen. Die Tempeltreppe führt zum Dorfportal.
## Meshy-Modelle: assets/temple/ (siehe docs/meshy-assets.md). Fehlt eines, steht ein Platzhalter.

const OUT := "res://scenes/forgotten_temple.tscn"
const NEXT := "res://scenes/level_4.tscn"

const START_Z := 6.0
const COURT_END := -78.0       # Kante zum Abgrund
const LEDGE_Z := -148.0        # Anfang der Grasebene
const END_Z := -264.0
const HALF_COURT := 16.0
const HALF_GAP := 13.0
const HALF_PLAIN := 22.0

const GROUND := "res://assets/terrain/ground_straight.glb"
const HEDGE := "res://assets/terrain/Meshy_AI_Verdant_Jungle_Cube_1025140322_texture.glb"
const CLIFF := "res://assets/props/gorge_cliff.glb"
const BOULDER := "res://assets/nature/jungle_boulder.glb"
const GATE := "res://assets/ruins/gate_realistic.glb"
const WALL := "res://assets/ruins/stone_wall_realistic.glb"
const WALL_CORNER := "res://assets/ruins/ruin_wall_corner_ruin.glb"
const PILLAR := "res://assets/ruins/ruin_pillar_broken.glb"
const COLUMN_FALLEN := "res://assets/ruins/ruin_column_fallen.glb"
const PEDESTAL := "res://assets/ruins/ruin_pedestal.glb"
const RUBBLE := "res://assets/ruins/ruin_rubble.glb"
const VINE_MODEL := "res://assets/elements/Meshy_AI__1026211657_texture.glb"
const TREE_L := "res://assets/nature/tree_large.glb"
const TREE_M := "res://assets/nature/tree_medium.glb"
const PALM := "res://assets/nature/palm.glb"
const FERN := "res://assets/nature/fern_large.glb"
const BANANA := "res://assets/nature/banana_plant.glb"
const MONSTERA := "res://assets/nature/jungle/monstera.glb"
const HELICONIA := "res://assets/nature/jungle/heliconia.glb"
const BROMELIAD := "res://assets/nature/bromeliad.glb"
const JAGUAR := "res://scenes/animals/jaguar.tscn"
# Meshy (19.12.)
const GORILLA := "res://assets/temple/gorilla_mother.glb"
const GORILLA_HEIGHT := 1.83
const GORILLA_BABY := "res://assets/temple/gorilla_baby.glb"
const PLATFORM := "res://assets/temple/floating_platform.glb"
const STATUE := "res://assets/temple/giant_statue.glb"
const PYRAMID := "res://assets/temple/temple_pyramid.glb"
const SHRINE := "res://assets/temple/temple_shrine.glb"

## Gorillas: Kind in der Hofmitte, Mutter daneben (blickt zum Eingang).
const BABY_POS := Vector3(0, 0, -42)
const MOTHER_POS := Vector3(2.4, 0, -40.2)
## Die Mutter verteidigt das Nest selbst nur aus nächster Nähe.
const PROTECT_RADIUS := 4.0
## Hof, in dem das Kind jagt (x, z, Breite, Tiefe): vom Tor bis kurz vor den Abgrund.
const BABY_TERRITORY := Rect2(-16.5, -68.0, 33.0, 55.0)

## Statue im Abgrund: Fuß tief unten, Scheitel bei y = STATUE_TOP.
const STATUE_POS := Vector3(0.5, -30.0, -115.0)
const STATUE_TOP := 11.0

## Schwebende Plattformen: [Name, Mitte der Oberkante, Breite, Gleitweg, Periode, Phase].
const PLATFORMS := [
	["P1", Vector3(-2.5, 0.0, -82.6), 3.2, Vector3.ZERO, 0.0, 0.0],
	["P2", Vector3(-5.5, 0.4, -87.4), 3.0, Vector3.ZERO, 0.0, 0.8],
	["P3", Vector3(-8.0, 0.8, -92.2), 3.0, Vector3(0, 0, -2.4), 7.0, 0.0],
	["P4", Vector3(-8.5, 1.2, -99.8), 3.2, Vector3.ZERO, 0.0, 1.6],
	["P5", Vector3(-7.6, 1.2, -110.2), 4.4, Vector3.ZERO, 0.0, 0.4],
	["P6", Vector3(-6.4, 1.6, -115.6), 3.0, Vector3(0, 0.0, 0), 0.0, 2.0],
	["P7", Vector3(-5.2, 2.0, -120.8), 3.0, Vector3(1.6, 0, 0), 6.5, 0.0],
	["P8", Vector3(-0.8, 2.0, -125.4), 3.2, Vector3.ZERO, 0.0, 1.1],
	["P9", Vector3(3.4, 1.6, -129.4), 3.2, Vector3.ZERO, 0.0, 2.4],
	["P10", Vector3(7.2, 0.9, -139.4), 4.4, Vector3.ZERO, 0.0, 0.7],
	["P11", Vector3(4.2, 0.5, -144.2), 3.0, Vector3(-2.0, 0, 0), 6.0, 1.5],
]
## Lianen: Aufhängepunkt, Länge.
const VINES := [
	["Liane1", Vector3(-8.2, 9.3, -104.6), 6.5],
	["Liane2", Vector3(5.6, 9.6, -134.0), 6.5],
]
## Jaguare auf der Grasebene: [Name, Start, Reviermitte, Radius, Fluchtpunkt].
const JAGUARS := [
	["JaguarA", Vector3(-12, 0.1, -178), Vector3(0, 0, -186), 15.0, Vector3(-40, 0.1, -190)],
	["JaguarB", Vector3(13, 0.1, -222), Vector3(0, 0, -228), 15.0, Vector3(40, 0.1, -232)],
]
const STAIR_Z := -240.0
const SUMMIT := Vector3(0, 16.8, STAIR_Z - 22.5)

var level: Node3D
var _boxes := {}
var _coins := 0
var _i := 0


func _initialize() -> void:
	_build.call_deferred()


func _build() -> void:
	await process_frame
	level = Node3D.new()
	level.name = "VergessenerTempel"
	# Nicht in den Baum hängen: sonst liefen _ready() der Level-Skripte schon beim Bauen.
	_environment()
	_player()
	_bounds()
	_courtyard()
	_gorillas()
	_chasm()
	_plain()
	_surroundings()
	_jaguars()
	_hints()
	_portal()
	var amb := _node("Node3D", "JungleAmbience", level) as Node3D
	amb.set_script(load("res://scripts/jungle_ambience.gd"))
	_node("Node3D", "Landschaft", level).set_script(load("res://scripts/act1/temple.gd"))
	_save(level, OUT)
	level.free()
	print("Vergessener Tempel gespeichert: ", OUT)
	quit()


# ---------- Umgebung ----------

func _environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.32, 0.52, 0.76)
	sky_mat.sky_horizon_color = Color(0.92, 0.84, 0.66)
	sky_mat.sky_curve = 0.12
	sky_mat.ground_bottom_color = Color(0.02, 0.03, 0.02)
	sky_mat.ground_horizon_color = Color(0.62, 0.62, 0.48)
	sky_mat.sun_angle_max = 25.0
	sky_mat.sun_curve = 0.1
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.66, 0.72, 0.74)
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
	env.fog_light_color = Color(0.8, 0.8, 0.66)
	env.fog_sun_scatter = 0.3
	env.fog_density = 0.5
	env.fog_sky_affect = 0.4
	env.fog_depth_begin = 14.0
	env.fog_depth_end = 130.0
	# Leichter Höhennebel: der Abgrund verschwindet nach unten im Dunst.
	env.fog_height = -6.0
	env.fog_height_density = 0.08
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.05
	var world := _node("WorldEnvironment", "WorldEnvironment", level) as WorldEnvironment
	world.environment = env
	var sun := _node("DirectionalLight3D", "DirectionalLight3D", level, Vector3(0, 20, 0)) as DirectionalLight3D
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.light_color = Color(1, 0.86, 0.66)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 90.0
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY


func _player() -> void:
	var player := _scene("res://scenes/player.tscn", "Player", level, Vector3(0, 0.3, START_Z - 2.0), PI)
	player.set("collision_layer", 3)


## Unsichtbare Wände um alle drei Abschnitte. Hinter den Wänden: Tempelmauern, Felsen, Hecken.
func _bounds() -> void:
	var g := _node("StaticBody3D", "Spielgrenze", level)
	var top := START_Z + 4.0
	for side: float in [-1.0, 1.0]:
		var s: String = "L" if side < 0 else "R"
		_wall_shape(g, "Hof" + s, Vector3(side * (HALF_COURT + 0.5), 15, (top + COURT_END) * 0.5), Vector3(1, 40, top - COURT_END))
		_wall_shape(g, "Abgrund" + s, Vector3(side * (HALF_GAP + 0.5), 15, (COURT_END + LEDGE_Z) * 0.5), Vector3(1, 40, COURT_END - LEDGE_Z + 1.0))
		_wall_shape(g, "Ebene" + s, Vector3(side * (HALF_PLAIN + 0.5), 15, (LEDGE_Z + END_Z) * 0.5), Vector3(1, 40, LEDGE_Z - END_Z))
		# Querstücke, wo die Breite wechselt
		_wall_shape(g, "QuerHof" + s, Vector3(side * (HALF_GAP + HALF_COURT + 1.0) * 0.5, 15, COURT_END - 0.5), Vector3(HALF_COURT - HALF_GAP + 1.0, 40, 1))
		_wall_shape(g, "QuerEbene" + s, Vector3(side * (HALF_GAP + HALF_PLAIN + 1.0) * 0.5, 15, LEDGE_Z + 0.5), Vector3(HALF_PLAIN - HALF_GAP + 1.0, 40, 1))
	_wall_shape(g, "Hinten", Vector3(0, 15, top + 0.5), Vector3(2 * HALF_COURT + 2.0, 40, 1))
	_wall_shape(g, "Vorn", Vector3(0, 15, END_Z - 0.5), Vector3(2 * HALF_PLAIN + 2.0, 40, 1))


# ---------- Abschnitt 1: Tempelhof ----------

func _courtyard() -> void:
	var court := _node("Node3D", "Tempelhof", level)
	# Boden: Gras mit ausgetretenem Pfad, in der Mitte ein Steinplatz um das Nest
	var g := _node("Node3D", "Boden", court)
	g.set_script(load("res://scripts/grass_field.gd"))
	g.set("blades_per_m2", 22.0)
	g.set("blade_height", Vector2(0.14, 0.36))
	g.set("random_seed", 1912)
	g.set("color_variation", 1.0)
	g.set("up_normal_blend", 0.65)
	g.set("flowers_per_m2", 0.15)
	# Kacheln unter dem Steinplatz ohne Gras (eigene Gruppe), sonst wachsen Halme durch die Platten
	var bare := _node("Node3D", "BodenPlatz", court)
	var n := 0
	var z := START_Z + 2.0
	while z > COURT_END:
		for x in [-16.0, -12.0, -8.0, -4.0, 0.0, 4.0, 8.0, 12.0, 16.0]:
			var under_plaza := absf(x - BABY_POS.x) < 5.0 and absf(z - BABY_POS.z) < 7.0
			_scene(GROUND, "Kachel%d" % n, bare if under_plaza else g, Vector3(x, 0, z))
			n += 1
		z -= 4.0
	_plaza(court)

	# Eingangstor
	_model(GATE, court, "Tor", Vector3(0, 0, -4.0), Vector3(9.0, 7.0, 0), 0.0)
	for side: float in [-1.0, 1.0]:
		_box_body("TorPfosten%d" % int(side), court, Vector3(side * 3.9, 3.0, -4.0), Vector3(1.4, 6.0, 1.6))
	for side: float in [-1.0, 1.0]:
		# Mauern links und rechts vom Tor bis zur Spielgrenze
		_model(WALL, court, "TorMauer%d" % int(side), Vector3(side * 9.5, 0, -4.0), Vector3(6.5, 3.6, 0), 0.0)
		_box_body("TorMauerFest%d" % int(side), court, Vector3(side * 10.8, 1.8, -4.0), Vector3(10.4, 3.6, 1.2))

	# Hofmauern entlang der Seiten, dahinter Stufenpyramiden und Dschungel
	var rng := RandomNumberGenerator.new()
	rng.seed = 1219
	for side: float in [-1.0, 1.0]:
		var wz := -8.0
		var k := 0
		while wz > COURT_END + 2.0:
			var path := WALL if k % 3 != 2 else WALL_CORNER
			_model(path, court, "Mauer%d_%d" % [int(side), k], Vector3(side * (HALF_COURT + 1.6), 0, wz),
				Vector3(0, rng.randf_range(3.0, 4.4), 0), side * PI / 2.0 + rng.randf_range(-0.06, 0.06))
			wz -= rng.randf_range(6.0, 7.0)
			k += 1
		_model(PYRAMID, court, "Pyramide%d" % int(side), Vector3(side * 32.0, -0.5, -46.0), Vector3(0, 24.0, 0), -side * PI / 2.0, true)
		for t in 6:
			_deco(TREE_L, court, Vector3(side * rng.randf_range(21.0, 25.0), 0, -6.0 - t * 12.0 + rng.randf_range(-2, 2)),
				rng.randf_range(11.0, 15.0), rng.randf() * TAU)
	# Hinter dem Start: Dschungel
	for x in [-14.0, -8.0, -2.0, 4.0, 10.0, 15.0]:
		_deco(TREE_L, court, Vector3(x + rng.randf_range(-1.5, 1.5), 0, START_Z + 7.0 + rng.randf_range(0, 3)), rng.randf_range(10.0, 14.0), rng.randf() * TAU)
		_deco(FERN, court, Vector3(x + 1.5, 0, START_Z + 4.6), rng.randf_range(1.2, 1.8), rng.randf() * TAU)

	# Säulenreihe entlang des Wegs (wie eine alte Prozessionsstraße)
	for zp in [-12.0, -20.0, -60.0, -68.0]:
		for side: float in [-1.0, 1.0]:
			_column(court, "Saeule%d_%d" % [int(-zp), int(side)], Vector3(side * 5.0, 0, zp), rng.randf_range(2.8, 4.2))

	# Hindernisse im Hof: man muss beim Ausweichen aufpassen, wohin man rollt
	for side: float in [-1.0, 1.0]:
		_model(RUBBLE, court, "Schutt%d" % int(side), Vector3(side * 9.5, 0, BABY_POS.z + 5.6), Vector3(0, 0.6, 0), rng.randf() * TAU)
		_model(COLUMN_FALLEN, court, "UmgestuerzteSaeule%d" % int(side), Vector3(side * 11.0, 0, BABY_POS.z + 9.5), Vector3(0, 1.0, 0), PI / 2.0 + side * 0.3)
		_box_body("UmgestuerzteSaeuleFest%d" % int(side), court, Vector3(side * 11.0, 0.5, BABY_POS.z + 9.5), Vector3(1.0, 1.0, 4.0)).rotation.y = PI / 2.0 + side * 0.3
		_model(WALL_CORNER, court, "Mauerrest%d" % int(side), Vector3(side * 10.0, 0, BABY_POS.z - 8.0), Vector3(0, 2.4, 0), side * 0.7)
		_box_body("MauerrestFest%d" % int(side), court, Vector3(side * 10.0, 1.2, BABY_POS.z - 8.0), Vector3(2.4, 2.4, 2.4)).rotation.y = side * 0.7

	# Münzen in den Ecken und neben dem Nest
	_coin(court, Vector3(-14.0, 1.0, -14.0))
	_coin(court, Vector3(14.0, 1.0, -26.0))
	_coin(court, Vector3(-7.6, 0.8, BABY_POS.z))
	_coin(court, Vector3(7.6, 0.8, BABY_POS.z))
	_coin(court, Vector3(-13.5, 1.0, -64.0))
	# Pflanzen am Rand
	for i in 24:
		var side := -1.0 if i % 2 == 0 else 1.0
		var pz := rng.randf_range(COURT_END + 4.0, -6.0)
		if absf(pz - BABY_POS.z) < 7.0:
			continue
		var plant: String = [FERN, MONSTERA, HELICONIA, BROMELIAD, BANANA][i % 5]
		_deco(plant, court, Vector3(side * rng.randf_range(13.5, 15.5), 0, pz), rng.randf_range(0.9, 2.0), rng.randf() * TAU)
	_checkpoint("tempel_abgrund", court, Vector3(0, 0, COURT_END + 6.0))


## Steinplatz um das Nest: Kalksteinplatten (prozedural), leicht unregelmäßig.
func _plaza(parent: Node) -> void:
	# Dieselbe Kalkstein-Textur wie die Meshy-Tempelmauern
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/ruins/stone_wall_realistic_0.jpg")
	mat.normal_enabled = true
	mat.normal_texture = load("res://assets/ruins/stone_wall_realistic_2.jpg")
	mat.roughness = 0.9
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE * 0.4
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var p := _node("Node3D", "Steinplatz", parent)
	var r := 5.4
	var x := -r
	while x <= r:
		var zz := -r
		while zz <= r:
			if Vector2(x, zz).length() < r + 0.4 and rng.randf() > 0.06:
				var mi := _node("MeshInstance3D", "Platte%d_%d" % [int(x * 10), int(zz * 10)], p,
					Vector3(BABY_POS.x + x, 0.03 + rng.randf_range(0.0, 0.03), BABY_POS.z + zz)) as MeshInstance3D
				var box := BoxMesh.new()
				box.size = Vector3(1.55, 0.12, 1.55)
				mi.mesh = box
				mi.material_override = mat
				mi.rotation = Vector3(rng.randf_range(-0.02, 0.02), rng.randf_range(-0.05, 0.05), rng.randf_range(-0.02, 0.02))
			zz += 1.6
		x += 1.6


func _column(parent: Node, node_name: String, pos: Vector3, height: float) -> void:
	var body := _box_body(node_name, parent, pos + Vector3(0, height * 0.5, 0), Vector3(1.1, height, 1.1))
	_model(PILLAR, body, "Modell", Vector3(0, -height * 0.5, 0), Vector3(0, height, 0), pos.x * 1.7 + pos.z)


func _gorillas() -> void:
	var g := _node("Node3D", "Gorillas", level)
	# Nest aus Blättern und Ästen
	var nest := _node("Node3D", "Nest", g, BABY_POS) as Node3D
	for i in 7:
		var a := i * TAU / 7.0
		_deco(FERN, nest, Vector3(cos(a) * 1.7, 0, sin(a) * 1.7), 0.55, a)
	var baby := CharacterBody3D.new()
	baby.name = "Kind"
	baby.position = BABY_POS + Vector3(0, 0.1, 0)
	baby.collision_layer = 0
	baby.collision_mask = 1
	baby.floor_snap_length = 0.2
	baby.set_script(load("res://scripts/gorilla_baby.gd"))
	_own(baby, g)
	baby.set("mother_path", NodePath("../Gorillamutter"))
	baby.set("territory", BABY_TERRITORY)
	if ResourceLoader.exists(GORILLA_BABY):
		# Meshy-Rig: Füße auf y = 0, 0,89 m groß; Skinning-AABB unbrauchbar, darum feste Werte
		var bm := _scene(GORILLA_BABY, "Modell", baby)
		bm.scale = Vector3.ONE * 0.85
	else:
		var holder := _node("Node3D", "Modell", baby) as Node3D
		_placeholder(holder, Color(0.12, 0.1, 0.09), Vector3(0.5, 0.7, 0.5))
	var baby_shape := CollisionShape3D.new()
	baby_shape.name = "Shape"
	var sphere := SphereShape3D.new()
	sphere.radius = 0.35
	baby_shape.shape = sphere
	baby_shape.position = Vector3(0, 0.35, 0)
	_own(baby_shape, baby)

	var mother := CharacterBody3D.new()
	mother.name = "Gorillamutter"
	mother.position = MOTHER_POS
	mother.collision_layer = 0
	mother.collision_mask = 1
	mother.floor_snap_length = 0.3
	mother.set_script(load("res://scripts/gorilla_mother.gd"))
	_own(mother, g)
	mother.set("baby_path", NodePath("../Kind"))
	mother.set("protect_radius", PROTECT_RADIUS)
	mother.set("sneak_radius", PROTECT_RADIUS)
	if ResourceLoader.exists(GORILLA):
		# Das Skinning-Mesh meldet eine winzige AABB (Skelett 0,01): darum feste Werte.
		# Meshy-Rig: Füße auf y = 0, aufrecht 1,83 m; im Level aufgerichtet 2 m groß.
		var model := _scene(GORILLA, "Model", mother)
		model.scale = Vector3.ONE * (2.0 / GORILLA_HEIGHT)
	else:
		var model := _node("Node3D", "Model", mother) as Node3D
		_placeholder(model, Color(0.1, 0.09, 0.08), Vector3(1.1, 1.9, 0.8))
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.55
	capsule.height = 1.9
	shape.shape = capsule
	shape.position = Vector3(0, 0.95, 0)
	_own(shape, mother)


# ---------- Abschnitt 2: Abgrund mit Statue ----------

func _chasm() -> void:
	var c := _node("Node3D", "Abgrund", level)
	_area("res://scripts/kill_zone.gd", "KillZoneAbgrund", c, Vector3(0, -12, (COURT_END + LEDGE_Z) * 0.5),
		Vector3(60, 4, COURT_END - LEDGE_Z + 4.0))
	# Felskante vorn und hinten (sichtbar unter der Graskante)
	var rock_mat := _pbr_mat("rock_face", 0.25, Color(0.7, 0.64, 0.55))
	for edge: Array in [[COURT_END, 1.0, "KanteHof"], [LEDGE_Z, -1.0, "KanteEbene"]]:
		var half := HALF_COURT if edge[1] > 0 else HALF_PLAIN
		var wall := _box_body(edge[2], c, Vector3(0, -15.0, edge[0] + edge[1] * 0.0), Vector3(half * 2.0 + 2.0, 30.0, 0.6))
		var wm := MeshInstance3D.new()
		wm.name = "Fels"
		wm.mesh = _rock_face_mesh(half * 2.0 + 2.0, 26.0, 500 if edge[1] > 0 else 501)
		wm.material_override = rock_mat
		wm.position = Vector3(0, 15.0, -edge[1] * 0.3)
		wm.rotation.y = PI if edge[1] > 0 else 0.0
		_own(wm, wall)
	# Felswände links und rechts, in zwei Reihen übereinander bis tief hinunter
	var rng := RandomNumberGenerator.new()
	rng.seed = 2412
	for side: float in [-1.0, 1.0]:
		var z := COURT_END + 1.0
		var i := 0
		while z > LEDGE_Z - 2.0:
			var w := rng.randf_range(7.0, 9.0)
			for row in 3:
				var y := 2.0 - row * 9.0
				_model(CLIFF, c, "Fels%d_%d_%d" % [int(side), i, row], Vector3(side * (HALF_GAP + 2.5 + row * 0.8 + rng.randf_range(0, 1.0)), y - 10.0, z - w * 0.5),
					Vector3(w, 12.0 + rng.randf_range(0, 3.0), 6.0), side * PI / 2.0 + rng.randf_range(-0.25, 0.25))
			if i % 2 == 0:
				_deco(TREE_M, c, Vector3(side * (HALF_GAP + 4.0), 2.0, z - w * 0.5), rng.randf_range(6.0, 8.0), rng.randf() * TAU)
			z -= w * 0.75
			i += 1

	# Die Statue ragt aus der Tiefe
	if ResourceLoader.exists(STATUE):
		_model(STATUE, c, "Statue", STATUE_POS, Vector3(0, STATUE_TOP - STATUE_POS.y, 0), 0.0)
	else:
		var holder := _node("Node3D", "Statue", c, STATUE_POS) as Node3D
		_placeholder(holder, Color(0.6, 0.56, 0.48), Vector3(6.0, STATUE_TOP - STATUE_POS.y, 4.0))

	# Plattformen
	var plats := _node("Node3D", "Plattformen", c)
	for entry in PLATFORMS:
		_platform(plats, entry[0], entry[1], entry[2], entry[3], entry[4], entry[5])
	# Ein paar weitere Plattformen weiter weg, nur fürs Bild
	var deco := [Vector3(9.0, 4.0, -95.0), Vector3(10.5, -3.0, -112.0), Vector3(-10.5, 5.5, -132.0), Vector3(4.5, 7.0, -104.0), Vector3(-3.0, -6.0, -138.0)]
	for i in deco.size():
		var holder := _node("AnimatableBody3D", "Schwebestein%d" % i, plats, deco[i]) as Node3D
		(holder as AnimatableBody3D).collision_layer = 0
		holder.set_script(load("res://scripts/floating_platform.gd"))
		if ResourceLoader.exists(PLATFORM):
			_model(PLATFORM, holder, "Modell", Vector3(0, -2.0, 0), Vector3(0, 2.0 + i * 0.3, 0), i * 1.3)

	# Lianen
	for entry in VINES:
		var vine := _node("Node3D", entry[0], c, entry[1]) as Node3D
		vine.set_script(load("res://scripts/vine.gd"))
		vine.set("length", entry[2])
		var ranke := _scene(VINE_MODEL, "Ranke", vine)
		ranke.transform = Transform3D(Basis.from_scale(Vector3(1, (entry[2] as float) / 2.0, 1)), Vector3(0, -(entry[2] as float), 0))
		# Großer Baum auf der Felskante, seine Krone reicht über den Aufhängepunkt
		var side := signf((entry[1] as Vector3).x)
		_deco(TREE_L, c, Vector3(side * (HALF_GAP + 2.2), 2.0, (entry[1] as Vector3).z), 16.0, side)
	# Münzen über den Plattformen
	_coin(c, Vector3(-8.5, 2.4, -99.8))
	_coin(c, VINES[0][1] + Vector3(0, -5.5, -2.4))
	_coin(c, Vector3(-0.8, 3.2, -125.4))
	_coin(c, VINES[1][1] + Vector3(0, -5.5, -2.4))


func _platform(parent: Node, node_name: String, top: Vector3, width: float, travel: Vector3, period: float, phase: float) -> void:
	var body := AnimatableBody3D.new()
	body.name = node_name
	body.position = top
	body.set_script(load("res://scripts/floating_platform.gd"))
	_own(body, parent)
	body.set("travel", travel)
	if period > 0.0:
		body.set("travel_period", period)
	body.set("phase", phase)
	body.set("bob_height", 0.18)
	body.set_meta("footstep_surface", "stone")
	# Kollision = sichtbare Oberseite plus 15 cm Kulanz je Seite. Vorher war sie quadratisch
	# 0,9 × Breite, die Steinplatte aber 1,0 × Breite lang: wer auf dem Rand landete, fiel durch.
	# Die Kapsel des Spielers (Radius 0,25) rutscht sonst an der Kante ab.
	var top_size := Vector2(width, width)
	var pb := AABB()
	var k := 1.0
	if ResourceLoader.exists(PLATFORM):
		pb = _box(PLATFORM)
		k = width / maxf(pb.size.x, pb.size.z)
		top_size = Vector2(pb.size.x * k, pb.size.z * k)
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box := BoxShape3D.new()
	box.size = Vector3(top_size.x + 0.3, 0.6, top_size.y + 0.3)
	shape.shape = box
	shape.position = Vector3(0, -0.3, 0)
	_own(shape, body)
	if ResourceLoader.exists(PLATFORM):
		var model := _scene(PLATFORM, "Modell", body)
		model.scale = Vector3.ONE * k
		# Oberkante des Modells auf y = 0
		model.position = Vector3(-pb.get_center().x * k, -(pb.position.y + pb.size.y) * k, -pb.get_center().z * k)
	else:
		var mi := _node("MeshInstance3D", "Platzhalter", body, Vector3(0, -0.3, 0)) as MeshInstance3D
		var bm := BoxMesh.new()
		bm.size = Vector3(width, 0.6, width)
		bm.material = _mat(Color(0.62, 0.58, 0.5))
		mi.mesh = bm


# ---------- Abschnitt 3: Grasebene ----------

func _plain() -> void:
	var p := _node("Node3D", "Grasebene", level)
	var g := _node("Node3D", "Boden", p)
	g.set_script(load("res://scripts/grass_field.gd"))
	g.set("blades_per_m2", 26.0)
	g.set("blade_height", Vector2(0.2, 0.55))
	g.set("random_seed", 1913)
	g.set("color_variation", 1.0)
	g.set("up_normal_blend", 0.65)
	g.set("flowers_per_m2", 0.3)
	var paths: Array[Vector4] = [Vector4(0, LEDGE_Z, 0, STAIR_Z)]
	g.set("worn_paths", paths)
	g.set("path_half_width", 0.7)
	g.set("path_opacity", 0.3)
	g.set("path_grass_retention", 0.6)
	var n := 0
	var z := LEDGE_Z - 2.0
	while z > END_Z - 2.0:
		var x := -HALF_PLAIN
		while x <= HALF_PLAIN + 0.1:
			_scene(GROUND, "Kachel%d" % n, g, Vector3(x, 0, z))
			n += 1
			x += 4.0
		z -= 4.0
	_checkpoint("tempel_ebene", p, Vector3(0, 0, LEDGE_Z - 4.0))

	# Tempelruinen: zwei Schreine, Säulenstümpfe, Mauerreste (Deckung vor den Jaguaren)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	_ruin(p, SHRINE, "SchreinLinks", Vector3(-13.0, 0, -170.0), 5.0, 0.4)
	_ruin(p, SHRINE, "SchreinRechts", Vector3(13.5, 0, -238.0), 5.0, -0.5)
	for entry in [[Vector3(-6.0, 0, -196.0), 3.2], [Vector3(7.0, 0, -182.0), 2.6], [Vector3(-9.0, 0, -226.0), 3.6],
			[Vector3(5.0, 0, -246.0), 2.4], [Vector3(15.0, 0, -200.0), 3.0], [Vector3(-16.0, 0, -246.0), 3.4]]:
		_column(p, "Stumpf%d" % _i, entry[0], entry[1])
		_i += 1
	_model(WALL_CORNER, p, "MauerrestA", Vector3(11.0, 0, -165.0), Vector3(0, 3.0, 0), 0.6)
	_box_body("MauerrestAFest", p, Vector3(11.0, 1.2, -165.0), Vector3(3.0, 2.4, 3.0))
	_model(WALL, p, "MauerrestB", Vector3(-12.0, 0, -212.0), Vector3(0, 2.8, 0), PI / 2.0 + 0.2)
	_box_body("MauerrestBFest", p, Vector3(-12.0, 1.4, -212.0), Vector3(1.4, 2.8, 5.0))
	_model(COLUMN_FALLEN, p, "LiegendeSaeule", Vector3(2.0, 0, -210.0), Vector3(0, 1.0, 0), 0.4)
	_model(PEDESTAL, p, "Sockel", Vector3(-3.0, 0, -160.0), Vector3(0, 1.2, 0), 0.0)

	# Ränder: Dschungelhecken und große Bäume, hinten die große Pyramide
	var packed := load(HEDGE) as PackedScene
	var hedges := _node("Node3D", "Hecken", p)
	n = 0
	for side: float in [-1.0, 1.0]:
		var hz := LEDGE_Z - 1.0
		while hz > END_Z - 2.0:
			_hedge_at(hedges, packed, "Hecke%d" % n, Vector2(side * rng.randf_range(HALF_PLAIN + 3.5, HALF_PLAIN + 4.5), hz), rng)
			n += 1
			hz -= rng.randf_range(2.3, 2.9)
		var tz := LEDGE_Z - 3.0
		while tz > END_Z:
			_deco(TREE_L, hedges, Vector3(side * rng.randf_range(HALF_PLAIN + 6.0, HALF_PLAIN + 9.0), 0, tz), rng.randf_range(11.0, 15.0), rng.randf() * TAU)
			tz -= rng.randf_range(7.0, 10.0)
	var x := -HALF_PLAIN - 3.0
	while x < HALF_PLAIN + 3.0:
		_hedge_at(hedges, packed, "Hecke%d" % n, Vector2(x, END_Z - 3.0), rng)
		n += 1
		x += rng.randf_range(2.4, 3.0)
	_scene("res://scenes/ruins/temple_ascent.tscn", "GrossePyramide", p, Vector3(0, 0, STAIR_Z))
	for i in 30:
		var side := -1.0 if i % 2 == 0 else 1.0
		var pz := rng.randf_range(END_Z + 4.0, LEDGE_Z - 4.0)
		var plant: String = [FERN, MONSTERA, HELICONIA, BANANA, PALM][i % 5]
		var h := 4.0 if plant == PALM else rng.randf_range(1.0, 2.2)
		_deco(plant, p, Vector3(side * rng.randf_range(HALF_PLAIN - 2.5, HALF_PLAIN - 0.5), 0, pz), h, rng.randf() * TAU)
	for pos in [Vector3(-13.0, 1.0, -174.0), Vector3(0.0, 1.0, -198.0), Vector3(13.5, 1.0, -242.0), Vector3(-18.0, 1.0, -230.0)]:
		_coin(p, pos)


func _ruin(parent: Node, path: String, node_name: String, pos: Vector3, height: float, yaw: float) -> void:
	_model(path, parent, node_name, pos, Vector3(0, height, 0), yaw, true)
	# Kollision: Sockel begehbar, Pfeiler als Klötze (Modell ist nur Optik)
	var box := _box(path) if ResourceLoader.exists(path) else AABB(Vector3(-1, 0, -1), Vector3(2, 1, 2))
	var k := height / maxf(box.size.y, 0.001)
	var w := box.size.x * k
	var d := box.size.z * k
	var body := _box_body(node_name + "Sockel", parent, pos + Vector3(0, 0.25, 0), Vector3(w * 0.85, 0.5, d * 0.85))
	body.rotation.y = yaw
	for s: float in [-1.0, 1.0]:
		var pillar := _box_body(node_name + "Pfeiler%d" % int(s), body, Vector3(s * w * 0.36, height * 0.5 - 0.25, 0), Vector3(w * 0.16, height, d * 0.25))
		pillar.rotation.y = 0.0


func _jaguars() -> void:
	var j := _node("Node3D", "Jaguare", level)
	for entry in JAGUARS:
		var jaguar := _scene(JAGUAR, entry[0], j, entry[1])
		jaguar.set("territory_center", entry[2])
		jaguar.set("territory_radius", entry[3])
		jaguar.set("leave_point", entry[4])
		jaguar.set("notice_radius", 26.0)
		jaguar.set("cleared_flag", "tempel_" + (entry[0] as String).to_lower())
		jaguar.set("flee_message", "Der Jaguar gibt auf und verschwindet im Dickicht!")


func _hints() -> void:
	var h := _node("Node3D", "Hinweise", level)
	_hint("HinweisGorilla", h, Vector3(0, 0, -22.0),
		"Eine Gorillamutter mit ihrem Kind!\nDas Kleine springt dich an. Rolle zur Seite (%s), sonst kommt die Mutter.", "dodge",
		Vector3(32, 3, 3))
	_hint("HinweisAbgrund", h, Vector3(0, 0, COURT_END + 3.0),
		"Die Steine schweben über dem Abgrund. Spring von Stein zu Stein, an den Lianen schwingst du weiter.", "",
		Vector3(32, 3, 3))
	_hint("HinweisJaguare", h, Vector3(0, 0, LEDGE_Z - 8.0),
		"Jaguare jagen auf der Ebene! Weich jedem Sprung mit einer Rolle aus (%s).", "dodge",
		Vector3(44, 3, 3))


func _portal() -> void:
	var portal := _scene("res://scenes/ruins/magic_portal.tscn", "MagicPortal", level, SUMMIT)
	portal.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3(1.2, 1.8, 1.0)), SUMMIT)
	portal.set("next_scene", NEXT)
	portal.set("rock_half_width", 4.65)
	portal.set("required_flag", "temple_sun")
	portal.set("locked_hint", "Am Fuß der Treppe warten drei Siegel.")


func _placeholder(parent: Node, color: Color, size: Vector3) -> void:
	var mesh := _node("MeshInstance3D", "Platzhalter", parent, Vector3(0, size.y * 0.5, 0)) as MeshInstance3D
	var box := BoxMesh.new()
	box.size = size
	box.material = _mat(color)
	mesh.mesh = box


## Ein Dschungelwürfel, beliebig gedreht, leicht gekippt und verschieden hoch.
## Rundherum Dschungel statt Leere: Waldboden bis zum Horizont, eine geschlossene Heckenwand
## um jeden Abschnitt, dahinter ein Ring aus großen Bäumen; unten im Abgrund dunkler Fels.
func _surroundings() -> void:
	var s := _node("Node3D", "Umgebung", level)
	var floor_mat := _mat(Color(0.13, 0.2, 0.07))
	floor_mat.roughness = 1.0
	var far := 120.0
	# Waldboden knapp unter den Graskacheln (Hof, Ebene) und neben dem Abgrund auf Felshöhe
	_ground_plane(s, "WaldbodenHof", Vector3(0, -0.04, (START_Z + far + COURT_END) * 0.5), Vector2(2.0 * far, START_Z + far - COURT_END), floor_mat)
	_ground_plane(s, "WaldbodenEbene", Vector3(0, -0.04, (LEDGE_Z + END_Z - far) * 0.5), Vector2(2.0 * far, LEDGE_Z - END_Z + far), floor_mat)
	for side: float in [-1.0, 1.0]:
		var inner := HALF_GAP + 6.0
		_ground_plane(s, "WaldbodenAbgrund%d" % int(side), Vector3(side * (inner + far) * 0.5, 1.9, (COURT_END + LEDGE_Z) * 0.5),
			Vector2(far - inner, COURT_END - LEDGE_Z), floor_mat)
	# Unten im Abgrund: Dschungel in der Tiefe (Baumkronen weit unter der Todeszone), kein leerer Dunst
	var deep := _mat(Color(0.08, 0.12, 0.05))
	deep.roughness = 1.0
	_ground_plane(s, "AbgrundGrund", Vector3(0, -26.0, (COURT_END + LEDGE_Z) * 0.5), Vector2(2.0 * (HALF_GAP + 10.0), COURT_END - LEDGE_Z + 6.0), deep)
	var low := RandomNumberGenerator.new()
	low.seed = 909
	var dz := COURT_END - 3.0
	while dz > LEDGE_Z + 2.0:
		for k in 3:
			var dx := low.randf_range(-HALF_GAP + 1.0, HALF_GAP - 1.0)
			if absf(dx - STATUE_POS.x) < 5.0 and absf(dz - STATUE_POS.z) < 5.0:
				continue
			_deco(TREE_L, s, Vector3(dx, -26.0, dz + low.randf_range(-2.0, 2.0)), low.randf_range(9.0, 12.0), low.randf() * TAU)
		dz -= low.randf_range(5.0, 7.0)

	# Geschlossene Heckenwand: Hof hinter den Mauern, Rückseite hinter dem Start, Abgrund auf den Felsen
	var packed := load(HEDGE) as PackedScene
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	var hedges := _node("Node3D", "Heckenwand", s)
	var n := 0
	for side: float in [-1.0, 1.0]:
		var hz := START_Z + 9.0
		while hz > COURT_END - 1.0:
			_hedge_at(hedges, packed, "Hof%d" % n, Vector2(side * rng.randf_range(HALF_COURT + 4.5, HALF_COURT + 5.5), hz), rng)
			n += 1
			hz -= rng.randf_range(2.3, 2.9)
		hz = COURT_END - 2.0
		while hz > LEDGE_Z + 1.0:
			_hedge_at(hedges, packed, "Abgrund%d" % n, Vector2(side * rng.randf_range(HALF_GAP + 6.5, HALF_GAP + 7.5), hz), rng, 1.9)
			n += 1
			hz -= rng.randf_range(2.3, 2.9)
	var x := -HALF_COURT - 5.0
	while x < HALF_COURT + 5.0:
		_hedge_at(hedges, packed, "Start%d" % n, Vector2(x, START_Z + 11.0 + rng.randf_range(-0.5, 0.5)), rng)
		n += 1
		x += rng.randf_range(2.4, 3.0)

	# Ring aus großen Bäumen dahinter, er füllt den Horizont
	var trees := _node("Node3D", "Waldring", s)
	var ring: Array[Vector3] = []
	for side: float in [-1.0, 1.0]:
		var tz := START_Z + 20.0
		while tz > END_Z - 20.0:
			var in_gap := tz < COURT_END and tz > LEDGE_Z
			var half := HALF_GAP + 10.0 if in_gap else (HALF_COURT + 9.0 if tz > COURT_END else HALF_PLAIN + 12.0)
			for row in 2:
				ring.append(Vector3(side * (half + row * 9.0 + rng.randf_range(0, 4.0)), 1.9 if in_gap else 0.0, tz + rng.randf_range(-2.0, 2.0)))
			tz -= rng.randf_range(6.0, 8.0)
	x = -HALF_COURT - 8.0
	while x < HALF_COURT + 8.0:
		ring.append(Vector3(x, 0, START_Z + 16.0 + rng.randf_range(0, 6.0)))
		x += rng.randf_range(6.0, 8.0)
	for i in ring.size():
		_deco(TREE_L, trees, ring[i], rng.randf_range(13.0, 19.0), rng.randf() * TAU)


func _ground_plane(parent: Node, node_name: String, pos: Vector3, size: Vector2, mat: Material) -> void:
	var m := MeshInstance3D.new()
	m.name = node_name
	var plane := PlaneMesh.new()
	plane.size = size
	m.mesh = plane
	m.material_override = mat
	m.position = pos
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_own(m, parent)


func _hedge_at(parent: Node, packed: PackedScene, node_name: String, p: Vector2, rng: RandomNumberGenerator, base_y := 0.0) -> void:
	var h := packed.instantiate() as Node3D
	h.name = node_name
	var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.12, 0.12)) \
		* Basis.from_scale(Vector3(rng.randf_range(0.85, 1.25), rng.randf_range(1.7, 3.0), rng.randf_range(0.85, 1.25)))
	h.transform = Transform3D(basis, Vector3(p.x, base_y + rng.randf_range(-2.2, -1.2), p.y))
	_own(h, parent)


func _wall_shape(body: Node, node_name: String, pos: Vector3, size: Vector3, yaw := 0.0) -> void:
	var shape := CollisionShape3D.new()
	shape.name = node_name
	shape.position = pos
	shape.rotation.y = yaw
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	_own(shape, body)


# ---------- Hilfen (wie tools/green_path/build_green_path.gd) ----------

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
