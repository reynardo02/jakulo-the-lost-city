extends SceneTree
## Baut das Level "Die Schwefelklamm" (Pauls Akt-1-Ablauf vom 16.12., nach dem friedlichen
## Dorf): scenes/sulfur_gorge.tscn.
##   godot --headless --path . -s res://tools/schwefelklamm/build_sulfur_gorge.gd
## Die Szene wird bei jedem Lauf komplett neu erzeugt.
##
## Eine enge Vulkanschlucht, überall grüner Giftnebel (Pauls Wunsch vom 20.12.). Die Gasmaske
## des Häuptlings setzt man mit der Taste "gas_mask" auf; Jakulo hält sie dann mit der linken
## Hand vors Gesicht (scripts/gas_mask_hand.gd). Gegen Hitze, Steine und Säure hilft sie nicht:
## Hier muss man ausweichen. Der Weg führt nach -Z:
##   Eingang (z +8 .. -8): Nebel ab z = 2, Hinweis auf die Maske.
##   1 Geysirfeld (-8 .. -72): fünf Felsriegel quer durch die Klamm, jeder mit Durchlässen, in
##     denen ein Dampfgeysir sitzt. Sie brechen im Takt nacheinander aus (scripts/steam_vent.gd).
##   2 Säuresee (-74 .. -130): gelbgrüne, kochende Säure, Trittsteine, zwei davon gleiten, auf
##     dreien sitzen Geysire.
##   3 Steinschlag (-132 .. -196): Brocken lösen sich aus der Wand, roter Ring = Einschlag
##     (scripts/rockfall.gd).
##   4 Schwefelwellen (-198 .. -258): enger Gang, heiße Rauchwände rollen im Takt heran, Schutz
##     nur in den Nischen (scripts/gas_wave.gd).
##   Ende (-258 .. -292): Steintafel mit dem Steinjaguar (Notiz), Portal.
## Meshy-Modelle: assets/schwefelklamm/, assets/props/gas_mask.glb (docs/meshy-assets.md).

const OUT := "res://scenes/sulfur_gorge.tscn"
const NEXT := "res://scenes/level_3_return.tscn"

const START_Z := 8.0
const FIELD_Z := -8.0
const ACID_START := -74.0
const ACID_END := -130.0
const FALL_END := -196.0
const WAVE_START := -198.0
const WAVE_END := -258.0
const END_Z := -292.0
const HALF_FIELD := 8.0
const HALF_ACID := 9.0
const HALF_FALL := 6.5
const HALF_WAVE := 3.4
const NICHE_DEPTH := 2.6
const NICHE_LENGTH := 3.4
const HALF_END := 9.0
const ACID_Y := -0.9

const CLIFF := "res://assets/schwefelklamm/sulfur_cliff.glb"
const VENT := "res://assets/schwefelklamm/fumarole.glb"
const BOULDER := "res://assets/schwefelklamm/sulfur_boulder.glb"
const TABLET := "res://assets/schwefelklamm/jaguar_tablet.glb"
const ROCK_SCENE := "res://scenes/props/sulfur_rock.tscn"
const SEA_SHADER := "res://assets/prolog/sea.gdshader"

## Felsriegel im Geysirfeld: z und x der Durchlässe (je ein Geysir darin).
const RIDGES := [
	[-18.0, [-4.0, 4.0]],
	[-30.0, [0.0]],
	[-42.0, [-5.0, 2.5]],
	[-54.0, [4.5]],
	[-66.0, [-2.5, 4.5]],
]
const GAP := 2.8
const VENT_PERIOD := 3.6
## Trittsteine im Säuresee: x, z, Breite, Gleitweg (x), Geysir darauf.
const STONES := [
	[-1.0, -78.5, 2.6, 0.0, false],
	[1.5, -82.5, 2.4, 0.0, false],
	[-1.5, -86.5, 2.6, 0.0, true],
	[1.0, -90.5, 2.4, 0.0, false],
	[-1.0, -95.0, 2.4, 4.0, false],
	[3.0, -99.5, 2.6, 0.0, false],
	[0.5, -103.5, 2.6, 0.0, true],
	[-2.5, -107.0, 2.4, 0.0, false],
	[0.5, -111.5, 2.4, -3.5, false],
	[2.0, -116.0, 2.6, 0.0, false],
	[0.0, -120.0, 2.6, 0.0, true],
	[-2.0, -124.0, 2.4, 0.0, false],
	[0.0, -127.5, 2.6, 0.0, false],
]
const STONE_TOP := 0.3
## Nischen im Wellengang: z-Mitte und Seite (-1 links, +1 rechts).
const NICHES := [[-204.0, -1.0], [-210.0, 1.0], [-216.0, -1.0], [-222.0, 1.0], [-228.0, -1.0],
	[-234.0, 1.0], [-240.0, -1.0], [-246.0, 1.0], [-252.0, -1.0]]
const TABLET_POS := Vector3(0, 0, -272.0)
const PORTAL_Z := -286.0

