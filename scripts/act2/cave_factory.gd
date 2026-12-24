extends "res://scripts/act1/temple_kit.gd"
## Level „Die Höhlenfabrik“ (Akt 2, nach der Schaltkammer, vor Level 6). Pauls Wünsche vom 23.12.:
## das bisher größte Level, Fabrikgegenstände und Maschinen aus einem Meshy-Set, Plattformen zum
## Klettern, ein Förderband, Treibsand, Ketten zum Schwingen, Gänge mit Maschinen, die James
## sabotiert hat. Wer die Aufgaben löst und den richtigen Weg findet, kommt zu Level 6.
##
## Ablauf (Spielrichtung -z), Umbau nach Pauls Wunsch: alle Maschinen stehen in EINER großen Halle
## (gut 100 × 180 m, unförmig, Gewölbe bis etwa 50 m hoch), der Brunnenraum liegt eine Etage tiefer:
## 1. Stollen und Eingangshalle (Boden y 0). James steht kurz oben auf der Galerie und geht.
##    Bodenloch, Leiter hinab zum Zwischenboden (y -7), zweite Leiter hinab in den Brunnenraum
##    (y -17): Trinkbrunnen, Smaragd, Notiz. Danach wieder hinauf, über Stahlgerüste zur Galerie (y 6).
## 2. Große Halle, vorderer Teil: zwei Förderbänder laufen dem Spieler entgegen, darüber Stampfer.
##    Darunter Treibsand über die ganze Hallenbreite, Steine führen zurück zur Leiter.
## 3. Glutgrube quer durch die Halle: drei Kranketten zum Schwingen, danach ein schmaler Steg mit
##    zwei schwingenden Kranlasten.
## 4. Maschinenboden: drei von James sabotierte Werke halten das Haupttor des Aufzugsturms:
##    Zahnradwerk (links, Zahnrad liegt oben, Klettern), Kesselhaus (rechts, Ventile, Dampfstöße),
##    Sandschleuse (hinten rechts, Treibsand mit Trittkisten, Kurbel blockiert). Der Gang „Lager“
##    durch die linke Wand ist eine Sackgasse.
## 5. Aufzugsturm hinter dem Haupttor fährt 12 m hinauf, oben ein Gang durch die Hallenwand zum
##    Portal nach Level 6.
##
## James läuft voraus und sabotiert vor den Augen des Spielers (Flags cf_james_*, je einmal):
## Hebel am Rastpodest (Band kehrt um), Hebel hinter dem Steg (Kranlasten schwingen), Pult im
## Aufzug (Tor fällt, Werke stehen, er fährt hinauf). Seine Zurufe ersetzen Tafeln und Kreide.
## Geheimgang in der rechten Wand der Eingangshalle unter dem Zahnrad, Hinweis nur auf der Grubenkarte (Level 5).
##
## Mauern, Gewölbe, Bögen und Geröll kommen aus Blender (tools/blender/cave_factory_shells.py),
## die Deko aus cave_factory_dressing.gd. Alles andere wird im Code gebaut (wie die Schaltkammer). Die Szene enthält nur Spieler, Umgebung und
## Portal. Maschinen sind Meshy-Modelle aus assets/props/factory/ (fehlt eins, steht ein Kasten).
## Test: tools/test_cave_factory.gd, Bilder: tools/preview_cave_factory.gd.

const JamesNpc := preload("res://scripts/act2/james_npc.gd")
const Ladder := preload("res://scripts/ladder.gd")
const Vine := preload("res://scripts/vine.gd")
const Quicksand := preload("res://scripts/quicksand.gd")
const SteamVent := preload("res://scripts/steam_vent.gd")
const FloatingPlatform := preload("res://scripts/floating_platform.gd")
const NoteTrigger := preload("res://scripts/note_trigger.gd")
const BRUNNEN := preload("res://scenes/brunnen.tscn")
const JEWEL := preload("res://scenes/pickups/jewel.tscn")
const COIN := preload("res://scenes/coin.tscn")
## So viel liegt noch in James' Beutel. Fest, damit die Preise des Schamanen am Pass aufgehen
## (tools/test_shaman_shop.gd); den Rest der gestohlenen Münzen trägt James bis Level 9.
const BAG_COINS := 5
const LANTERN := preload("res://scenes/props/wall_lantern.tscn")
const SAND_SHADER := preload("res://assets/cave/quicksand.gdshader")
const STONE := preload("res://assets/music/sounds/stone_hit.wav")
const CHIME := preload("res://assets/music/sounds/coin.wav")
const CRY := preload("res://assets/music/sounds/hurt.wav")
const JAMES_SPEED := 6.0
const JAMES_WAIT := Vector3(0, UP, -212.5)      # hier wartet er vor dem Haupttor
const FACTORY := "res://assets/props/factory/%s.glb"

# ---------- Maße ----------
const UP := 6.0                 # Höhe von Förderband, Grube und Maschinenboden
const HALL_Z := Vector2(-12, -52)
const HALL_X := 18.0
const HALL_TOP := 20.0
const MID_ROOM := AABB(Vector3(-16, -7, -32), Vector3(8, 6, 12))      # Zwischenboden
const HOLE_2 := Rect2(-14, -30, 3, 3)                                  # x, z, Breite, Tiefe
const WELL_ROOM := AABB(Vector3(-21, -17, -35), Vector3(16, 9, 16))   # Brunnenraum, eine Etage tiefer
const CLIMB := [Vector3(9, 1, -30), Vector3(9, 2, -33.3), Vector3(8.5, 3, -36.6), Vector3(7, 4, -39.9), Vector3(4.8, 5, -43.0)]
# Die große Maschinenhalle: alles Weitere liegt darin.
const BIG_X := 48.0
const BIG_Z := Vector2(-52, -232)
const BIG_TOP := 52.0           # Deckel über dem Felsgewölbe (Scheitel etwa 41 bis 51 m)
const SPRING := 18.0            # bis hier Mauerwerk, darüber Fels
const CRANE_Y := 29.0           # Laufkräne
const OUT_X := 58.0             # so weit reichen die Böden unter die Nischen
## Die Halle ist unförmig: Nischen in den Seitenwänden (z-Mitte, Breite, Tiefe).
## Gleiche Tabelle wie in tools/blender/cave_factory_shells.py.
const BAYS := {
	-1: [[-67.5, 24.0, 7.5], [-93.5, 21.0, 4.0], [-120.0, 25.0, 8.5], [-148.0, 24.0, 5.0], [-205.0, 8.0, 2.5], [-223.0, 17.0, 6.5]],
	1: [[-67.5, 24.0, 4.5], [-93.5, 22.0, 8.5], [-120.0, 25.0, 5.0], [-148.0, 24.0, 9.0]],
}
const ARCHES := [[-54.0, 0.0], [-81.0, 0.0], [-105.5, 6.0], [-134.0, -13.0], [-162.0, 6.0], [-199.0, 6.0]]   # z, Fuß
const SAND_Z := Vector2(-59, -102)
const BELTS := [[-56.0, -76.0, 2.8], [-80.0, -102.0, 3.3]]   # z0, z1, Tempo (m/s, Richtung +z)
const STAMPS := [[-64.0, 0.0], [-71.0, 1.5], [-87.0, 0.6], [-95.0, 2.1]]   # z, Phase (s)
const STAMP_PERIOD := 3.0
const STEPPING := [-61.0, -64.5, -68.0, -71.5, -75.0, -78.5, -82.0, -85.5, -89.0, -92.5, -96.0, -99.5]
const CHASM_Z := Vector2(-108, -160)
const CHAINS := [-112.0, -124.5, -136.5]
const ISLANDS := [Vector2(-116.5, -120.5), Vector2(-128.5, -132.5)]
const LANDING_Z := Vector2(-140.5, -145)
const CATWALK_HALF := 1.2
const CHAIN_TOP := 11.6          # Kranbahn; die Ketten hängen bis UP + 0,9 (4,7 m lang)
const CHAIN_SWING := 3.8         # Schwung beim Greifen (m/s), ergibt etwa 35 Grad Ausschlag
const PENDULUMS := [[-149.5, 0.0], [-155.0, 2.2]]   # z, Phase
const PENDULUM_TOP := 20.0
const PENDULUM_LEN := 11.5
const PENDULUM_SWING := 0.62
const PENDULUM_PERIOD := 3.2
const SAND_POOL := Rect2(6, -232, 42, 30)          # x, z (kleinstes z), Breite, Tiefe
const SLUICE_DECK := Rect2(36, -232, 12, 6)
const CRATE_COUNT := 13
## Geheimgang in der rechten Wand der Eingangshalle, unter dem großen Zahnrad (Paul, 23.12.).
## x der Wand und z der Öffnung. Den Hinweis gibt nur die Grubenkarte (Notiz "mine_map").
const SECRET_X := HALL_X
const SECRET_Z := Vector2(-13.9, -15.7)
const SECRET_TOP := 2.6
const SECRET_ROOM := AABB(Vector3(24, 0, -18.8), Vector3(8, 4, 8))
const DEAD_Z := Vector2(-210, -213.5)
const LIFT_ROOM := Rect2(-4, -232, 8, 16)         # Aufzugsturm, Tor bei z -216
const LIFT_CENTER_Z := -223.0
const LIFT_RISE := 12.0
const LIFT_TIME := 7.0
const TOP_Z := Vector2(-233, -248)

const GEAR_MACHINE := Vector3(-45.5, UP, -180)
const GEAR_ROUTE := [Vector3(-30, 7, -188), Vector3(-33, 8, -190), Vector3(-36.5, 9, -189)]
const GEAR_MOVER := Vector3(-40, 10, -187)
const GEAR_MOVER_TRAVEL := Vector3(0, 0, 10)
const GEAR_ROUTE_2 := [Vector3(-40.5, 11, -174), Vector3(-38.5, 12.2, -170.4)]
const GEAR_SHELF := AABB(Vector3(-48, 12.4, -172), Vector3(7.5, 1.0, 4))
const GEAR_SPOT := Vector3(-44.6, 13.4, -169.8)
const GEAR_RADIUS := 0.4         # das fehlende Zahnrad, liegend und eingesetzt
const BOILER := Vector3(44.5, UP, -180)
const VALVES := [
	{"name": "GRÜN", "color": Color(0.2, 0.75, 0.3), "pos": Vector3(37.5, UP, -173), "want": true},
	{"name": "ROT", "color": Color(0.85, 0.15, 0.12), "pos": Vector3(37.5, UP, -180), "want": false},
	{"name": "BLAU", "color": Color(0.2, 0.4, 0.95), "pos": Vector3(37.5, UP, -187), "want": true},
]
const VENTS := [[Vector3(31.5, UP, -176.5), 0.0], [Vector3(31.5, UP, -183.5), 2.0], [Vector3(34.5, UP, -180), 1.0], [Vector3(28.5, UP, -180), 3.0]]
const CRANK_POS := Vector3(38.6, UP + 0.3, -229.8)

const IRON := Vector3(1.75, 1.7, 1.65)      # Faktor auf die dunklen Eisenplatten
const RUST := Vector3(2.9, 1.55, 0.95)
const WARM := Color("ffc890")
const STONE_DIR := "res://assets/cave/factory_stone/"
const STONE_SHADER := preload("res://assets/cave/factory_stone/factory_stone.gdshader")
const LAVA_SHADER := preload("res://assets/cave/factory_stone/factory_lava.gdshader")
const SHELLS := preload("res://assets/cave/factory_stone/factory_shells.glb")
const Dressing := preload("res://scripts/act2/cave_factory_dressing.gd")
const LAMP_RED := Color(0.9, 0.12, 0.08)
const LAMP_GREEN := Color(0.2, 0.95, 0.35)

@onready var player: CharacterBody3D = $Player

var _iron_mat: ShaderMaterial
var _iron_moving: ShaderMaterial      # für bewegte Teile
var _floor_mat: ShaderMaterial
var _wall_mat: ShaderMaterial
var _rock_mat: ShaderMaterial
var _block_mat: ShaderMaterial
var _belt_mat: ShaderMaterial
var belt_mats: Array[ShaderMaterial] = []
var prompt: Label3D
var james: Node3D
var clock := 0.0
var stamps: Array[Node3D] = []
var pendulums: Array[Node3D] = []
var _stamp_hit_lock := 0.0
var _push_left := 0.0
var _push_dir := Vector3.ZERO
var gate: StaticBody3D
var gate_lamps: Array[MeshInstance3D] = []
var _gate_home := 0.0
var belts: Array[StaticBody3D] = []
var belt_lever: Node3D
var load_lever: Node3D
## Kranlasten: hängen zur Seite gezogen fest, bis James sie löst.
var loads_free: Array[bool] = [false, false]
var _load_shift: Array[float] = [0.0, 0.0]
var secret_door: Node3D
var _james_token := 0
var _james_on_lift := false
var gear_pickup: Node3D
var gear_wheel: Node3D
var valve_state := [false, true, false]
var valve_wheels: Array[Node3D] = []
var gauge: Label3D
var coin_bag: Node3D
var sand_body: StaticBody3D
var sand_area: Area3D
var sand_mesh: MeshInstance3D
var sand_stream: GPUParticles3D
var jam_bar: Node3D
var sluice_wheel: Node3D
var sluice_running := false
var lift: AnimatableBody3D
var lift_moving := false
var lift_up := false
var _james_seen := false
var _busy := false


class Spot:
	var pos: Vector3
	var radius: float
	var label: Callable
	var action: Callable



