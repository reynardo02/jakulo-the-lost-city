extends "res://scripts/act1/temple_kit.gd"
## Level „Die Höhlenfabrik“ (Akt 2, nach der Schaltkammer, vor Level 6). Pauls Wünsche vom 23.12.:
## das bisher größte Level, Fabrikgegenstände und Maschinen aus einem Meshy-Set, Plattformen zum
## Klettern, ein Förderband, Treibsand, Ketten zum Schwingen, Gänge mit Maschinen, die James
## sabotiert hat. Wer die Aufgaben löst und den richtigen Weg findet, kommt zu Level 6.
##
## Ablauf (Spielrichtung -z):
## 1. Stollen und Eingangshalle (Boden y 0). James steht kurz oben auf der Galerie und geht.
##    Ein Bodenloch mit Leiter führt hinunter in den Brunnenraum: Trinkbrunnen, Smaragd, Notiz.
##    Danach wieder hinauf. Weiter geht es über Stahlgerüste hinauf zur Galerie (y 6).
## 2. Förderhalle: zwei Förderbänder laufen dem Spieler entgegen, darüber Stampfer im Takt.
##    Wer hinunterfällt, landet im Treibsand und rettet sich über Steine zur Leiter am Anfang.
## 3. Schlucht: drei Kranketten über der Glut, man schwingt sich wie an Lianen hinüber.
## 4. Verteilerhalle mit dem Haupttor und vier Gängen. Drei Werke halten das Tor, alle drei hat
##    James sabotiert: Zahnradwerk (Zahnrad liegt oben, Klettern), Kesselhaus (Ventile verstellt,
##    Dampfstöße), Sandschleuse (Treibsand, Kurbel blockiert). Der vierte Gang ist eine Sackgasse.
## 5. Hinter dem Haupttor der Lastenaufzug hinauf zum Pass, dort das Portal zu Level 6.
##
## Alles wird im Code gebaut (wie die Schaltkammer). Die Szene enthält nur Spieler, Umgebung und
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
const LANTERN := preload("res://scenes/props/wall_lantern.tscn")
const SAND_SHADER := preload("res://assets/cave/quicksand.gdshader")
const STONE := preload("res://assets/music/sounds/stone_hit.wav")
const CHIME := preload("res://assets/music/sounds/coin.wav")
const FACTORY := "res://assets/props/factory/%s.glb"

# ---------- Maße ----------
const UP := 6.0                 # Höhe von Förderband, Schlucht, Verteilerhalle
const HALL_Z := Vector2(-12, -52)
const HALL_X := 18.0
const HALL_TOP := 16.0
const HOLE := Rect2(-14, -25, 3, 3)       # x, z (Ecke mit kleinstem z), Breite, Tiefe
const WELL_ROOM := AABB(Vector3(-18, -7, -32), Vector3(10, 6, 12))
const CLIMB := [Vector3(9, 1, -30), Vector3(9, 2, -33.3), Vector3(8.5, 3, -36.6), Vector3(7, 4, -39.9), Vector3(4.8, 5, -43.0)]
const BELT_HALL_Z := Vector2(-52, -146)
const BELT_HALF := 10.0
const SAND_Z := Vector2(-59, -102)
const BELTS := [[-56.0, -76.0, 2.8], [-80.0, -102.0, 3.3]]   # z0, z1, Tempo (m/s, Richtung +z)
const STAMPS := [[-64.0, 0.0], [-71.0, 1.5], [-87.0, 0.6], [-95.0, 2.1]]   # z, Phase (s)
const STAMP_PERIOD := 3.0
const STEPPING := [-61.0, -64.5, -68.0, -71.5, -75.0, -78.5, -82.0, -85.5, -89.0, -92.5, -96.0, -99.5]
const CHASM_Z := Vector2(-108, -140.5)
const CHAINS := [-112.0, -124.5, -136.5]
const ISLANDS := [Vector2(-116.5, -120.5), Vector2(-128.5, -132.5)]
const CHAIN_TOP := 14.5
const HUB_Z := Vector2(-146, -178)
const HUB_X := 16.0
const HUB_TOP := 20.0
const GEAR_ROOM := Rect2(-46, -174, 20, 24)
const BOILER_ROOM := Rect2(26, -174, 20, 24)
const SAND_ROOM := Rect2(4, -212, 22, 22)
const DEAD_END := Rect2(-13, -198, 3, 20)
const LIFT_ROOM := Rect2(-4, -190, 8, 12)
const LIFT_RISE := 12.0
const LIFT_TIME := 7.0
const TOP_Z := Vector2(-190, -206)

const GEAR_ROUTE := [Vector3(-30, 7, -170), Vector3(-33, 8, -172), Vector3(-36.5, 9, -171)]
const GEAR_MOVER := Vector3(-40, 10, -169)
const GEAR_MOVER_TRAVEL := Vector3(0, 0, 10)
const GEAR_ROUTE_2 := [Vector3(-40.5, 11, -156), Vector3(-38.5, 12.2, -152.4)]
const GEAR_SHELF := AABB(Vector3(-46, 12.4, -154), Vector3(5.5, 1.0, 4))
const GEAR_SPOT := Vector3(-43.6, 13.4, -151.8)
const GEAR_MACHINE := Vector3(-43.5, UP, -162)
const VALVES := [
	{"name": "GRÜN", "color": Color(0.2, 0.75, 0.3), "pos": Vector3(35.5, UP, -155), "want": true},
	{"name": "ROT", "color": Color(0.85, 0.15, 0.12), "pos": Vector3(35.5, UP, -162), "want": false},
	{"name": "BLAU", "color": Color(0.2, 0.4, 0.95), "pos": Vector3(35.5, UP, -169), "want": true},
]
const VENTS := [[Vector3(29.5, UP, -158.5), 0.0], [Vector3(29.5, UP, -165.5), 2.0], [Vector3(32.5, UP, -162), 1.0]]
const CRATES := [Vector2(11.5, -195), Vector2(14.2, -197.4), Vector2(12.2, -200.4), Vector2(15.0, -203.0), Vector2(17.8, -205.2)]
const CRANK_POS := Vector3(18.6, UP, -209.3)