var level: Node3D
var _boxes := {}
var _coins := 0
var _i := 0
var _rock_mat: StandardMaterial3D
var _ground_mat: StandardMaterial3D
var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	_build.call_deferred()


func _build() -> void:
	await process_frame
	_rng.seed = 2012
	_rock_mat = _pbr_mat("rock_face", 0.22, Color(0.95, 0.85, 0.6))
	_ground_mat = _pbr_mat("rock_face", 0.12, Color(0.8, 0.74, 0.56))
	_rock_scene()
	level = Node3D.new()
	level.name = "Schwefelklamm"
	_environment()
	_player()
	_floors()
	_walls()
	_entrance()
	_geyser_field()
	_acid_lake()
	_rockfall()
	_wave_corridor()
	_end()
	_gas()
	_surroundings()
	_coins_and_checkpoints()
	_node("Node3D", "Landschaft", level).set_script(load("res://scripts/act1/gorge.gd"))
	_save(level, OUT)
	level.free()
	print("Schwefelklamm gespeichert: ", OUT)
	quit()


# ---------- Umgebung ----------

func _environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.46, 0.5, 0.52)
	sky_mat.sky_horizon_color = Color(0.72, 0.8, 0.55)
	sky_mat.sky_curve = 0.15
	sky_mat.ground_bottom_color = Color(0.1, 0.09, 0.05)
	sky_mat.ground_horizon_color = Color(0.7, 0.64, 0.44)
	sky_mat.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.ssao_radius = 1.5
	env.ssao_intensity = 2.0
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.08
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.5, 0.74, 0.3)
	env.fog_sun_scatter = 0.2
	env.fog_density = 0.6
	env.fog_sky_affect = 0.5
	env.fog_depth_begin = 10.0
	env.fog_depth_end = 95.0
	# Volumetrischer Nebel nur für die Gaswolken (FogVolume), überall sonst Dichte 0
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0
	env.volumetric_fog_albedo = Color(0.55, 0.85, 0.35)
	env.volumetric_fog_length = 48.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 0.95
	var world := _node("WorldEnvironment", "WorldEnvironment", level) as WorldEnvironment
	world.environment = env
	var sun := _node("DirectionalLight3D", "Sonne", level, Vector3(0, 30, 0)) as DirectionalLight3D
	sun.rotation_degrees = Vector3(-55, 20, 0)
	sun.light_color = Color(1, 0.9, 0.72)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 80.0


func _player() -> void:
	var player := _scene("res://scenes/player.tscn", "Player", level, Vector3(0, 0.3, START_Z - 3.0), PI)
	player.set("collision_layer", 3)


## Boden: Schwefelsand-Fels. Der Säuresee hat keinen Boden auf Höhe 0.
func _floors() -> void:
	var f := _node("Node3D", "Boden", level)
	_floor(f, "BodenEingangFeld", START_Z + 6.0, ACID_START - 0.5, HALF_FIELD + 3.0)
	_floor(f, "BodenNachSee", ACID_END - 0.5, END_Z - 6.0, HALF_END + 3.0)
	# Unter der Säure: tiefer Grund, damit man nicht in den Himmel schaut
	var bed := _node("MeshInstance3D", "Seegrund", f, Vector3(0, -3.0, (ACID_START + ACID_END) * 0.5)) as MeshInstance3D
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.0 * HALF_ACID + 6.0, ACID_START - ACID_END + 6.0)
	bed.mesh = plane
	bed.material_override = _mat(Color(0.2, 0.2, 0.08))


func _floor(parent: Node, node_name: String, z0: float, z1: float, half: float) -> void:
	var body := _box_body(node_name, parent, Vector3(0, -0.5, (z0 + z1) * 0.5), Vector3(2.0 * half, 1.0, z0 - z1))
	body.set_meta("footstep_surface", "stone")
	var mi := MeshInstance3D.new()
	mi.name = "Oberflaeche"
	var box := BoxMesh.new()
	box.size = Vector3(2.0 * half, 1.0, z0 - z1)
	mi.mesh = box
	mi.material_override = _ground_mat
	_own(mi, body)


