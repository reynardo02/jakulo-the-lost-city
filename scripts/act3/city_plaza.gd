extends "res://scripts/act3/city_part.gd"
## Platz und Markt von Jakulo (Level 8): Tempeltreppe im Süden, Pyramidentor im Norden mit drei
## Siegelsockeln, Markt mit dem Wächter-Priester, Brunnen in der Mitte. Von hier gehen die drei
## Viertel ab: Westen Wasser, Osten oben Terrassen, Osten unten Gräber. Hinter dem Tor liegt die
## Vorhalle der Pyramide mit James' Falle und dem Portal.

const Priest := preload("res://scripts/act3/city_priest.gd")
const Spikes := preload("res://scripts/act3/spikes.gd")
const BlastWall := preload("res://scripts/blast_wall.gd")
const BRUNNEN := preload("res://scenes/brunnen.tscn")
const PYRAMID := preload("res://assets/temple/temple_pyramid.glb")
const PRIEST_FALLBACK := preload("res://assets/village/chief.glb")
const CityModel := preload("res://scripts/act3/city_model.gd")

const START := Vector3(0, 5.15, 25.0)
const GATE_Z := -46.6
const GATE_HIGH := 6.6
const SLAB_Z := -53.0
const PEDESTALS := [Vector3(-5, 0, -41), Vector3(0, 0, -41), Vector3(5, 0, -41)]
const PRIEST_POS := Vector3(14.5, 0, -17.0)
const WALL_TOP := 7.0
const HOME := Vector3(-20.0, 0, -30.2)       ## Haus von Jori und Mara, Tür nach Osten
const JORI := Vector3(-0.6, 0, -1.9)         ## in den Koordinaten des Hauses
const MARA := Vector3(0.9, 0, -2.0)
const SOUP := Vector3(-2.7, 0, 0.6)

var gate: AnimatableBody3D
var chain := Node3D.new()
var slab: StaticBody3D
var side_door: AnimatableBody3D
var priest: Node3D
var guard: CharacterBody3D
var sockets: Array[Node3D] = []
var home: Node3D
var siblings := {}


func build() -> void:
	_ground()
	_walls()
	_market()
	_siblings_home()
	_festive()
	_gate()
	_vestibule()
	_pyramid()
	_neighbours()


func _ground() -> void:
	_slab(-24.6, 24.6, GATE_Z, 4.6, 0.0, 1.0)
	# Tempeltreppe: Absatz mit Brüstung, dahinter der Felsen, aus dem Leo kommt
	_block(Vector3(-9, -1, 16), Vector3(9, 5, 30), _floor_mat)
	_steps(Vector3(0, 5, 16), Vector3(0, 0, 4), 11.0, 3.4)
	for side in [-1, 1]:
		_block(Vector3(side * 5.5, -1, 4.0), Vector3(side * 6.6, 1.2, 16.0), _wall_mat, false)
		_solid(Vector3(side * 6.05, 4.0, 10.0), Vector3(1.1, 10, 12.4))
		for i in 4:
			_block(Vector3(side * 5.4, 0, 5.0 + i * 3.0), Vector3(side * 6.7, 1.8 + i * 1.3, 6.4 + i * 3.0), _wall_mat, false)
		_parapet(Vector2(side * 8.7, 16.2), Vector2(side * 8.7, 29.6), 5.0)
		_parapet(Vector2(side * 6.7, 16.2), Vector2(side * 8.7, 16.2), 5.0)
	_block(Vector3(-14, -1, 29.4), Vector3(14, 13, 31.4), _rock_mat)
	_block(Vector3(-2.3, 5, 29.2), Vector3(2.3, 9.4, 29.5), _iron_mat, false)
	for side in [-1, 1]:
		_pillar(Vector3(side * 3.3, 5, 28.6))
	_block(Vector3(-4.6, 9.4, 28.2), Vector3(4.6, 10.6, 29.6), _wall_mat, false)
	_symbol("auge", self, Vector3(0, 10.0, 28.15), 1.4, _gold_mat, Vector3(0, PI, 0))
	# Prachtweg vom Fuß der Treppe zum Tor
	var strip := _stone("floor", 3.0, Vector3(1.05, 0.9, 0.66))
	_block(Vector3(-3.2, -0.5, GATE_Z + 0.7), Vector3(3.2, 0.03, 3.8), strip, false)
	_block(Vector3(-24, -0.5, -14.6), Vector3(24, 0.025, -10.6), strip, false)


