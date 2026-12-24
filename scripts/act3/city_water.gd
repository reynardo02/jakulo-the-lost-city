extends "res://scripts/act3/city_part.gd"
## Wasserviertel von Jakulo (Level 8), im Westen und unten. Leo springt über Seerosen und
## Krokodile, öffnet mit der Schlinge zwei Schleusen (der Wasserstand sinkt und gibt den Weg
## frei), geht hinter dem Schild an zwei Bogenschützen vorbei und holt das Siegel von der Insel
## unter dem Wasserfall. Den See überquert er auf Steinen, die auf Fontänen tanzen. Zurück führt eine Treppe, deren Tor sich nur von innen öffnet.

const DartTrap := preload("res://scripts/dart_trap.gd")
const DriftingLog := preload("res://scripts/drifting_log.gd")
const LILY := preload("res://scenes/lily_pad.tscn")
const CROC := preload("res://scenes/animals/crocodile_stepping_stone.tscn")
const LOG := preload("res://assets/deco/swamp_log.glb")
const DancingStone := preload("res://scripts/act3/dancing_stone.gd")
const LAP := preload("res://assets/music/sounds/water_flow.wav")

const Y := -5.0                 ## Höhe der Ufer
const LEVEL := -5.8             ## Wasserspiegel
const DROP := 1.5               ## so weit sinkt er
const SEAL := Vector3(-82, -5.0, -45)
const DOOR := Vector3(-24.6, 0, -44)
const HOME := Vector3(-37.6, Y, 5.0)          ## Haus des Fischers am ersten Ufer
const CHEST := Vector3(-39.6, Y, 7.4)
const NICHE := Rect2(-69.4, -18.8, 3.4, 5.6)  ## Nische mit dem Juwel, nie unter dem See

var sluices: Array[Node3D] = []
var archers: Array[Node3D] = []
var door: AnimatableBody3D
var seal: Node3D
var ditch: MeshInstance3D
var lake: Node3D
var niche_water: MeshInstance3D
var stones: Array[Node3D] = []
var ditch_low := 0.0            ## 0 = voll, 1 = abgelassen
var lake_low := 0.0


## Riegel über einer Schleuse: Ziel für die Schlinge.
class SluiceLatch extends Node3D:
	signal shot
	var flag := ""

	func _ready() -> void:
		add_to_group("sling_target")

	func can_be_hit() -> bool:
		return not GameState.has_flag(flag)

	func get_sling_radius() -> float:
		return 1.1

	func sling_hit() -> void:
		shot.emit()


func build() -> void:
	_banks()
	_walls()
	_first_canal()
	_ditch()
	_gallery()
	_lake()
	_way_back()
	_green()
	_home_by_the_water()
	if GameState.has_flag("l8_sluice_1"):
		ditch_low = 1.0
	if GameState.has_flag("l8_sluice_2"):
		lake_low = 1.0
	_set_levels()


func _banks() -> void:
	_steps(Vector3(-24, 0, -12.5), Vector3(-34, Y, -12.5), 5.0, 6.0)
	_block(Vector3(-34, Y - 4, -15.8), Vector3(-24, 0.0, -15.0), _wall_mat)
	_block(Vector3(-34, Y - 4, -10.0), Vector3(-24, 0.0, -9.2), _wall_mat)
	# Ankunft, Westufer (vor und hinter dem Graben), Insel
	_bank(Vector3(-44, Y, -20), Vector3(-34, Y, 9))
	_bank(Vector3(-66, Y, -12), Vector3(-60, Y, 9))
	_bank(Vector3(-66, Y, -46), Vector3(-60, Y, -20))
	# Seebett und Kanalbett
	_block(Vector3(-93, -12, -57), Vector3(-34, -10, 10), _rock_mat)


func _bank(a: Vector3, b: Vector3) -> void:
	_block(Vector3(a.x, -11, a.z), b, _floor_mat)
	_block(Vector3(a.x - 0.12, Y - 0.35, a.z - 0.12), Vector3(b.x + 0.12, Y - 0.05, b.z + 0.12), _wall_mat, false)