## Unsichtbare Wände je Abschnitt, davor die Meshy-Felswände.
func _walls() -> void:
	var g := _node("StaticBody3D", "Spielgrenze", level)
	var sections := [
		["Feld", START_Z + 4.0, ACID_START, HALF_FIELD],
		["See", ACID_START, ACID_END, HALF_ACID],
		["Fall", ACID_END, WAVE_START, HALF_FALL],
		["Ende", WAVE_END, END_Z, HALF_END],
	]
	for s in sections:
		for side: float in [-1.0, 1.0]:
			_wall_shape(g, "%s%d" % [s[0], int(side)], Vector3(side * (s[3] + 0.5), 15, (s[1] + s[2]) * 0.5), Vector3(1, 40, s[1] - s[2]))
	# Querstücke, wo die Breite wechselt
	for side: float in [-1.0, 1.0]:
		_wall_shape(g, "QuerSee%d" % int(side), Vector3(side * (HALF_ACID + HALF_FIELD + 1.0) * 0.5, 15, ACID_START), Vector3(HALF_ACID - HALF_FIELD + 1.0, 40, 1))
		_wall_shape(g, "QuerFall%d" % int(side), Vector3(side * (HALF_ACID + HALF_FALL + 1.0) * 0.5, 15, ACID_END), Vector3(HALF_ACID - HALF_FALL + 1.0, 40, 1))
		_wall_shape(g, "QuerGang%d" % int(side), Vector3(side * (HALF_FALL + HALF_WAVE + 1.0) * 0.5, 15, WAVE_START), Vector3(HALF_FALL - HALF_WAVE + 1.0, 40, 1))
		_wall_shape(g, "QuerEnde%d" % int(side), Vector3(side * (HALF_END + HALF_WAVE + 1.0) * 0.5, 15, WAVE_END), Vector3(HALF_END - HALF_WAVE + 1.0, 40, 1))
	_wall_shape(g, "Hinten", Vector3(0, 15, START_Z + 4.5), Vector3(2 * HALF_FIELD + 2.0, 40, 1))
	_wall_shape(g, "Vorn", Vector3(0, 15, END_Z - 0.5), Vector3(2 * HALF_END + 2.0, 40, 1))
	# Wellengang: Wände mit Nischen
	for side: float in [-1.0, 1.0]:
		var cuts: Array = []
		for n in NICHES:
			if n[1] == side:
				cuts.append(n[0])
		var z := WAVE_START
		cuts.sort()
		cuts.reverse()
		for c: float in cuts:
			var a := c + NICHE_LENGTH * 0.5
			_wall_shape(g, "Gang%d_%d" % [int(side), int(-z)], Vector3(side * (HALF_WAVE + 0.5), 15, (z + a) * 0.5), Vector3(1, 40, z - a))
			var back := side * (HALF_WAVE + NICHE_DEPTH + 0.5)
			_wall_shape(g, "Nische%d" % int(-c), Vector3(back, 15, c), Vector3(1, 40, NICHE_LENGTH + 2.0))
			for e: float in [-1.0, 1.0]:
				_wall_shape(g, "NischeRand%d_%d" % [int(-c), int(e)],
					Vector3(side * (HALF_WAVE + NICHE_DEPTH * 0.5 + 0.5), 15, c + e * (NICHE_LENGTH * 0.5 + 0.5)), Vector3(NICHE_DEPTH + 1.0, 40, 1))
			z = c - NICHE_LENGTH * 0.5
		_wall_shape(g, "Gang%d_Ende" % int(side), Vector3(side * (HALF_WAVE + 0.5), 15, (z + WAVE_END) * 0.5), Vector3(1, 40, z - WAVE_END))

	# Sichtbare Felswände
	var c := _node("Node3D", "Felswaende", level)
	for side: float in [-1.0, 1.0]:
		_cliff_row(c, side, START_Z + 6.0, ACID_START, HALF_FIELD + 0.8)
		_cliff_row(c, side, ACID_START, ACID_END, HALF_ACID + 0.8)
		_cliff_row(c, side, ACID_END, WAVE_START, HALF_FALL + 0.8)
		_cliff_row(c, side, WAVE_END, END_Z - 4.0, HALF_END + 0.8)
	# Quer: hinter dem Start und am Ende
	for x in range(-12, 13, 4):
		_cliff(c, Vector3(x, -1.0, START_Z + 5.5), PI, _rng.randf_range(10.0, 13.0))
		_cliff(c, Vector3(x, -1.0, END_Z - 1.5), 0.0, _rng.randf_range(10.0, 13.0))
	# Querwände an den Breitenwechseln
	for side: float in [-1.0, 1.0]:
		_cliff(c, Vector3(side * (HALF_FALL + 2.5), -1.0, WAVE_START + 1.2), 0.0, 11.0)
		_cliff(c, Vector3(side * (HALF_FALL + 6.5), -1.0, WAVE_START + 1.2), 0.0, 11.0)
		_cliff(c, Vector3(side * (HALF_WAVE + 3.0), -1.0, WAVE_END - 1.2), PI, 11.0)
		_cliff(c, Vector3(side * (HALF_WAVE + 7.0), -1.0, WAVE_END - 1.2), PI, 11.0)


## Felswände entlang einer Seite (side -1 links, +1 rechts), Felsseite zur Mitte.
func _cliff_row(parent: Node, side: float, z0: float, z1: float, x: float) -> void:
	var z := z0
	while z > z1 - 0.5:
		var h := _rng.randf_range(9.0, 13.5)
		var p := Vector3(side * (x + _rng.randf_range(0.0, 0.6)), -1.0, z)
		_cliff(parent, p, -side * PI * 0.5 + _rng.randf_range(-0.15, 0.15), h)
		z -= _rng.randf_range(3.8, 4.6)