func _walls() -> void:
	_rampart(Vector2(-24.6, GATE_Z), Vector2(-24.6, 4.6), -0.5, WALL_TOP, [[-15.0, -10.0, 4.6], [-45.5, -42.5, 3.6]])
	_rampart(Vector2(24.6, GATE_Z), Vector2(24.6, 4.6), -0.5, WALL_TOP,
		[[-11.0, -6.0, 4.6], [-29.5, -26.5, 3.6], [-36.0, -32.0, 4.4], [-43.5, -40.5, 3.6]])
	_rampart(Vector2(-24.6, 4.6), Vector2(24.6, 4.6), -0.5, 3.4, [[-5.5, 5.5, 3.4]])
	_solid(Vector3(-15.0, 6.5, 4.6), Vector3(19.0, 7.0, 1.2))
	_solid(Vector3(15.0, 6.5, 4.6), Vector3(19.0, 7.0, 1.2))
	_rampart(Vector2(-24.6, GATE_Z), Vector2(24.6, GATE_Z), -0.5, WALL_TOP + 1.5, [[-2.6, 2.6, GATE_HIGH], [8.6, 11.4, 3.4]])
	# Wegweiser: Zeichen des Viertels über jedem Eingang
	_symbol("wasser", self, Vector3(-23.65, 5.9, -12.5), 1.5, _jade_mat, Vector3(0, PI / 2, 0))
	_symbol("sonne", self, Vector3(23.65, 5.9, -8.5), 1.5, _gold_mat, Vector3(0, -PI / 2, 0))
	_symbol("auge", self, Vector3(23.65, 5.7, -34.0), 1.6, _gold_mat, Vector3(0, -PI / 2, 0))