## Hohle Stelle in der Wand: Ein Tritt (kick_attack.gd) schlägt sie ein, Dynamit (dynamite.gd)
## sprengt sie auf.
class HollowWall extends Node3D:
	signal broken(from: Vector3)

	func kick_hit(from: Vector3) -> void:
		broken.emit(from)

	func blast() -> void:
		broken.emit(global_position)

	## Mitte der Kerben.
	func get_blast_point() -> Vector3:
		return global_position + Vector3.UP * 0.95

	func get_blast_radius() -> float:
		return 1.1

	## Die Stange landet auf der Hallenseite am Fuß der Wand.
	func get_landing_point(_from: Vector3) -> Vector3:
		return global_position + Vector3(-0.5, -0.45, 0)

	## Kein Leuchtring: Er würde das Versteck von weitem verraten.
	func hides_blast_marker() -> bool:
		return true


func _ready() -> void:
	rng.seed = 2312
	_build_materials()
	_build_shells()
	_build_entry()
	_build_hall()
	_build_secret()
	_build_well_room()
	_build_big_hall()
	_build_belt_zone()
	_build_chasm()
	_build_pendulums()
	_build_hub()
	_build_gear_area()
	_build_boiler_area()
	_build_sand_area()
	_build_dead_end()
	_build_lift()
	var dressing := Dressing.new()
	dressing.name = "Deko"
	add_child(dressing)
	dressing.build(self)
	_boost_lights()
	prompt = label_at(Vector3.ZERO, "")
	prompt.visibility_range_end = 0
	james = JamesNpc.new()
	james.name = "James"
	add_child(james)
	james.global_position = Vector3(0, UP, -50.5)
	james.hide()
	_restore()


# ---------- Ablauf ----------

func _restore() -> void:
	_james_seen = GameState.has_flag("cf_james_seen")
	if GameState.has_flag("cf_gear_taken") or GameState.has_flag("cf_fix_gears"):
		gear_pickup.hide()
	if GameState.has_flag("cf_fix_gears"):
		_set_gear_running(true)
	if GameState.has_flag("cf_fix_steam"):
		valve_state = [true, false, true]
		_update_valves(false)
	if GameState.has_flag("cf_fix_sand"):
		_run_sluice()
	elif GameState.has_flag("cf_bar_pulled"):
		jam_bar.hide()
	if GameState.has_flag("cf_coin_bag"):
		coin_bag.hide()
	# Spielstände von vor James' Sabotage-Szenen: Wer schon an den Werken war, hat sie hinter sich.
	for flag in ["cf_gear_taken", "cf_fix_gears", "cf_fix_steam", "cf_fix_sand", "cf_bar_pulled"]:
		if GameState.has_flag(flag):
			for done in ["cf_james_belt", "cf_james_loads", "cf_james_lift"]:
				GameState.set_flag(done)
			break
	_set_belts(GameState.has_flag("cf_james_belt"))
	if GameState.has_flag("cf_james_loads"):
		loads_free = [true, true]
		load_lever.rotation.x = 0.6
		if not GameState.has_flag("cf_james_lift"):
			james.global_position = JAMES_WAIT
			james.face(Vector3(0, UP, -160))
			james.show()
	if GameState.has_flag("cf_secret_open"):
		secret_door.queue_free()
	if not GameState.has_flag("cf_james_lift"):
		gate.position.y = _gate_home + 5.2
	_update_gate(true)


func _physics_process(delta: float) -> void:
	clock += delta
	_stamp_hit_lock = maxf(0.0, _stamp_hit_lock - delta)
	_update_stamps()
	_update_pendulums()
	if _push_left > 0.0:
		_push_left -= delta
		player.add_push(_push_dir)
	_update_belt_scroll()
	if _james_on_lift:
		james.global_position.y = lift.global_position.y + 0.2
	_check_progress()
	_update_prompt()


func _check_progress() -> void:
	var p := player.global_position
	if not _james_seen and p.z < -17.0 and p.y > -1.0:
		_james_seen = true
		_james_on_gallery()
	if p.z < -14.0 and p.y > -1.0:
		GameState.unlock_note("cf_james")
		if GameState.has_item("mine_map"):
			GameState.unlock_note("mine_map")   # Karte mit dem Hinweis auf den Geheimgang (auch beim Direktstart)
	if p.y > UP - 0.5:
		if p.z < -49.0 and p.z > -108.0 and not GameState.has_flag("cf_james_belt"):
			_james_belt()
		elif p.z < -127.0 and p.z > -161.0 and not GameState.has_flag("cf_james_loads"):
			_james_loads()
		elif p.z < -166.0 and p.z > -212.0 and not GameState.has_flag("cf_james_lift"):
			_james_lift()
		if p.z < -103.0 and p.z > -108.0:
			GameState.set_checkpoint("cf_band", Vector3(0, UP + 0.1, -105))
		elif p.z < -140.5 and p.z > -145.0 and absf(p.x) < 4.0:
			GameState.set_checkpoint("cf_steg", Vector3(0, UP + 0.1, -142.5))
		elif p.z < -161.0 and p.z > -166.0 and absf(p.x) < 6.0:
			GameState.set_checkpoint("cf_verteiler", Vector3(0, UP + 0.1, -163))
	if p.y > UP + LIFT_RISE - 0.5 and p.z < BIG_Z.y - 1.0:
		GameState.set_checkpoint("cf_pass", Vector3(0, UP + LIFT_RISE + 0.1, BIG_Z.y - 3))
	if p.y < -12.0 and p.z < -100.0:
		GameState.player_died(player)


func _james_on_gallery() -> void:
	GameState.set_flag("cf_james_seen")
	james.show()
	james.global_position = Vector3(0, UP, -50.2)
	james.face(player.global_position)
	james.play("Talk")
	GameState.flash_event("James (oben auf der Galerie): „Leo! Zäh bist du ja. Aber die Maschinen hier unten hören jetzt auf mich.“", 4.5)
	_james_token += 1
	var token := _james_token
	await get_tree().create_timer(3.2, false).timeout
	if token == _james_token and await _james_go([Vector3(0, UP, -62)]):
		james.hide()


## James rennt die Punkte ab. false, wenn inzwischen eine andere Szene mit ihm begonnen hat.
func _james_go(points: Array) -> bool:
	var token := _james_token
	for point: Vector3 in points:
		while true:
			if not is_inside_tree():
				return false
			await get_tree().physics_frame
			if not is_inside_tree() or token != _james_token:
				return false
			var to := point - james.global_position
			if to.length() < 0.1:
				break
			var delta := get_physics_process_delta_time()
			if _james_waits_for_stamp():
				james.play("Idle", 0.1)
				continue
			james.play("Run", 0.12)
			james.turn_toward(point, delta, 10.0)
			james.global_position += to.normalized() * minf(JAMES_SPEED * delta, to.length())
	return true


## Vor einem Stampfer wartet er, bis er sicher darunter durchkommt.
func _james_waits_for_stamp() -> bool:
	for i in STAMPS.size():
		var gap: float = james.global_position.z - STAMPS[i][0]
		if gap < 1.3 or gap > 2.0 or absf(james.global_position.x) > 1.6:
			continue
		for k in 8:
			if stamp_drop(clock + STAMPS[i][1] + k * 0.1) > 0.0:
				return true
	return false


## Hebel mit rotem Griff auf einem Eisensockel. Gibt den drehbaren Arm zurück.
func _lever(foot: Vector3, yaw: float) -> Node3D:
	_block(foot + Vector3(-0.15, 0, -0.15), foot + Vector3(0.15, 0.9, 0.15), _iron_mat)
	var arm := Node3D.new()
	arm.position = foot + Vector3.UP * 0.9
	arm.rotation = Vector3(-0.6, yaw, 0)
	add_child(arm)
	_block(Vector3(-0.04, 0, -0.04), Vector3(0.04, 0.6, 0.04), _iron_moving, false, arm)
	var knob := _lamp_mesh(Vector3.ZERO, LAMP_RED, 0.09)
	knob.reparent(arm, false)
	knob.position = Vector3(0, 0.62, 0)
	return arm


func _pull_lever(arm: Node3D) -> void:
	sound(arm.global_position, STONE, 0.0)
	create_tween().tween_property(arm, "rotation:x", 0.6, 0.25)


## Auf dem Rastpodest legt er den Hebel um: Die Bänder laufen dem Spieler ab jetzt entgegen.
func _james_belt() -> void:
	GameState.set_flag("cf_james_belt")
	_james_token += 1
	var token := _james_token
	james.show()
	james.global_position = Vector3(-0.8, UP, -79.2)
	james.face(belt_lever.global_position)
	james.play_from("Push")
	GameState.flash_event("James: „Das Band läuft ab jetzt andersherum, Leo. Gern geschehen!“", 4.0)
	await get_tree().create_timer(0.7, false).timeout
	if not is_inside_tree():
		return
	_pull_lever(belt_lever)
	_set_belts(true)
	await get_tree().create_timer(1.0, false).timeout
	if not is_inside_tree():
		return
	if token != _james_token:
		return
	if await _james_go([Vector3(0, UP, -80.5), Vector3(0, UP, -105), Vector3(-44, UP, -106)]):
		james.hide()


## Hinter dem Steg löst er die festgezurrten Kranlasten und läuft weiter zum Haupttor.
func _james_loads() -> void:
	GameState.set_flag("cf_james_loads")
	_james_token += 1
	var token := _james_token
	james.show()
	james.global_position = Vector3(0.9, UP, -161.2)
	james.face(load_lever.global_position)
	james.play_from("Push")
	GameState.flash_event("James: „Vorsicht, die Lasten hängen locker! Ich hab nachgeholfen!“", 4.0)
	await get_tree().create_timer(0.7, false).timeout
	if not is_inside_tree():
		return
	_pull_lever(load_lever)
	_free_load(0)
	await get_tree().create_timer(0.8, false).timeout
	if not is_inside_tree():
		return
	_free_load(1)
	await get_tree().create_timer(0.6, false).timeout
	if not is_inside_tree():
		return
	if token != _james_token:
		return
	if await _james_go([Vector3(0, UP, -166), JAMES_WAIT]):
		james.face(player.global_position)
		james.play("Idle")


## Die Last schwingt von dort los, wo sie festgezurrt war (Ausschlag = PENDULUM_SWING).
func _free_load(i: int) -> void:
	_load_shift[i] = PI / 2 - (TAU * clock / PENDULUM_PERIOD + PENDULUMS[i][1])
	loads_free[i] = true


## Vor den Augen des Spielers: James rennt in den Aufzug, legt am Pult die drei Werke still, das
## Tor kracht herunter, er fährt hinauf. Danach kommt der Aufzug leer zurück.
func _james_lift() -> void:
	GameState.set_flag("cf_james_loads")
	GameState.set_flag("cf_james_lift")
	loads_free = [true, true]
	_james_token += 1
	lift_moving = true
	james.show()
	james.global_position = JAMES_WAIT
	GameState.flash_event("James: „Drei Werke halten dieses Tor, Leo. Und alle drei stehen gleich still!“", 3.4)
	if not await _james_go([Vector3(0, UP, -219), Vector3(1.0, UP, -224.0)]):
		return
	james.face(lift.global_position + Vector3(1.4, 0, -2.0))
	james.play_from("Push")
	await get_tree().create_timer(0.5, false).timeout
	if not is_inside_tree():
		return
	sound(gate.global_position, STONE, 2.0)
	create_tween().tween_property(gate, "position:y", _gate_home, 0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	for lamp in gate_lamps:
		_set_lamp(lamp, false)
		sound(lamp.global_position, STONE, -10.0)
		await get_tree().create_timer(0.25, false).timeout
		if not is_inside_tree():
			return
	james.face(player.global_position)
	james.play("Talk")
	_james_on_lift = true
	var home := lift.position.y
	var up := create_tween()
	up.tween_property(lift, "position:y", home + LIFT_RISE, LIFT_TIME).set_trans(Tween.TRANS_SINE)
	sound(lift.global_position, STONE, -2.0)
	GameState.flash_event("James: „Das Zahnrad liegt ganz oben. Viel Spaß beim Klettern!“", 3.4)
	await get_tree().create_timer(3.5, false).timeout
	if not is_inside_tree():
		return
	GameState.flash_event("James: „An den Ventilen hab ich auch gedreht. Und der Sand ist wie Wasser, nur schlimmer!“", 4.5)
	await up.finished
	_james_on_lift = false
	if not await _james_go([Vector3(0, UP + LIFT_RISE, -228), Vector3(0, UP + LIFT_RISE, -238)]):
		return
	james.hide()
	var down := create_tween()
	down.tween_property(lift, "position:y", home, LIFT_TIME * 0.7).set_trans(Tween.TRANS_SINE)
	await down.finished
	lift_moving = false


## Laufrichtung der Bänder: anfangs in Spielrichtung, nach James' Eingriff dagegen.
func _set_belts(reversed: bool) -> void:
	var dir := 1.0 if reversed else -1.0
	for i in belts.size():
		belts[i].constant_linear_velocity = Vector3(0, 0, BELTS[i][2] * dir)
		belt_mats[i].set_shader_parameter("speed", BELTS[i][2] * dir)
	if reversed and belt_lever.rotation.x < 0.0 and clock < 0.1:
		belt_lever.rotation.x = 0.6


# ---------- Stampfer ----------

## Hub des Stampfers zur Zeit t: 0 = oben, 1 = unten auf dem Band.
func stamp_drop(t: float) -> float:
	var c := fposmod(t, STAMP_PERIOD)
	if c < 1.6:
		return 0.0            # oben, Pause
	if c < 1.75:
		return (c - 1.6) / 0.15   # fällt
	if c < 2.25:
		return 1.0            # liegt auf
	return 1.0 - (c - 2.25) / 0.75   # hebt sich


func _update_stamps() -> void:
	for i in stamps.size():
		var hammer := stamps[i]
		var drop := stamp_drop(clock + STAMPS[i][1])
		hammer.position.y = UP + 3.4 - drop * 3.35
		if drop > 0.55 and _stamp_hit_lock <= 0.0:
			var rel: Vector3 = player.global_position - Vector3(0, UP, STAMPS[i][0])
			if absf(rel.x) < 1.5 and absf(rel.z) < 1.05 and rel.y > -0.3 and rel.y < 1.8:
				_stamp_hit_lock = 3.0   # so lange liegt er und steht wieder auf
				sound(hammer.global_position, STONE, -2.0)
				sound(player.global_position, CRY, 2.0)
				GameState.hurt(player, "Vom Stampfer getroffen!")
				# Er schreit auf und wird rückwärts umgeworfen (knockdown.gd).
				player.knock_down(Vector3(0, 0, 6.0))


func _update_belt_scroll() -> void:
	for mat in belt_mats:
		mat.set_shader_parameter("offset", clock)


# ---------- Verteilerhalle: Werke und Tor ----------

func _set_gear_running(on: bool) -> void:
	if gear_wheel:
		gear_wheel.visible = on
		gear_wheel.set_meta("spin", on)


func _process(delta: float) -> void:
	if gear_wheel and gear_wheel.visible:
		gear_wheel.rotate_object_local(Vector3.FORWARD, delta * 1.4)
	if sluice_running:
		sluice_wheel.rotate_object_local(Vector3.FORWARD, delta * 1.4)
	if gear_pickup and gear_pickup.visible:
		gear_pickup.rotate_y(delta * 1.2)


func _fixed_count() -> int:
	var n := 0
	for flag in ["cf_fix_gears", "cf_fix_steam", "cf_fix_sand"]:
		if GameState.has_flag(flag):
			n += 1
	return n


func _set_lamp(lamp: MeshInstance3D, on: bool) -> void:
	var mat := lamp.material_override as StandardMaterial3D
	mat.albedo_color = LAMP_GREEN if on else LAMP_RED
	mat.emission = LAMP_GREEN if on else LAMP_RED


func _update_gate(instant := false) -> void:
	var flags := ["cf_fix_gears", "cf_fix_steam", "cf_fix_sand"]
	for i in gate_lamps.size():
		# Grün, solange James das Werk noch nicht stillgelegt hat oder wenn es wieder läuft.
		_set_lamp(gate_lamps[i], GameState.has_flag(flags[i]) or not GameState.has_flag("cf_james_lift"))
	if _fixed_count() < 3 or not gate.visible:
		return
	if not GameState.has_flag("cf_gate_open"):
		GameState.set_flag("cf_gate_open")
	if instant:
		gate.hide()
		gate.process_mode = Node.PROCESS_MODE_DISABLED
		gate.collision_layer = 0
		return
	GameState.flash_event("Alle drei Werke laufen. Das Haupttor öffnet sich!", 3.5)
	sound(gate.global_position, STONE, 0.0)
	var t := create_tween()
	t.tween_property(gate, "position:y", gate.position.y + 5.2, 3.0).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func() -> void:
		gate.collision_layer = 0
		gate.hide())