const IRON := Color(0.5, 0.42, 0.35)
const RUST := Color(0.45, 0.25, 0.13)
const WARM := Color("ffb36b")
const LAMP_RED := Color(0.9, 0.12, 0.08)
const LAMP_GREEN := Color(0.2, 0.95, 0.35)

@onready var player: CharacterBody3D = $Player

var _iron_mat: StandardMaterial3D
var _floor_mat: StandardMaterial3D
var ROCK_MAT: StandardMaterial3D
var _belt_mat: ShaderMaterial
var belt_mats: Array[ShaderMaterial] = []
var prompt: Label3D
var james: Node3D
var clock := 0.0
var stamps: Array[Node3D] = []
var _stamp_hit_lock := 0.0
var _push_left := 0.0
var _push_dir := Vector3.ZERO
var gate: StaticBody3D
var gate_lamps: Array[MeshInstance3D] = []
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


func _ready() -> void:
	rng.seed = 2312
	_build_materials()
	_build_entry()
	_build_hall()
	_build_well_room()
	_build_belt_hall()
	_build_chasm()
	_build_hub()
	_build_gear_room()
	_build_boiler_room()
	_build_sand_room()
	_build_dead_end()
	_build_lift()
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
		_drain_sand(true)
	elif GameState.has_flag("cf_bar_pulled"):
		jam_bar.hide()
	if GameState.has_flag("cf_coin_bag") or GameState.get_item_count("james_coin_bag") <= 0:
		coin_bag.hide()
	_update_gate(true)


func _physics_process(delta: float) -> void:
	clock += delta
	_stamp_hit_lock = maxf(0.0, _stamp_hit_lock - delta)
	_update_stamps()
	if _push_left > 0.0:
		_push_left -= delta
		player.add_push(_push_dir)
	_update_belt_scroll()
	_check_progress()
	_update_prompt()


func _check_progress() -> void:
	var p := player.global_position
	if not _james_seen and p.z < -17.0 and p.y > -1.0:
		_james_seen = true
		_james_on_gallery()
	if p.z < -14.0 and p.y > -1.0:
		GameState.unlock_note("cf_james")
	if p.y > UP - 0.5:
		if p.z < -103.0 and p.z > -108.0:
			GameState.set_checkpoint("cf_band", Vector3(0, UP + 0.1, -105))
		elif p.z < -147.0 and p.z > -152.0 and absf(p.x) < 6.0:
			GameState.set_checkpoint("cf_verteiler", Vector3(0, UP + 0.1, -149))
	if p.y > UP + LIFT_RISE - 0.5 and p.z < -191.0:
		GameState.set_checkpoint("cf_pass", Vector3(0, UP + LIFT_RISE + 0.1, -193))
	if p.y < -12.0:
		GameState.player_died(player)


func _james_on_gallery() -> void:
	GameState.set_flag("cf_james_seen")
	james.show()
	james.global_position = Vector3(0, UP, -50.2)
	james.face(player.global_position)
	james.play("Talk")
	GameState.flash_event("James (oben auf der Galerie): „Leo! Zäh bist du ja. Aber die Maschinen hier unten hören jetzt auf mich.“", 4.5)
	await get_tree().create_timer(3.8).timeout
	if not is_inside_tree():
		return
	james.face(Vector3(0, UP, -60))
	james.play("Run")
	var run := create_tween()
	run.tween_property(james, "global_position", Vector3(0, UP, -58), 1.6)
	run.tween_callback(james.hide)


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
				_stamp_hit_lock = 1.2
				sound(hammer.global_position, STONE, -2.0)
				GameState.hurt(player, "Vom Stampfer getroffen!")
				_push_dir = Vector3(0, 0, 3.5)
				_push_left = 0.35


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
	if gear_pickup and gear_pickup.visible:
		gear_pickup.rotate_y(delta * 1.2)


func _fixed_count() -> int:
	var n := 0
	for flag in ["cf_fix_gears", "cf_fix_steam", "cf_fix_sand"]:
		if GameState.has_flag(flag):
			n += 1
	return n


func _update_gate(instant := false) -> void:
	var flags := ["cf_fix_gears", "cf_fix_steam", "cf_fix_sand"]
	for i in gate_lamps.size():
		var on := GameState.has_flag(flags[i])
		var mat := gate_lamps[i].material_override as StandardMaterial3D
		mat.albedo_color = LAMP_GREEN if on else LAMP_RED
		mat.emission = LAMP_GREEN if on else LAMP_RED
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
	var bag := GameState.get_item_count("james_coin_bag")
	coin_bag.hide()
	GameState.set_flag("cf_coin_bag")
	if bag > 0:
		GameState.use_item("james_coin_bag", bag)
		GameState.add_coin(bag)
	sound(player.global_position, CHIME)
	GameState.flash_event("James' Münzbeutel! Er hat ihn hier liegen lassen. (+%d Münzen)" % bag, 3.5)


func _pull_bar() -> void:
	GameState.set_flag("cf_bar_pulled")
	jam_bar.hide()
	sound(CRANK_POS, STONE)
	GameState.flash_event("Eine Eisenstange klemmte in der Kurbel. Jetzt lässt sie sich drehen.", 3.0)


func _close_sluice() -> void:
	sound(CRANK_POS, STONE, 0.0)
	_drain_sand(false)
	_werk_fixed("cf_fix_sand", "Die Schleuse ist zu. Der Sand rieselt ab, die Sandschleuse läuft wieder.")


func _drain_sand(instant: bool) -> void:
	if jam_bar:
		jam_bar.hide()
	sand_area.monitoring = false
	sand_area.set_deferred("monitoring", false)
	sand_body.remove_from_group("quicksand_floor")
	if sand_stream:
		sand_stream.emitting = false
	var mat := sand_mesh.material_override as ShaderMaterial
	if instant:
		sand_mesh.position.y = UP - 0.25
		mat.set_shader_parameter("flow_speed", 0.0)
		return
	var t := create_tween()
	t.tween_property(sand_mesh, "position:y", UP - 0.25, 2.5)
	mat.set_shader_parameter("flow_speed", 0.0)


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
			list.append(_spot(CRANK_POS, 1.8, "Schleuse zudrehen", _close_sluice))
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
## und unter jedem großen Deckenlicht hängt eine glühende Lampe.
func _boost_lights() -> void:
	for lamp: OmniLight3D in find_children("*", "OmniLight3D", false, false):
		lamp.light_energy *= 1.7
		lamp.omni_range *= 1.25
		if lamp.position.y > 7.0 and lamp.omni_range > 15.0:
			_lamp_mesh(lamp.position + Vector3.UP * 0.4, Color(1.0, 0.72, 0.4), 0.3)
			_block(lamp.position + Vector3(-0.03, 0.6, -0.03), lamp.position + Vector3(0.03, 6.0, 0.03), _iron_mat, false)