func _market() -> void:
	var spring := BRUNNEN.instantiate() as Node3D
	spring.name = "Brunnen"
	spring.position = Vector3(0, 0, -21.0)
	add_child(spring)
	for stall: Array in [[Vector3(-10.5, 0, -5.0), 0.5], [Vector3(-16.5, 0, -1.6), 0.1], [Vector3(11.0, 0, -1.8), -0.3],
			[Vector3(17.6, 0, -1.0), -0.1], [PRIEST_POS + Vector3(2.6, 0, 0), -PI / 2]]:
		_stall(stall[0], stall[1])
	priest = Priest.new()
	priest.name = "Priester"
	priest.position = PRIEST_POS
	priest.rotation.y = -PI / 2
	var scene: PackedScene = load(MODELS + "guardian_priest.glb") if _has_model("guardian_priest") else PRIEST_FALLBACK
	priest.add_child(scene.instantiate())
	add_child(priest)
	_solid(PRIEST_POS + Vector3.UP * 0.9, Vector3(0.6, 1.8, 0.6))
	light(PRIEST_POS + Vector3(-1.2, 2.6, 0.6), Color("ffcf8a"), 5.0, 0.6)
	# Bäume und Beete gliedern den Platz und verdecken Ecken
	for p: Array in [[Rect2(-15, -31, 5, 5), 7], [Rect2(8.5, -31, 5, 5), 7], [Rect2(-21, -24, 3.4, 5), 5], [Rect2(-22.5, -41, 4, 6), 6]]:
		_planter(p[0], 0.0, p[1])
	_tree("nature/tree_medium", Vector3(-12.5, 0.4, -28.5), 9.0)
	_tree("nature/tree_medium", Vector3(11.0, 0.4, -28.5), 8.5)
	_tree("nature/palm", Vector3(-20.5, 0.4, -38.0), 8.0, 0.35)
	_tree("nature/palm", Vector3(20.5, 0, 0.6), 7.0, 0.35)
	_tree("nature/palm", Vector3(-21.5, 0, 1.4), 7.6, 0.35)
	for p: Vector3 in [Vector3(-7, 0, -13), Vector3(7, 0, -13), Vector3(-7, 0, -34), Vector3(7, 0, -34)]:
		_brazier(p, false)
	prop("ruins/ruin_column_fallen", Vector3(-15, 0, -17.5), 1.1, 0.7)
	_solid(Vector3(-15, 0.5, -17.5), Vector3(3.0, 1.0, 1.4)).rotation.y = 0.7
	prop("ruins/ruin_rubble", Vector3(20.6, 0, -38.6), 1.1, 1.8)
	# Notiz an der Hauswand beim Markt und Feder von James am Tor
	_paper(Vector3(-13.4, 0.05, -7.6), 0.4)
	_note_area(Vector3(-13.4, 0, -7.6), "jakulo_people")
	_note_area(Vector3(0, 0, -8), "jakulo", Vector3(12, 3, 4))
	guard = StoneGuard.new()
	guard.name = "WaechterPlatz"
	guard.flag_name = "l8_guard_plaza"
	guard.leash = 13.0
	guard.position = Vector3(15.6, 0.05, -34.0)
	guard.rotation.y = PI / 2
	add_child(guard)
	_coin(Vector3(-22.4, 0, -20.0))


func _stall(pos: Vector3, yaw: float) -> void:
	if _city_model("market_stall", 2.7, pos, yaw) == null:
		var holder := Node3D.new()
		holder.position = pos
		holder.rotation.y = yaw
		add_child(holder)
		_block(Vector3(-1.4, 0, -0.5), Vector3(1.4, 0.9, 0.5), _wall_mat, false, holder)
		_block(Vector3(-1.7, 2.3, -0.9), Vector3(1.7, 2.45, 1.0), _iron_mat, false, holder)
	_solid(pos + Vector3.UP * 0.9, Vector3(2.8, 1.8, 1.5)).rotation.y = yaw


# ---------- Jori und Mara ----------

## Das bewohnte Haus am Platz: Licht in den Fenstern, Suppe auf dem Feuer, zwei alte Bekannte
## aus der Feldpost.
func _siblings_home() -> void:
	home = _home(HOME, PI / 2, Vector3(7.8, 3.7, 7.4), Color(0.75, 0.24, 0.14), "auge", 1.7)
	siblings["Jori"] = _person("jori", "village/villager_a", home.transform * JORI, home.rotation.y + 0.15)
	siblings["Mara"] = _person("mara", "village/villager_c", home.transform * MARA, home.rotation.y - 0.1)
	for at: Vector3 in [JORI, MARA]:
		_solid_in(home, at + Vector3.UP * 0.9, Vector3(0.55, 1.8, 0.55))
	_furnish(home, "stone_hearth", 0.95, SOUP, PI / 2, Vector3(1.5, 0.8, 1.5))
	_furnish(home, "sleeping_mat", 0.75, Vector3(-2.7, 0, -2.1), PI / 2, Vector3(1.1, 0.7, 2.2))
	_furnish(home, "loom", 2.0, Vector3(2.9, 0, -1.3), -PI / 2, Vector3(1.7, 2.0, 0.6))
	_furnish(home, "wall_shelf", 1.9, Vector3(0.1, 0, -2.95), 0.0, Vector3(1.7, 1.9, 0.6))
	_furnish(home, "clay_pots", 0.9, Vector3(-3.0, 0, 2.6), 0.5, Vector3(0.9, 0.8, 0.9))
	_furnish(home, "clay_pots", 1.1, Vector3(-0.6, 0, 4.4), -0.4, Vector3(1.1, 0.9, 1.0))
	# Tisch aus einer Expeditionskiste, darauf ein Stapel Feldpost
	prop("props/crate_expedition", Vector3(-0.9, 0, 2.3), 0.7, 0.2, home)
	_solid_in(home, Vector3(-0.9, 0.35, 2.3), Vector3(0.9, 0.7, 0.9))
	prop("props/sealed_letter", Vector3(-1.0, 0.71, 2.3), 0.06, 0.7, home)
	var fire := OmniLight3D.new()
	fire.set_script(FlickerLight)
	fire.light_color = Color("ff8a3c")
	fire.omni_range = 4.0
	fire.light_energy = 1.4
	fire.position = SOUP + Vector3(0.2, 0.9, 0)
	home.add_child(fire)
	light(home.transform * Vector3(1.7, 2.3, 4.6), Color("ffc27a"), 5.0, 0.8)