func _cliff(parent: Node, pos: Vector3, yaw: float, height: float) -> void:
	_i += 1
	var holder := _model(CLIFF, parent, "Fels%d" % _i, pos, Vector3(0, height, 0), yaw)
	holder.scale.x = _rng.randf_range(0.9, 1.2)


# ---------- Abschnitte ----------

func _entrance() -> void:
	var e := _node("Node3D", "Eingang", level)
	_hint("HinweisMaske", e, Vector3(0, 0, START_Z - 3.0),
		"Die Schwefelklamm ist voller Giftnebel! Setz die Gasmaske auf (%s).\nGegen Dampf, Steine und Säure hilft sie nicht.",
		"gas_mask", Vector3(2 * HALF_FIELD, 3, 3))
	var note := _scene("res://scenes/note_trigger.tscn", "NotizKlamm", e, Vector3(0, 1, -4.0))
	note.set("note_id", "sulfur_gorge")
	for x: float in [-5.5, 5.5]:
		_deco(BOULDER, e, Vector3(x, 0, 2.0), _rng.randf_range(1.2, 1.8), _rng.randf() * TAU)


func _geyser_field() -> void:
	var f := _node("Node3D", "Geysirfeld", level)
	_hint("HinweisGeysire", f, Vector3(0, 0, -12.0),
		"Dampfgeysire! Wenn es brodelt und orange glüht, bricht gleich heißer Dampf aus.\nWarte den Ausbruch ab und lauf im Takt durch die Lücke.", "",
		Vector3(2 * HALF_FIELD, 3, 3))
	var row := 0
	for r in RIDGES:
		var z: float = r[0]
		var gaps: Array = r[1]
		var ridge := _node("Node3D", "Riegel%d" % (row + 1), f)
		# Riegel aus Felsbrocken zwischen den Lücken (2,2 m hoch, zu hoch zum Springen)
		var x := -HALF_FIELD
		var edges: Array[float] = []
		for gx: float in gaps:
			edges.append(gx - GAP * 0.5)
			edges.append(gx + GAP * 0.5)
		edges.append(HALF_FIELD)
		var start := x
		for k in range(0, edges.size(), 2):
			var stop: float = edges[k]
			if stop - start > 0.2:
				_ridge_piece(ridge, start, stop, z)
			if k + 1 < edges.size():
				start = edges[k + 1]
		for gi in gaps.size():
			var gx: float = gaps[gi]
			_vent(ridge, "Geysir%d" % (gi + 1), Vector3(gx, 0, z), VENT_PERIOD, row * 0.9 + gi * 1.8)
		row += 1
	# Kleine Dampflöcher als Zierde (ohne Ausbruch) und Brocken zwischen den Riegeln
	for i in 10:
		var p := Vector3(_rng.randf_range(-HALF_FIELD + 1.5, HALF_FIELD - 1.5), 0, _rng.randf_range(-70.0, -12.0))
		var near := false
		for r in RIDGES:
			if absf(p.z - r[0]) < 3.0:
				near = true
		if near:
			continue
		_deco(BOULDER, f, p, _rng.randf_range(0.5, 0.9), _rng.randf() * TAU)


func _ridge_piece(parent: Node, x0: float, x1: float, z: float) -> void:
	var w := x1 - x0
	var body := _box_body("Riegel_%d" % int(x0 * 10), parent, Vector3((x0 + x1) * 0.5, 1.1, z), Vector3(w, 2.2, 1.6))
	body.set_meta("footstep_surface", "stone")
	var n := maxi(1, int(ceil(w / 1.7)))
	for k in n:
		var cx := x0 + (k + 0.5) * w / n
		_model(BOULDER, body, "Brocken%d" % k, Vector3(cx - (x0 + x1) * 0.5, -1.25, _rng.randf_range(-0.2, 0.2)),
			Vector3(w / n + 0.5, _rng.randf_range(2.4, 2.9), 2.0), _rng.randf_range(-0.3, 0.3))


func _vent(parent: Node, node_name: String, pos: Vector3, period: float, phase: float) -> Node3D:
	var v := _node("Node3D", node_name, parent, pos) as Node3D
	v.set_script(load("res://scripts/steam_vent.gd"))
	v.set("period", period)
	v.set("phase", phase)
	_model(VENT, v, "Model", Vector3(0, -0.35, 0), Vector3(2.4, 0, 0), _rng.randf() * TAU)
	return v