func _build_materials() -> void:
	_iron_mat = StandardMaterial3D.new()
	_iron_mat.albedo_color = IRON
	_iron_mat.albedo_texture = preload("res://assets/cave/textures/rock_face_diffuse_1k.jpg")
	_iron_mat.metallic = 0.55
	_iron_mat.roughness = 0.62
	_iron_mat.uv1_triplanar = true
	_iron_mat.uv1_scale = Vector3.ONE * 0.6
	_floor_mat = StandardMaterial3D.new()
	_floor_mat.albedo_color = Color(0.55, 0.5, 0.45)
	_floor_mat.albedo_texture = preload("res://assets/cave/textures/rocky_terrain_diffuse_1k.jpg")
	_floor_mat.normal_enabled = true
	_floor_mat.normal_texture = preload("res://assets/cave/textures/rocky_terrain_nor_gl_1k.jpg")
	_floor_mat.uv1_triplanar = true
	_floor_mat.uv1_scale = Vector3.ONE * 0.25
	_floor_mat.roughness = 0.95
	# Fels der Hallenwände: grober Stein, matt (der Höhlen-Shader glitzerte in den großen Flächen).
	ROCK_MAT = StandardMaterial3D.new()
	ROCK_MAT.albedo_color = Color(0.5, 0.44, 0.38)
	ROCK_MAT.albedo_texture = preload("res://assets/cave/textures/rock_face_diffuse_1k.jpg")
	ROCK_MAT.normal_enabled = true
	ROCK_MAT.normal_texture = preload("res://assets/cave/textures/rock_face_nor_gl_1k.jpg")
	ROCK_MAT.normal_scale = 0.8
	ROCK_MAT.uv1_triplanar = true
	ROCK_MAT.uv1_scale = Vector3.ONE * 0.14
	ROCK_MAT.roughness = 1.0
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
			_block(Vector3(u, y0, z - thick / 2), Vector3(h[0], y1, z + thick / 2), ROCK_MAT)
		if h[2] > y0:
			_block(Vector3(h[0], y0, z - thick / 2), Vector3(h[1], h[2], z + thick / 2), ROCK_MAT)
		if h[3] < y1:
			_block(Vector3(h[0], h[3], z - thick / 2), Vector3(h[1], y1, z + thick / 2), ROCK_MAT)
		u = h[1]
	if u < x1:
		_block(Vector3(u, y0, z - thick / 2), Vector3(x1, y1, z + thick / 2), ROCK_MAT)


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
			_block(Vector3(x - thick / 2, y0, u), Vector3(x + thick / 2, y1, h[0]), ROCK_MAT)
		if h[2] > y0:
			_block(Vector3(x - thick / 2, y0, h[0]), Vector3(x + thick / 2, h[2], h[1]), ROCK_MAT)
		if h[3] < y1:
			_block(Vector3(x - thick / 2, h[3], h[0]), Vector3(x + thick / 2, y1, h[1]), ROCK_MAT)
		u = h[1]
	if u < hi:
		_block(Vector3(x - thick / 2, y0, u), Vector3(x + thick / 2, y1, hi), ROCK_MAT)


## Raum: Boden (Oberkante y0), Decke, vier Wände. holes: {"n": [...], "s": [...], "w": [...], "e": [...]}
## n = Wand bei z_hi (Richtung Eingang), s = bei z_lo, w = bei x_lo, e = bei x_hi.
func _room(x0: float, x1: float, z_hi: float, z_lo: float, y0: float, y1: float, holes := {}, with_floor := true) -> void:
	if with_floor:
		_block(Vector3(x0, y0 - 1.0, z_lo), Vector3(x1, y0, z_hi), _floor_mat)
	_block(Vector3(x0 - 0.5, y1, z_lo - 0.5), Vector3(x1 + 0.5, y1 + 1.0, z_hi + 0.5), ROCK_MAT)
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


func _scratch(pos: Vector3, yaw: float, text: String) -> Label3D:
	var label := _sign(pos, yaw, text, 34)
	label.modulate = Color(0.95, 0.95, 0.9, 0.85)
	label.outline_size = 4
	label.width = 900
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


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
	_block(Vector3(center.x - half + 0.25, bottom, center.z - half + 0.25), Vector3(center.x + half - 0.25, top - 0.4, center.z + half - 0.25), null)


# ---------- Bau: Stollen und Eingangshalle ----------