## Punkt in den Koordinaten des Hauses, in der Welt.
func home_point(local: Vector3) -> Vector3:
	return home.global_transform * local


## Wer gerade spricht, redet mit den Händen; die anderen stehen ruhig. "" = alle ruhig.
func sibling_talks(who: String) -> void:
	for title: String in siblings:
		for anim: AnimationPlayer in siblings[title].find_children("*", "AnimationPlayer", true, false):
			anim.process_mode = Node.PROCESS_MODE_ALWAYS   # in Szenen steht das Viertel still
			if anim.has_animation("Talk") and anim.has_animation("Idle"):
				anim.get_animation("Talk").loop_mode = Animation.LOOP_LINEAR
				anim.play("Talk" if title == who else "Idle", 0.35)


## Eine Schale Suppe pro gefundenem Siegel füllt die Leben auf.
func _soup_flag() -> String:
	return "l8_soup_%d" % level.seals_found()


func _eat() -> void:
	if GameState.lives >= GameState.max_lives:
		GameState.flash_event("Satt und gesund. Die Suppe hebst du dir auf.", 2.5)
		return
	GameState.set_flag(_soup_flag())
	GameState.heal(GameState.max_lives)
	sound(home_point(SOUP), SEAL_SOUND, -4.0)
	GameState.flash_event("Joris Suppe. Alle Leben sind wieder voll.", 2.5)


## Festschmuck: Wimpel über dem Markt, Blumenbögen an den Wegen, Brunnen und Krüge.
func _festive() -> void:
	for line: Array in [[Vector3(-23.8, 6.2, -9.0), Vector3(-6.4, 5.4, 3.9)], [Vector3(-23.8, 6.4, -17.0), Vector3(-6.4, 5.2, 3.9)],
			[Vector3(23.8, 6.2, -13.0), Vector3(6.4, 5.4, 3.9)], [Vector3(23.8, 6.4, -21.0), Vector3(6.4, 5.2, 3.9)]]:
		_pennants(line[0], line[1], 0.9)
	for p: Array in [[Vector3(-22.6, 0, -12.5), PI / 2], [Vector3(22.6, 0, -8.5), -PI / 2]]:
		if _city_model("flower_arch", 5.0, p[0], p[1]):
			for side in [-1, 1]:
				_solid(p[0] + Vector3(0, 1.5, side * 1.75), Vector3(0.7, 3.0, 0.7))
	var fountain := Vector3(19.4, 0, -23.4)
	if _city_model("serpent_fountain", 3.4, fountain, -PI / 2):
		_solid(fountain + Vector3.UP * 0.7, Vector3(3.0, 1.4, 3.0))
		_loop_sound(fountain + Vector3.UP, preload("res://assets/music/sounds/water_flow.wav"), -12.0, 14.0)
	for p: Array in [[Vector3(-7.6, 0, 2.6), 0.3], [Vector3(7.8, 0, 2.4), 2.0], [Vector3(-23.0, 0, -8.6), 1.2], [Vector3(23.0, 0, -3.9), -1.4], [Vector3(-23.0, 0, -18.2), 0.9], [Vector3(22.8, 0, -16.0), 2.4], [Vector3(-13.0, 0, -45.0), 0.2], [Vector3(15.0, 0, -45.0), -0.3]]:
		_furnish(self, "clay_pots", 1.2, p[0], p[1], Vector3(1.0, 1.0, 1.0))