func _werk_fixed(flag: String, text: String) -> void:
	GameState.set_flag(flag)
	sound(player.global_position, CHIME, -2.0)
	var left := 3 - _fixed_count()
	if left > 0:
		text += "\nNoch %d %s, dann geht das Haupttor auf." % [left, "Werk" if left == 1 else "Werke"]
	GameState.flash_event(text, 4.0)
	_update_gate()


func _take_gear() -> void:
	GameState.set_flag("cf_gear_taken")
	gear_pickup.hide()
	sound(player.global_position, CHIME)
	GameState.flash_event("Das fehlende Zahnrad! Schwer, aber du kriegst es zum Zahnradwerk.", 3.0)


func _insert_gear() -> void:
	_set_gear_running(true)
	sound(GEAR_MACHINE, STONE)
	_werk_fixed("cf_fix_gears", "Das Zahnrad sitzt. Das Zahnradwerk läuft wieder.")


func _turn_valve(i: int) -> void:
	valve_state[i] = not valve_state[i]
	sound(VALVES[i].pos, STONE, -8.0)
	_update_valves(true)
	var open: bool = valve_state[i]
	if open and open != VALVES[i].want:
		# Falsch geöffnet: Dampf zischt direkt am Ventil heraus.
		var rel: Vector3 = player.global_position - VALVES[i].pos
		GameState.hurt(player, "Heißer Dampf! Falsches Ventil.")
		_push_dir = Vector3(-4.0, 0, 0) if rel.x < 0.0 else Vector3(4.0, 0, 0)
		_push_left = 0.3


func _update_valves(check: bool) -> void:
	var right := 0
	for i in VALVES.size():
		var open: bool = valve_state[i]
		if open == VALVES[i].want:
			right += 1
		if i < valve_wheels.size():
			valve_wheels[i].rotation.z = PI / 2 if open else 0.0
	if gauge:
		gauge.text = "DRUCK  %s" % ["▮".repeat(right) + "▯".repeat(3 - right)]
		gauge.modulate = LAMP_GREEN if right == 3 else Color("ffe6aa")
	if check and right == 3 and not GameState.has_flag("cf_fix_steam"):
		_werk_fixed("cf_fix_steam", "Der Druck stimmt. Das Kesselhaus arbeitet wieder.")


func _take_coin_bag() -> void:
	coin_bag.hide()
	GameState.set_flag("cf_coin_bag")
	var stolen := GameState.get_item_count("james_coin_bag")
	if stolen > 0:
		GameState.use_item("james_coin_bag", mini(BAG_COINS, stolen))
	GameState.add_coin(BAG_COINS)
	sound(player.global_position, CHIME)
	GameState.flash_event("James' Münzbeutel, fast leer! Den Rest hat er noch bei sich. (+%d Münzen)" % BAG_COINS, 3.5)


func _pull_bar() -> void:
	GameState.set_flag("cf_bar_pulled")
	jam_bar.hide()
	sound(CRANK_POS, STONE)
	GameState.flash_event("Eine Eisenstange klemmte in der Kurbel. Jetzt lässt sie sich drehen.", 3.0)


func _open_sluice() -> void:
	sound(CRANK_POS, STONE, 0.0)
	_run_sluice()
	_werk_fixed("cf_fix_sand", "Das Rad dreht sich, der Sand strömt. Die Sandschleuse läuft wieder.")


## Schleuse repariert: Das Rad dreht sich und der Sand strömt aus dem Silo. Vorher steht beides
## still (Paul, 23.12.). Das Becken ist in beiden Fällen Treibsand, zurück geht es über die Kisten.
func _run_sluice() -> void:
	jam_bar.hide()
	sand_stream.emitting = true
	sluice_running = true


func _ride_lift() -> void:
	if lift_moving or lift_up:
		return
	lift_moving = true
	sound(lift.global_position, STONE, -2.0)
	GameState.flash_event("Der Aufzug ruckt an und fährt hinauf.", 2.5)
	var t := create_tween()
	t.tween_property(lift, "position:y", lift.position.y + LIFT_RISE, LIFT_TIME).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func() -> void:
		lift_moving = false
		lift_up = true
		GameState.flash_event("Oben weht kalte Luft herein. Das muss der Pass sein.", 3.0))


# ---------- Benutzen ----------

func _spots() -> Array[Spot]:
	var list: Array[Spot] = []
	if gear_pickup.visible:
		list.append(_spot(GEAR_SPOT, 1.6, "Zahnrad nehmen", _take_gear))
	if GameState.has_flag("cf_gear_taken") and not GameState.has_flag("cf_fix_gears"):
		list.append(_spot(GEAR_MACHINE + Vector3(3.2, 0, 0), 2.2, "Zahnrad einsetzen", _insert_gear))
	if not GameState.has_flag("cf_fix_steam"):
		for i in VALVES.size():
			var state := "zudrehen" if valve_state[i] else "aufdrehen"
			list.append(_spot(VALVES[i].pos + Vector3(-1.0, 0, 0), 1.4, "Ventil %s %s" % [VALVES[i].name, state], _turn_valve.bind(i)))
	if coin_bag.visible:
		list.append(_spot(coin_bag.global_position, 1.4, "Beutel aufheben", _take_coin_bag))
	if not GameState.has_flag("cf_fix_sand"):
		if not GameState.has_flag("cf_bar_pulled"):
			list.append(_spot(CRANK_POS, 1.8, "Eisenstange herausziehen", _pull_bar))
		else:
			list.append(_spot(CRANK_POS, 1.8, "Schleuse aufdrehen", _open_sluice))
	if lift and not lift_moving and not lift_up and GameState.has_flag("cf_gate_open"):
		list.append(_spot(lift.global_position + Vector3(1.4, 0, -2.0), 1.6, "Aufzug starten", _ride_lift))
	return list


func _spot(pos: Vector3, radius: float, label: String, action: Callable) -> Spot:
	var spot := Spot.new()
	spot.pos = pos
	spot.radius = radius
	spot.label = func() -> String: return label
	spot.action = action
	return spot


func _nearest_spot() -> Spot:
	var best: Spot
	var best_dist := INF
	for spot in _spots():
		var flat := spot.pos - player.global_position
		if absf(flat.y) > 2.2:
			continue
		flat.y = 0.0
		var d := flat.length()
		if d < spot.radius and d < best_dist:
			best = spot
			best_dist = d
	return best


func _update_prompt() -> void:
	var spot := _nearest_spot() if player.is_physics_processing() else null
	if spot == null:
		prompt.text = ""
		return
	prompt.text = "%s  %s" % [_interact_label(), spot.label.call()]
	prompt.global_position = spot.pos + Vector3.UP * 2.1


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or GameState.ui_just_closed() or not player.is_physics_processing():
		return
	var spot := _nearest_spot()
	if spot:
		get_viewport().set_input_as_handled()
		spot.action.call()


func _interact_label() -> String:
	var key := GameState.action_label("interact")
	return key + " kurz" if GameState.using_gamepad else key


## Für Tests: Benutzen an der nächsten Stelle, als hätte man die Taste gedrückt.
func interact_here() -> bool:
	var spot := _nearest_spot()
	if spot == null:
		return false
	spot.action.call()
	return true


# ---------- Bau: Werkzeuge ----------

## Die Fabrik soll nicht so finster sein wie die Höhlen: alle Lampen etwas heller und weiter,
## und an jedem großen Deckenlicht hängt eine Käfiglampe an einer Stange vom Gewölbe.
func _boost_lights() -> void:
	for lamp: OmniLight3D in find_children("*", "OmniLight3D", false, false):
		lamp.light_energy *= 1.7
		lamp.omni_range *= 1.25
		if lamp.position.y > 7.0 and lamp.omni_range > 15.0:
			var at := lamp.position
			var roof := ceiling_at(at.x, at.z)
			prop("props/factory/factory_lamp", at + Vector3.UP * 0.1, 2.4)
			_lamp_mesh(at + Vector3.UP * 0.62, Color(1.0, 0.8, 0.5), 0.2)
			_block(at + Vector3(-0.04, 2.4, -0.04), Vector3(at.x + 0.04, roof, at.z + 0.04), _iron_mat, false)


## Seitenwand der großen Halle bei z: Betrag von x (side -1 links, 1 rechts).
func wall_at(side: int, z: float) -> float:
	var x := BIG_X
	for bay: Array in BAYS[side]:
		var k: float = (z - bay[0]) / bay[1] * 2.0
		if absf(k) < 1.0:
			x += bay[2] * 0.5 * (1.0 + cos(PI * k))
	return x


## Ungefähre Höhe des Gewölbes (etwas darüber, damit Stangen und Ketten im Fels enden).
func ceiling_at(x: float, z: float) -> float:
	if z > BIG_Z.x:
		return 12.0 + 7.6 * sqrt(maxf(0.0, 1.0 - pow(x / HALL_X, 2.0))) + 0.6
	var apex := 46.0 + 3.5 * sin(z * 0.055) + 1.8 * sin(z * 0.13 + 1.0)
	return SPRING + (apex - SPRING) * sqrt(maxf(0.0, 1.0 - pow(x / BIG_X, 2.0))) + 1.0