func _build_entry() -> void:
	_room(-3, 3, 2, HALL_Z.x, 0, 5, {"s": [[-3, 3, 0, 5]]})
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
	_block(Vector3(x0 - 0.5, HALL_TOP, z1 - 0.5), Vector3(x1 + 0.5, HALL_TOP + 1, z0 + 0.5), ROCK_MAT)
	_wall_z(z0 + 0.5, x0 - 1, x1 + 1, -1, HALL_TOP, [[-3, 3, 0, 5]])
	_wall_z(z1 - 0.5, x0 - 1, x1 + 1, -1, HALL_TOP, [[-3, 3, UP, UP + 5]])
	_wall_x(x0 - 0.5, z0, z1, -1, HALL_TOP)
	_wall_x(x1 + 0.5, z0, z1, -1, HALL_TOP)
	# Geländer um das Loch, an der Leiterseite offen
	_block(Vector3(-14.1, 0, -22.1), Vector3(-10.9, 1.0, -21.9), _iron_mat)
	_block(Vector3(-14.1, 0, -25), Vector3(-13.9, 1.0, -22), _iron_mat)
	_block(Vector3(-11.1, 0, -25), Vector3(-10.9, 1.0, -22), _iron_mat)
	_sign(Vector3(-12.5, 1.6, -21.85), 0, "Brunnen ↓", 44)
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
	machine("pipe_wall", Vector3(17.3, 0, -20), Vector3(5, 6, 1.2), -PI / 2)
	machine("workbench", Vector3(14, 0, -15), Vector3(2.6, 1.2, 1.2), PI)
	_block(Vector3(12.6, 0, -15.7), Vector3(15.4, 1.1, -14.3), null)
	machine("steel_platform", Vector3(-15, 0, -15.5), Vector3(3, 4, 3))
	_block(Vector3(-16.5, 0, -17), Vector3(-13.5, 4, -14), null)
	machine("control_panel", Vector3(-4.5, 0, -48.8), Vector3(1.2, 1.8, 1.0))
	_block(Vector3(-5.1, 0, -49.3), Vector3(-3.9, 1.8, -48.3), null)
	_coin(CLIMB[2] + Vector3(0, 0.1, 0))
	_coin(CLIMB[4] + Vector3(0, 0.1, 0))
	# Kreide von James an der Wand neben dem Eingang
	_scratch(Vector3(-5.2, 2.4, z0 - 0.02), 0, "LEO, DU BIST JA DOCH RAUSGEKOMMEN.\nDIE MASCHINEN HÖREN JETZT AUF MICH.  – J.")
	for pos in [Vector3(-17.3, 3.0, -16), Vector3(17.3, 3.0, -30), Vector3(-17.3, 3.0, -48), Vector3(17.3, 3.0, -44)]:
		_lantern(pos, PI / 2 if pos.x < 0 else -PI / 2)
	light(Vector3(0, 9, -24), WARM, 22, 1.1)
	light(Vector3(0, 9, -42), WARM, 20, 1.0)
	light(Vector3(0, UP + 3, -50), Color("ffd08a"), 8, 1.2)


func _build_well_room() -> void:
	var r := WELL_ROOM
	var x0 := r.position.x
	var x1 := r.end.x
	var z_lo := r.position.z
	var z_hi := r.end.z
	_block(Vector3(x0, r.position.y - 1, z_lo), Vector3(x1, r.position.y, z_hi), _floor_mat)
	_wall_z(z_hi + 0.5, x0 - 1, x1 + 1, r.position.y - 1, -1)
	_wall_z(z_lo - 0.5, x0 - 1, x1 + 1, r.position.y - 1, -1)
	_wall_x(x0 - 0.5, z_hi, z_lo, r.position.y - 1, -1)
	_wall_x(x1 + 0.5, z_hi, z_lo, r.position.y - 1, -1)
	# Leiter am Rand des Lochs (Rückseite bei z -25), oben steigt man auf den Hallenboden aus.
	_ladder(Vector3(-12.5, r.position.y, -24.75), -r.position.y, PI)
	var well := BRUNNEN.instantiate() as Node3D
	well.position = Vector3(-15.5, r.position.y, -29.5)
	add_child(well)
	_jewel(Vector3(-9.3, r.position.y, -31.0), "jewel_cf_1", true)
	machine("workbench", Vector3(-16.9, r.position.y, -22.2), Vector3(2.2, 1.0, 1.0), PI / 2)
	_block(Vector3(-17.5, r.position.y, -23.3), Vector3(-16.3, r.position.y + 1.0, -21.1), null)
	_paper(Vector3(-16.8, r.position.y + 1.06, -22.0), 0.4)
	_note_area(Vector3(-16.0, r.position.y, -22.2), "cf_foreman", Vector3(3, 2.5, 3))
	_lantern(Vector3(-8.3, r.position.y + 2.3, -27), -PI / 2)
	light(Vector3(-13, r.position.y + 4, -27), Color("9fe7ff"), 9, 0.9)
	light(Vector3(-16, r.position.y + 2.5, -23), WARM, 5, 0.8)


# ---------- Bau: Förderhalle und Schlucht ----------