func _acid_lake() -> void:
	var a := _node("Node3D", "Saeuresee", level)
	_hint("HinweisSaeure", a, Vector3(0, 0, ACID_START + 3.5),
		"Kochende Säure! Spring von Stein zu Stein. Auf manchen Steinen sitzt ein Geysir: Lande dort erst nach dem Ausbruch.", "",
		Vector3(2 * HALF_FIELD, 3, 3))
	var acid := _node("MeshInstance3D", "Saeure", a, Vector3(0, ACID_Y, (ACID_START + ACID_END) * 0.5)) as MeshInstance3D
	var plane := PlaneMesh.new()
	plane.size = Vector2(2 * HALF_ACID + 6.0, ACID_START - ACID_END + 4.0)
	plane.subdivide_width = 20
	plane.subdivide_depth = 60
	acid.mesh = plane
	var mat := ShaderMaterial.new()
	mat.shader = load(SEA_SHADER)
	mat.set_shader_parameter("calm_color", Color(0.42, 0.45, 0.06))
	mat.set_shader_parameter("storm_color", Color(0.3, 0.3, 0.05))
	mat.set_shader_parameter("foam_color", Color(0.95, 0.92, 0.6))
	mat.set_shader_parameter("shallow_color", Color(0.7, 0.72, 0.22))
	mat.set_shader_parameter("wave_height", 0.04)
	mat.set_shader_parameter("roughness", 0.15)
	mat.set_shader_parameter("self_light", 0.35)
	mat.set_shader_parameter("ripple_strength", 0.9)
	mat.set_shader_parameter("ripple_speed", 1.4)
	mat.set_shader_parameter("clarity", 0.6)
	mat.set_shader_parameter("shore_foam", 0.8)
	acid.material_override = mat
	acid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Blasen und Dampf über der Säure
	_drift_particles(a, "SaeureDampf", Vector3(0, ACID_Y + 0.3, (ACID_START + ACID_END) * 0.5),
		Vector3(HALF_ACID, 0.2, (ACID_START - ACID_END) * 0.5), 70, 6.0, 3.0, Color(0.9, 0.92, 0.6, 0.18))
	var glow := _node("OmniLight3D", "SaeureLicht", a, Vector3(0, ACID_Y + 1.5, (ACID_START + ACID_END) * 0.5)) as OmniLight3D
	glow.light_color = Color(0.85, 0.95, 0.3)
	glow.omni_range = 30.0
	glow.light_energy = 0.6
	# Wer hineinfällt, stirbt
	var kill := _area("res://scripts/kill_zone.gd", "Todeszone", a, Vector3(0, ACID_Y - 0.7, (ACID_START + ACID_END) * 0.5),
		Vector3(2 * HALF_ACID + 4.0, 1.0, ACID_START - ACID_END + 2.0))
	kill.name = "Todeszone"
	# Ufer-Brocken
	for side: float in [-1.0, 1.0]:
		for z in [ACID_START - 1.0, ACID_END + 1.0]:
			_deco(BOULDER, a, Vector3(side * (HALF_ACID - 1.5), ACID_Y - 0.3, z), 1.3, _rng.randf() * TAU)
	var n := 0
	for s in STONES:
		n += 1
		var top := Vector3(s[0], STONE_TOP, s[1])
		var width: float = s[2]
		var travel: float = s[3]
		if travel != 0.0:
			var body := AnimatableBody3D.new()
			body.name = "GleitStein%d" % n
			body.position = top
			body.set_script(load("res://scripts/floating_platform.gd"))
			_own(body, a)
			body.set("travel", Vector3(travel, 0, 0))
			body.set("travel_period", 7.0)
			body.set("bob_height", 0.05)
			body.set("phase", n * 0.7)
			_stone_body(body, width)
		else:
			var body := _node("StaticBody3D", "Stein%d" % n, a, top) as StaticBody3D
			_stone_body(body, width)
			if s[4]:
				_vent(body, "Geysir", Vector3(0, 0.0, 0), VENT_PERIOD + 0.8, n * 0.6)
	# Säure blubbert hörbar
	var amb := _node("AudioStreamPlayer3D", "Blubbern", a, Vector3(0, 0, (ACID_START + ACID_END) * 0.5)) as AudioStreamPlayer3D
	amb.stream = load("res://assets/music/sounds/sulfur_bubble.wav")
	amb.autoplay = true
	amb.unit_size = 10.0
	amb.max_distance = 45.0
	amb.volume_db = -8.0


## Trittstein: Kollision = Oberseite (Oberkante y = 0 im Körper), Brocken bis unter die Säure.
func _stone_body(body: Node3D, width: float) -> void:
	body.set_meta("footstep_surface", "stone")
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box := BoxShape3D.new()
	box.size = Vector3(width + 0.3, 2.0, width + 0.3)
	shape.shape = box
	shape.position = Vector3(0, -1.0, 0)
	_own(shape, body)
	var h := STONE_TOP - ACID_Y + 0.8
	var holder := _model(BOULDER, body, "Brocken", Vector3(0, -h, 0), Vector3(width + 0.2, h, width + 0.2), _rng.randf() * TAU)
	holder.name = "Brocken"