func _walls() -> void:
	var top := 2.2
	_rampart(Vector2(-34, 9.6), Vector2(-93, 9.6), -11, top)
	_rampart(Vector2(-92.6, 9.6), Vector2(-92.6, -56.6), -11, top)
	_rampart(Vector2(-93, -56.6), Vector2(-59.4, -56.6), -11, top + 7.0)
	_rampart(Vector2(-33.6, 9.6), Vector2(-33.6, -20), -11, top, [[-15.0, -10.0, top]])
	_rampart(Vector2(-34, -20.6), Vector2(-60, -20.6), -11, top)
	_rampart(Vector2(-59.4, -20), Vector2(-59.4, -56.6), -11, top, [[-45.6, -42.4, -1.2]])


# ---------- Kanal mit Krokodilen ----------

func _first_canal() -> void:
	_water(Rect2(-60, -9, 16, 18), LEVEL, Vector2(0, 0.7))
	_block(Vector3(-60, -11, -20), Vector3(-44, Y, -9), _floor_mat)
	# Die Terrasse zwischen Kanal und Mauer ist Ufer, der Durchgang nach Westen aber zugemauert
	_rampart(Vector2(-52, -20), Vector2(-52, -6.6), Y - 3, Y + 4.2)
	_solid(Vector3(-52, 2.5, -13.3), Vector3(1.2, 9, 13.4))
	for x in [-46.4, -53.0]:
		var pad := LILY.instantiate() as Node3D
		pad.position = Vector3(x, LEVEL, -4.0)
		add_child(pad)
	for i in 2:
		var croc := CROC.instantiate() as Node3D
		croc.name = "Krokodil%d" % (i + 1)
		croc.position = Vector3([-49.7, -56.4][i], LEVEL - 0.95, -5.0)
		croc.scale = Vector3.ONE * 1.25
		croc.set("warning_time", 1.0 - i * 0.15)
		add_child(croc)
	# Zweiter Weg: Treibholz, dort liegt eine Münze
	_driftwood(Vector3(-46.6, LEVEL + 0.05, 5.0), Vector3(-10.6, 0, 0), 1.7)
	_coin(Vector3(-42.6, Y, 7.0))
	for x: float in [-45.2, -48.5, -58.8, -54.6]:
		_reeds(Vector3(x, LEVEL - 0.3, 8.2))
	_loop_sound(Vector3(-52, Y, 0), LAP, -14.0, 24.0)


func _driftwood(from: Vector3, travel: Vector3, speed: float) -> Node3D:
	var wood := AnimatableBody3D.new()
	wood.set_script(DriftingLog)
	wood.travel = travel
	wood.speed = speed
	wood.position = from
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.7, 0.5, 3.4)
	shape.shape = box
	wood.add_child(shape)
	add_child(wood)
	_fitted(LOG, AABB(Vector3(-0.85, -0.45, -1.7), Vector3(1.7, 0.75, 3.4)), Vector3.ZERO, 0.0, wood)
	return wood


func _reeds(pos: Vector3) -> void:
	prop("level3/reeds", pos, rng.randf_range(1.5, 2.1), rng.randf() * TAU)


# ---------- Schleuse 1: der Graben quer über den Weg ----------

func _ditch() -> void:
	# Bett mit Stufen hinunter und hinauf, daneben die Nische mit dem Juwel
	_block(Vector3(-66, -11, -20), Vector3(-60, Y - 1.5, -12), _floor_mat)
	_steps(Vector3(-63, Y, -12), Vector3(-63, Y - 1.5, -14), 6.0, 1.0)
	_steps(Vector3(-63, Y - 1.5, -18), Vector3(-63, Y, -20), 6.0, 1.0)
	ditch = _water(Rect2(-66, -20, 6, 8), Y - 0.25, Vector2(-1.4, 0), 0.8)
	niche_water = _water(NICHE.grow_side(SIDE_LEFT, -0.4), Y - 0.25, Vector2(-0.4, 0), 0.3)
	_latch(Vector3(-64.6, -1.6, -20.4), "l8_sluice_1", _open_first, Vector3(-59.4, 2.6, -20.4))
	_gate_wheel(Vector3(-60.15, Y - 1.0, -16), PI / 2)