# ---------- Pyramidentor ----------

func _gate() -> void:
	gate = _stone_door(Vector3(0, 0, GATE_Z), 5.2, GATE_HIGH, true)
	if _has_model("pyramid_gate"):
		# Meshy-Tor: Rahmen vor der Mauer, das Torblatt versinkt mit `gate`
		var frame := (load(MODELS + "pyramid_gate.glb") as PackedScene).instantiate() as Node3D
		frame.position = Vector3(0, 0, GATE_Z + 1.2)
		frame.scale.x = 1.15
		add_child(frame)
		for old in gate.get_children():
			if old is MeshInstance3D:
				old.hide()
		var leaf := frame.find_child("Tor", true, false) as Node3D
		leaf.get_parent().remove_child(leaf)
		leaf.owner = null
		leaf.position = Vector3(0, 0, 1.2)
		leaf.scale = Vector3(1.15, 0.97, 1.0)
		gate.add_child(leaf)
	else:
		for side in [-1, 1]:
			_fitted(load("res://assets/temple/giant_statue.glb"), AABB(Vector3(-1.2, 0, -1), Vector3(2.4, 7.2, 2)), Vector3(side * 4.6, 0, GATE_Z + 1.6), 0.0, self, 0.0, true)
	for side in [-1, 1]:
		_solid(Vector3(side * 4.2, 2.5, GATE_Z + 1.6), Vector3(3.7, 5.0, 2.1))
	# Frische Kratzspuren von James' Messer auf dem Tor
	var scar := StandardMaterial3D.new()
	scar.albedo_color = Color(0.93, 0.88, 0.76)
	var bar := BoxMesh.new()
	bar.size = Vector3(0.7, 0.025, 0.02)
	for i in 7:
		_mesh_part(gate, bar, Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0.9, 1.7), 0.27), scar, Vector3(0, 0, rng.randf_range(-0.9, 0.9)))
	_feather(Vector3(1.4, 0.06, GATE_Z + 2.3), 0.8)
	_note_area(Vector3(0, 0, GATE_Z + 2.4), "pyramid_gate", Vector3(5, 3, 3))
	for i in PEDESTALS.size():
		var pos: Vector3 = PEDESTALS[i]
		_block(pos + Vector3(-0.6, 0, -0.6), pos + Vector3(0.6, 0.25, 0.6), _wall_mat)
		_block(pos + Vector3(-0.42, 0.25, -0.42), pos + Vector3(0.42, 1.05, 0.42), _wall_mat)
		_symbol(level.SEALS[i].sign, self, pos + Vector3(0, 0.66, 0.44), 0.55, _gold_mat if i > 0 else _jade_mat)
		var disc := _seal_disc(self, pos + Vector3(0, 1.45, 0), 0.8)
		disc.visible = GameState.has_flag(level.SEALS[i].flag + "_set")
		sockets.append(disc)
	if GameState.has_flag("l8_gate_open"):
		_open_door(gate, false)