func _rockfall() -> void:
	var r := _node("Node3D", "Steinschlag", level)
	_hint("HinweisSteinschlag", r, Vector3(0, 0, ACID_END - 5.0),
		"Steinschlag! Der rote Ring zeigt, wo ein Brocken einschlägt. Wechsle die Richtung oder roll zur Seite (%s).", "dodge",
		Vector3(2 * HALF_FALL, 3, 3))
	var zone := _node("Node3D", "Bereich", r, Vector3(0, 0, (ACID_END - 4.0 + FALL_END) * 0.5)) as Node3D
	zone.set_script(load("res://scripts/rockfall.gd"))
	zone.set("zone", Vector2(HALF_FALL, (ACID_END - 4.0 - FALL_END) * 0.5))
	zone.set("rock_scene", load(ROCK_SCENE))
	# Brocken, die schon heruntergekommen sind (Deckung zum Umlaufen)
	var spots := [Vector3(-3.5, 0, -146), Vector3(3.8, 0, -156), Vector3(-1.5, 0, -168), Vector3(4.0, 0, -177), Vector3(-4.0, 0, -186)]
	for p: Vector3 in spots:
		var body := _box_body("Geroell%d" % int(-p.z), r, p + Vector3(0, 0.6, 0), Vector3(1.8, 1.2, 1.8))
		_model(BOULDER, body, "Model", Vector3(0, -0.75, 0), Vector3(2.0, 1.4, 2.0), _rng.randf() * TAU)
	# Zwei Geysire am Rand
	_vent(r, "GeysirLinks", Vector3(-4.6, 0, -161.0), 4.4, 0.0)
	_vent(r, "GeysirRechts", Vector3(4.6, 0, -181.0), 4.4, 2.0)


func _wave_corridor() -> void:
	var w := _node("Node3D", "Schwefelwellen", level)
	_hint("HinweisWellen", w, Vector3(0, 0, WAVE_START - 2.0),
		"Hörst du das Grollen? Heiße Schwefelwellen rollen durch den Gang.\nRenn von Nische zu Nische und lass sie vorbeiziehen.", "",
		Vector3(2 * HALF_WAVE, 3, 3))
	var wave := _node("Node3D", "Welle", w, Vector3(0, 0, WAVE_END)) as Node3D
	wave.set_script(load("res://scripts/gas_wave.gd"))
	wave.set("length", WAVE_END * -1.0 + WAVE_START)
	wave.set("half_width", HALF_WAVE)
	wave.set("interval", 12.0)
	wave.set("speed", 6.5)
	# Die Felsmodelle an den Kollisionskanten abschneiden. Zufällige
	# Überlappungen der normalen Felsreihen würden die Eingänge verdecken.
	var walls := _node("Node3D", "Nischen", w)
	for side: float in [-1.0, 1.0]:
		var start := WAVE_START + 1.0
		for n in NICHES:
			if n[1] != side:
				continue
			var z: float = n[0]
			_passage_wall(walls, side, start, z + NICHE_LENGTH * 0.5)
			_shelter(walls, side, z)
			start = z - NICHE_LENGTH * 0.5
		_passage_wall(walls, side, start, WAVE_END - 1.0)


func _passage_wall(parent: Node, side: float, start: float, end: float) -> void:
	var count := ceili((start - end) / 5.5)
	var step := (start - end) / count
	for i in count:
		var z := start - step * (i + 0.5)
		_model(CLIFF, parent, "Gangfels%d_%d" % [int(side), int(-z)],
			Vector3(side * (HALF_WAVE + 1.0), -0.8, z),
			Vector3(step + 0.55, 11.5 + sin(z), 2.2), -side * PI * 0.5)


func _shelter(parent: Node, side: float, z: float) -> void:
	var cave := _node("Node3D", "Bucht%d" % int(-z), parent, Vector3(side * HALF_WAVE, 0, z)) as Node3D
	cave.rotation.y = -side * PI * 0.5
	# Lokales +Z zeigt aus der Bucht in den Gang.
	_model(CLIFF, cave, "Rueckwand", Vector3(0, -0.8, -NICHE_DEPTH - 0.85),
		Vector3(NICHE_LENGTH + 3.0, 11.0, 1.9))
	for edge: float in [-1.0, 1.0]:
		_model(CLIFF, cave, "Flanke%d" % int(edge),
			Vector3(edge * (NICHE_LENGTH * 0.5 + 0.7), -0.6, -NICHE_DEPTH * 0.5 - 0.65),
			Vector3(NICHE_DEPTH + 0.8, 6.0, 1.5), -edge * PI * 0.5)
	_model(CLIFF, cave, "Ueberhang", Vector3(0, 3.15, -1.15),
		Vector3(NICHE_LENGTH + 2.1, 7.8 + cos(z), NICHE_DEPTH + 1.1))
	var light := _node("OmniLight3D", "Licht", cave, Vector3(0, 1.65, -1.3)) as OmniLight3D
	light.light_color = Color(0.35, 0.85, 1.0)
	light.omni_range = 4.0
	light.light_energy = 1.25