## Sichtbarer Riegel mit Zielscheibe.
func _latch(pos: Vector3, flag: String, action: Callable, wall: Vector3) -> void:
	var latch := SluiceLatch.new()
	latch.name = "Riegel_" + flag
	latch.flag = flag
	latch.position = pos
	add_child(latch)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.42
	disc.bottom_radius = 0.42
	disc.height = 0.12
	_mesh_part(latch, disc, Vector3.ZERO, _iron_mat, Vector3(PI / 2, 0, 0))
	var heart := SphereMesh.new()
	heart.radius = 0.2
	heart.height = 0.4
	_mesh_part(latch, heart, Vector3(0, 0, 0.05), _jade_mat)
	_mesh_part(latch, heart, Vector3(0, 0, -0.05), _jade_mat)
	var glow := OmniLight3D.new()
	glow.light_color = JADE
	glow.omni_range = 4.0
	glow.light_energy = 0.9
	latch.add_child(glow)
	# Kette an einem Kragbalken, der aus der Mauer ragt
	_rope(pos + Vector3.UP * 0.4, Vector3(pos.x, wall.y, pos.z), _iron_mat)
	_block(Vector3(pos.x, wall.y, pos.z) - Vector3.ONE * 0.12, wall + Vector3.ONE * 0.12, _iron_mat, false)
	latch.visible = not GameState.has_flag(flag)
	latch.shot.connect(func() -> void:
		GameState.set_flag(flag)
		sound(pos, STONE, 2.0)
		var fall := create_tween().set_parallel()
		fall.tween_property(latch, "position:y", pos.y - 5.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fall.tween_property(latch, "rotation:z", 5.0, 0.7)
		fall.chain().tween_callback(latch.hide)
		action.call())
	sluices.append(latch)


func _gate_wheel(pos: Vector3, yaw: float) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = yaw
	add_child(holder)
	for i in 7:
		_block(Vector3(-2.1 + i * 0.7, -1.5, -0.12), Vector3(-1.95 + i * 0.7, 2.2, 0.03), _iron_mat, false, holder)
	_block(Vector3(-2.4, 2.1, -0.2), Vector3(2.5, 2.4, 0.12), _iron_mat, false, holder)


func _open_first() -> void:
	sound(Vector3(-63, Y, -16), RUMBLE, 2.0)
	create_tween().tween_property(self, "ditch_low", 1.0, 3.5).set_trans(Tween.TRANS_SINE)
	GameState.flash_event("Die Schleuse geht auf. Das Wasser im Graben sinkt.", 3.0)


func _open_second() -> void:
	sound(Vector3(-72, Y, -46), RUMBLE, 2.0)
	create_tween().tween_property(self, "lake_low", 1.0, 4.0).set_trans(Tween.TRANS_SINE)
	GameState.flash_event("Der See fällt. Fontänen heben Steine aus dem Grund, bis hinüber zur Insel.", 3.5)


func _set_levels() -> void:
	ditch.position.y = Y - 0.25 - DROP * ditch_low
	niche_water.position.y = ditch.position.y
	lake.position.y = lake_level()
	for stone in stones:
		stone.active = lake_low > 0.95


func lake_level() -> float:
	return LEVEL - DROP * lake_low


# ---------- Galerie der Bogenschützen ----------

func _gallery() -> void:
	# Lücke in der Brüstung: Hier beginnt der Steg zur Insel
	_parapet(Vector2(-65.7, -45.6), Vector2(-65.7, -43.0), Y, 1.6)
	_parapet(Vector2(-65.7, -39.2), Vector2(-65.7, -20.6), Y, 1.6)
	for i in 2:
		var x: float = [-64.3, -61.6][i]
		var trap := DartTrap.new()
		trap.name = "Bogenschuetze%d" % (i + 1)
		trap.interval = 1.7
		trap.start_delay = i * 0.85
		trap.range = 24.0
		trap.speed = 12.0
		trap.position = Vector3(x, Y, -45.6)
		trap.rotation.y = PI      # schießt nach Süden, den Weg entlang
		add_child(trap)
		archers.append(trap)
		if _city_model("archer_statue", 2.6, Vector3(x, Y, -45.9)) == null:
			prop("temple/giant_statue", Vector3(x, Y, -46.0), 2.7, 0.0)
		_solid(Vector3(x, Y + 1.3, -46.1), Vector3(1.0, 2.6, 1.2))
	# Zwei Steinblöcke zum Durchatmen
	for p: Vector3 in [Vector3(-64.5, Y, -27.0), Vector3(-61.4, Y, -35.0)]:
		_block(p + Vector3(-0.9, 0, -0.5), p + Vector3(0.9, 1.9, 0.5), _wall_mat)
	_note_area(Vector3(-63, Y, -22), "stone_archers", Vector3(5, 3, 2))
	_coin(Vector3(-61.0, Y, -32.5))


# ---------- See, Insel, Wasserfall ----------

func _lake() -> void:
	# Der See spart die Nische am Graben aus, sonst stünde sie unter Wasser
	lake = Node3D.new()
	lake.name = "See"
	add_child(lake)
	for area: Rect2 in [Rect2(-92.6, -56.6, 23.2, 66.6), Rect2(-69.4, -56.6, 3.4, 37.8), Rect2(-69.4, -13.2, 3.4, 23.2)]:
		_water(area, 0.0, Vector2(0.25, 0.5)).reparent(lake, false)
	# Steg: liegt unter Wasser, bis die zweite Schleuse offen ist. Dahinter tanzen die Steine.
	_block(Vector3(-70.5, -11, -42.6), Vector3(-66, LEVEL - 1.0, -39.6), _floor_mat)
	_steps(Vector3(-66, Y, -41.1), Vector3(-68.2, LEVEL - 1.0, -41.1), 3.0, 1.0)
	for i in 3:
		var stone := DancingStone.new()
		stone.name = "TanzenderStein%d" % (i + 1)
		stone.low = LEVEL - 1.2
		stone.high = Y + 0.1
		stone.phase = i * 0.36
		stone.water = LEVEL - DROP
		add_child(stone)
		stone.setup([Vector3(-72.2, 0, -41.4), Vector3(-74.6, 0, -42.0), Vector3(-76.9, 0, -42.8)][i], 0.95, _floor_mat, _gold_mat)
		stones.append(stone)
	_note_area(Vector3(-67.5, Y - 1.5, -41.1), "dancing_stones", Vector3(3, 3, 3))
	_block(Vector3(-67.2, Y, -43.0), Vector3(-66.0, Y + 1.0, -42.6), _wall_mat)
	var island := CylinderMesh.new()
	island.top_radius = 5.2
	island.bottom_radius = 6.4
	island.height = 6.0
	island.radial_segments = 10
	_mesh_part(self, island, Vector3(SEAL.x - 1.0, Y - 3.0, SEAL.z), _rock_mat)
	var body := StaticBody3D.new()
	body.position = Vector3(SEAL.x - 1.0, Y - 3.0, SEAL.z)
	var shape := CollisionShape3D.new()
	var disc := CylinderShape3D.new()
	disc.radius = 5.2
	disc.height = 6.0
	shape.shape = disc
	body.add_child(shape)
	add_child(body)
	_latch(Vector3(-72.0, -1.2, -55.4), "l8_sluice_2", _open_second, Vector3(-72.0, 3.0, -56.2))
	_gate_wheel(Vector3(-72.0, Y - 1.0, -55.9), 0.0)
	# Wasserfall hinter der Insel
	for x in [-86.4, -84.0, -81.6]:
		cascade(Vector3(x, LEVEL - DROP, -54.9), 12.4, 2.4, 0.3)
	_block(Vector3(-88.4, 4.7, -56.4), Vector3(-79.6, 5.4, -54.6), _rock_mat, false)
	for side in [-1, 1]:
		for i in 13:
			var y := -9.5 + i * 1.15
			var out := rng.randf_range(4.4, 7.4 - i * 0.2)
			prop("nature/jungle_boulder", Vector3(-84.0 + side * out, y, -55.8 + rng.randf_range(-0.3, 0.9)), rng.randf_range(2.0, 3.9), rng.randf() * TAU)
		tuft(Vector3(-84 + side * 4.6, 5.0, -55.2), 1.6)
	_loop_sound(Vector3(-84, Y, -52), LAP, 0.0, 45.0)
	# Siegel auf dem Altar der Insel
	_block(SEAL + Vector3(-1.1, 0, -0.9), SEAL + Vector3(1.1, 0.35, 0.9), _wall_mat)
	_block(SEAL + Vector3(-0.6, 0.35, -0.5), SEAL + Vector3(0.6, 1.0, 0.5), _wall_mat)
	seal = _seal_disc(self, SEAL + Vector3(0, 1.55, 0), 1.0)
	seal.rotation.y = PI / 2
	seal.visible = not GameState.has_flag("l8_seal_water")
	light(SEAL + Vector3(0, 2.4, 0), GOLD, 7.0, 1.2)
	for p: Vector3 in [Vector3(-86, Y, -42.5), Vector3(-85.6, Y, -47.6), Vector3(-80.4, Y, -48.8)]:
		_tree("nature/palm", p, rng.randf_range(5.0, 6.5), 0.3)
	_feather(Vector3(-79.6, Y + 0.06, -42.6), 2.0)
	# Juwel in der Nische des Grabens: Es liegt über dem Wasser auf einem Absatz mit Stufen.
	# Hinüber kommt Leo erst, wenn die erste Schleuse offen ist.
	_block(Vector3(-69.4, -11, -18.6), Vector3(-66, Y - 1.5, -13.4), _floor_mat)
	_block(Vector3(-69.4, -11, -18.6), Vector3(-69.0, Y + 2.7, -13.4), _wall_mat)
	for z in [-18.8, -13.6]:
		_block(Vector3(-69.4, -11, z), Vector3(-65.9, Y + 2.7, z + 0.4), _wall_mat)
	_block(Vector3(-69.4, Y + 2.3, -18.8), Vector3(-66, Y + 2.7, -13.2), _wall_mat)
	_block(Vector3(-69.1, Y - 1.6, -18.5), Vector3(-67.7, Y + 0.1, -13.5), _floor_mat)
	_steps(Vector3(-65.9, Y - 1.5, -16.0), Vector3(-67.7, Y + 0.1, -16.0), 4.9, 0.9)
	_jewel(Vector3(-68.3, Y + 0.1, -16.0), "jewel_l8_1")
	light(Vector3(-67.6, Y + 1.6, -16.0), JADE, 4.0, 0.8)


# ---------- Rückweg ----------

func _way_back() -> void:
	_block(Vector3(-59.4, -11, -46), Vector3(-34, Y, -42), _floor_mat)
	_rampart(Vector2(-59.4, -46.6), Vector2(-24.6, -46.6), Y - 1, 3.8)
	_rampart(Vector2(-59.4, -41.4), Vector2(-24.6, -41.4), Y - 1, 3.8)
	_steps(Vector3(-34, Y, -44), Vector3(-25.2, 0, -44), 4.0, 5.4)
	_block(Vector3(-58.6, -1.2, -46), Vector3(-34, -0.7, -42), _wall_mat)
	for x in [-55.0, -45.0, -36.0]:
		_lantern(Vector3(x, Y + 2.4, -41.98), PI)
	door = _stone_door(DOOR, 3.0, 3.6, false)
	if GameState.has_flag("l8_door_water"):
		_open_door(door, false)
	_paper(Vector3(-50, Y + 0.05, -43.4), 0.6)
	_note_area(Vector3(-50, Y, -44), "jakulo_water")


func _green() -> void:
	for p: Array in [[Rect2(-38, -19.6, 3.6, 2.6), 4], [Rect2(-59.4, -19.4, 6.6, 3.0), 5], [Rect2(-51.0, -19.4, 6.6, 3.4), 6]]:
		_planter(p[0], Y, p[1], 1.6)
	_tree("nature/palm", Vector3(-36.2, Y + 0.4, -18.3), 7.5, 0.35)
	_tree("nature/tree_medium", Vector3(-56.5, Y + 0.4, -17.8), 8.0)
	_tree("nature/palm", Vector3(-62.4, Y, 7.6), 7.0, 0.35)
	for i in 9:
		_reeds(Vector3(rng.randf_range(-91, -70), LEVEL - 1.9, rng.randf_range(-24, 8)))
	for i in 7:
		prop("deco/lily_pad_realistic", Vector3(rng.randf_range(-90, -69), LEVEL + 0.03, rng.randf_range(-30, 6)), 0.12, rng.randf() * TAU)
	for p: Array in [[Vector3(-76, -7.7, 2), 8.0, "round_house"], [Vector3(-86, -7.9, -14), 10.0, "palace_house"], [Vector3(-79, -9, -22), 7.0, "city_house"], [Vector3(-88, -7.7, 3), 7.5, "round_house"], [Vector3(-88.5, -7.7, -28), 7.0, "round_house"]]:
		_house(p[0], rng.randf_range(0.9, 1.6), p[1], true, p[2])
	for p: Array in [[Vector3(-57.6, LEVEL, 6.6), 0.4], [Vector3(-45.2, LEVEL, -6.8), 1.4], [Vector3(-71.6, LEVEL - 0.05, -8.0), 1.9], [Vector3(-74.0, LEVEL - 0.05, -31.0), 2.4]]:
		_boat(p[0], p[1])


## Vertäutes Boot. Ohne Modell liegt dort ein Baumstamm.
func _boat(pos: Vector3, yaw: float) -> void:
	if _city_model("reed_boat", 1.5, pos + Vector3.DOWN * 0.2, yaw) == null:
		_fitted(LOG, AABB(Vector3(-1.7, -0.45, -0.6), Vector3(3.4, 0.8, 1.2)), pos, yaw)


## Haus des Fischers: offen, mit Bett, Kochstelle und Truhe.
func _home_by_the_water() -> void:
	var home := _home(HOME, PI, Vector3(6.2, 3.5, 6.4), Color(0.16, 0.5, 0.47), "wasser")
	_furnish(home, "sleeping_mat", 0.75, Vector3(-2.0, 0, -1.2), PI / 2, Vector3(1.1, 0.7, 2.3))
	_furnish(home, "stone_hearth", 0.9, Vector3(1.7, 0, 0.6), -PI / 2, Vector3(1.4, 0.8, 1.4))
	_furnish(home, "wall_shelf", 1.9, Vector3(0.2, 0, -2.45), 0.0, Vector3(1.7, 1.9, 0.6))
	_furnish(home, "clay_pots", 0.9, Vector3(-2.1, 0, 1.9), 0.4, Vector3(1.0, 0.8, 1.0))
	_furnish(home, "clay_pots", 1.0, Vector3(2.3, 0, 3.9), -0.5, Vector3(1.0, 0.8, 1.0))
	_chest(CHEST, PI)
	_paper(HOME + Vector3(0.4, 0.05, -0.4), 0.7)
	_note_area(HOME, "jakulo_fisher", Vector3(5, 3, 5))


# ---------- Ablauf ----------

func tick(_delta: float) -> void:
	_set_levels()
	for archer in archers:
		archer.active = not GameState.has_flag("l8_seal_water") and player.global_position.z < -19.5 and player.global_position.x < -59.0
	if not level.scene_free():
		return
	var p := player.global_position
	if not GameState.has_flag("l8_james_water") and p.x < -60.0 and p.z < -20.5:
		level.james_far("l8_james_water", Vector3(-88, 9.75, -56.6), Vector3(-76, 9.75, -56.6), Vector3(-66.5, -1.0, -36), "water")


func fallen(p: Vector3) -> String:
	if p.x > -44.0 or p.y > Y - 0.5:
		return ""
	if p.x > -66.0 and p.x < -60.0 and p.z > -20.5 and p.z < -11.5:
		return "Die Strömung im Graben reißt dich mit!" if ditch_low < 0.95 and p.y < ditch.position.y - 0.55 else ""
	if p.x < -66.0 and p.x > -69.4 and p.z > -19.0 and p.z < -13.0:
		return ""
	var surface := LEVEL if p.x > -60.0 else lake_level()
	return "Platsch! Das Wasser zieht dich unter." if p.y < surface - 0.55 else ""


func safe_points() -> Array[Vector3]:
	return [Vector3(-39, Y + 0.1, -5), Vector3(-63, Y + 0.1, -4), Vector3(-63, Y + 0.1, -22), Vector3(-63, Y + 0.1, -40.5), Vector3(-81, Y + 0.1, -42.5)]


func checkpoints() -> Array:
	return [["l8_wasser", Vector3(-39, Y, -12), 6.0, Vector3(-38, Y + 0.15, -10)],
		["l8_wasser2", Vector3(-63, Y, -6), 4.6, Vector3(-63, Y + 0.15, -7)],
		["l8_wasser3", Vector3(-63, Y, -42), 3.2, Vector3(-62, Y + 0.15, -41)]]


func _spots() -> Array[Spot]:
	var list: Array[Spot] = []
	if not GameState.has_flag("l8_seal_water"):
		list.append(_spot(SEAL, 2.7, "Sonnensiegel nehmen", func() -> void: level.take_seal(0, seal, Vector3(-80.2, Y + 0.15, -43.4))))
	if not GameState.has_flag("l8_chest_water"):
		list.append(_spot(CHEST, 2.1, "Truhe öffnen", _open_chest.bind("l8_chest_water", CHEST)))
	if not GameState.has_flag("l8_door_water"):
		list.append(_spot(DOOR + Vector3(-1.0, 0, 0), 2.2, "Tor entriegeln", _unlock))
	return list


func _unlock() -> void:
	GameState.set_flag("l8_door_water")
	_open_door(door)
	GameState.flash_event("Die Abkürzung zum Platz ist offen.", 2.5)