func _stone(texture: String, tile: float, tint := Vector3.ONE, metal := 0.0, moving := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = STONE_SHADER
	mat.set_shader_parameter("albedo_tex", load(STONE_DIR + texture + "_albedo.jpg"))
	mat.set_shader_parameter("normal_tex", load(STONE_DIR + texture + "_normal.jpg"))
	mat.set_shader_parameter("rough_tex", load(STONE_DIR + texture + "_rough.jpg"))
	mat.set_shader_parameter("tile_size", tile)
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("metallic", metal)
	mat.set_shader_parameter("local_space", moving)
	return mat


## Fels, Bögen und Mauern aus Blender (tools/blender/cave_factory_shells.py). Der Namensanfang
## bestimmt das Material; Mauerwerk (Wall_) und Felsnasen (Solid_) halten auch den Spieler auf.
func _build_shells() -> void:
	var shells := SHELLS.instantiate() as Node3D
	shells.name = "Fels"
	add_child(shells)
	for mesh: MeshInstance3D in shells.find_children("*", "MeshInstance3D", true, false):
		if mesh.name.begins_with("Wall_") or mesh.name.begins_with("Solid_"):
			mesh.material_override = _wall_mat if mesh.name.begins_with("Wall_") else _rock_mat
			mesh.create_trimesh_collision()
			for shape: CollisionShape3D in mesh.find_children("*", "CollisionShape3D", true, false):
				(shape.shape as ConcavePolygonShape3D).backface_collision = true
		elif mesh.name.begins_with("Block_"):
			mesh.material_override = _block_mat
		else:
			mesh.material_override = _rock_mat


func _build_materials() -> void:
	# Alle Steinflächen kommen aus Meshy-Bildern (docs/meshy-assets.md), nahtlos gemacht.
	_wall_mat = _stone("wall", 7.0, Vector3(0.74, 0.69, 0.62))
	_floor_mat = _stone("floor", 8.0, Vector3(0.86, 0.82, 0.77))
	_rock_mat = _stone("rock", 11.0, Vector3(0.78, 0.76, 0.75))
	_block_mat = _stone("rock", 5.0, Vector3(0.98, 0.91, 0.82))
	_iron_mat = _stone("iron", 4.0, IRON, 0.35)
	_iron_moving = _stone("iron", 4.0, IRON, 0.35, true)
	var shader := Shader.new()
	shader.code = """shader_type spatial;
uniform float offset = 0.0;
uniform float speed = 3.0;
void fragment() {
	float v = fract((UV.y * 22.0) - offset * speed * 0.5);
	float rib = smoothstep(0.0, 0.08, v) * (1.0 - smoothstep(0.82, 0.9, v));
	ALBEDO = mix(vec3(0.05, 0.045, 0.04), vec3(0.16, 0.14, 0.12), rib);
	ROUGHNESS = 0.85;
}
"""
	_belt_mat = ShaderMaterial.new()
	_belt_mat.shader = shader


## Fester Kasten von `a` bis `b` (Ecken), sichtbar mit `mat`.
func _block(a: Vector3, b: Vector3, mat: Material = null, collide := true, parent: Node3D = self) -> Node3D:
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	var size := hi - lo
	var holder: Node3D
	if collide:
		holder = StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		holder.add_child(shape)
	else:
		holder = Node3D.new()
	holder.position = (lo + hi) * 0.5
	if mat != null:
		var mesh := MeshInstance3D.new()
		var cube := BoxMesh.new()
		cube.size = size
		mesh.mesh = cube
		mesh.material_override = mat
		holder.add_child(mesh)
	parent.add_child(holder)
	return holder


## Wand quer zur z-Achse bei `z`, von x0 bis x1 und y0 bis y1, mit Öffnungen [xa, xb, ya, yb].
func _wall_z(z: float, x0: float, x1: float, y0: float, y1: float, holes: Array = [], thick := 1.0) -> void:
	var u := x0
	var sorted := holes.duplicate()
	sorted.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	for h: Array in sorted:
		if h[0] > u:
			_block(Vector3(u, y0, z - thick / 2), Vector3(h[0], y1, z + thick / 2), _wall_mat)
		if h[2] > y0:
			_block(Vector3(h[0], y0, z - thick / 2), Vector3(h[1], h[2], z + thick / 2), _wall_mat)
		if h[3] < y1:
			_block(Vector3(h[0], h[3], z - thick / 2), Vector3(h[1], y1, z + thick / 2), _wall_mat)
		u = h[1]
	if u < x1:
		_block(Vector3(u, y0, z - thick / 2), Vector3(x1, y1, z + thick / 2), _wall_mat)


## Wand quer zur x-Achse bei `x`, von z0 bis z1 (z0 > z1 oder umgekehrt), Öffnungen [za, zb, ya, yb].
func _wall_x(x: float, z0: float, z1: float, y0: float, y1: float, holes: Array = [], thick := 1.0) -> void:
	var lo := minf(z0, z1)
	var hi := maxf(z0, z1)
	var u := lo
	var sorted := []
	for h: Array in holes:
		sorted.append([minf(h[0], h[1]), maxf(h[0], h[1]), h[2], h[3]])
	sorted.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	for h: Array in sorted:
		if h[0] > u:
			_block(Vector3(x - thick / 2, y0, u), Vector3(x + thick / 2, y1, h[0]), _wall_mat)
		if h[2] > y0:
			_block(Vector3(x - thick / 2, y0, h[0]), Vector3(x + thick / 2, h[2], h[1]), _wall_mat)
		if h[3] < y1:
			_block(Vector3(x - thick / 2, h[3], h[0]), Vector3(x + thick / 2, y1, h[1]), _wall_mat)
		u = h[1]
	if u < hi:
		_block(Vector3(x - thick / 2, y0, u), Vector3(x + thick / 2, y1, hi), _wall_mat)


## Raum: Boden (Oberkante y0), Decke, vier Wände. holes: {"n": [...], "s": [...], "w": [...], "e": [...]}
## n = Wand bei z_hi (Richtung Eingang), s = bei z_lo, w = bei x_lo, e = bei x_hi.
func _room(x0: float, x1: float, z_hi: float, z_lo: float, y0: float, y1: float, holes := {}, with_floor := true) -> void:
	if with_floor:
		_block(Vector3(x0, y0 - 1.0, z_lo), Vector3(x1, y0, z_hi), _floor_mat)
	_block(Vector3(x0 - 0.5, y1, z_lo - 0.5), Vector3(x1 + 0.5, y1 + 1.0, z_hi + 0.5), _rock_mat)
	_wall_z(z_hi + 0.5, x0 - 1.0, x1 + 1.0, y0 - 1.0, y1, holes.get("n", []))
	_wall_z(z_lo - 0.5, x0 - 1.0, x1 + 1.0, y0 - 1.0, y1, holes.get("s", []))
	_wall_x(x0 - 0.5, z_hi, z_lo, y0 - 1.0, y1, holes.get("w", []))
	_wall_x(x1 + 0.5, z_hi, z_lo, y0 - 1.0, y1, holes.get("e", []))


## Meshy-Maschine aus dem Fabrik-Set in einen Kasten (Größe `size`, unten auf `pos`) eingepasst.
## Fehlt das Modell, steht ein Eisenkasten da.
func machine(model: String, pos: Vector3, size: Vector3, yaw := 0.0, fit_height := false) -> Node3D:
	var path := FACTORY % model
	if ResourceLoader.exists(path):
		var scene := load(path) as PackedScene
		var node := _fitted(scene, AABB(Vector3(-size.x / 2, 0, -size.z / 2), size), pos, yaw, self, 0.0, fit_height)
		node.name = model
		return node
	var holder := Node3D.new()
	holder.name = model
	holder.position = pos
	holder.rotation.y = yaw
	add_child(holder)
	_block(Vector3(-size.x / 2, 0, -size.z / 2), Vector3(size.x / 2, size.y, size.z / 2), _iron_mat, false, holder)
	return holder


func _lantern(pos: Vector3, yaw: float) -> void:
	var lamp := LANTERN.instantiate() as Node3D
	lamp.position = pos
	lamp.rotation.y = yaw
	add_child(lamp)


func _lamp_mesh(pos: Vector3, color: Color, radius := 0.22) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 2
	mesh.mesh = ball
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.5
	mesh.material_override = mat
	mesh.position = pos
	add_child(mesh)
	return mesh


func _sign(pos: Vector3, yaw: float, text: String, size := 64) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.rotation.y = yaw
	label.font_size = size
	label.outline_size = 10
	label.modulate = Color("f2d6a0")
	label.double_sided = false
	add_child(label)
	return label


## Großes Werksschild: Schrift der Höhe `height` (m) auf einer Eisentafel.
func _board(pos: Vector3, yaw: float, text: String, height: float) -> void:
	var label := _sign(pos, yaw, text, 96)
	label.pixel_size = height / 96.0
	label.outline_size = 0
	label.modulate = Color("ffe2ae")
	var front := Basis(Vector3.UP, yaw)
	var width := (text.length() * 0.68 + 1.0) * height
	for part: Array in [[Vector3(width, height * 1.7, 0.12), _iron_mat], [Vector3(width + 0.25, height * 1.7 + 0.25, 0.06), _iron_mat]]:
		var plate := MeshInstance3D.new()
		var cube := BoxMesh.new()
		cube.size = part[0]
		plate.mesh = cube
		plate.material_override = part[1]
		plate.position = pos - front.z * (0.05 + part[0].z)
		plate.rotation.y = yaw
		add_child(plate)


func _coin(pos: Vector3) -> void:
	var coin := COIN.instantiate() as Node3D
	coin.position = pos + Vector3.UP * 0.6
	add_child(coin)


func _jewel(pos: Vector3, flag: String, emerald := false) -> Node3D:
	var gem := JEWEL.instantiate() as Node3D
	gem.set("pickup_flag", flag)
	gem.position = pos
	if emerald:
		gem.set("message", "Ein Smaragd!")
		var glow := gem.get_node_or_null("Glow") as OmniLight3D
		if glow:
			glow.light_color = Color(0.2, 1.0, 0.45)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.08, 0.75, 0.32, 0.9)
		mat.metallic = 0.3
		mat.roughness = 0.12
		mat.emission_enabled = true
		mat.emission = Color(0.05, 0.5, 0.2)
		for mesh: MeshInstance3D in gem.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = mat
	add_child(gem)
	return gem


func _note_area(pos: Vector3, note_id: String, size := Vector3(3, 2.5, 3)) -> void:
	var area := Area3D.new()
	area.set_script(NoteTrigger)
	area.set("note_id", note_id)
	area.collision_layer = 0
	area.collision_mask = 2
	area.position = pos + Vector3.UP * size.y / 2
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	area.add_child(shape)
	add_child(area)


func _paper(pos: Vector3, yaw: float) -> void:
	var mesh := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.32, 0.42)
	quad.orientation = PlaneMesh.FACE_Y
	mesh.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.86, 0.7)
	mat.emission_enabled = true
	mat.emission = Color(0.25, 0.22, 0.15)
	mesh.material_override = mat
	mesh.position = pos
	mesh.rotation.y = yaw
	add_child(mesh)


func _ladder(foot: Vector3, height: float, yaw: float) -> Node3D:
	var ladder := Node3D.new()
	ladder.set_script(Ladder)
	ladder.set("height", height)
	ladder.position = foot
	ladder.rotation.y = yaw
	add_child(ladder)
	return ladder


## Eiserne Pfeiler und Querträger unter einer Plattform.
func _iron_tower(center: Vector3, half: float, bottom: float, top: float) -> void:
	_block(Vector3(center.x - half, top - 0.4, center.z - half), Vector3(center.x + half, top, center.z + half), _iron_mat)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var c := Vector3(center.x + sx * (half - 0.2), 0, center.z + sz * (half - 0.2))
			_block(Vector3(c.x - 0.18, bottom, c.z - 0.18), Vector3(c.x + 0.18, top - 0.4, c.z + 0.18), _iron_mat, false)
	# Kreuzstreben an allen vier Seiten
	var rise := top - 0.4 - bottom
	var span := 2.0 * (half - 0.2)
	if rise > 0.5:
		for k in 4:
			var side := Basis(Vector3.UP, k * PI / 2)
			for lean in [-1, 1]:
				var bar := MeshInstance3D.new()
				var cube := BoxMesh.new()
				cube.size = Vector3(0.1, Vector2(span, rise).length(), 0.06)
				bar.mesh = cube
				bar.material_override = _iron_mat
				bar.transform = Transform3D(side * Basis(Vector3.BACK, lean * atan2(span, rise)),
						Vector3(center.x, bottom + rise / 2, center.z) + side.z * (half - 0.2))
				add_child(bar)
	_block(Vector3(center.x - half + 0.25, bottom, center.z - half + 0.25), Vector3(center.x + half - 0.25, top - 0.4, center.z + half - 0.25), null)


# ---------- Bau: Stollen und Eingangshalle ----------

func _build_entry() -> void:
	_room(-3, 3, 2, HALL_Z.x, 0, 6, {"s": [[-3, 3, 0, 6]]})
	_lantern(Vector3(-2.7, 2.4, -4), PI / 2)
	_lantern(Vector3(2.7, 2.4, -9), -PI / 2)
	light(Vector3(0, 3.5, -6), WARM, 9, 0.9)
	machine("workbench", Vector3(1.9, 0, -2.5), Vector3(1.0, 1.0, 2.0), -PI / 2)