func _vestibule() -> void:
	_slab(-13, 13, -62, GATE_Z, 0.0, 1.0)
	_rampart(Vector2(-7.6, -62), Vector2(-7.6, GATE_Z), 0, 7)
	_rampart(Vector2(7.6, -62), Vector2(7.6, GATE_Z), 0, 7, [[-59.0, -56.0, 3.4]])
	_rampart(Vector2(12.0, -62), Vector2(12.0, GATE_Z), 0, 5)
	_rampart(Vector2(-7.6, -62), Vector2(12.0, -62), 0, 7)
	_block(Vector3(-8, 7, -62.6), Vector3(12.6, 7.6, GATE_Z), _wall_mat)
	_rampart(Vector2(-7.6, SLAB_Z), Vector2(7.6, SLAB_Z), 0, 7, [[-2.3, 2.3, 4.5]])
	for side in [-1, 1]:
		_pillar(Vector3(side * 5.6, 0, -49.6))
		_brazier(Vector3(side * 5.6, 0, -60.6))
		_lantern(Vector3(side * 6.7, 2.4, -50.8), -side * PI / 2)
	_symbol("auge", self, Vector3(0, 5.7, SLAB_Z + 0.95), 2.0, _gold_mat)
	# Seitengang mit Stacheln im Takt, die andere Lösung neben der Sprengung
	side_door = _stone_door(Vector3(10, 0, GATE_Z), 2.8, 3.4, true)
	for i in 3:
		var trap := Spikes.new()
		trap.size = Vector2(2.6, 1.9)
		trap.beat = 2.6
		trap.offset = i * 0.85
		trap.position = Vector3(9.8, 0.0, -49.6 - i * 2.9)
		add_child(trap)
	light(Vector3(9.8, 2.8, -48.4), GOLD, 6.0, 0.9)
	light(Vector3(9.8, 2.8, -57.5), GOLD, 6.0, 0.9)
	# Kette, die die Platte oben hält, bis James sie durchschießt
	var link := TorusMesh.new()
	link.inner_radius = 0.07
	link.outer_radius = 0.13
	for i in 26:
		_mesh_part(chain, link, Vector3(0, 6.9 - i * 0.18, 0), _iron_mat, Vector3(PI / 2, 0, PI / 2 * (i % 2)))
	chain.position = Vector3(3.1, 0, SLAB_Z + 0.95)
	add_child(chain)
	slab = _rubble_wall(Vector3(0, 0, SLAB_Z), 4.6, 4.5, 0.0, "l8_slab_blasted", true)
	set_slab(GameState.has_flag("l8_slab_down"))
	slab.blasted.connect(func() -> void: GameState.flash_event("Die Platte bricht. Weiter, hinter James her!", 3.0))


## Steinplatte vor der inneren Halle: vor der Falle noch oben im Schacht.
func set_slab(down: bool) -> void:
	if GameState.has_flag("l8_slab_blasted"):
		return
	slab.position.y = 0.0 if down else 4.4
	slab.visible = down
	chain.visible = not down
	(slab.get_node("Form") as CollisionShape3D).disabled = not down
	if down:
		slab.add_to_group("blast_target")
		side_door.position.y = -7.0
	else:
		slab.remove_from_group("blast_target")


## Verschütteter Durchgang oder Platte zum Sprengen (scripts/blast_wall.gd) mit rotem Kreuz.
func _rubble_wall(pos: Vector3, width: float, high: float, yaw: float, flag: String, flat := false) -> StaticBody3D:
	return rubble_wall(self, pos, width, high, yaw, flag, _wall_mat if flat else _rock_mat, flat)