func _build_belt_hall() -> void:
	var z0 := BELT_HALL_Z.x
	var z1 := BELT_HALL_Z.y
	var h := BELT_HALF
	var top := 18.0
	_block(Vector3(-h - 0.5, top, z1 - 0.5), Vector3(h + 0.5, top + 1, z0), ROCK_MAT)
	_wall_x(-h - 0.5, z0, z1, -14, top)
	_wall_x(h + 0.5, z0, z1, -14, top)
	_wall_z(z1 - 0.5, -h - 1, h + 1, -14, top, [[-3, 3, UP, UP + 5]])
	# Steinboden am Anfang, Sockel unter dem Startpodest, Treibsand dahinter
	_block(Vector3(-h, -1, SAND_Z.x), Vector3(h, 0, z0), _floor_mat)
	_block(Vector3(-3, 0, -56), Vector3(3, UP, z0), _iron_mat)
	_ladder(Vector3(-1.8, 0, -56.25), UP, 0)
	var sand_len := SAND_Z.x - SAND_Z.y
	var belt_sand := _block(Vector3(-h, -1, SAND_Z.y), Vector3(h, 0, SAND_Z.x), null)
	belt_sand.add_to_group("quicksand_floor", true)
	var sand := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2 * h, sand_len)
	sand.mesh = plane
	var smat := ShaderMaterial.new()
	smat.shader = SAND_SHADER
	sand.material_override = smat
	sand.position = Vector3(0, 0.0, (SAND_Z.x + SAND_Z.y) / 2)
	add_child(sand)
	var area := Area3D.new()
	area.set_script(Quicksand)
	area.name = "TreibsandFoerderhalle"
	add_child(area)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2 * h, 2.0, sand_len)
	shape.shape = box
	area.position = Vector3(0, 0.6, (SAND_Z.x + SAND_Z.y) / 2)
	area.add_child(shape)
	# Steine im Sand zurück zur Leiter
	for z: float in STEPPING:
		var stone := StaticBody3D.new()
		stone.position = Vector3(-7 + (0.8 if int(z) % 2 == 0 else -0.6), 0.0, z)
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
		stone.position.y = 0.35 - 0.5
		add_child(stone)
	# Förderbänder mit Rastpodest dazwischen
	for belt: Array in BELTS:
		var a: float = belt[0]
		var b: float = belt[1]
		var surface := StaticBody3D.new()
		surface.name = "Foerderband"
		surface.constant_linear_velocity = Vector3(0, 0, belt[2])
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
		machine("conveyor_belt", Vector3(0, UP - 1.3, (a + b) / 2), Vector3(3.3, 1.3, absf(a - b)), 0)
		var n := int(absf(a - b) / 5.0)
		for i in n + 1:
			var z := a - i * absf(a - b) / n
			for sx in [-1.3, 1.3]:
				_block(Vector3(sx - 0.2, 0, z - 0.2), Vector3(sx + 0.2, UP - 1.2, z + 0.2), _iron_mat, false)
	_iron_tower(Vector3(0, 0, -78), 2.0, 0, UP)
	# Rückwand der Eingangshalle reicht nur bis 16 m, die Förderhalle ist 18 m hoch.
	_block(Vector3(-h - 1, HALL_TOP, z0 - 1.0), Vector3(h + 1, top, z0), ROCK_MAT)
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
		var hmat := _iron_mat.duplicate() as StandardMaterial3D
		hmat.albedo_color = RUST
		head.material_override = hmat
		hammer.add_child(head)
		var rod := MeshInstance3D.new()
		var rc := CylinderMesh.new()
		rc.top_radius = 0.18
		rc.bottom_radius = 0.18
		rc.height = 3.0
		rod.mesh = rc
		rod.position.y = 2.6
		rod.material_override = _iron_mat
		hammer.add_child(rod)
		stamps.append(hammer)
		_lamp_mesh(Vector3(-2.0, UP + 5.9, z), Color(1.0, 0.55, 0.15), 0.16)
	# Sandsilos am Rand, aus denen der Sand rieselt
	for spot: Vector3 in [Vector3(-7.5, 0, -66), Vector3(7.5, 0, -90)]:
		_block(spot + Vector3(-1.6, -1, -1.6), spot + Vector3(1.6, 0.4, 1.6), _floor_mat)
		machine("sand_hopper", spot + Vector3(0, 0.4, 0), Vector3(3, 6, 3), 0, true)
		_sand_fall(spot + Vector3(0, 2.2, 0), 2.2)
	machine("stamp_press", Vector3(7.5, 0.4, -72), Vector3(3, 5, 2.4), -PI / 2, true)
	_block(Vector3(6, -1, -73.6), Vector3(9, 0.4, -70.4), _floor_mat)
	# Ende des Bandes: Podest über die ganze Breite
	_block(Vector3(-h, -14, -108), Vector3(h, UP, SAND_Z.y), _iron_mat)
	_coin(Vector3(0, UP, -78))
	_coin(Vector3(-7, 0.35, -82))
	for z in [-60.0, -84.0, -100.0]:
		_lantern(Vector3(-h + 0.2, 4.0, z), PI / 2)
		_lantern(Vector3(h - 0.2, 4.0, z - 8), -PI / 2)
	for z in [-62.0, -80.0, -98.0]:
		light(Vector3(0, UP + 6, z), WARM, 16, 1.0)
	_scratch(Vector3(h - 0.02, UP + 1.6, -104.5), -PI / 2, "DAS BAND LÄUFT JETZT ANDERSHERUM. GERN GESCHEHEN. – J.")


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
	# Glut tief unten
	var glow := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2 * BELT_HALF, CHASM_Z.x - CHASM_Z.y)
	glow.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.06, 0.0)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.3, 0.05)
	mat.emission_energy_multiplier = 1.6
	glow.material_override = mat
	glow.position = Vector3(0, -10, (CHASM_Z.x + CHASM_Z.y) / 2)
	add_child(glow)
	for z in [-114.0, -126.0, -137.0]:
		light(Vector3(0, -6, z), Color(1.0, 0.42, 0.12), 18, 2.0)
	# Inseln aus Eisen
	for isl: Vector2 in ISLANDS:
		_block(Vector3(-2, -14, isl.y), Vector3(2, UP, isl.x), _iron_mat)
		_block(Vector3(-2.2, UP - 0.25, isl.y - 0.2), Vector3(2.2, UP + 0.05, isl.x + 0.2), _iron_mat)
	# Landeplatz und Krananlage
	_block(Vector3(-BELT_HALF, -14, BELT_HALL_Z.y), Vector3(BELT_HALF, UP, CHASM_Z.y), _iron_mat)
	_block(Vector3(-0.35, CHAIN_TOP, CHASM_Z.y), Vector3(0.35, CHAIN_TOP + 0.7, CHASM_Z.x), _iron_mat, false)
	for z in [CHASM_Z.x, CHASM_Z.y]:
		_block(Vector3(-BELT_HALF, CHAIN_TOP, z - 0.4), Vector3(BELT_HALF, CHAIN_TOP + 0.7, z + 0.4), _iron_mat, false)
	for z: float in CHAINS:
		var vine := Node3D.new()
		vine.name = "Kette"
		vine.position = Vector3(0, CHAIN_TOP, z)
		var hook_path := FACTORY % "crane_hook"
		if ResourceLoader.exists(hook_path):
			var model := (load(hook_path) as PackedScene).instantiate() as Node3D
			vine.add_child(model)
			_fit_hanging(model, CHAIN_TOP - (UP + 0.9))
		vine.set_script(Vine)
		vine.set("length", CHAIN_TOP - (UP + 0.9))
		vine.set("rope_color", Color(0.3, 0.27, 0.24))
		vine.set("note_id", "")
		add_child(vine)
	_coin(Vector3(0, UP, -118.5))
	_coin(Vector3(0, UP, -130.5))
	_lantern(Vector3(-BELT_HALF + 0.2, UP + 2.4, -143), PI / 2)
	_lantern(Vector3(BELT_HALF - 0.2, UP + 2.4, -143), -PI / 2)
	light(Vector3(0, UP + 4, -143), WARM, 10, 1.0)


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


# ---------- Bau: Verteilerhalle ----------