func _end() -> void:
	var e := _node("Node3D", "Ende", level)
	_model(TABLET, e, "Steintafel", TABLET_POS, Vector3(0, 3.2, 0), 0.0)
	_box_body("TafelKoerper", e, TABLET_POS + Vector3(0, 1.6, 0), Vector3(1.9, 3.2, 0.6))
	var note := _scene("res://scenes/note_trigger.tscn", "NotizSteinjaguar", e, TABLET_POS + Vector3(0, 1, 2.5))
	note.set("note_id", "stone_jaguar")
	_hint("HinweisTafel", e, TABLET_POS + Vector3(0, 0, 3.0),
		"Eine alte Steintafel: ein Jaguar aus Stein, umgeben von Zeichen.\nDas Buch hat einen neuen Eintrag.", "",
		Vector3(8, 3, 3))
	var light := _node("SpotLight3D", "TafelLicht", e, TABLET_POS + Vector3(0, 6, 4)) as SpotLight3D
	light.rotation_degrees = Vector3(-55, 0, 0)
	light.light_color = Color(1, 0.9, 0.7)
	light.spot_range = 10.0
	light.light_energy = 1.5
	# Belohnung der Klamm: an der Tafel lernt man den Supersprung (scripts/super_jump_tablet.gd)
	_area("res://scripts/super_jump_tablet.gd", "SupersprungTafel", e, TABLET_POS + Vector3(0, 0, 2.5),
		Vector3(6, 3, 3), Vector3(0, 1.5, 0))
	for x: float in [-5.0, 5.0]:
		_deco(VENT, e, Vector3(x, 0, -266.0), 0.9, _rng.randf() * TAU)
		_deco(BOULDER, e, Vector3(x * 1.2, 0, -279.0), 1.6, _rng.randf() * TAU)
	var portal := _scene("res://scenes/ruins/magic_portal.tscn", "MagicPortal", level, Vector3(0, 0, PORTAL_Z))
	portal.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3(1.2, 1.8, 1.0)), Vector3(0, 0, PORTAL_Z))
	portal.set("next_scene", NEXT)
	portal.set("rock_half_width", 7.7)


# ---------- Gas ----------

## Grüner Giftnebel über die ganze Klamm (scripts/sulfur_gas.gd), sichtbar als
## volumetrischer Nebel und als treibende Schwaden. Paul (20.12.): auch am Start, die Maske
## muss im ganzen Level auf sein.
func _gas() -> void:
	var g := _node("Node3D", "Giftnebel", level)
	var top := START_Z + 4.5
	var bottom := END_Z
	var area := _area("res://scripts/sulfur_gas.gd", "GasBereich", g, Vector3(0, 0, (top + bottom) * 0.5),
		Vector3(2 * HALF_ACID + 4.0, 9.0, top - bottom), Vector3(0, 2.5, 0))
	area.name = "GasBereich"
	var fog_mat := FogMaterial.new()
	fog_mat.density = 0.12
	fog_mat.albedo = Color(0.4, 0.85, 0.22)
	fog_mat.emission = Color(0.04, 0.12, 0.0)
	fog_mat.height_falloff = 0.6
	fog_mat.edge_fade = 0.3
	var sections := [
		[START_Z + 4.0, ACID_START, HALF_FIELD], [ACID_START, ACID_END, HALF_ACID],
		[ACID_END, WAVE_START, HALF_FALL], [WAVE_START, WAVE_END, HALF_WAVE],
		[WAVE_END, END_Z, HALF_END],
	]
	var n := 0
	for s in sections:
		n += 1
		var len: float = s[0] - s[1]
		var fv := _node("FogVolume", "GasNebel%d" % n, g, Vector3(0, 0.6, (s[0] + s[1]) * 0.5)) as FogVolume
		# Im Wellengang den Dunst bodennah halten, damit die seitlichen Buchten erkennbar bleiben.
		var passage: bool = s[0] == WAVE_START
		fv.size = Vector3(2.0 * s[2] + 1.0, 2.6 if passage else 4.6, len + 2.0)
		fv.material = fog_mat
		_drift_particles(g, "Schwaden%d" % n, Vector3(0, 0.9, (s[0] + s[1]) * 0.5),
			Vector3(s[2], 0.7, len * 0.5), int(len * (1.2 if passage else 2.2)), 9.0, 4.5, Color(0.45, 0.85, 0.25, 0.32))


func _drift_particles(parent: Node, node_name: String, center: Vector3, extents: Vector3, amount: int,
		life: float, size: float, color: Color) -> GPUParticles3D:
	var p := _node("GPUParticles3D", node_name, parent, center) as GPUParticles3D
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.visibility_aabb = AABB(-extents - Vector3(4, 2, 4), extents * 2.0 + Vector3(8, 8, 8))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = extents
	m.direction = Vector3(0.3, 0.2, 0)
	m.spread = 180.0
	m.initial_velocity_min = 0.1
	m.initial_velocity_max = 0.4
	m.gravity = Vector3.ZERO
	m.scale_min = 0.6
	m.scale_max = 1.3
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	grad.colors = PackedColorArray([Color(color.r, color.g, color.b, 0.0), color, Color(color.r, color.g, color.b, 0.0)])
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	m.color_ramp = gt
	p.process_material = m
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = load("res://scripts/steam_vent.gd").puff_material()
	p.draw_pass_1 = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