func _build_hall() -> void:
	var z0 := HALL_Z.x
	var z1 := HALL_Z.y
	var x0 := -HALL_X
	var x1 := HALL_X
	# Boden mit Loch für den Brunnenschacht
	_block(Vector3(x0, -1, -22), Vector3(x1, 0, z0), _floor_mat)
	_block(Vector3(x0, -1, z1), Vector3(x1, 0, -25), _floor_mat)
	_block(Vector3(x0, -1, -25), Vector3(-14, 0, -22), _floor_mat)
	_block(Vector3(-11, -1, -25), Vector3(x1, 0, -22), _floor_mat)
	_block(Vector3(x0 - 0.5, HALL_TOP, z1 - 0.5), Vector3(x1 + 0.5, HALL_TOP + 1, z0 + 0.5), _rock_mat)
	_wall_z(z0 + 0.5, x0 - 1, x1 + 1, -1, HALL_TOP, [[-3, 3, 0, 6]])
	_wall_z(z1 - 0.5, x0 - 1, x1 + 1, -1, HALL_TOP, [[-3, 3, UP, UP + 5]])
	_wall_x(x0 - 0.5, z0, z1, -1, HALL_TOP)
	_wall_x(x1 + 0.5, z0, z1, -1, HALL_TOP, [[SECRET_Z.x, SECRET_Z.y, 0, SECRET_TOP]])
	# Geländer um das Loch, an der Leiterseite offen
	_block(Vector3(-14.1, 0, -22.1), Vector3(-10.9, 1.0, -21.9), _iron_mat)
	_block(Vector3(-14.1, 0, -25), Vector3(-13.9, 1.0, -22), _iron_mat)
	_block(Vector3(-11.1, 0, -25), Vector3(-10.9, 1.0, -22), _iron_mat)
	# Galerie vor dem Ausgang (y 6) und die Stahlgerüste dorthin
	_block(Vector3(-6, UP - 0.6, z1), Vector3(6, UP, z1 + 6), _iron_mat)
	for x in [-5.8, 5.8]:
		_block(Vector3(x - 0.2, 0, z1 + 5.6), Vector3(x + 0.2, UP - 0.6, z1 + 6), _iron_mat, false)
	_block(Vector3(-6, UP, z1 + 5.9), Vector3(-3.2, UP + 1.0, z1 + 6.0), _iron_mat)
	for step: Vector3 in CLIMB:
		_iron_tower(step, 1.3, 0, step.y)
	# Maschinen und Werkzeug
	machine("generator", Vector3(-10, 0, -44), Vector3(6, 5, 5), PI / 2)
	_block(Vector3(-13, 0, -46.5), Vector3(-7, 4.2, -41.5), null)
	machine("stamp_press", Vector3(13, 0, -47.5), Vector3(4, 6.5, 3), 0, true)
	_block(Vector3(11, 0, -49), Vector3(15, 6, -46), null)
	machine("pipe_wall", Vector3(-17.3, 0, -33), Vector3(6, 7, 1.2), PI / 2)
	machine("pipe_wall", Vector3(17.3, 0, -24), Vector3(5, 6, 1.2), -PI / 2)
	machine("workbench", Vector3(14, 0, -15), Vector3(2.6, 1.2, 1.2), PI)
	_block(Vector3(12.6, 0, -15.7), Vector3(15.4, 1.1, -14.3), null)
	machine("steel_platform", Vector3(-15, 0, -15.5), Vector3(3, 4, 3))
	_block(Vector3(-16.5, 0, -17), Vector3(-13.5, 4, -14), null)
	machine("control_panel", Vector3(-4.5, 0, -48.8), Vector3(1.2, 1.8, 1.0))
	_block(Vector3(-5.1, 0, -49.3), Vector3(-3.9, 1.8, -48.3), null)
	_coin(CLIMB[2] + Vector3(0, 0.1, 0))
	_coin(CLIMB[4] + Vector3(0, 0.1, 0))
	for pos in [Vector3(-17.3, 3.0, -16), Vector3(17.3, 3.0, -31.5), Vector3(-17.3, 3.0, -48), Vector3(17.3, 3.0, -44)]:
		_lantern(pos, PI / 2 if pos.x < 0 else -PI / 2)
	light(Vector3(0, 9, -24), WARM, 22, 1.1)
	light(Vector3(0, 9, -42), WARM, 20, 1.0)
	light(Vector3(0, UP + 3, -50), Color("ffd08a"), 8, 1.2)


## Geheimgang hinter der rechten Hallenwand. Von außen nur drei Kerben im Stein, kein
## Prompt: Wer die Randnotiz auf der Grubenkarte kennt, tritt dagegen, und die Stelle bricht ein.
func _build_secret() -> void:
	var x := SECRET_X
	var za := SECRET_Z.x
	var zb := SECRET_Z.y
	secret_door = Node3D.new()
	secret_door.name = "HohleWand"
	add_child(secret_door)
	_block(Vector3(x, 0, zb), Vector3(x + 1.0, SECRET_TOP, za), _wall_mat, true, secret_door)
	# Drei große Kerben mit hell ausgebrochenem Rand, dazu Splitter am Boden und Streiflicht
	# (Paul, 23.12.: Die feinen Kerben waren nicht zu finden).
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.03, 0.025, 0.02)
	dark.roughness = 1.0
	var chipped := StandardMaterial3D.new()
	chipped.albedo_color = Color(0.66, 0.58, 0.45)
	chipped.roughness = 1.0
	var mid_z := (za + zb) / 2
	for i in 3:
		var notch := Node3D.new()
		notch.position = Vector3(x, 1.45, mid_z + (i - 1) * 0.4)
		notch.rotation.x = 0.16
		secret_door.add_child(notch)
		_block(Vector3(-0.02, -0.52, -0.1), Vector3(0.01, 0.52, 0.1), chipped, false, notch)
		_block(Vector3(-0.03, -0.45, -0.05), Vector3(0.01, 0.45, 0.05), dark, false, notch)
	for i in 7:
		var chip := 0.05 + 0.03 * (i % 3)
		var at := Vector3(x - 0.15 - 0.12 * (i % 4), 0, mid_z - 0.6 + i * 0.2)
		_block(at, at + Vector3(chip, chip * 0.7, chip * 1.3), chipped, false, secret_door)
	light(Vector3(x - 1.3, 2.7, mid_z), WARM, 4.5, 0.8)
	var target := HollowWall.new()
	target.position = Vector3(x - 0.1, 0.5, (za + zb) / 2)
	target.add_to_group("kick_target")
	target.add_to_group("blast_target")
	target.broken.connect(func(_from: Vector3) -> void: _break_secret())
	secret_door.add_child(target)
	# Niedriger Gang, dahinter eine alte Kammer
	var room := SECRET_ROOM
	var x1 := room.position.x
	_block(Vector3(x + 1, -1, zb), Vector3(x1, 0, za), _floor_mat)
	_block(Vector3(x + 1, SECRET_TOP, zb - 0.5), Vector3(x1 - 1, SECRET_TOP + 1, za + 0.5), _rock_mat)
	for z in [za + 0.25, zb - 0.25]:
		_block(Vector3(x + 1, -1, z - 0.25), Vector3(x1 - 1, SECRET_TOP, z + 0.25), _rock_mat)
	_room(x1, room.end.x, room.end.z, room.position.z, 0, room.size.y, {"w": [[za, zb, 0, SECRET_TOP]]})
	var mid := room.get_center()
	prop("ruins/statue_head", Vector3(room.end.x - 1.3, 0, mid.z), 2.0, -PI / 2)
	_block(Vector3(room.end.x - 2.1, 0, mid.z - 0.8), Vector3(room.end.x - 0.5, 1.9, mid.z + 0.8), null)
	for i in 12:
		var a := TAU * i / 12.0
		_coin(Vector3(mid.x - 0.6 + cos(a) * 1.9, 0, mid.z + sin(a) * 1.9))
	_paper(Vector3(mid.x - 0.6, 0.02, mid.z), 0.4)
	_note_area(Vector3(mid.x - 0.6, 0, mid.z), "cf_secret")
	_lantern(Vector3(mid.x, 2.2, room.position.z + 0.25), 0)
	light(Vector3(mid.x, 2.8, mid.z), WARM, 7, 1.0)


func _break_secret() -> void:
	if GameState.has_flag("cf_secret_open"):
		return
	GameState.set_flag("cf_secret_open")
	var at := secret_door.get_child(0) as Node3D
	var center := at.global_position
	secret_door.queue_free()
	sound(center, STONE, 4.0)
	sound(center, preload("res://assets/music/sounds/rumble.wav"), -4.0)
	# Brocken fallen in den Gang; sie halten den Spieler nicht auf und verschwinden bald.
	for i in 16:
		var size := Vector3(rng.randf_range(0.25, 0.6), rng.randf_range(0.2, 0.5), rng.randf_range(0.25, 0.6))
		var rock := RigidBody3D.new()
		rock.collision_layer = 0
		rock.collision_mask = 1
		rock.position = center + Vector3(rng.randf_range(-0.2, 0.3), rng.randf_range(-1.0, 1.0), rng.randf_range(-0.8, 0.8))
		var mesh := MeshInstance3D.new()
		var cube := BoxMesh.new()
		cube.size = size
		mesh.mesh = cube
		mesh.material_override = _stone("wall", 7.0, Vector3(0.74, 0.69, 0.62), 0.0, true)
		rock.add_child(mesh)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		rock.add_child(shape)
		add_child(rock)
		rock.linear_velocity = Vector3(rng.randf_range(1.0, 4.0), rng.randf_range(0.0, 2.0), rng.randf_range(-1.0, 1.0))
		rock.angular_velocity = Vector3(rng.randf_range(-4, 4), rng.randf_range(-4, 4), rng.randf_range(-4, 4))
		get_tree().create_timer(12.0, false).timeout.connect(rock.queue_free)
	GameState.flash_event("Die Wand war hohl! Der Kapitän hatte recht.", 3.0)


func _build_well_room() -> void:
	# Erste Leiter: vom Hallenboden hinunter auf den Zwischenboden (y -7).
	var mid := MID_ROOM
	_block(Vector3(mid.position.x, mid.position.y - 1, mid.position.z), Vector3(mid.end.x, mid.position.y, HOLE_2.position.y), _floor_mat)
	_block(Vector3(mid.position.x, mid.position.y - 1, HOLE_2.end.y), Vector3(mid.end.x, mid.position.y, mid.end.z), _floor_mat)
	_block(Vector3(mid.position.x, mid.position.y - 1, HOLE_2.position.y), Vector3(HOLE_2.position.x, mid.position.y, HOLE_2.end.y), _floor_mat)
	_block(Vector3(HOLE_2.end.x, mid.position.y - 1, HOLE_2.position.y), Vector3(mid.end.x, mid.position.y, HOLE_2.end.y), _floor_mat)
	_wall_z(mid.end.z + 0.5, mid.position.x - 1, mid.end.x + 1, mid.position.y - 1, -1)
	_wall_z(mid.position.z - 0.5, mid.position.x - 1, mid.end.x + 1, mid.position.y - 1, -1)
	_wall_x(mid.position.x - 0.5, mid.end.z, mid.position.z, mid.position.y - 1, -1)
	_wall_x(mid.end.x + 0.5, mid.end.z, mid.position.z, mid.position.y - 1, -1)
	_ladder(Vector3(-12.5, mid.position.y, -24.75), -mid.position.y, PI)
	# Geländer um das zweite Loch, an der Leiterseite (z -30) offen
	var h2 := HOLE_2
	_block(Vector3(h2.position.x - 0.1, mid.position.y, h2.end.y - 0.1), Vector3(h2.end.x + 0.1, mid.position.y + 1.0, h2.end.y + 0.1), _iron_mat)
	_block(Vector3(h2.position.x - 0.1, mid.position.y, h2.position.y), Vector3(h2.position.x + 0.1, mid.position.y + 1.0, h2.end.y), _iron_mat)
	_block(Vector3(h2.end.x - 0.1, mid.position.y, h2.position.y), Vector3(h2.end.x + 0.1, mid.position.y + 1.0, h2.end.y), _iron_mat)
	machine("pipe_wall", Vector3(mid.end.x - 0.6, mid.position.y, -24), Vector3(4, 5.5, 1.0), -PI / 2)
	_coin(Vector3(-15, mid.position.y, -21.5))
	_lantern(Vector3(mid.position.x + 0.3, mid.position.y + 2.3, -25), PI / 2)
	light(Vector3(-12, mid.position.y + 4, -26), WARM, 8, 0.8)
	# Zweite Leiter: vom Zwischenboden in den Brunnenraum (y -14).
	var r := WELL_ROOM
	var x0 := r.position.x
	var x1 := r.end.x
	var z_lo := r.position.z
	var z_hi := r.end.z
	_block(Vector3(x0, r.position.y - 1, z_lo), Vector3(x1, r.position.y, z_hi), _floor_mat)
	_wall_z(z_hi + 0.5, x0 - 1, x1 + 1, r.position.y - 1, mid.position.y - 1)
	_wall_z(z_lo - 0.5, x0 - 1, x1 + 1, r.position.y - 1, mid.position.y - 1)
	_wall_x(x0 - 0.5, z_hi, z_lo, r.position.y - 1, mid.position.y - 1)
	_wall_x(x1 + 0.5, z_hi, z_lo, r.position.y - 1, mid.position.y - 1)
	_block(Vector3(x0 - 1, mid.position.y - 1, z_lo - 1), Vector3(x1 + 1, mid.position.y - 0.99, z_hi + 1), null, false)
	# Decke außerhalb des Zwischenbodens
	_block(Vector3(mid.end.x, mid.position.y - 1, z_lo - 1), Vector3(x1 + 1, mid.position.y, z_hi + 1), _rock_mat)
	_block(Vector3(x0 - 1, mid.position.y - 1, z_lo - 1), Vector3(mid.position.x, mid.position.y, z_hi + 1), _rock_mat)
	_block(Vector3(mid.position.x, mid.position.y - 1, z_lo - 1), Vector3(mid.end.x, mid.position.y, mid.position.z), _rock_mat)
	_ladder(Vector3(h2.get_center().x, r.position.y, h2.position.y + 0.25), mid.position.y - r.position.y, PI)
	var well := BRUNNEN.instantiate() as Node3D
	well.position = Vector3(-17.5, r.position.y, -29.5)
	add_child(well)
	_jewel(Vector3(-7.5, r.position.y, -32.0), "jewel_cf_1", true)
	machine("workbench", Vector3(-18.9, r.position.y, -22.2), Vector3(2.2, 1.0, 1.0), PI / 2)
	_block(Vector3(-19.5, r.position.y, -23.3), Vector3(-18.3, r.position.y + 1.0, -21.1), null)
	_paper(Vector3(-18.8, r.position.y + 1.06, -22.0), 0.4)
	_note_area(Vector3(-17.5, r.position.y, -22.2), "cf_foreman", Vector3(3, 2.5, 3))
	_lantern(Vector3(x1 - 0.3, r.position.y + 2.3, -27), -PI / 2)
	light(Vector3(-13, r.position.y + 4, -27), Color("9fe7ff"), 10, 0.9)
	light(Vector3(-18, r.position.y + 2.5, -23), WARM, 5, 0.8)


# ---------- Bau: die große Maschinenhalle ----------