func _build_hub() -> void:
	var z0 := HUB_Z.x
	var z1 := HUB_Z.y
	var h := HUB_X
	_block(Vector3(-h, UP - 1, z1), Vector3(h, UP, z0), _floor_mat)
	_block(Vector3(-h, -14, z1), Vector3(h, UP - 1, z0), null)
	_block(Vector3(-h - 0.5, HUB_TOP, z1 - 0.5), Vector3(h + 0.5, HUB_TOP + 1, z0 + 0.5), ROCK_MAT)
	_wall_z(z0 + 0.5, -h - 1, h + 1, UP - 1, HUB_TOP, [[-3, 3, UP, UP + 5]])
	_wall_z(z1 - 0.5, -h - 1, h + 1, UP - 1, HUB_TOP, [[-2.5, 2.5, UP, UP + 5.5], [10, 13, UP, UP + 4.5], [-13, -10, UP, UP + 4.5]])
	_wall_x(-h - 0.5, z0, z1, UP - 1, HUB_TOP, [[-160, -164, UP, UP + 4.5]])
	_wall_x(h + 0.5, z0, z1, UP - 1, HUB_TOP, [[-160, -164, UP, UP + 4.5]])
	# Haupttor mit drei Lampen
	gate = _block(Vector3(-2.5, UP, z1 - 0.35), Vector3(2.5, UP + 5.5, z1 + 0.35), _iron_mat) as StaticBody3D
	gate.name = "Haupttor"
	var gmat := _iron_mat.duplicate() as StandardMaterial3D
	gmat.albedo_color = RUST
	(gate.get_child(1) as MeshInstance3D).material_override = gmat
	for i in 3:
		gate_lamps.append(_lamp_mesh(Vector3(-1.6 + i * 1.6, UP + 6.4, z1 + 0.6), LAMP_RED, 0.28))
	_sign(Vector3(0, UP + 7.5, z1 + 0.55), 0, "HAUPTTOR · AUFZUG ZUM PASS", 56)
	_sign(Vector3(-h + 0.55, UP + 5.4, -162), PI / 2, "ZAHNRADWERK", 50)
	_sign(Vector3(h - 0.55, UP + 5.4, -162), -PI / 2, "KESSELHAUS", 50)
	_sign(Vector3(11.5, UP + 5.2, z1 + 0.55), 0, "SANDSCHLEUSE", 44)
	_sign(Vector3(-11.5, UP + 5.2, z1 + 0.55), 0, "LAGER", 44)
	_scratch(Vector3(-5.5, UP + 2.2, z1 + 0.52), 0, "DREI WERKE, DREI KLEINE ÜBERRASCHUNGEN.\nUND EIN GANG, DER NIRGENDWO HINFÜHRT. – J.")
	machine("generator", Vector3(-11, UP, -151), Vector3(5, 4.2, 4), PI)
	_block(Vector3(-13.5, UP, -153), Vector3(-8.5, UP + 4.0, -149), null)
	machine("pipe_wall", Vector3(h - 0.7, UP, -172), Vector3(6, 7, 1.2), -PI / 2)
	# Alter Lastenaufzug, längst außer Betrieb
	machine("freight_elevator", Vector3(-13, UP, -173.5), Vector3(4, 5, 4), 0, true)
	_block(Vector3(-15, UP, -175.5), Vector3(-11, UP + 5, -171.5), null)
	machine("workbench", Vector3(11, UP, -150), Vector3(2.6, 1.2, 1.2), PI)
	_block(Vector3(9.6, UP, -150.7), Vector3(12.4, UP + 1.1, -149.3), null)
	for pos in [Vector3(-h + 0.2, UP + 3, -152), Vector3(h - 0.2, UP + 3, -154), Vector3(-h + 0.2, UP + 3, -172), Vector3(h - 0.2, UP + 3, -168)]:
		_lantern(pos, PI / 2 if pos.x < 0 else -PI / 2)
	light(Vector3(0, UP + 8, -158), WARM, 22, 1.1)
	light(Vector3(0, UP + 5, -174), Color("ffd08a"), 10, 1.2)


func _build_gear_room() -> void:
	var r := GEAR_ROOM
	# Gang
	_room(r.end.x, -HUB_X - 1, -160, -164, UP, UP + 4.5, {"w": [[-160, -164, UP, UP + 4.5]], "e": [[-160, -164, UP, UP + 4.5]]})
	_room(r.position.x, r.end.x, r.end.y, r.position.y, UP, UP + 14, {"e": [[-160, -164, UP, UP + 4.5]]})
	machine("gear_machine", GEAR_MACHINE, Vector3(5, 4, 3.2), PI / 2)
	_block(GEAR_MACHINE + Vector3(-1.6, 0, -2.5), GEAR_MACHINE + Vector3(1.6, 3.6, 2.5), null)
	# Leere Stelle: Hier gehört das Zahnrad hin. Läuft es, dreht es sich.
	gear_wheel = _gear_mesh(1.0)
	gear_wheel.position = GEAR_MACHINE + Vector3(1.75, 2.0, 0)
	gear_wheel.rotation.y = PI / 2
	gear_wheel.hide()
	_sign(GEAR_MACHINE + Vector3(1.8, 4.6, 0), PI / 2, "ZAHNRAD FEHLT", 40)
	# Kletterweg hinauf zum Regal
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
	mmesh.material_override = _iron_mat
	mmesh.position.y = -0.2
	mover.add_child(mmesh)
	add_child(mover)
	for step: Vector3 in GEAR_ROUTE_2:
		_iron_tower(step, 1.2, UP, step.y)
	_block(GEAR_SHELF.position, GEAR_SHELF.end, _iron_mat)
	for x in [GEAR_SHELF.position.x + 0.3, GEAR_SHELF.end.x - 0.3]:
		_block(Vector3(x - 0.2, UP, GEAR_SHELF.position.z + 0.3), Vector3(x + 0.2, GEAR_SHELF.position.y, GEAR_SHELF.position.z + 0.7), _iron_mat, false)
	gear_pickup = _gear_mesh(0.7)
	gear_pickup.position = GEAR_SPOT + Vector3.UP * 0.9
	light(GEAR_SPOT + Vector3.UP * 2, Color(1.0, 0.8, 0.45), 5, 1.0)
	_coin(GEAR_ROUTE[2] + Vector3(0, 0.1, 0))
	_coin(GEAR_ROUTE_2[0] + Vector3(0, 0.1, 0))
	_scratch(Vector3(r.position.x + 0.52, UP + 2.4, -168), PI / 2, "DAS ZAHNRAD HAB ICH NACH OBEN GELEGT.\nVIEL SPASS BEIM KLETTERN, LEO. – J.")
	machine("pipe_wall", Vector3(r.position.x + 10, UP, r.end.y - 0.7), Vector3(6, 7, 1.2), PI)
	for pos in [Vector3(r.position.x + 0.2, UP + 3, -156), Vector3(r.end.x - 0.2, UP + 3, -170)]:
		_lantern(pos, PI / 2 if pos.x < r.get_center().x else -PI / 2)
	light(Vector3(r.get_center().x, UP + 9, r.get_center().y), WARM, 20, 1.1)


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