# ---------- Rundherum ----------

## Hinter den Felswänden: höhere Felsen und Boden, damit nirgends Leere zu sehen ist.
func _surroundings() -> void:
	var s := _node("Node3D", "Umgebung", level)
	var far := _mat(Color(0.46, 0.41, 0.28))
	far.roughness = 1.0
	_ground_plane(s, "FernerBoden", Vector3(0, 6.0, (START_Z + END_Z) * 0.5), Vector2(160, START_Z - END_Z + 60), far)
	var z := START_Z + 8.0
	while z > END_Z - 8.0:
		for side: float in [-1.0, 1.0]:
			var x := side * _rng.randf_range(16.0, 19.0)
			_cliff(s, Vector3(x, 2.0, z), -side * PI * 0.5 + _rng.randf_range(-0.4, 0.4), _rng.randf_range(16.0, 22.0))
		z -= _rng.randf_range(7.0, 9.0)


func _coins_and_checkpoints() -> void:
	var c := _node("Node3D", "Muenzen", level)
	for p: Vector3 in [
		Vector3(-4.0, 1.0, -24.0), Vector3(5.0, 1.0, -48.0), Vector3(-2.5, 1.0, -60.0),
		Vector3(3.0, STONE_TOP + 1.0, -99.5), Vector3(-2.5, STONE_TOP + 1.0, -107.0),
		Vector3(-4.5, 1.0, -150.0), Vector3(4.5, 1.0, -172.0),
		Vector3(-(HALF_WAVE + 1.6), 1.0, -204.0), Vector3(HALF_WAVE + 1.6, 1.0, -246.0),
		Vector3(0.0, 1.0, -278.0),
	]:
		_coin(c, p)
	var k := _node("Node3D", "Checkpoints", level)
	_checkpoint("klamm_see", k, Vector3(0, 0, -71.0))
	_checkpoint("klamm_steinschlag", k, Vector3(0, 0, ACID_END - 2.0))
	_checkpoint("klamm_wellen", k, Vector3(0, 0, WAVE_START + 1.0), 1.6)


## Szene für einen fallenden Schwefelbrocken (Mitte im Ursprung, etwa 1 m groß).
func _rock_scene() -> void:
	var holder := Node3D.new()
	holder.name = "SchwefelBrocken"
	var box := _box(BOULDER)
	var model := (load(BOULDER) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	model.name = "Model"
	var k := 1.0 / maxf(box.size.y, 0.001)
	model.scale = Vector3.ONE * k
	model.position = -box.get_center() * k
	holder.add_child(model)
	model.owner = holder
	_tint_untextured(model, holder)
	_save(holder, ROCK_SCENE)
	holder.free()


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


func _wall_shape(body: Node, node_name: String, pos: Vector3, size: Vector3, yaw := 0.0) -> void:
	var shape := CollisionShape3D.new()
	shape.name = node_name
	shape.position = pos
	shape.rotation.y = yaw
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	_own(shape, body)


# ---------- Hilfen (wie tools/temple/build_forgotten_temple.gd) ----------

func _save(scene: Node, path: String) -> void:
	var uid := ResourceLoader.get_resource_uid(path) if ResourceLoader.exists(path) else ResourceUID.INVALID_ID
	var packed := PackedScene.new()
	var err := packed.pack(scene)
	assert(err == OK)
	ResourceSaver.save(packed, path)
	if uid != ResourceUID.INVALID_ID:
		ResourceSaver.set_uid(path, uid)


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
## Metern; eine 0 übernimmt den Maßstab der Höhe, Höhe 0 den der Breite.
func _model(path: String, parent: Node, node_name: String, pos: Vector3, size: Vector3,
		yaw := 0.0, strip := true) -> Node3D:
	var holder := _node("Node3D", node_name, parent, pos) as Node3D
	holder.rotation.y = yaw
	if strip:
		holder.set_script(load("res://scripts/strip_collision.gd"))
	var box := _box(path)
	var ky := size.y / maxf(box.size.y, 0.001) if size.y > 0 else size.x / maxf(box.size.x, 0.001)
	var k := Vector3(size.x / box.size.x if size.x > 0 else ky, ky, size.z / box.size.z if size.z > 0 else ky)
	var model := _scene(path, "Model", holder)
	model.scale = k
	var c := box.get_center()
	model.position = Vector3(-c.x * k.x, -box.position.y * k.y, -c.z * k.z)
	_tint_untextured(model, level)
	return holder


## Meshy-Vorschauen haben keine Textur: dann Schwefelfels-Material darüberlegen.
func _tint_untextured(model: Node, owner_node: Node) -> void:
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var textured := false
		for si in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(si) as BaseMaterial3D
			if sm and sm.albedo_texture:
				textured = true
		if not textured:
			mi.material_override = _rock_mat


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