func _build_big_hall() -> void:
	var x := BIG_X
	var z0 := BIG_Z.x
	var z1 := BIG_Z.y
	# Sichtbar sind Mauern, Bögen und Gewölbe aus Blender (_build_shells); hier nur Deckel und Pfeiler.
	_block(Vector3(-OUT_X, BIG_TOP, z1 - 8), Vector3(OUT_X, BIG_TOP + 1, z0), null)
	for a: Array in ARCHES:
		for side in [-1, 1]:
			_block(Vector3(side * (x - 4.8), a[1], a[0] - 1.7), Vector3(side * x, SPRING, a[0] + 1.7), null)
	# Der Gang zum Pass durchbricht die Rückwand im Aufzugsturm
	_wall_z(z1 - 0.5, -5, 5, UP - 1, UP + LIFT_RISE + 8, [[-2.5, 2.5, UP + LIFT_RISE, UP + LIFT_RISE + 5.4]])
	# Laufkräne quer durch die Halle, mit Haken
	for zc in [-70.0, -123.0, -185.0]:
		for dz in [-1.1, 1.1]:
			_block(Vector3(-x + 3, CRANE_Y, zc + dz - 0.25), Vector3(x - 3, CRANE_Y + 1.1, zc + dz + 0.25), _iron_mat, false)
		var cx := -16.0 if zc < -100.0 else 18.0
		_block(Vector3(cx - 2, CRANE_Y - 0.6, zc - 1.6), Vector3(cx + 2, CRANE_Y + 1.6, zc + 1.6), _iron_mat, false)
		var hook := Node3D.new()
		hook.position = Vector3(cx, CRANE_Y - 0.6, zc)
		add_child(hook)
		var model := (load(FACTORY % "crane_hook") as PackedScene).instantiate() as Node3D
		hook.add_child(model)
		_fit_hanging(model, 9.0)
	# Hallenlampen im Raster, damit man die ganze Halle überblickt
	for lz in range(-62, -230, -21):
		for lx in [-36.0, -14.0, 14.0, 36.0]:
			light(Vector3(lx, UP + 14, lz), Color(1.0, 0.86, 0.68), 28, 1.5)
	# Dampfrohre an den Pfeilern entlang
	for side in [-1, 1]:
		for r: Array in [[0.38, 16.5, 42.7], [0.2, 15.7, 42.9]]:
			var pipe := MeshInstance3D.new()
			var tube := CylinderMesh.new()
			tube.top_radius = r[0]
			tube.bottom_radius = r[0]
			tube.height = z0 - z1 - 6.0
			tube.radial_segments = 14
			pipe.mesh = tube
			pipe.material_override = _stone("iron", 2.5, RUST, 0.45)
			pipe.position = Vector3(side * r[2], r[1], (z0 + z1) / 2)
			pipe.rotation.x = PI / 2
			add_child(pipe)


func _build_belt_zone() -> void:
	var z0 := BIG_Z.x
	var x := BIG_X
	# Steinboden am Anfang, Sockel unter dem Startpodest, dahinter Treibsand über die ganze Breite
	_block(Vector3(-OUT_X, -1, SAND_Z.x), Vector3(OUT_X, 0, z0), _floor_mat)
	_block(Vector3(-3, 0, -56), Vector3(3, UP - 0.3, z0), _wall_mat)
	_block(Vector3(-3.1, UP - 0.3, -56.1), Vector3(3.1, UP, z0), _floor_mat)
	_ladder(Vector3(-1.8, 0, -56.25), UP, 0)
	var sand_len := SAND_Z.x - SAND_Z.y
	var belt_sand := _block(Vector3(-OUT_X, -1, SAND_Z.y), Vector3(OUT_X, 0, SAND_Z.x), null)
	belt_sand.add_to_group("quicksand_floor", true)
	var sand := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2 * OUT_X, sand_len)
	sand.mesh = plane
	var smat := _sand_material()
	sand.material_override = smat
	sand.position = Vector3(0, 0.0, (SAND_Z.x + SAND_Z.y) / 2)
	add_child(sand)
	var area := Area3D.new()
	area.set_script(Quicksand)
	area.name = "TreibsandFoerderhalle"
	add_child(area)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2 * OUT_X, 2.0, sand_len)
	shape.shape = box
	area.position = Vector3(0, 0.6, (SAND_Z.x + SAND_Z.y) / 2)
	area.add_child(shape)
	# Steine im Sand zurück zur Leiter
	for z: float in STEPPING:
		var stone := StaticBody3D.new()
		stone.position = Vector3(-7 + (0.8 if int(z) % 2 == 0 else -0.6), 0.35 - 0.5, z)
		var col := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.85
		cyl.height = 1.0
		col.shape = cyl
		stone.add_child(col)
		var mesh := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.85
		cm.bottom_radius = 1.0
		cm.height = 1.0
		mesh.mesh = cm
		mesh.material_override = _floor_mat
		stone.add_child(mesh)
		add_child(stone)
	# Förderbänder mit Rastpodest dazwischen
	for belt: Array in BELTS:
		var a: float = belt[0]
		var b: float = belt[1]
		var surface := StaticBody3D.new()
		surface.name = "Foerderband"
		surface.position = Vector3(0, UP - 0.25, (a + b) / 2)
		var bshape := CollisionShape3D.new()
		var bbox := BoxShape3D.new()
		bbox.size = Vector3(3, 0.5, absf(a - b))
		bshape.shape = bbox
		surface.add_child(bshape)
		var stripe := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(2.7, absf(a - b))
		quad.orientation = PlaneMesh.FACE_Y
		stripe.mesh = quad
		var mat := _belt_mat.duplicate() as ShaderMaterial
		mat.set_shader_parameter("speed", belt[2])
		stripe.material_override = mat
		stripe.position = Vector3(0, 0.27, 0)
		surface.add_child(stripe)
		add_child(surface)
		belt_mats.append(mat)
		belts.append(surface)
		machine("conveyor_belt", Vector3(0, UP - 1.3, (a + b) / 2), Vector3(3.3, 1.3, absf(a - b)), 0)
		var n := int(absf(a - b) / 5.0)
		for i in n + 1:
			var z := a - i * absf(a - b) / n
			for sx in [-1.3, 1.3]:
				_block(Vector3(sx - 0.2, 0, z - 0.2), Vector3(sx + 0.2, UP - 1.2, z + 0.2), _iron_mat, false)
	_iron_tower(Vector3(0, 0, -78), 2.0, 0, UP)
	belt_lever = _lever(Vector3(-1.65, UP, -79.6), 0)
	# Stampfer
	for s: Array in STAMPS:
		var z: float = s[0]
		for sx in [-2.0, 2.0]:
			_block(Vector3(sx - 0.3, 0, z - 0.4), Vector3(sx + 0.3, UP + 5.4, z + 0.4), _iron_mat)
		_block(Vector3(-2.3, UP + 5.0, z - 0.5), Vector3(2.3, UP + 5.8, z + 0.5), _iron_mat, false)
		var hammer := Node3D.new()
		hammer.name = "Stampfer"
		hammer.position = Vector3(0, UP + 3.4, z)
		add_child(hammer)
		var head := MeshInstance3D.new()
		var cube := BoxMesh.new()
		cube.size = Vector3(2.8, 1.1, 1.8)
		head.mesh = cube
		head.position.y = 0.55
		head.material_override = _stone("iron", 2.8, RUST, 0.35, true)
		hammer.add_child(head)
		var rod := MeshInstance3D.new()
		var rc := CylinderMesh.new()
		rc.top_radius = 0.18
		rc.bottom_radius = 0.18
		rc.height = 3.0
		rod.mesh = rc
		rod.position.y = 2.6
		rod.material_override = _iron_moving
		hammer.add_child(rod)
		stamps.append(hammer)
		_lamp_mesh(Vector3(-2.0, UP + 5.9, z), Color(1.0, 0.55, 0.15), 0.16)
	# Maschinen auf Sockeln im Sand: Sandsilos, Pressen, Generatoren
	for spot: Array in [[Vector3(-14, 0, -66), "sand_hopper", Vector3(3, 6, 3)], [Vector3(14, 0, -90), "sand_hopper", Vector3(3, 6, 3)],
			[Vector3(14, 0, -68), "stamp_press", Vector3(3, 5, 2.4)], [Vector3(-26, 0, -84), "generator", Vector3(5, 4.5, 4)],
			[Vector3(28, 0, -62), "gear_machine", Vector3(5, 4, 3)], [Vector3(-34, 0, -62), "stamp_press", Vector3(3.4, 6, 2.6)],
			[Vector3(34, 0, -94), "steam_boiler", Vector3(6, 4, 3.4)], [Vector3(-38, 0, -98), "sand_hopper", Vector3(3, 6, 3)]]:
		var at: Vector3 = spot[0]
		var size: Vector3 = spot[2]
		_block(at + Vector3(-size.x / 2 - 0.6, -1, -size.z / 2 - 0.6), at + Vector3(size.x / 2 + 0.6, 0.4, size.z / 2 + 0.6), _floor_mat)
		machine(spot[1], at + Vector3(0, 0.4, 0), size, rng.randf_range(-0.4, 0.4) + (PI / 2 if at.x > 0 else -PI / 2), spot[1] in ["sand_hopper", "stamp_press"])
		if spot[1] == "sand_hopper":
			_sand_fall(at + Vector3(0, 2.4, 0), 2.4)
	# Ende des Bandes: Damm über die ganze Breite
	_block(Vector3(-OUT_X, -14, -108), Vector3(OUT_X, UP - 0.35, SAND_Z.y), _wall_mat)
	_block(Vector3(-OUT_X, UP - 0.35, -108.15), Vector3(OUT_X, UP, SAND_Z.y + 0.15), _floor_mat)
	_coin(Vector3(0, UP, -78))
	_coin(Vector3(-7, 0.35, -82))
	for z in [-62.0, -80.0, -98.0]:
		light(Vector3(0, UP + 7, z), WARM, 18, 1.0)
		light(Vector3(-28, UP + 6, z - 6), WARM, 16, 0.8)
		light(Vector3(28, UP + 6, z + 4), WARM, 16, 0.8)
	for z in [-67.0, -85.0, -94.0]:
		_lantern(Vector3(-wall_at(-1, z) + 0.2, 4.0, z), PI / 2)
		_lantern(Vector3(wall_at(1, z - 5) - 0.2, 4.0, z - 5), -PI / 2)


## Heller, trockener Sand statt des nassen Lehms aus Level 4.
func _sand_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SAND_SHADER
	mat.set_shader_parameter("mud_dark", Color(0.47, 0.37, 0.24))
	mat.set_shader_parameter("mud_light", Color(0.74, 0.62, 0.43))
	mat.set_shader_parameter("water_tint", Color(0.4, 0.31, 0.2))
	mat.set_shader_parameter("scale", 0.42)
	return mat


func _sand_fall(at: Vector3, height: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 60
	p.lifetime = 0.9
	p.position = at
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.DOWN
	pm.spread = 6.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3(0, -6, 0)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.25
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.18, 0.4)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.62, 0.5, 0.3, 0.8)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = mat
	p.draw_pass_1 = quad
	p.visibility_aabb = AABB(Vector3(-1, -height - 1, -1), Vector3(2, height + 2, 2))
	add_child(p)
	return p


func _build_chasm() -> void:
	var x := BIG_X
	# Glutgrube über die ganze Hallenbreite
	var glow := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2 * OUT_X, CHASM_Z.x - CHASM_Z.y)
	glow.mesh = plane
	var mat := ShaderMaterial.new()
	mat.shader = LAVA_SHADER
	glow.material_override = mat
	glow.position = Vector3(0, -10, (CHASM_Z.x + CHASM_Z.y) / 2)
	add_child(glow)
	for z in [-114.0, -126.0, -138.0, -152.0]:
		for gx in [-24.0, 0.0, 24.0]:
			light(Vector3(gx, -6, z), Color(1.0, 0.42, 0.12), 18, 2.0)
	# Felssäulen (Optik aus Blender) mit Steinplatten
	for isl: Vector2 in ISLANDS:
		_block(Vector3(-2, -14, isl.y), Vector3(2, UP, isl.x), null)
		_block(Vector3(-2.2, UP - 0.3, isl.y - 0.2), Vector3(2.2, UP + 0.05, isl.x + 0.2), _floor_mat)
	# Landeplatz und schmaler Steg mit den Kranlasten
	_block(Vector3(-4, -14, LANDING_Z.y), Vector3(4, UP - 0.3, LANDING_Z.x), null)
	_block(Vector3(-4.1, UP - 0.3, LANDING_Z.y), Vector3(4.1, UP, LANDING_Z.x + 0.1), _floor_mat)
	_block(Vector3(-CATWALK_HALF, UP - 0.5, CHASM_Z.y), Vector3(CATWALK_HALF, UP, LANDING_Z.y), _iron_mat)
	for z in range(int(LANDING_Z.y), int(CHASM_Z.y), -4):
		_block(Vector3(-0.3, -14, z - 0.3), Vector3(0.3, UP - 0.5, z + 0.3), _iron_mat, false)
	# Kranbahn über der Grube
	load_lever = _lever(Vector3(2.0, UP, -161.4), PI / 2)
	_block(Vector3(-0.35, CHAIN_TOP, LANDING_Z.x), Vector3(0.35, CHAIN_TOP + 0.7, CHASM_Z.x), _iron_mat, false)
	for z in [CHASM_Z.x, LANDING_Z.x]:
		_block(Vector3(-wall_at(-1, z), CHAIN_TOP, z - 0.4), Vector3(wall_at(1, z), CHAIN_TOP + 0.7, z + 0.4), _iron_mat, false)
	for z: float in CHAINS:
		var vine := Node3D.new()
		vine.name = "Kette"
		vine.position = Vector3(0, CHAIN_TOP, z)
		vine.add_child(_chain_mesh(CHAIN_TOP - (UP + 0.9)))
		vine.set_script(Vine)
		vine.set("min_swing_speed", CHAIN_SWING)
		vine.set("max_swing_speed", CHAIN_SWING)
		vine.set("max_angle_deg", 55.0)
		vine.set("note_id", "")
		add_child(vine)
	_coin(Vector3(0, UP, -118.5))
	_coin(Vector3(0, UP, -130.5))
	light(Vector3(0, UP + 4, -143), WARM, 10, 1.0)