static func rubble_wall(parent: Node3D, pos: Vector3, width: float, high: float, yaw: float, flag: String, mat: Material, flat := false) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Sprengwand_" + flag
	body.set_script(BlastWall)
	body.flag_name = flag
	body.half_depth = 0.7
	var shape := CollisionShape3D.new()
	shape.name = "Form"
	var box := BoxShape3D.new()
	box.size = Vector3(width, high, 1.0)
	shape.shape = box
	shape.position.y = high / 2
	body.add_child(shape)
	var rubble := Node3D.new()
	rubble.name = "Geroell"
	body.add_child(rubble)
	if flat:
		# Eine Platte aus Stücken: beim Sprengen fliegen sie auseinander
		var cube := BoxMesh.new()
		for ix in 3:
			for iy in 3:
				var node := MeshInstance3D.new()
				node.mesh = cube
				node.material_override = mat
				node.scale = Vector3(width / 3, high / 3, 0.7)
				node.position = Vector3((ix - 1) * width / 3, (iy + 0.5) * high / 3, 0)
				rubble.add_child(node)
	else:
		var boulders := preload("res://assets/props/cave_boulders.glb")
		var rows := ceili(high / 0.75)
		for i in rows * 4:
			var stone := boulders.instantiate() as Node3D
			stone.position = Vector3((i % 4 - 1.5) * width / 4 + (0.35 if (i / 4) % 2 else -0.35) * 0.6, (i / 4) * 0.75, ((i * 7) % 3 - 1) * 0.25)
			stone.rotation.y = i * 1.7
			stone.scale = Vector3.ONE * (0.95 + 0.2 * (i % 3))
			rubble.add_child(stone)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.78, 0.08, 0.05)
	paint.emission_enabled = true
	paint.emission = Color(0.55, 0.04, 0.02)
	paint.emission_energy_multiplier = 0.6
	var bar := BoxMesh.new()
	bar.size = Vector3(1.5, 0.16, 0.04)
	for tilt in [0.7, -0.7]:
		var line := MeshInstance3D.new()
		line.mesh = bar
		line.material_override = paint
		line.position = Vector3(0, 1.7, 0.42 if flat else 1.25)
		line.rotation.z = tilt
		rubble.add_child(line)
	body.position = pos
	body.rotation.y = yaw
	parent.add_child(body)
	return body


# ---------- Umgebung ----------

func _pyramid() -> void:
	var model := PYRAMID.instantiate() as Node3D
	model.name = "Pyramide"
	model.scale = Vector3.ONE * 2.2
	model.position = Vector3(0, -1.0, -93.0)
	add_child(model)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 5.0
	cone.height = 7.0
	cone.radial_segments = 4
	cone.rings = 1
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var part := mesh.global_transform * mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	var tip := _mesh_part(self, cone, Vector3(box.get_center().x, box.end.y + 2.4, box.get_center().z), _gold_mat, Vector3(0, PI / 4, 0))
	tip.name = "Goldspitze"
	# Großes Auge auf der Vorderseite, schräg an der Flanke
	_symbol("auge", self, Vector3(0, 27.0, -76.5), 15.0, _gold_mat, Vector3(-0.75, 0, 0))