func _build_boiler_room() -> void:
	var r := BOILER_ROOM
	_room(HUB_X + 1, r.position.x, -160, -164, UP, UP + 4.5, {"w": [[-160, -164, UP, UP + 4.5]], "e": [[-160, -164, UP, UP + 4.5]]})
	_room(r.position.x, r.end.x, r.end.y, r.position.y, UP, UP + 14, {"w": [[-160, -164, UP, UP + 4.5]]})
	var boiler := Vector3(42.5, UP, -162)
	machine("steam_boiler", boiler, Vector3(7, 4.5, 3.6), -PI / 2)
	_block(boiler + Vector3(-1.8, 0, -3.5), boiler + Vector3(1.8, 4.0, 3.5), null)
	machine("pipe_wall", Vector3(r.end.x - 0.7, UP, -153), Vector3(5, 7, 1.2), -PI / 2)
	machine("pipe_wall", Vector3(r.end.x - 0.7, UP, -171), Vector3(5, 7, 1.2), -PI / 2)
	_sign(boiler + Vector3(-1.9, 4.9, 0), -PI / 2, "WERKVORSCHRIFT\nGRÜN AUF · ROT ZU · BLAU AUF", 40)
	gauge = _sign(boiler + Vector3(-1.9, 3.4, 0), -PI / 2, "", 46)
	_scratch(Vector3(r.position.x + 0.52, UP + 2.2, -154), PI / 2, "HAB DIE VENTILE EIN BISSCHEN UMGESTELLT.\nPASS AUF DEINE FINGER AUF. – J.")
	# Rohr von den Ventilen zum Kessel
	var pipe_mat := _iron_mat.duplicate() as StandardMaterial3D
	pipe_mat.albedo_color = Color(0.55, 0.36, 0.2)
	pipe_mat.metallic = 0.8
	_block(Vector3(35.9, UP + 1.0, -169.3), Vector3(36.3, UP + 1.4, -154.7), pipe_mat, false)
	_block(Vector3(36.3, UP + 1.0, -162.2), Vector3(40.6, UP + 1.4, -161.8), pipe_mat, false)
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
	coin_bag.position = Vector3(44.2, UP + 0.25, -151.5)
	add_child(coin_bag)
	for pos in [Vector3(r.position.x + 0.2, UP + 3, -170), Vector3(r.end.x - 0.2, UP + 3, -162)]:
		_lantern(pos, PI / 2 if pos.x < r.get_center().x else -PI / 2)
	light(Vector3(r.get_center().x, UP + 9, r.get_center().y), WARM, 20, 1.1)
	light(boiler + Vector3(-2.5, 2, 0), Color(1.0, 0.55, 0.25), 6, 1.0)


func _build_sand_room() -> void:
	var r := SAND_ROOM
	# Gang von der Verteilerhalle
	_room(10, 13, HUB_Z.y - 1, r.end.y, UP, UP + 4.5, {"n": [[10, 13, UP, UP + 4.5]], "s": [[10, 13, UP, UP + 4.5]]})
	var sand_z0 := -193.0
	var sand_z1 := -206.5
	_room(r.position.x, r.end.x, r.end.y, r.position.y, UP, UP + 12, {"n": [[10, 13, UP, UP + 4.5]]}, false)
	_block(Vector3(r.position.x, UP - 1, sand_z0), Vector3(r.end.x, UP, r.end.y), _floor_mat)
	_block(Vector3(r.position.x, UP - 1, r.position.y), Vector3(r.end.x, UP, sand_z1), _floor_mat)
	sand_body = _block(Vector3(r.position.x, UP - 1, sand_z1), Vector3(r.end.x, UP, sand_z0), null) as StaticBody3D
	sand_body.add_to_group("quicksand_floor", true)
	sand_mesh = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(r.size.x, sand_z0 - sand_z1)
	sand_mesh.mesh = plane
	var smat := ShaderMaterial.new()
	smat.shader = SAND_SHADER
	sand_mesh.material_override = smat
	sand_mesh.position = Vector3(r.get_center().x, UP, (sand_z0 + sand_z1) / 2)
	add_child(sand_mesh)
	sand_area = Area3D.new()
	sand_area.set_script(Quicksand)
	sand_area.name = "TreibsandSchleuse"
	add_child(sand_area)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(r.size.x, 2.0, sand_z0 - sand_z1)
	shape.shape = box
	sand_area.position = Vector3(r.get_center().x, UP + 0.6, (sand_z0 + sand_z1) / 2)
	sand_area.add_child(shape)
	var crate_scene := "res://assets/props/crate_expedition.glb"
	for c: Vector2 in CRATES:
		_block(Vector3(c.x - 0.75, UP - 1, c.y - 0.75), Vector3(c.x + 0.75, UP + 0.6, c.y + 0.75), _iron_mat if not ResourceLoader.exists(crate_scene) else null)
		if ResourceLoader.exists(crate_scene):
			_fitted(load(crate_scene), AABB(Vector3(-0.78, 0, -0.78), Vector3(1.56, 1.6, 1.56)), Vector3(c.x, UP - 1.0, c.y), rng.randf() * 0.4)
	var hopper := Vector3(21.5, UP, -209.5)
	machine("sand_hopper", hopper, Vector3(4, 7.5, 4), 0, true)
	_block(hopper + Vector3(-2, 0, -2), hopper + Vector3(2, 3.0, 2), null)
	sand_stream = _sand_fall(hopper + Vector3(0, 2.6, 2.2), 2.6)
	# Kurbel mit eingeklemmter Eisenstange
	var crank := _gear_mesh(0.45)
	crank.position = CRANK_POS + Vector3(0, 1.2, -0.4)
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
	_scratch(Vector3(r.end.x - 0.52, UP + 2.2, -200), -PI / 2, "SAND IST WIE WASSER, LEO.\nNUR SCHLIMMER. – J.")
	_coin(Vector3(CRATES[2].x, UP + 0.6, CRATES[2].y))
	_coin(Vector3(CRATES[4].x, UP + 0.6, CRATES[4].y))
	for pos in [Vector3(r.position.x + 0.2, UP + 3, -198), Vector3(r.end.x - 0.2, UP + 3, -195)]:
		_lantern(pos, PI / 2 if pos.x < r.get_center().x else -PI / 2)
	light(Vector3(r.get_center().x, UP + 8, r.get_center().y), WARM, 18, 1.1)
	light(CRANK_POS + Vector3(0, 2.5, 1), WARM, 6, 0.9)