## Dünne Eisenkette aus einzelnen Gliedern, hängt `length` lang vom Ursprung nach unten.
## Alles in einem Mesh; unten ein größerer Ring zum Festhalten.
func _chain_mesh(length: float) -> MeshInstance3D:
	var link := TorusMesh.new()
	link.inner_radius = 0.05
	link.outer_radius = 0.1
	link.rings = 10
	link.ring_segments = 6
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pitch := 0.21
	var ring := 0.32
	var n := int((length - ring) / pitch)
	for i in n:
		# Glied hochkant stellen, in die Länge ziehen, jedes zweite um 90 Grad gedreht
		var basis := Basis(Vector3.UP, PI / 2 * (i % 2)) * Basis.from_scale(Vector3(1, 1.45, 1)) * Basis(Vector3.RIGHT, PI / 2)
		st.append_from(link, 0, Transform3D(basis, Vector3(0, -(i + 0.5) * pitch, 0)))
	var grip := Basis.from_scale(Vector3.ONE * (ring / 0.2)) * Basis(Vector3.RIGHT, PI / 2)
	st.append_from(link, 0, Transform3D(grip, Vector3(0, -length + ring / 2, 0)))
	var mesh := MeshInstance3D.new()
	mesh.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.62, 0.56, 0.5)
	mat.metallic = 0.7
	mat.roughness = 0.5
	mesh.material_override = mat
	return mesh


## Kranhaken-Modell so skalieren, dass es `length` lang von seinem Knoten nach unten hängt.
func _fit_hanging(model: Node3D, length: float) -> void:
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var part := _relative(mesh, model) * mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	var s := length / maxf(box.size.y, 0.01)
	model.scale = Vector3(s * 1.6, s, s * 1.6)
	model.position = -Vector3(box.get_center().x * s * 1.6, box.end.y * s, box.get_center().z * s * 1.6)


# ---------- Kranlasten über dem Steg ----------

func _build_pendulums() -> void:
	for p: Array in PENDULUMS:
		var pivot := Node3D.new()
		pivot.name = "Kranlast"
		pivot.position = Vector3(0, PENDULUM_TOP, p[0])
		add_child(pivot)
		var rope := MeshInstance3D.new()
		var rc := CylinderMesh.new()
		rc.top_radius = 0.06
		rc.bottom_radius = 0.06
		rc.height = PENDULUM_LEN
		rope.mesh = rc
		rope.material_override = _iron_moving
		rope.position.y = -PENDULUM_LEN / 2
		pivot.add_child(rope)
		var load_mesh := MeshInstance3D.new()
		var cube := BoxMesh.new()
		cube.size = Vector3(1.6, 1.5, 1.6)
		load_mesh.mesh = cube
		var lmat := _stone("iron", 2.2, RUST, 0.35, true)
		load_mesh.material_override = lmat
		load_mesh.position.y = -PENDULUM_LEN - 0.75
		pivot.add_child(load_mesh)
		pendulums.append(pivot)
	_block(Vector3(-8, PENDULUM_TOP, PENDULUMS[0][0] - 0.3), Vector3(8, PENDULUM_TOP + 0.6, PENDULUMS[0][0] + 0.3), _iron_mat, false)
	_block(Vector3(-8, PENDULUM_TOP, PENDULUMS[1][0] - 0.3), Vector3(8, PENDULUM_TOP + 0.6, PENDULUMS[1][0] + 0.3), _iron_mat, false)


## Auslenkung der Kranlast i zur Zeit t (Bogenmaß, um die z-Achse).
func pendulum_angle(i: int, t: float) -> float:
	return PENDULUM_SWING * sin(TAU * t / PENDULUM_PERIOD + PENDULUMS[i][1] + _load_shift[i])


func _update_pendulums() -> void:
	for i in pendulums.size():
		var pivot := pendulums[i]
		var a := pendulum_angle(i, clock) if loads_free[i] else PENDULUM_SWING
		pivot.rotation.z = a
		if _stamp_hit_lock > 0.0:
			continue
		var bottom := pivot.global_position + Vector3(sin(a) * (PENDULUM_LEN + 0.75), -cos(a) * (PENDULUM_LEN + 0.75), 0)
		var rel := player.global_position - bottom
		if absf(rel.x) < 1.2 and absf(rel.z) < 1.1 and rel.y > -2.4 and rel.y < 0.8:
			if player.is_dodging():
				continue
			_stamp_hit_lock = 1.5
			sound(bottom, STONE, -2.0)
			if GameState.try_block(player, bottom):
				continue
			# In Schwungrichtung nach links oder rechts vom Steg geschleudert. Das Leben kostet
			# erst der Sturz in die Glut (_check_progress), sonst wären es zwei für einen Treffer.
			var side := signf(pendulum_angle(i, clock + 0.02) - a)
			sound(player.global_position, CRY, 2.0)
			GameState.flash_event("Von der Kranlast getroffen!", 1.5)
			player.knock_down(Vector3(side * 10.0, 0, 0))
			player.velocity.y = 3.5


# ---------- Bau: Maschinenboden hinter der Grube ----------

## Geländer aus Pfosten und zwei Holmen, davor eine unsichtbare Sperre.
func _railing(x0: float, x1: float, z: float) -> void:
	_block(Vector3(x0, UP, z - 0.15), Vector3(x1, UP + 1.0, z + 0.15), null)
	for y in [0.55, 1.0]:
		_block(Vector3(x0, UP + y - 0.05, z - 0.05), Vector3(x1, UP + y + 0.05, z + 0.05), _iron_mat, false)
	var n := int((x1 - x0) / 2.5)
	for i in n + 1:
		var px := lerpf(x0 + 0.1, x1 - 0.1, float(i) / n)
		_block(Vector3(px - 0.08, UP, z - 0.08), Vector3(px + 0.08, UP + 1.1, z + 0.08), _iron_mat, false)


func _build_hub() -> void:
	var x := BIG_X
	var z0 := CHASM_Z.y
	var z1 := BIG_Z.y
	_block(Vector3(-OUT_X, UP - 1, SAND_POOL.end.y), Vector3(OUT_X, UP, z0), _floor_mat)
	_block(Vector3(-OUT_X, UP - 1, z1), Vector3(SAND_POOL.position.x, UP, SAND_POOL.end.y), _floor_mat)
	_block(Vector3(-40, UP - 1, z1 - 6), Vector3(-5, UP, z1), _floor_mat)
	_block(Vector3(-OUT_X, -14, z1), Vector3(OUT_X, UP - 1, z0), null)
	# Geländer am Rand der Grube, außer am Steg
	_railing(-x - 1.0, -CATWALK_HALF - 0.1, z0)
	_railing(CATWALK_HALF + 0.1, x + 1.0, z0)
	_board(Vector3(-x + 0.3, UP + 6.4, -180), PI / 2, "ZAHNRADWERK", 1.1)
	_board(Vector3(x - 0.3, UP + 7.2, -180), -PI / 2, "KESSELHAUS", 1.1)
	_board(Vector3(27, UP + 6.4, z1 + 0.3), 0, "SANDSCHLEUSE", 1.1)
	_board(Vector3(-x + 0.3, UP + 5.6, (DEAD_Z.x + DEAD_Z.y) / 2), PI / 2, "LAGER", 0.7)
	machine("generator", Vector3(-16, UP, -170), Vector3(5, 4.2, 4), PI / 2)
	_block(Vector3(-18.5, UP, -172.5), Vector3(-13.5, UP + 4.0, -167.5), null)
	machine("generator", Vector3(16, UP, -195), Vector3(5, 4.2, 4), -PI / 2)
	_block(Vector3(13.5, UP, -197.5), Vector3(18.5, UP + 4.0, -192.5), null)
	machine("stamp_press", Vector3(-18, UP, -200), Vector3(3.4, 6, 2.6), PI / 2, true)
	_block(Vector3(-19.5, UP, -201.5), Vector3(-16.5, UP + 6, -198.5), null)
	machine("freight_elevator", Vector3(-30, UP, -224), Vector3(4, 5, 4), 0, true)
	_block(Vector3(-32, UP, -226), Vector3(-28, UP + 5, -222), null)
	machine("workbench", Vector3(10, UP, -166), Vector3(2.6, 1.2, 1.2), PI)
	_block(Vector3(8.6, UP, -166.7), Vector3(11.4, UP + 1.1, -165.3), null)
	machine("conveyor_belt", Vector3(-8, UP, -192), Vector3(2.4, 1.2, 12), 0)
	_block(Vector3(-9.2, UP, -198), Vector3(-6.8, UP + 1.1, -186), null)
	for pos in [Vector3(-x + 0.2, UP + 3, -166.5), Vector3(x - 0.2, UP + 3, -174), Vector3(-x + 0.2, UP + 3, -208), Vector3(x - 0.2, UP + 3, -210), Vector3(-wall_at(-1, -223) + 0.2, UP + 3, -223)]:
		_lantern(pos, PI / 2 if pos.x < 0 else -PI / 2)
	for z in [-168.0, -198.0, -222.0]:
		light(Vector3(0, UP + 9, z), WARM, 24, 1.1)


func _build_gear_area() -> void:
	machine("gear_machine", GEAR_MACHINE, Vector3(5, 4, 3.2), PI / 2)
	_block(GEAR_MACHINE + Vector3(-1.6, 0, -2.5), GEAR_MACHINE + Vector3(1.6, 3.6, 2.5), null)
	# Leere Stelle: Hier gehört das Zahnrad hin. Läuft es, dreht es sich.
	gear_wheel = _gear_mesh(GEAR_RADIUS)
	gear_wheel.position = GEAR_MACHINE + Vector3(1.75, 2.0, 0)
	gear_wheel.rotation.y = PI / 2
	gear_wheel.hide()
	_sign(GEAR_MACHINE + Vector3(1.8, 4.6, 0), PI / 2, "ZAHNRAD FEHLT", 40)
	# Kletterweg hinauf zum Regal an der Wand
	for step: Vector3 in GEAR_ROUTE:
		_iron_tower(step, 1.2, UP, step.y)
	var mover := AnimatableBody3D.new()
	mover.set_script(FloatingPlatform)
	mover.position = GEAR_MOVER
	mover.set("bob_height", 0.0)
	mover.set("travel", GEAR_MOVER_TRAVEL)
	mover.set("travel_period", 8.0)
	var mcol := CollisionShape3D.new()
	var mbox := BoxShape3D.new()
	mbox.size = Vector3(2.4, 0.4, 2.4)
	mcol.shape = mbox
	mcol.position.y = -0.2
	mover.add_child(mcol)
	var mmesh := MeshInstance3D.new()
	var mcube := BoxMesh.new()
	mcube.size = Vector3(2.4, 0.4, 2.4)
	mmesh.mesh = mcube
	mmesh.material_override = _iron_moving
	mmesh.position.y = -0.2
	mover.add_child(mmesh)
	add_child(mover)
	for step: Vector3 in GEAR_ROUTE_2:
		_iron_tower(step, 1.2, UP, step.y)
	_block(GEAR_SHELF.position, GEAR_SHELF.end, _iron_mat)
	for gx in [GEAR_SHELF.position.x + 0.3, GEAR_SHELF.end.x - 0.3]:
		_block(Vector3(gx - 0.2, UP, GEAR_SHELF.position.z + 0.3), Vector3(gx + 0.2, GEAR_SHELF.position.y, GEAR_SHELF.position.z + 0.7), _iron_mat, false)
	gear_pickup = _gear_mesh(GEAR_RADIUS)
	gear_pickup.position = GEAR_SPOT + Vector3.UP * 0.9
	light(GEAR_SPOT + Vector3.UP * 2, Color(1.0, 0.8, 0.45), 5, 1.0)
	_coin(GEAR_ROUTE[2] + Vector3(0, 0.1, 0))
	_coin(GEAR_ROUTE_2[0] + Vector3(0, 0.1, 0))
	machine("pipe_wall", Vector3(-BIG_X + 0.7, UP, -194), Vector3(6, 7, 1.2), PI / 2)
	light(Vector3(-36, UP + 9, -180), WARM, 20, 1.1)


func _gear_mesh(radius: float) -> Node3D:
	var holder := Node3D.new()
	add_child(holder)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.52, 0.26)
	mat.metallic = 0.85
	mat.roughness = 0.35
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.3
	disc.mesh = cyl
	disc.rotation.x = PI / 2
	disc.material_override = mat
	holder.add_child(disc)
	for i in 12:
		var tooth := MeshInstance3D.new()
		var tb := BoxMesh.new()
		tb.size = Vector3(0.26 * radius, 0.34 * radius, 0.3)
		tooth.mesh = tb
		var a := TAU * i / 12.0
		tooth.position = Vector3(cos(a), sin(a), 0) * (radius + 0.12 * radius)
		tooth.rotation.z = a + PI / 2
		tooth.material_override = mat
		holder.add_child(tooth)
	return holder