## Dächer und Bäume hinter den Mauern, nur zum Ansehen.
func _neighbours() -> void:
	_lawn(Rect2(-210, -250, 420, 420), -12.5, [], 14.0)
	# Straßen hinter den Mauern: Erdsockel auf Platzhöhe, darauf Häuser und Bäume
	for area: Rect2 in [Rect2(-59, -41, 34, 20), Rect2(-62, 10.5, 53, 26), Rect2(9, 5.4, 76, 31), Rect2(-60, -82, 52, 35), Rect2(13, -100, 80, 32)]:
		_block(Vector3(area.position.x, -12.6, area.position.y), Vector3(area.end.x, -0.6, area.end.y), _wall_mat, false)
		_lawn(area, -0.55, [], 2.0)
	for p: Array in [[Vector3(-32, -0.6, -27), PI / 2, 11.0, "palace_house"], [Vector3(-39, -0.6, -35.6), 0.0, 8.5, "city_house"], [Vector3(-51, -0.6, -27), 0.0, 9.0, "round_house"], [Vector3(-46, -0.6, -36.8), 0.0, 8.0, "round_house"],
			[Vector3(-30, -0.6, 17), PI, 9.5, "palace_house"], [Vector3(-44, -0.6, 16), PI, 8.0, "round_house"], [Vector3(-18, -0.6, 13), PI, 8.4, "round_house"], [Vector3(18, -0.6, 12), PI, 8.4, "round_house"], [Vector3(31, -0.6, 17), PI, 9.5, "palace_house"],
			[Vector3(-20, -0.6, -56), 0.0, 11.0, "palace_house"], [Vector3(-33, -0.6, -60), 0.0, 9.0, "round_house"], [Vector3(20, -0.6, -74), 0.0, 9.0, "city_house"], [Vector3(34, -0.6, -76), 0.0, 11.0, "palace_house"]]:
		_house(p[0], p[1], p[2], false, p[3])
	_overgrow(Vector3(-24.6, WALL_TOP, -40), Vector3(-24.6, WALL_TOP, 3), Vector3.RIGHT, 7)
	_overgrow(Vector3(24.6, WALL_TOP, -44), Vector3(24.6, WALL_TOP, 3), Vector3.LEFT, 7)
	_overgrow(Vector3(-23, WALL_TOP + 1.5, GATE_Z), Vector3(-8, WALL_TOP + 1.5, GATE_Z), Vector3.BACK, 3)
	_overgrow(Vector3(13, WALL_TOP + 1.5, GATE_Z), Vector3(23, WALL_TOP + 1.5, GATE_Z), Vector3.BACK, 2)
	var trees: Array[Transform3D] = []
	for i in 150:
		var a := rng.randf() * TAU
		var r := rng.randf_range(105.0, 170.0)
		trees.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.3, 2.4)), Vector3(cos(a) * r, -12.5, -40 + sin(a) * r)))
	for i in 24:
		var side := -1 if i % 2 else 1
		trees.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.3)), Vector3(side * rng.randf_range(16, 40), -0.5, rng.randf_range(20, 48))))
	CityModel.crowd(self, preload("res://assets/nature/tree_large.glb"), trees)
	# Falter über den Beeten
	for p: Vector3 in [Vector3(-12, 1.6, -27), Vector3(11, 1.5, -27), Vector3(-20, 1.4, -21)]:
		_flutter(p)


## Blaue Falter kreisen über einer Stelle.
func _flutter(pos: Vector3) -> void:
	var bugs := CPUParticles3D.new()
	var wing := PrismMesh.new()
	wing.size = Vector3(0.16, 0.12, 0.01)
	var blue := StandardMaterial3D.new()
	blue.albedo_color = Color(0.2, 0.5, 1.0)
	blue.emission_enabled = true
	blue.emission = Color(0.05, 0.15, 0.5)
	blue.cull_mode = BaseMaterial3D.CULL_DISABLED
	wing.material = blue
	bugs.mesh = wing
	bugs.amount = 5
	bugs.lifetime = 7.0
	bugs.preprocess = 7.0
	bugs.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	bugs.emission_sphere_radius = 1.6
	bugs.gravity = Vector3.ZERO
	bugs.initial_velocity_max = 0.5
	bugs.spread = 180.0
	bugs.orbit_velocity_max = 0.0
	bugs.angular_velocity_min = -220.0
	bugs.angular_velocity_max = 220.0
	bugs.position = pos
	bugs.visibility_aabb = AABB(Vector3(-5, -4, -5), Vector3(10, 8, 10))
	add_child(bugs)


# ---------- Ablauf ----------

func _spots() -> Array[Spot]:
	var list: Array[Spot] = []
	list.append(_spot(home_point(Vector3(0.3, 0, -0.9)), 1.7, "Mit Jori und Mara reden", level.visit_siblings))
	if not GameState.has_flag(_soup_flag()):
		list.append(_spot(home_point(SOUP + Vector3(0.9, 0, 0)), 1.3, "Suppe essen", _eat))
	for i in PEDESTALS.size():
		var seal: Dictionary = level.SEALS[i]
		if GameState.has_flag(seal.flag) and not GameState.has_flag(seal.flag + "_set"):
			list.append(_spot(PEDESTALS[i], 1.8, "Siegel einsetzen", level.place_seal.bind(i)))
	return list


func open_gate() -> void:
	_open_door(gate)