func _build_dead_end() -> void:
	var r := DEAD_END
	_room(r.position.x, r.end.x, HUB_Z.y - 1, r.position.y, UP, UP + 4.5, {"n": [[r.position.x, r.end.x, UP, UP + 4.5]]})
	var rubble := "res://assets/props/stone_rubble.glb"
	if ResourceLoader.exists(rubble):
		prop("props/stone_rubble", Vector3(-11.5, UP, r.position.y + 1.4), 2.2, 0.4)
	else:
		prop("props/cave_boulders", Vector3(-11.5, UP, r.position.y + 1.4), 1.6, 0.4)
	_block(Vector3(r.position.x, UP, r.position.y), Vector3(r.end.x, UP + 2.0, r.position.y + 2.4), null)
	for i in 4:
		_coin(Vector3(-11.5, UP, -184.0 - i * 2.5))
	_jewel(Vector3(-11.5, UP, r.position.y + 3.3), "jewel_cf_2")
	_scratch(Vector3(r.end.x - 0.52, UP + 2.0, r.position.y + 4.5), -PI / 2, "SACKGASSE, LEO. FALSCH GERATEN. – J.")
	light(Vector3(-11.5, UP + 3.4, -190), WARM, 8, 0.8)


func _build_lift() -> void:
	var r := LIFT_ROOM
	var top := UP + LIFT_RISE
	var x0 := r.position.x
	var x1 := r.end.x
	var z_hi := r.end.y
	var z_lo := r.position.y
	# Schacht: Boden um die Plattform herum, Wände bis über den oberen Ausgang
	_block(Vector3(x0, UP - 1, -181), Vector3(x1, UP, z_hi), _floor_mat)
	_block(Vector3(x0, UP - 1, z_lo), Vector3(x1, UP, -187), _floor_mat)
	_block(Vector3(x0, UP - 1, -187), Vector3(-2.5, UP, -181), _floor_mat)
	_block(Vector3(2.5, UP - 1, -187), Vector3(x1, UP, -181), _floor_mat)
	_block(Vector3(-2.5, UP - 1, -187), Vector3(2.5, UP - 0.45, -181), _floor_mat)
	_block(Vector3(x0 - 0.5, top + 7, z_lo - 0.5), Vector3(x1 + 0.5, top + 8, z_hi + 0.5), ROCK_MAT)
	_wall_x(x0 - 0.5, z_hi, z_lo, UP - 1, top + 7)
	_wall_x(x1 + 0.5, z_hi, z_lo, UP - 1, top + 7)
	_wall_z(HUB_Z.y - 0.5, x0 - 1, x1 + 1, HUB_TOP, top + 7, [], 1.0)
	_wall_z(z_lo - 0.5, x0 - 1, x1 + 1, UP - 1, top + 7, [[-2.5, 2.5, top, top + 4.5]])
	# Galerie oben vor dem Ausgang, damit man von der Plattform nach hinten aussteigt
	_block(Vector3(x0, top - 0.6, z_lo), Vector3(x1, top, -187.2), _iron_mat)
	# Plattform
	lift = AnimatableBody3D.new()
	lift.name = "Aufzug"
	lift.sync_to_physics = true
	lift.position = Vector3(0, UP - 0.2, -184)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.9, 0.4, 5.9)
	col.shape = box
	lift.add_child(col)
	var mesh := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = Vector3(4.9, 0.4, 5.9)
	mesh.mesh = cube
	mesh.material_override = _iron_mat
	lift.add_child(mesh)
	add_child(lift)
	# Seitengeländer und Querträger mit Seilrolle über der Plattform
	for sx in [-2.35, 2.35]:
		_block(Vector3(sx - 0.08, 0.2, -2.9), Vector3(sx + 0.08, 1.2, 2.9), _iron_mat, true, lift)
		for sz in [-2.8, 2.8]:
			_block(Vector3(sx - 0.12, 0.2, sz - 0.12), Vector3(sx + 0.12, 4.6, sz + 0.12), _iron_mat, false, lift)
	_block(Vector3(-2.5, 4.4, -0.15), Vector3(2.5, 4.7, 0.15), _iron_mat, false, lift)
	_block(Vector3(-0.05, 4.7, -0.05), Vector3(0.05, top + 7 - UP, 0.05), _iron_mat, false, lift)
	var panel := machine("control_panel", Vector3.ZERO, Vector3(0.9, 1.5, 0.8), PI)
	panel.reparent(lift, false)
	panel.position = Vector3(1.4, 0.2, -2.0)
	panel.rotation.y = 0
	light(Vector3(0, UP + 4, -184), WARM, 9, 1.0)
	# Oben: Gang zum Pass mit Portal
	_room(-2.5, 2.5, z_lo - 1, TOP_Z.y, top, top + 4.5, {"n": [[-2.5, 2.5, top, top + 4.5]]})
	var feather := _red_feather()
	feather.position = Vector3(0.5, top + 0.05, -194)
	light(Vector3(0, top + 3.5, -197), Color(0.75, 0.9, 1.0), 9, 1.4)
	light(Vector3(0, top + 3.5, -192), WARM, 6, 0.8)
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