func _build_boiler_area() -> void:
	var boiler := BOILER
	machine("steam_boiler", boiler, Vector3(7, 4.5, 3.6), -PI / 2)
	_block(boiler + Vector3(-1.8, 0, -3.5), boiler + Vector3(1.8, 4.0, 3.5), null)
	machine("pipe_wall", Vector3(BIG_X - 0.7, UP, boiler.z + 9), Vector3(5, 7, 1.2), -PI / 2)
	machine("pipe_wall", Vector3(BIG_X - 0.7, UP, boiler.z - 9), Vector3(5, 7, 1.2), -PI / 2)
	_sign(boiler + Vector3(-1.9, 4.9, 0), -PI / 2, "WERKVORSCHRIFT\nGRÜN AUF · ROT ZU · BLAU AUF", 40)
	gauge = _sign(boiler + Vector3(-1.9, 3.4, 0), -PI / 2, "", 46)
	# Rohr von den Ventilen zum Kessel
	var pipe_mat := _stone("iron", 2.0, RUST, 0.5)
	var vx: float = VALVES[0].pos.x
	_block(Vector3(vx + 0.4, UP + 1.0, VALVES[2].pos.z - 0.3), Vector3(vx + 0.8, UP + 1.4, VALVES[0].pos.z + 0.3), pipe_mat, false)
	_block(Vector3(vx + 0.8, UP + 1.0, boiler.z - 0.2), Vector3(boiler.x - 1.9, UP + 1.4, boiler.z + 0.2), pipe_mat, false)
	for i in VALVES.size():
		var v: Dictionary = VALVES[i]
		var pos: Vector3 = v.pos
		_block(pos + Vector3(-0.2, 0, -0.2), pos + Vector3(0.2, 1.6, 0.2), pipe_mat)
		var wheel := Node3D.new()
		wheel.position = pos + Vector3(-0.32, 1.35, 0)
		add_child(wheel)
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.3
		torus.outer_radius = 0.4
		ring.mesh = torus
		ring.rotation.z = PI / 2
		var vm := StandardMaterial3D.new()
		vm.albedo_color = v.color
		vm.metallic = 0.4
		vm.roughness = 0.4
		ring.material_override = vm
		wheel.add_child(ring)
		var bar := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(0.06, 0.7, 0.08)
		bar.mesh = bb
		bar.material_override = vm
		wheel.add_child(bar)
		valve_wheels.append(wheel)
		_sign(pos + Vector3(-0.3, 2.2, 0), -PI / 2, v.name, 36)
	_update_valves(false)
	for vent: Array in VENTS:
		var node := Node3D.new()
		node.set_script(SteamVent)
		node.set("period", 4.0)
		node.set("phase", vent[1])
		node.set("height", 4.0)
		node.position = vent[0]
		add_child(node)
		var grate := MeshInstance3D.new()
		var gc := CylinderMesh.new()
		gc.top_radius = 0.7
		gc.bottom_radius = 0.75
		gc.height = 0.08
		grate.mesh = gc
		grate.material_override = _iron_mat
		grate.position = vent[0] + Vector3.UP * 0.04
		add_child(grate)
	# James' Münzbeutel (nur wenn er ihn genommen hat)
	coin_bag = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.28
	sphere.height = 0.5
	(coin_bag as MeshInstance3D).mesh = sphere
	var bag_mat := StandardMaterial3D.new()
	bag_mat.albedo_color = Color(0.42, 0.27, 0.14)
	(coin_bag as MeshInstance3D).material_override = bag_mat
	coin_bag.position = boiler + Vector3(1.7, 0.25, 9.5)
	add_child(coin_bag)
	light(Vector3(36, UP + 9, boiler.z), WARM, 20, 1.1)
	light(boiler + Vector3(-2.5, 2, 0), Color(1.0, 0.55, 0.25), 6, 1.0)


func _build_sand_area() -> void:
	var r := SAND_POOL
	sand_body = _block(Vector3(r.position.x, UP - 1, r.position.y), Vector3(r.end.x, UP, r.end.y), null) as StaticBody3D
	sand_body.add_to_group("quicksand_floor", true)
	sand_mesh = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = r.size
	sand_mesh.mesh = plane
	var smat := _sand_material()
	sand_mesh.material_override = smat
	sand_mesh.position = Vector3(r.get_center().x, UP, r.get_center().y)
	add_child(sand_mesh)
	sand_area = Area3D.new()
	sand_area.set_script(Quicksand)
	sand_area.name = "TreibsandSchleuse"
	add_child(sand_area)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(r.size.x, 2.0, r.size.y)
	shape.shape = box
	sand_area.position = Vector3(r.get_center().x, UP + 0.6, r.get_center().y)
	sand_area.add_child(shape)
	# Kisten als Trittsteine im Zickzack bis zum Podest an der Schleuse
	var crate_scene := "res://assets/props/crate_expedition.glb"
	for c: Vector2 in crate_path():
		_block(Vector3(c.x - 0.75, UP - 1, c.y - 0.75), Vector3(c.x + 0.75, UP + 0.6, c.y + 0.75), _iron_mat if not ResourceLoader.exists(crate_scene) else null)
		if ResourceLoader.exists(crate_scene):
			_fitted(load(crate_scene), AABB(Vector3(-0.78, 0, -0.78), Vector3(1.56, 1.6, 1.56)), Vector3(c.x, UP - 1.0, c.y), rng.randf() * 0.4)
	# Podest mit Sandsilo und Kurbel an der Rückwand
	_block(Vector3(SLUICE_DECK.position.x, UP - 1, SLUICE_DECK.position.y), Vector3(SLUICE_DECK.end.x, UP + 0.3, SLUICE_DECK.end.y), _iron_mat)
	var hopper := Vector3(44.5, UP + 0.3, -229.5)
	machine("sand_hopper", hopper, Vector3(4, 7.5, 4), 0, true)
	_block(hopper + Vector3(-2, 0, -2), hopper + Vector3(2, 3.0, 2), null)
	sand_stream = _sand_fall(hopper + Vector3(-1.8, 2.6, 2.2), 2.6)
	sand_stream.emitting = false   # läuft erst nach der Reparatur (_run_sluice)
	sluice_wheel = _gear_mesh(0.45)
	sluice_wheel.position = CRANK_POS + Vector3(0, 1.2, -0.4)
	_block(CRANK_POS + Vector3(-0.2, 0, -0.6), CRANK_POS + Vector3(0.2, 1.2, -0.2), _iron_mat)
	jam_bar = MeshInstance3D.new()
	var bar := CylinderMesh.new()
	bar.top_radius = 0.05
	bar.bottom_radius = 0.05
	bar.height = 1.4
	(jam_bar as MeshInstance3D).mesh = bar
	(jam_bar as MeshInstance3D).material_override = _iron_mat
	jam_bar.position = CRANK_POS + Vector3(0, 1.2, -0.25)
	jam_bar.rotation.z = 0.9
	add_child(jam_bar)
	var path := crate_path()
	_coin(Vector3(path[3].x, UP + 0.6, path[3].y))
	_coin(Vector3(path[8].x, UP + 0.6, path[8].y))
	light(Vector3(r.get_center().x, UP + 8, r.get_center().y), WARM, 22, 1.1)
	light(CRANK_POS + Vector3(0, 2.5, 1), WARM, 6, 0.9)


## Trittkisten im Treibsand, vom Rand der Halle (links vorn) bis zum Podest an der Schleuse.
func crate_path() -> Array[Vector2]:
	var list: Array[Vector2] = []
	var a := Vector2(SAND_POOL.position.x + 1.8, SAND_POOL.end.y - 1.8)
	var b := Vector2(SLUICE_DECK.position.x - 1.6, SLUICE_DECK.end.y - 1.5)
	var n := CRATE_COUNT
	for i in n:
		var t := float(i) / float(n - 1)
		var p := a.lerp(b, t)
		var side := Vector2(-(b - a).y, (b - a).x).normalized()
		p += side * (1.0 if i % 2 == 0 else -1.0) * 0.9
		list.append(p)
	return list


func _build_dead_end() -> void:
	var z_hi := DEAD_Z.x
	var z_lo := DEAD_Z.y
	var x_in := -BIG_X - 1.0
	var x_end := x_in - 18.0
	_room(x_end, x_in, z_hi, z_lo, UP, UP + 4.5, {"e": [[z_hi, z_lo, UP, UP + 4.5]]})
	prop("props/stone_rubble", Vector3(x_end + 1.4, UP, (z_hi + z_lo) / 2), 2.2, 0.4)
	_block(Vector3(x_end, UP, z_lo), Vector3(x_end + 2.4, UP + 2.0, z_hi), null)
	for i in 4:
		_coin(Vector3(x_in - 3.0 - i * 2.5, UP, (z_hi + z_lo) / 2))
	_jewel(Vector3(x_end + 3.3, UP, (z_hi + z_lo) / 2), "jewel_cf_2")
	light(Vector3(x_end + 6, UP + 3.4, (z_hi + z_lo) / 2), WARM, 8, 0.8)


func _build_lift() -> void:
	var r := LIFT_ROOM
	var top := UP + LIFT_RISE
	var x0 := r.position.x
	var x1 := r.end.x
	var z_hi := r.end.y
	var z_lo := r.position.y
	var pz := LIFT_CENTER_Z
	# Aufzugsturm in der Halle: Boden um die Plattform, Wände bis unter die Decke
	_block(Vector3(x0, UP - 1, pz + 3), Vector3(x1, UP, z_hi), _floor_mat)
	_block(Vector3(x0, UP - 1, z_lo), Vector3(x1, UP, pz - 3), _floor_mat)
	_block(Vector3(x0, UP - 1, pz - 3), Vector3(-2.5, UP, pz + 3), _floor_mat)
	_block(Vector3(2.5, UP - 1, pz - 3), Vector3(x1, UP, pz + 3), _floor_mat)
	_block(Vector3(-2.5, UP - 1, pz - 3), Vector3(2.5, UP - 0.45, pz + 3), _floor_mat)
	_block(Vector3(x0 - 0.5, top + 7, z_lo), Vector3(x1 + 0.5, top + 8, z_hi + 0.5), _wall_mat)
	_wall_x(x0 - 0.5, z_hi, z_lo, UP - 1, top + 7)
	_wall_x(x1 + 0.5, z_hi, z_lo, UP - 1, top + 7)
	_wall_z(z_hi + 0.5, x0 - 1, x1 + 1, UP - 1, top + 7, [[-2.5, 2.5, UP, UP + 5.5]])
	# Haupttor mit drei Lampen
	gate = _block(Vector3(-2.5, UP, z_hi + 0.15), Vector3(2.5, UP + 5.5, z_hi + 0.85), null) as StaticBody3D
	gate.name = "Haupttor"
	_gate_home = gate.position.y
	# Fallgitter: Man sieht James dahinter im Aufzug hinauffahren.
	var rust := _stone("iron", 3.0, RUST, 0.4, true)
	for i in 9:
		var bx := -2.36 + i * 0.59
		_block(Vector3(bx - 0.07, -2.75, -0.07), Vector3(bx + 0.07, 2.75, 0.07), rust, false, gate)
	for by in [-2.4, -0.8, 0.8, 2.4]:
		_block(Vector3(-2.5, by - 0.09, -0.12), Vector3(2.5, by + 0.09, 0.12), rust, false, gate)
	for i in 3:
		gate_lamps.append(_lamp_mesh(Vector3(-1.6 + i * 1.6, UP + 6.4, z_hi + 1.1), LAMP_RED, 0.28))
	_board(Vector3(0, UP + 7.9, z_hi + 1.3), 0, "AUFZUG ZUM PASS", 0.62)
	# Galerie oben vor dem Ausgang
	_block(Vector3(x0, top - 0.6, z_lo), Vector3(x1, top, pz - 3.2), _iron_mat)
	lift = AnimatableBody3D.new()
	lift.name = "Aufzug"
	lift.sync_to_physics = true
	lift.position = Vector3(0, UP - 0.2, pz)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.9, 0.4, 5.9)
	col.shape = box
	lift.add_child(col)
	var mesh := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = Vector3(4.9, 0.4, 5.9)
	mesh.mesh = cube
	mesh.material_override = _iron_moving
	lift.add_child(mesh)
	add_child(lift)
	for sx in [-2.35, 2.35]:
		_block(Vector3(sx - 0.08, 0.2, -2.9), Vector3(sx + 0.08, 1.2, 2.9), _iron_moving, true, lift)
		for sz in [-2.8, 2.8]:
			_block(Vector3(sx - 0.12, 0.2, sz - 0.12), Vector3(sx + 0.12, 4.6, sz + 0.12), _iron_moving, false, lift)
	_block(Vector3(-2.5, 4.4, -0.15), Vector3(2.5, 4.7, 0.15), _iron_moving, false, lift)
	_block(Vector3(-0.05, 4.7, -0.05), Vector3(0.05, top + 7 - UP, 0.05), _iron_moving, false, lift)
	var panel := machine("control_panel", Vector3.ZERO, Vector3(0.9, 1.5, 0.8), PI)
	panel.reparent(lift, false)
	panel.position = Vector3(1.4, 0.2, -2.0)
	panel.rotation.y = 0
	light(Vector3(0, UP + 4, pz), WARM, 9, 1.0)
	# Oben: Gang durch die Hallenwand zum Pass mit Portal
	_room(-2.5, 2.5, BIG_Z.y - 1, TOP_Z.y, top, top + 5.5, {"n": [[-2.5, 2.5, top, top + 5.4]]})
	var feather := _red_feather()
	feather.position = Vector3(0.5, top + 0.05, BIG_Z.y - 4)
	light(Vector3(0, top + 3.5, TOP_Z.y + 5), Color(0.75, 0.9, 1.0), 9, 1.4)
	light(Vector3(0, top + 3.5, BIG_Z.y - 3), WARM, 6, 0.8)
	var portal := get_node_or_null("MagicPortal") as Node3D
	if portal:
		portal.position = Vector3(0, top, TOP_Z.y + 3.5)


func _red_feather() -> Node3D:
	var holder := Node3D.new()
	add_child(holder)
	var mesh := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.12, 0.45)
	quad.orientation = PlaneMesh.FACE_Y
	mesh.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.1, 0.08)
	mat.emission_enabled = true
	mat.emission = Color(0.4, 0.02, 0.0)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material_override = mat
	mesh.rotation.y = 0.6
	holder.add_child(mesh)
	return holder
