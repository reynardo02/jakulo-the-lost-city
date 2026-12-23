extends "res://scripts/act3/ruins_kit.gd"
## Level 7 „Die Tempelruinen“ (Anfang von Akt 3), nach dem Akt-3-Plan (Version 2). Spielrichtung -z.
##
## 1. Abstieg: Serpentinenpfad vom Schnee (y 28) in den Dschungel (y 0), eine Eiswand, James'
##    leeres Lager mit Karte, Liane über den Bach. Gelände: level_7_valley.gd.
## 2. Außentor: James läuft vor Leo hindurch und lässt das Fallgitter fallen. Die Seilwinde hebt es
##    nur, solange man kurbelt (Benutzen halten). Der Sperrzahn hängt oben an der Mauer: mit der
##    Schlinge herunterschießen, aufheben, einsetzen, kurbeln. Amaru (befreit) oder ein fremder
##    Wächter steht daneben; nur Amaru verrät: „Tritt nur auf das Auge.“
## 3. Fallenhalle: Platten mit Auge sind sicher, die anderen schießen Pfeile oder Stacheln. Links
##    eine Pfeilwand, die Leo mit der Kiste blockiert (Juwel). Danach Stacheln im Takt und
##    Fledermäuse, die das Fackellicht aufschreckt.
## 4. Hebelkammer: drei Hebel in der Reihenfolge der Wandzeichen. Ein Fehler senkt die Decke.
## 5. Altar: eine zweite Winde hebt die Steinbrücke. Tempelschatz nehmen oder liegen lassen
##    (Decisions.choose_treasure), das zählt in Level 8.
## 6. Tempeltreppe: Blick auf die Stadt, dann rollt die Steinkugel. Nischen, zwei Bruchstellen, am
##    Ende ein Sims (Supersprung; die zersprungene Kugel hinterlässt Stufen für alle anderen).
##
## Alles wird im Code gebaut. Test: tools/test_level_7.gd, Bilder: tools/preview_level_7.gd.

const JamesNpc := preload("res://scripts/act2/james_npc.gd")
const CratePush := preload("res://scripts/act2/crate_push.gd")
const PlateDartTrap := preload("res://scripts/act2/plate_dart_trap.gd")
const ChoiceDialog := preload("res://scripts/choice_dialog.gd")
const IceWall := preload("res://scripts/ice_wall.gd")
const Vine := preload("res://scripts/vine.gd")
const Valley := preload("res://scripts/act3/level_7_valley.gd")
const CityFar := preload("res://scripts/act3/city_far.gd")
const Winch := preload("res://scripts/act3/winch.gd")
const Snake := preload("res://scripts/act3/snake.gd")
const Spikes := preload("res://scripts/act3/spikes.gd")
const DartWall := preload("res://scripts/act3/dart_wall.gd")
const BatSwarm := preload("res://scripts/act3/bat_swarm.gd")
const StoneBall := preload("res://scripts/act3/stone_ball.gd")
const FlickerLight := preload("res://scripts/flicker_light.gd")
const BRUNNEN := preload("res://scenes/brunnen.tscn")
const LEVER_BASE := preload("res://assets/temple/inside/lever_base.glb")
const LEVER_ARM := preload("res://assets/temple/inside/lever_arm.glb")
const PLATE := preload("res://assets/props/pressure_plate.glb")
const STATUE := "temple/giant_statue"

# ---------- Maße ----------
const GATE_Z := -160.5
const GATE_LIFT := 4.7
const WINCH_POS := Vector3(6.6, 0, -157.6)
const PAWL_HOME := Vector3(6.6, 6.2, -159.3)
const PAWL_FLOOR := Vector3(5.2, 0.12, -156.4)
const CAMP := Vector3(5.2, 0, -111.0)
## Fallenhalle: Reihen von vorn nach hinten. E = Auge (sicher), D = Pfeile, S = Stacheln.
const PLATES := ["SESED", "DESES", "SEESS", "DSEDS", "SDEES", "SSDES", "DSSES"]
const CELL := 2.4
const GRID_Z := -168.0
## Platten, die James schon verbraucht hat [Spalte, Reihe]. Ist er wütend (nicht gefolgt), keine.
const SPENT := [[0, 1], [4, 2], [1, 3], [0, 5]]
const LEVERS := [
	{"pos": Vector3(-4.6, 0, -213.0), "sign": "auge"},
	{"pos": Vector3(-3.8, 0, -219.4), "sign": "wasser"},
	{"pos": Vector3(3.8, 0, -219.4), "sign": "sonne"},
]
const LEVER_ORDER := ["wasser", "sonne", "auge"]
const SIGN_NAMES := {"wasser": "Wasser", "sonne": "Sonne", "auge": "Auge"}
const PIT_Z := Vector2(-232, -241)
const WINCH2_POS := Vector3(5.2, 0, -229.4)
const ALTAR := Vector3(0, 0, -245.0)
const STAIR_Z := Vector2(-262, -322)
const CITY_Y := -26.0
const GAPS := [Vector2(-286.5, -288.7), Vector2(-307.5, -309.7)]   # Bruchstellen der Treppe
const NICHES := [[1, -271.0], [-1, -280.0], [1, -296.0], [-1, -302.5], [1, -315.0]]   # Seite, z
const NICHE_HALF := 1.5
const STAIR_HALF := 2.6
const SIMS_Y := -22.6
const END_Z := -330.0
const ALTAR_FLAGS := ["l7_james_gate", "l7_gate_open", "l7_levers", "l7_bridge", "temple_treasure_taken", "temple_treasure_left"]

var valley: Node3D
var james: Node3D
var guard: Node3D
var gate: AnimatableBody3D
var winch: Node3D
var winch2: Node3D
var bridge: AnimatableBody3D
var pawl: Node3D
var plate_traps: Array[Node3D] = []
var snakes: Array[Node3D] = []
var bats: Node3D
var dart_wall: Node3D
var crate: StaticBody3D
var pusher: Node
var lever_arms: Array[Node3D] = []
var lever_done: Array[String] = []
var lever_door: AnimatableBody3D
var ceiling: Node3D
var ceiling_drop := 0
var treasure: Node3D
var ball: Node3D
var ball_rubble: Node3D
var vine: Node3D
var ice_wall: Node3D
var clock := 0.0
var _env: Environment
var _dark := 0.0
var _day_mat: StandardMaterial3D
var _busy := false
var _torch_hint := false
var _brook_lock := false
var _checkpoint := -1
var _wall_mat: ShaderMaterial
var _floor_mat: ShaderMaterial
var _rock_mat: ShaderMaterial
var _iron_mat: ShaderMaterial
var _gold_mat: StandardMaterial3D
var _jade_mat: StandardMaterial3D

## [ID, z, Position]. Sie zählen nur vorwärts.
var _checkpoints := [
	["l7_eis", -67.0, Vector3(-22.6, 16.0, -68.0)],
	["l7_bach", -130.5, Vector3(0, 0.15, -132)],
	["l7_tor", -147.0, Vector3(0, 0.15, -149)],
	["l7_halle", -163.0, Vector3(0, 0.15, -164.5)],
	["l7_gang", -186.0, Vector3(0, 0.15, -190)],
	["l7_hebel", -210.0, Vector3(0, 0.15, -211)],
	["l7_altar", -224.0, Vector3(0, 0.15, -225.5)],
	["l7_treppe", -252.0, Vector3(0, 0.15, -258.5)],
	["l7_sims", -331.0, Vector3(0, SIMS_Y + 0.15, -334)],
]


## Sperrzahn in der Halterung an der Mauer: Ziel für die Schlinge.
class PawlTarget extends Node3D:
	signal shot

	func _ready() -> void:
		add_to_group("sling_target")

	func can_be_hit() -> bool:
		return not GameState.has_flag("l7_pawl_down")

	func sling_hit() -> void:
		shot.emit()


func _ready() -> void:
	rng.seed = 707
	camera_walls = true
	_env = ($WorldEnvironment as WorldEnvironment).environment
	_build_materials()
	valley = Valley.new()
	valley.name = "Tal"
	add_child(valley)
	valley.build(self)
	_build_descent()
	_build_gate()
	_build_hall()
	_build_corridor()
	_build_lever_room()
	_build_altar_room()
	_build_stairs()
	_build_city()
	_build_daylight()
	_setup_tools()
	prompt.outline_size = 14
	prompt.outline_modulate = Color(0.08, 0.05, 0.02)
	james = JamesNpc.new()
	james.name = "James"
	add_child(james)
	james.hide()
	_build_guard()
	pusher = CratePush.new()
	pusher.name = "KisteSchieben"
	add_child(pusher)
	pusher.setup(player, crate)
	_restore()


# ---------- Ablauf ----------

func _restore() -> void:
	var opened := GameState.has_flag("l7_gate_open")
	pawl.visible = not GameState.has_flag("l7_pawl_taken")
	if GameState.has_flag("l7_pawl_down"):
		pawl.global_position = PAWL_FLOOR
		pawl.rotation = Vector3(PI / 2, 0.4, 0)
	winch.set_pawl(GameState.has_flag("l7_pawl_set"))
	# Bevor James hindurchgelaufen ist, steht das Tor offen.
	if opened:
		winch.set_progress(1.0)
	elif not GameState.has_flag("l7_james_gate"):
		_lift_gate(1.0)
		james.global_position = Vector3(1.2, 0, -156.5)
		james.face(Vector3(0, 0, -100))
		james.show()
	if GameState.has_flag("l7_levers"):
		lever_door.position.y = -8.0
		for i in LEVERS.size():
			_set_lever(i, true, 0.0)
	if GameState.has_flag("l7_bridge"):
		winch2.set_progress(1.0)
	if GameState.has_flag(Decisions.TREASURE_TAKEN):
		treasure.hide()
	if GameState.has_flag("l7_ball_done"):
		ball.hide()
	else:
		_show_rubble(false)
	for i in _checkpoints.size():
		if GameState.checkpoint_id == _checkpoints[i][0]:
			_checkpoint = i
	_update_air(1.0)


func _physics_process(delta: float) -> void:
	clock += delta
	_update_air(delta)
	valley.keep_on_path(player)
	var p := player.global_position
	if not in_scene:
		_progress(p)
	_work_winch(winch, WINCH_POS)
	_work_winch(winch2, WINCH2_POS)
	_update_prompt()


func _progress(p: Vector3) -> void:
	for i in _checkpoints.size():
		var c: Array = _checkpoints[i]
		if i > _checkpoint and p.z < c[1] and absf(p.y - c[2].y) < 4.0:
			_checkpoint = i
			GameState.set_checkpoint(c[0], c[2])
	# Bach: ein Leben, und zurück ans Ufer
	if p.y < WATER_LINE and p.z > -131.0 and p.z < -118.0 and not _brook_lock:
		_fall_in_brook()
	# Schlucht in der Altarkammer, Bruchstellen der Treppe
	if p.z < -200.0 and p.z > -262.0 and p.y < -5.0 or p.z <= -262.0 and p.y < stair_y(p.z) - 4.5:
		GameState.player_died(player)
	if _busy or not player.is_physics_processing():
		return
	if not GameState.has_flag("l7_james_gate") and p.z < -131.0 and player.is_on_floor():
		_james_at_gate()
	elif GameState.has_flag("l7_james_gate") and not GameState.has_flag("l7_guard_talk") \
			and p.distance_to(guard.global_position) < 5.0:
		_guard_talk()
	elif p.z < -163.0 and not _torch_hint:
		_torch_hint = true
		if not GameState.is_torch_lit():
			GameState.flash_message("Hier ist es stockdunkel. Fackel: %s" % GameState.action_label("torch"), 3.5)
	elif p.z < -254.5 and not GameState.has_flag("l7_vista"):
		_vista()
	elif p.z < STAIR_Z.x - 1.0 and GameState.has_flag("l7_vista") and not GameState.has_flag("l7_ball_done") \
			and not ball.rolling:
		ball.start()
		GameState.flash_message("Die Steinkugel! Lauf, oder ab in eine Nische!", 2.5)


const WATER_LINE := -2.9


func _fall_in_brook() -> void:
	_brook_lock = true
	sound(player.global_position, preload("res://assets/music/sounds/stone_splash.wav"), 0.0)
	GameState.hurt(player, "Das Schmelzwasser reißt dich mit!")
	if GameState.lives > 0 and player.is_physics_processing():
		var back := -119.0 if player.global_position.z > valley.BROOK_Z or not GameState.has_checkpoint() \
				or _checkpoint < 1 else -131.5
		player.global_position = Vector3(0, 0.2, back)
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
	await get_tree().create_timer(0.5, false).timeout
	_brook_lock = false


## Draußen Morgenlicht, im Tempel fast schwarz: nur Fackel, Glut und Jadelicht.
func _update_air(delta: float) -> void:
	var z := player.global_position.z
	var want := smoothstep(-161.5, -167.0, z) * (1.0 - smoothstep(-246.0, -251.0, z))
	if in_scene and view.global_position.z > -161.0 or in_scene and view.global_position.z < -251.0:
		want = 0.0
	_dark = want if in_scene else move_toward(_dark, want, delta * 1.6)
	_env.ambient_light_energy = lerpf(0.75, 0.1, _dark)
	_env.fog_density = lerpf(0.0022, 0.012, _dark)
	_env.fog_light_color = Color(0.86, 0.72, 0.6).lerp(Color(0.05, 0.04, 0.035), _dark)
	_env.fog_sky_affect = lerpf(0.25, 1.0, _dark)
	($Sonne as DirectionalLight3D).light_energy = lerpf(1.25, 0.0, _dark)
	_day_mat.albedo_color.a = _dark * 0.96
	# Im Tempel sieht man die Stadt nicht, dann muss sie auch niemand zeichnen.
	($Jakulo as Node3D).visible = _dark < 0.98


# ---------- Außentor ----------

func _james_at_gate() -> void:
	_busy = true
	GameState.set_flag("l7_james_gate")
	await _scene_begin()
	_cam(Vector3(3.2, 2.0, -147.0), Vector3(0.6, 1.4, -158))
	var angry := not Decisions.james_followed()
	await _say("James", "Leo?! Bleib endlich weg von mir!" if angry else "Langsam wie immer, Leo. Die Stadt wartet nicht auf dich.", 2.8)
	# Wer ihn in der Schaltkammer getroffen hat, sieht ihn humpeln.
	var hurt := GameState.has_flag(Decisions.JAMES_WOUNDED)
	james.face(Vector3(0, 0, -170))
	james.play("Walk" if hurt else "Run")
	await _move(james, "global_position", Vector3(0, 0, -160.5), 1.9 if hurt else 1.2)
	await _move(james, "global_position", Vector3(0, 0, -164.5), 1.5 if hurt else 1.0)
	sound(Vector3(0, 3, GATE_Z), STONE, 4.0)
	await _move(gate, "position:y", _gate_home, 0.3)
	winch.set_progress(0.0)
	james.face(Vector3(0, 0, -150))
	james.play("Idle")
	_cam(Vector3(4.0, 1.7, -153.4), PAWL_HOME)
	await _say("James", "Den Sperrzahn habe ich euch hoch an die Mauer gehängt. Viel Spaß beim Kurbeln!", 3.4)
	james.hide()
	await _scene_end()
	_busy = false


var _gate_home := 0.0


func _lift_gate(k: float) -> void:
	gate.position.y = _gate_home + GATE_LIFT * k


func _build_guard() -> void:
	guard = Node3D.new()
	guard.name = "Waechter"
	guard.position = Vector3(-5.4, 0, -155.2)
	guard.rotation.y = 0.5
	add_child(guard)
	var friend := Decisions.villager_freed()
	var model := (load("res://assets/village/%s.glb" % ("villager_amaru" if friend else "villager_a")) as PackedScene).instantiate() as Node3D
	guard.add_child(model)
	for animator: AnimationPlayer in model.find_children("*", "AnimationPlayer", true, false):
		if animator.has_animation(&"Idle"):
			animator.get_animation(&"Idle").loop_mode = Animation.LOOP_LINEAR
			animator.play(&"Idle")
	_solid(guard.position + Vector3.UP * 0.9, Vector3(0.6, 1.8, 0.6))


func _guard_talk() -> void:
	_busy = true
	GameState.set_flag("l7_guard_talk")
	await _scene_begin()
	var g := guard.global_position
	_face_player(g)
	guard.rotation.y = atan2(player.global_position.x - g.x, player.global_position.z - g.z)
	_cam(g + Vector3(2.4, 1.75, 2.6), g + Vector3(-0.1, 1.35, 0))
	if Decisions.villager_freed():
		await _say("Amaru", "Leo! Du hast mich aus dem Käfig geholt, also hör zu.", 3.0)
		await _say("Amaru", "Mein Volk hat Jakulo gebaut. Als das Eis kam, gingen sie hinunter, nicht hinauf.", 4.4)
		await _say("Amaru", "Hinter dem Tor liegt die Fallenhalle. Tritt nur auf das Auge.", 4.0)
	else:
		await _say("Wächter", "Noch ein Fremder. Der mit den roten Federn war schon einer zu viel.", 4.0)
		await _say("Leo", "Ich will ihn aufhalten.", 2.2)
		await _say("Wächter", "Das sagen sie alle. Von mir erfährst du nichts.", 3.2)
	await _scene_end()
	_busy = false


func _shoot_pawl() -> void:
	GameState.set_flag("l7_pawl_down")
	sound(PAWL_HOME, STONE, 0.0)
	var fall := create_tween().set_parallel()
	fall.tween_property(pawl, "global_position:x", PAWL_FLOOR.x, 0.75)
	fall.tween_property(pawl, "global_position:z", PAWL_FLOOR.z, 0.75)
	fall.tween_property(pawl, "global_position:y", PAWL_FLOOR.y, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(pawl, "rotation", Vector3(PI / 2 + TAU, 0.4, 0), 0.75)
	fall.chain().tween_callback(func() -> void: sound(PAWL_FLOOR, preload("res://assets/music/sounds/tap.wav"), 2.0))
	GameState.flash_event("Der Sperrzahn fällt herunter.", 2)


func _take_pawl() -> void:
	GameState.set_flag("l7_pawl_taken")
	pawl.hide()
	sound(PAWL_FLOOR, CHIME, -6.0)
	GameState.flash_event("Ein eiserner Sperrzahn. Der gehört ins Zahnrad der Winde.", 3)


func _insert_pawl() -> void:
	GameState.set_flag("l7_pawl_set")
	winch.set_pawl(true)
	sound(WINCH_POS, STONE, -4.0)
	GameState.flash_event("Der Sperrzahn sitzt. Jetzt hält das Seil.", 2.5)


func _gate_opened() -> void:
	GameState.set_flag("l7_gate_open")
	sound(Vector3(0, 3, GATE_Z), STONE, 2.0)
	GameState.flash_event("Das Fallgitter bleibt oben.", 2.5)


## Kurbelt, solange der Spieler davor steht und Benutzen hält.
func _work_winch(which: Node3D, at: Vector3) -> void:
	var flat := player.global_position - at
	var near := not in_scene and not _busy and player.is_physics_processing() \
			and Vector2(flat.x, flat.z).length() < 1.9 and absf(flat.y) < 1.5
	if which == winch:
		near = near and GameState.has_flag("l7_james_gate") and not _pawl_ready()
	which.player_near = near
	which.cranking = near and Input.is_action_pressed("interact")
	if which.cranking and not which.done:
		player.velocity.x = 0.0
		player.velocity.z = 0.0
		_face_player(at)


func _pawl_ready() -> bool:
	return GameState.has_flag("l7_pawl_taken") and not GameState.has_flag("l7_pawl_set")


# ---------- Benutzen-Stellen ----------

func _spots() -> Array[Spot]:
	var list: Array[Spot] = []
	if not GameState.has_note("james_map"):
		list.append(_spot(MAP_POS, 1.7, "Karte ansehen", _read_map))
	if GameState.has_flag("l7_james_gate") and not winch.done:
		if _pawl_ready():
			list.append(_spot(WINCH_POS, 1.9, "Sperrzahn einsetzen", _insert_pawl))
		else:
			list.append(_spot(WINCH_POS, 1.9, "Kurbeln (halten)", _winch_hint))
	if GameState.has_flag("l7_pawl_down") and not GameState.has_flag("l7_pawl_taken"):
		list.append(_spot(PAWL_FLOOR, 1.3, "Sperrzahn aufheben", _take_pawl))
	if pusher and pusher.active:
		list.append(_spot(player.global_position, 99.0, "Kiste loslassen", func() -> void: pusher.release()))
	elif pusher:
		list.append(_spot(crate.global_position, 1.6, "Kiste schieben", func() -> void: pusher.grab()))
	if not GameState.has_flag("l7_levers") and not _busy:
		for i in LEVERS.size():
			if not LEVERS[i].sign in lever_done:
				list.append(_spot(LEVERS[i].pos, 1.6, "Hebel „%s“" % SIGN_NAMES[LEVERS[i].sign], _pull_lever.bind(i)))
		list.append(_spot(SIGN_POS - Vector3(1.0, SIGN_POS.y, 0), 1.6, "Wandzeichen ansehen", _read_signs))
	if not winch2.done:
		list.append(_spot(WINCH2_POS, 1.9, "Kurbeln (halten)", _winch_hint))
	if not Decisions.treasure_decided() and not _busy:
		list.append(_spot(ALTAR + Vector3(0, 0, 1.3), 1.7, "Tempelschatz", _ask_treasure))
	return list


## Beim Schieben steht die Spielerphysik still, dann gilt nur „loslassen“.
func _unhandled_input(event: InputEvent) -> void:
	if pusher and pusher.active and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		pusher.release()
		return
	super(event)


func _update_prompt() -> void:
	super()
	if pusher and pusher.active:
		prompt.text = "%s  Kiste loslassen" % _interact_label()
		prompt.global_position = player.global_position + Vector3.UP * 2.3


## Kurbeln läuft über _work_winch, der Druck selbst löst nichts aus.
func _winch_hint() -> void:
	if winch.player_near and not winch.pawl and not GameState.has_flag("l7_winch_tried"):
		GameState.set_flag("l7_winch_tried")
		GameState.flash_message("Lässt Leo los, rauscht das Gitter zurück. An der Winde fehlt ein Teil.", 4)


func _read_map() -> void:
	sound(MAP_POS, preload("res://assets/music/sounds/tap.wav"), -4.0)
	GameState.unlock_note("james_map")


# ---------- Hebelkammer ----------

func _read_signs() -> void:
	GameState.flash_event("In den Stein gemeißelt: ein Punkt unter dem Wasser, zwei unter der Sonne, drei unter dem Auge.", 5)


func _set_lever(i: int, down: bool, time := 0.35) -> void:
	var angle := 0.55 if down else -0.55
	if time <= 0.0:
		lever_arms[i].rotation.z = angle
	else:
		create_tween().tween_property(lever_arms[i], "rotation:z", angle, time)


func _pull_lever(i: int) -> void:
	if _busy:
		return
	var id: String = LEVERS[i].sign
	sound(LEVERS[i].pos, STONE, -2.0)
	_set_lever(i, true)
	if id != LEVER_ORDER[lever_done.size()]:
		_wrong_lever()
		return
	lever_done.append(id)
	if lever_done.size() == LEVER_ORDER.size():
		GameState.set_flag("l7_levers")
		sound(lever_door.global_position, RUMBLE, 0.0)
		create_tween().tween_property(lever_door, "position:y", -8.0, 2.2).set_trans(Tween.TRANS_SINE)
		create_tween().tween_property(ceiling, "position:y", CEILING_Y, 2.0)
		GameState.flash_event("Die Steintür versinkt im Boden.", 2.5)


## Falsche Reihenfolge: Die Decke kommt ein Stück herunter, die Hebel springen zurück. Niemand
## stirbt; nach dem dritten Fehler zieht sie sich wieder hoch.
func _wrong_lever() -> void:
	_busy = true
	lever_done.clear()
	ceiling_drop = (ceiling_drop + 1) % 4
	sound(Vector3(0, 4, -215), RUMBLE, 4.0)
	GameState.flash_message("Die Decke senkt sich! Die Hebel springen zurück." if ceiling_drop > 0 else "Knirschend fährt die Decke wieder hoch.", 3)
	create_tween().tween_property(ceiling, "position:y", CEILING_Y - ceiling_drop * 1.35, 0.9).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.7, false).timeout
	for i in LEVERS.size():
		_set_lever(i, false)
	await get_tree().create_timer(0.4, false).timeout
	_busy = false


# ---------- Altar ----------

func _bridge_up() -> void:
	GameState.set_flag("l7_bridge")
	sound(Vector3(0, 0, -236), STONE, 2.0)


func _ask_treasure() -> void:
	_busy = true
	var dialog := ChoiceDialog.new()
	add_child(dialog)
	dialog.ask("Der Tempelschatz", "Goldmünzen, jede mit dem Auge darauf. Zwei steinerne Wächter sehen zu. Nimmst du den Schatz?", "Nehmen (15 Münzen)", "Liegen lassen")
	var take: bool = await dialog.chosen
	dialog.queue_free()
	Decisions.choose_treasure(take)
	GameState.pin_checkpoint("l7_altar2", Vector3(0, 0.15, -243.0), ALTAR_FLAGS)
	if take:
		treasure.hide()
		GameState.add_kept_coins(15)
		sound(ALTAR, CHIME, 2.0)
		sound(ALTAR, RUMBLE, 2.0)
		_shake(1.6)
		GameState.flash_event("15 Münzen! Tief unter der Stadt knirscht Stein, als wäre etwas aufgewacht.", 5)
	else:
		sound(ALTAR, CHIME, -8.0)
		GameState.unlock_note("golden_eye")
	_busy = false


func _shake(seconds: float) -> void:
	var tween := create_tween()
	for i in int(seconds / 0.05):
		tween.tween_property(chase, "h_offset", rng.randf_range(-0.07, 0.07), 0.05)
	tween.tween_property(chase, "h_offset", 0.0, 0.05)


# ---------- Tempeltreppe ----------

func stair_y(z: float) -> float:
	return lerpf(0.0, CITY_Y, clampf((STAIR_Z.x - z) / (STAIR_Z.x - STAIR_Z.y), 0.0, 1.0))


## Blick auf Jakulo, James verschwindet unten in den Gassen, dann löst sich die Kugel.
func _vista() -> void:
	_busy = true
	await _scene_begin()
	_face_player(Vector3(0, 0, -400))
	_cam(Vector3(5.5, 3.4, -256.5), Vector3(0, -10, -420))
	create_tween().tween_property(view, "global_position", Vector3(3.0, 7.5, -261.0), 6.0).set_trans(Tween.TRANS_SINE)
	await _say("", "Jakulo", 2.6)
	await _say("Leo", "Die verlorene Stadt. Sie ist gar nicht verloren. Sie blüht.", 3.4)
	james.global_position = Vector3(0.6, SIMS_Y, -333.0)
	james.face(Vector3(0, SIMS_Y, -400))
	james.show()
	james.play("Run")
	_cam(Vector3(3.5, SIMS_Y + 5.0, -318.0), Vector3(0, SIMS_Y + 0.8, -338))
	await _move(james, "global_position", Vector3(-1.5, SIMS_Y, -340.0), 1.8)
	james.hide()
	await _say("Leo", "Rote Federn. James!", 1.8)
	_cam(Vector3(4.6, 2.2, -262.0), Vector3(0, 9.0, -250))
	sound(ball.global_position, STONE, 4.0)
	var shake := 0.0 if skipping else 1.0
	for i in 6:
		await _move(ball, "rotation:z", 0.05 * shake * (1 if i % 2 else -1), 0.12)
	ball.rotation.z = 0.0
	await _say("Leo", "Oh nein.", 1.2)
	GameState.set_flag("l7_vista")
	await _scene_end()
	_busy = false


func _ball_crashed() -> void:
	GameState.set_flag("l7_ball_done")
	_shake(0.6)
	_show_rubble(true)


## Trümmer der Kugel am Fuß des Sims, als Stufen begehbar.
func _show_rubble(on: bool) -> void:
	ball_rubble.visible = on
	for shape: CollisionShape3D in ball_rubble.find_children("*", "CollisionShape3D", true, false):
		shape.set_deferred("disabled", not on)


# ---------- Bau: Materialien und kleine Teile ----------

func _build_materials() -> void:
	_wall_mat = _stone("wall", 6.0, Vector3(1.0, 0.92, 0.78))
	_floor_mat = _stone("floor", 6.0, Vector3(0.95, 0.88, 0.76))
	_rock_mat = _stone("rock", 9.0, Vector3(0.72, 0.7, 0.62))
	_iron_mat = _stone("iron", 4.0, Vector3(0.5, 0.44, 0.38), 0.5, true)
	_gold_mat = StandardMaterial3D.new()
	_gold_mat.albedo_color = Color(1.0, 0.72, 0.24)
	_gold_mat.metallic = 0.75
	_gold_mat.roughness = 0.32
	_gold_mat.emission_enabled = true
	_gold_mat.emission = Color(0.8, 0.45, 0.08)
	_gold_mat.emission_energy_multiplier = 0.45
	_jade_mat = StandardMaterial3D.new()
	_jade_mat.albedo_color = Color(0.2, 0.75, 0.62)
	_jade_mat.emission_enabled = true
	_jade_mat.emission = Color(0.12, 0.8, 0.62)
	_jade_mat.emission_energy_multiplier = 0.9
	_jade_mat.roughness = 0.4


func _mesh_part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, turn := Vector3.ZERO, size := Vector3.ONE) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	node.rotation = turn
	node.scale = size
	node.material_override = mat
	parent.add_child(node)
	return node


## Zeichen (Auge, Sonne, Wasser) flach in der xy-Ebene, etwa `size` m breit.
func _symbol(kind: String, parent: Node3D, pos: Vector3, size: float, mat: Material, turn := Vector3.ZERO) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation = turn
	holder.scale = Vector3.ONE * size
	parent.add_child(holder)
	var bar := BoxMesh.new()
	bar.size = Vector3.ONE
	match kind:
		"auge":
			# Mandel aus zwei Bögen, in der Mitte die Pupille
			for side in [-1, 1]:
				for i in 8:
					var next := Vector2(lerpf(-0.5, 0.5, (i + 1) / 8.0), sin((i + 1) / 8.0 * PI) * 0.27 * side)
					var from := Vector2(lerpf(-0.5, 0.5, i / 8.0), sin(i / 8.0 * PI) * 0.27 * side)
					var mid := (from + next) / 2
					_mesh_part(holder, bar, Vector3(mid.x, mid.y, 0), mat, Vector3(0, 0, (next - from).angle()), Vector3(from.distance_to(next) + 0.03, 0.06, 0.05))
			var ball_mesh := SphereMesh.new()
			_mesh_part(holder, ball_mesh, Vector3.ZERO, mat, Vector3.ZERO, Vector3(0.26, 0.26, 0.1))
		"sonne":
			var disc := CylinderMesh.new()
			disc.top_radius = 0.2
			disc.bottom_radius = 0.2
			disc.height = 0.05
			_mesh_part(holder, disc, Vector3.ZERO, mat, Vector3(PI / 2, 0, 0))
			for i in 8:
				var a := TAU * i / 8
				_mesh_part(holder, bar, Vector3(cos(a), sin(a), 0) * 0.37, mat, Vector3(0, 0, a), Vector3(0.19, 0.06, 0.05))
		"wasser":
			for row in 3:
				for i in 6:
					var up := 1 if i % 2 else -1
					_mesh_part(holder, bar, Vector3(-0.42 + i * 0.168, 0.24 - row * 0.24, 0), mat, Vector3(0, 0, up * 0.6), Vector3(0.21, 0.055, 0.05))
	return holder


func _lintel(z: float, half: float, bottom := 4.8) -> void:
	_block(Vector3(-half, bottom, z - 0.5), Vector3(half, 8.4, z + 0.5), _wall_mat)


## Boden mit eigener Steinfläche, `depth` dick.
func _slab(x0: float, x1: float, z0: float, z1: float, y := 0.0, depth := 0.6) -> void:
	_block(Vector3(x0, y - depth, z0), Vector3(x1, y, z1), _floor_mat)


func _brazier(pos: Vector3) -> void:
	prop("props/stone_brazier", pos, 1.2, rng.randf() * TAU)
	_solid(pos + Vector3.UP * 0.6, Vector3(0.9, 1.2, 0.9))
	var glow := OmniLight3D.new()
	glow.set_script(FlickerLight)
	glow.position = pos + Vector3.UP * 1.7
	glow.light_color = Color("ff9a48")
	glow.omni_range = 8.0
	glow.light_energy = 1.9
	add_child(glow)
	var ember := StandardMaterial3D.new()
	ember.albedo_color = Color(1.0, 0.45, 0.1)
	ember.emission_enabled = true
	ember.emission = Color(1.0, 0.4, 0.08)
	ember.emission_energy_multiplier = 3.0
	for i in 5:
		var coal := SphereMesh.new()
		coal.radius = 0.11
		coal.height = 0.18
		coal.radial_segments = 8
		coal.rings = 4
		var a := TAU * i / 5
		_mesh_part(self, coal, pos + Vector3(cos(a) * 0.16, 1.16, sin(a) * 0.16), ember)


func _feather(pos: Vector3, yaw: float) -> void:
	var arrow := _red_arrow(pos, yaw)
	arrow.scale = Vector3.ONE * 1.3
	add_child(arrow)


func _add_snake(pos: Vector3, jar: bool, flee: Vector3) -> void:
	var snake := Snake.new()
	snake.in_jar = jar
	snake.flee_dir = flee
	snake.position = pos
	add_child(snake)
	snakes.append(snake)


# ---------- Bau: Abstieg ----------

const MAP_POS := Vector3(3.6, 0.0, -110.2)


func _build_descent() -> void:
	# Felstor am Kesselrand, durch das Leo vom Pass kommt
	prop("ruins/ruin_pillar_broken", Vector3(-3.6, 27.9, 7.0), 3.4, 0.4)
	prop("ruins/pillar", Vector3(3.6, 27.9, 7.0), 4.2)
	prop("ruins/ruin_rubble", Vector3(-3.2, 27.9, 3.5), 0.8, 1.0)
	# Rückwand hinter dem Start
	_block(Vector3(-9, 24, 9.4), Vector3(9, 36, 11.4), _rock_mat)
	_build_ice_wall(Vector3(-26, 15.0, -53.0), 3.6)
	# James' Spur
	_feather(Vector3(-1.2, valley.height(-1.2, -5) + 0.06, -5), 0.9)
	_feather(Vector3(26.0, valley.height(26, -21) + 0.06, -21), 2.6)
	_feather(Vector3(-8.0, valley.height(-8, -76.5) + 0.06, -76.5), 1.7)
	# Lager: Schlafrolle und Rucksack, kalte Feuerstelle, die Karte auf einem Stein
	prop("props/explorer_camp", CAMP, 1.1, -0.7)
	prop("deco/campfire", Vector3(2.6, 0.12, -113.0), 0.35)
	light(Vector3(2.6, 0.6, -113.0), Color("ff7a35"), 3.0, 0.7)
	prop("deco/river_stone", MAP_POS + Vector3(0, 0.05, 0), 0.45)
	_paper(MAP_POS + Vector3(0, 0.62, 0), 0.4)
	_feather(MAP_POS + Vector3(-0.5, 0.2, 0.7), 2.2)
	_add_snake(Vector3(13.0, valley.height(13, -97.6), -97.6), false, Vector3(1, 0, -0.6))
	_add_snake(Vector3(-3.6, valley.height(-3.6, -115.5), -115.5), false, Vector3(-1, 0, 0.1))
	# Liane über den Bach, an einem dicken Ast
	var bark := StandardMaterial3D.new()
	bark.albedo_texture = preload("res://assets/cave/textures/wood_planks_diffuse_1k.jpg")
	bark.albedo_color = Color(0.4, 0.33, 0.24)
	bark.uv1_triplanar = true
	bark.uv1_scale = Vector3.ONE * 0.5
	bark.roughness = 1.0
	var limb := CylinderMesh.new()
	limb.top_radius = 0.16
	limb.bottom_radius = 0.42
	limb.height = 12.0
	_mesh_part(self, limb, Vector3(4.6, 7.4, valley.BROOK_Z), bark, Vector3(0, 0, PI / 2 - 0.1))
	prop("nature/jungle/giant_tree", Vector3(10.6, valley.height(10.6, valley.BROOK_Z) - 0.4, valley.BROOK_Z), 15.0, 0.6)
	prop("nature/roots", Vector3(5.2, -0.1, -130.0), 1.1, 0.3)
	vine = Node3D.new()
	vine.name = "Liane"
	vine.set_script(Vine)
	vine.set("length", 6.0)
	vine.set("max_swing_speed", 8.0)
	vine.set("max_angle_deg", 60.0)
	vine.position = Vector3(0, 7.1, valley.BROOK_Z)
	add_child(vine)
	_coin(Vector3(29.0, valley.height(29, -26), -26))
	_coin(Vector3(20.0, valley.height(20, -92), -92))


## Gefrorener Wasserfall quer über den Pfad (scripts/ice_wall.gd).
func _build_ice_wall(foot: Vector3, high: float) -> void:
	var size := Vector3(7.0, high, 2.4)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/level6/ice.gdshader")
	ice_wall = Node3D.new()
	ice_wall.name = "Eiswand"
	ice_wall.position = foot
	ice_wall.set_script(IceWall)
	var area := Area3D.new()
	area.name = "Area"
	area.collision_layer = 0
	area.collision_mask = 2
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, 2.2, 2.2)
	shape.shape = box
	shape.position = Vector3(0, 1.0, 1.2)
	area.add_child(shape)
	ice_wall.add_child(area)
	_block(Vector3(-size.x / 2, -1.0, 0.225 - size.z), Vector3(size.x / 2, size.y, 0.225), mat, true, ice_wall)
	# Gefrorene Wasserzungen vor dem Block, oben eine Schneekappe
	var tongue := CylinderMesh.new()
	tongue.radial_segments = 14
	for i in 13:
		var thick := rng.randf_range(0.42, 0.75)
		var tall := high * rng.randf_range(0.86, 1.0)
		_mesh_part(ice_wall, tongue, Vector3(-3.4 + i * 0.57, tall / 2 - 0.1, 0.3 - thick * 0.8), mat, Vector3(0, rng.randf() * TAU, 0), Vector3(thick * 2, tall / 2, thick * 1.8))
	var snow := StandardMaterial3D.new()
	snow.albedo_color = Color(0.93, 0.95, 1.0)
	snow.roughness = 0.9
	var lump := SphereMesh.new()
	for i in 12:
		_mesh_part(ice_wall, lump, Vector3(-3.3 + i * 0.6, high - 0.12, rng.randf_range(-0.5, -0.1)), snow, Vector3.ZERO, Vector3(1.3, rng.randf_range(0.4, 0.62), rng.randf_range(1.2, 1.8)))
	var paths: Array[NodePath] = []
	for i in 3:
		var mark := Marker3D.new()
		mark.name = "Griff%d" % (i + 1)
		mark.position = Vector3(0, high + 0.05, -0.75) if i == 2 else Vector3(0, high * (i + 1) / 3.0, 0.35)
		ice_wall.add_child(mark)
		paths.append(NodePath(String(mark.name)))
	ice_wall.set("holds", paths)
	add_child(ice_wall)


# ---------- Bau: Außentor ----------

func _build_gate() -> void:
	# Mauer mit Vorsprüngen, oben gebrochen
	for side in [-1, 1]:
		_block(Vector3(side * 2.0, -2, GATE_Z - 0.9), Vector3(side * 26.0, 9.4, GATE_Z + 0.9), _wall_mat)
		_block(Vector3(side * 26.0, -2, GATE_Z - 1.6), Vector3(side * 46.0, 7.0, GATE_Z + 1.6), _wall_mat)
		_block(Vector3(side * 2.0, -1, GATE_Z - 1.3), Vector3(side * 3.5, 10.6, GATE_Z + 1.5), _wall_mat)
		for i in 8:
			var x: float = side * (5.0 + i * 2.9)
			_block(Vector3(x - 0.7, 9.4, GATE_Z - 0.9), Vector3(x + 0.7, 10.1 + 0.5 * rng.randf(), GATE_Z + 0.9), _wall_mat, false)
		prop(STATUE, Vector3(side * 10.8, 0, -157.6), 5.6, 0.0)
		_solid(Vector3(side * 10.8, 1.5, -157.6), Vector3(2.6, 3.0, 2.0))
		prop("nature/liana_long", Vector3(side * 15.5, 4.4, -159.4), 5.0, side * 0.6)
		_brazier(Vector3(side * 3.6, 0, -156.0))
	_block(Vector3(-2.0, 5.0, GATE_Z - 1.1), Vector3(2.0, 10.6, GATE_Z + 1.3), _wall_mat)
	_block(Vector3(-4.0, 10.6, GATE_Z - 1.4), Vector3(4.0, 11.5, GATE_Z + 1.7), _wall_mat)
	# Das goldene Auge über dem Tor
	_symbol("auge", self, Vector3(0, 7.7, GATE_Z + 1.36), 3.0, _gold_mat)
	# Fallgitter
	gate = AnimatableBody3D.new()
	gate.name = "Fallgitter"
	gate.sync_to_physics = false
	gate.position = Vector3(0, 0, GATE_Z)
	add_child(gate)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 5.0, 0.3)
	shape.shape = box
	shape.position.y = 2.5
	gate.add_child(shape)
	for i in 9:
		_block(Vector3(-1.86 + i * 0.465 - 0.05, 0.12, -0.05), Vector3(-1.86 + i * 0.465 + 0.05, 5.0, 0.05), _iron_mat, false, gate)
	for y in [0.7, 1.9, 3.1, 4.3]:
		_block(Vector3(-2.0, y - 0.06, -0.08), Vector3(2.0, y + 0.06, 0.08), _iron_mat, false, gate)
	_gate_home = gate.position.y
	# Winde und Seil über die Mauer
	winch = Winch.new()
	winch.name = "Winde"
	winch.position = WINCH_POS
	add_child(winch)
	winch.changed.connect(_lift_gate)
	winch.finished.connect(_gate_opened)
	var rope := StandardMaterial3D.new()
	rope.albedo_color = Color(0.6, 0.48, 0.3)
	_rope(WINCH_POS + Vector3(0, 1.2, 0), Vector3(7.5, 9.7, -159.3), rope)
	_rope(Vector3(7.5, 9.7, -159.3), Vector3(0, 10.3, GATE_Z + 1.5), rope)
	# Halterung mit dem Sperrzahn, daneben steckt James' Pfeil
	_block(PAWL_HOME + Vector3(-0.4, 0.5, -0.35), PAWL_HOME + Vector3(0.4, 0.62, 0.15), _iron_mat, false)
	pawl = PawlTarget.new()
	pawl.name = "Sperrzahn"
	pawl.position = PAWL_HOME
	add_child(pawl)
	var model := Winch.make_pawl(_gold_mat)
	model.scale = Vector3.ONE * 1.9
	pawl.add_child(model)
	pawl.shot.connect(_shoot_pawl)
	_feather(PAWL_HOME + Vector3(0.7, 0.1, 0.1), 0.0)
	var well := BRUNNEN.instantiate() as Node3D
	well.position = Vector3(-7.2, 0, -148.5)
	add_child(well)
	var mark := prop("props/checkpoint", Vector3(5.0, 0, -147.0), 2.4)
	mark.name = "Wegmarke"
	_add_snake(Vector3(8.8, 0, -151.6), true, Vector3(1, 0, 0.5))


func _rope(from: Vector3, to: Vector3, mat: Material) -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = 0.035
	tube.bottom_radius = 0.035
	tube.height = from.distance_to(to)
	tube.radial_segments = 8
	var node := _mesh_part(self, tube, (from + to) / 2, mat)
	node.basis = Basis(Quaternion(Vector3.UP, (to - from).normalized()))


# ---------- Bau: Fallenhalle ----------

func _build_hall() -> void:
	# Vorraum und Landung: durchgehender Boden, dazwischen das Plattenfeld
	_slab(-7, 7, GATE_Z + 0.9, GRID_Z)
	_slab(-7, 7, GRID_Z - CELL * PLATES.size(), -193.0)
	_block(Vector3(-7, -0.9, GRID_Z), Vector3(7, -0.02, GRID_Z - CELL * PLATES.size()), _rock_mat)
	_temple_roof(-7.2, 7.2, -161.2, -193.4)
	for d in range(163, 193, 4):
		for side in [-1, 1]:
			if side < 0 and d == 187:
				continue
			_wall(side * 6.4, d, -side * PI / 2, d % 12 == 7)
	for side in [-1, 1]:
		_wall(side * 4.0, 193.4)
		_pillar(Vector3(side * 5.1, 0, -164.0))
		_jade_mask(Vector3(side * 5.75, 3.6, -190.8), -side * PI / 2)
		light(Vector3(side * 4.4, 3.4, -190.6), JADE, 6, 0.9)
	_lintel(-193.4, 2.0)
	_brazier(Vector3(4.9, 0, -167.0))
	_brazier(Vector3(-4.9, 0, -167.0))
	light(Vector3(0, 6.4, -177), Color("ffb36b"), 13, 0.55)
	for row in PLATES.size():
		for col in 5:
			_plate(row, col, PLATES[row][col])
	# Alkoven mit der Pfeilwand: Kiste davorschieben, dann ist der Weg zum Juwel frei
	_slab(-14.4, -7, -189.4, -184.6)
	_temple_roof(-14.6, -6.0, -184.2, -189.8)
	for x in [-8.0, -12.0]:
		_wall(x, 184.6, PI)
		_wall(x, 189.4)
	_wall(-14.4, 187, PI / 2, true, 5.0)
	dart_wall = DartWall.new()
	dart_wall.name = "Pfeilwand"
	dart_wall.position = Vector3(-10.0, 0, -188.84)
	add_child(dart_wall)
	light(Vector3(-12.6, 2.6, -187), JADE, 5, 1.2)
	_jewel(Vector3(-13.0, 0.8, -186.4), "jewel_l7_1")
	crate = StaticBody3D.new()
	crate.name = "Kiste"
	add_child(crate)
	crate.position = Vector3(-4.2, 0, -188.0)
	var form := CollisionShape3D.new()
	form.name = "Form"
	var box := BoxShape3D.new()
	box.size = Vector3(1.3, 1.4, 1.0)
	form.shape = box
	form.position.y = 0.7
	crate.add_child(form)
	_fitted(preload("res://assets/props/crate_expedition.glb"), AABB(Vector3(-0.65, 0, -0.5), Vector3(1.3, 1.4, 1.0)), Vector3.ZERO, 0.0, crate)
	_add_snake(Vector3(4.6, 0, -187.6), true, Vector3(0.2, 0, -1))
	_feather(Vector3(1.4, 0.08, -186.6), 0.4)


func plate_pos(row: int, col: int) -> Vector3:
	return Vector3((col - 2) * CELL, 0, GRID_Z - (row + 0.5) * CELL)


func _plate(row: int, col: int, kind: String) -> void:
	var at := plate_pos(row, col)
	# Tragender Boden unter der Platte
	_block(at + Vector3(-CELL / 2, -0.3, -CELL / 2), at + Vector3(CELL / 2, 0, CELL / 2), null)
	var dress := func(holder: Node3D, size: float) -> void:
		_dim(_fitted(PLATE, AABB(Vector3(-size / 2, -0.06, -size / 2), Vector3(size, 0.09, size)), Vector3.ZERO, 0.0, holder))
	if kind == "E":
		var safe := Node3D.new()
		safe.position = at
		add_child(safe)
		dress.call(safe, 2.3)
		_symbol("auge", safe, Vector3(0, 0.045, 0), 1.5, _jade_mat, Vector3(-PI / 2, 0, 0))
		return
	var spent := [col, row] in SPENT and not Decisions.james_refused()
	if kind == "D":
		var trap := PlateDartTrap.new()
		trap.wall = at.x + 5.9
		trap.plate_size = 1.9
		trap.push = 0.5
		trap.active = not spent
		trap.position = at
		add_child(trap)
		trap.dress(func(holder: Node3D, _size: float) -> void: dress.call(holder, 2.3))
		plate_traps.append(trap)
	else:
		var holder := Node3D.new()
		holder.position = at
		add_child(holder)
		dress.call(holder, 2.3)
		var trap := Spikes.new()
		trap.size = Vector2(1.9, 1.9)
		trap.active = not spent
		trap.position = at
		add_child(trap)
		plate_traps.append(trap)
		if spent:
			holder.position.y -= 0.05
	# James' Spuren: Pfeile auf verbrauchten Platten, aber auch auf ein paar, die nachgeladen haben
	if spent or [col, row] in [[4, 0], [3, 3]]:
		for i in 3:
			_loose_dart(at + Vector3(rng.randf_range(-0.8, 0.8), 0.07, rng.randf_range(-0.8, 0.8)))


func _loose_dart(pos: Vector3) -> void:
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.0
	shaft.bottom_radius = 0.03
	shaft.height = 0.7
	shaft.radial_segments = 6
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.5, 0.37, 0.22)
	_mesh_part(self, shaft, pos, wood, Vector3(PI / 2, rng.randf() * TAU, 0))


## Steindach, oben bewachsen, damit der Tempel vom Pfad aus wie eine Ruine im Dschungel wirkt.
func _temple_roof(x0: float, x1: float, z0: float, z1: float) -> void:
	_block(Vector3(x0, 8.0, z0), Vector3(x1, 8.8, z1), _wall_mat)
	var count := int(absf(z1 - z0) / 5.0)
	for i in count:
		var at := Vector3(rng.randf_range(x0 + 1, x1 - 1), 8.75, lerpf(z0, z1, (i + 0.5) / count))
		tuft(at, rng.randf_range(0.9, 2.0))


# ---------- Bau: Gang mit Stacheln und Fledermäusen ----------

func _build_corridor() -> void:
	_slab(-2.4, 2.4, -193.0, -209.0)
	_temple_roof(-2.8, 2.8, -193.4, -208.8)
	for d in [195.4, 199.4, 203.4, 207.0]:
		for side in [-1, 1]:
			_wall(side * 2.4, d, -side * PI / 2)
	var step := 0
	for z in [-196.5, -199.3, -202.1]:
		var strip := Spikes.new()
		strip.size = Vector2(3.8, 1.1)
		strip.beat = 2.6
		strip.offset = step * 0.75
		strip.position = Vector3(0, 0, z)
		add_child(strip)
		step += 1
	light(Vector3(0, 3.4, -195), GOLD, 5, 0.9)
	bats = BatSwarm.new()
	bats.name = "Fledermaeuse"
	bats.position = Vector3(0, 7.2, -206.4)
	bats.radius = 2.9
	bats.push = Vector3(0, 0, 2.4)
	add_child(bats)
	# Schwaches Jadelicht: Mit ausgeschalteter Fackel findet man trotzdem weiter
	_jade_mask(Vector3(1.75, 2.6, -205.0), -PI / 2, 0.9)
	light(Vector3(0, 2.6, -205.5), JADE, 5.5, 1.1)
	_coin(Vector3(0, 0, -204.6))


# ---------- Bau: Hebelkammer ----------

const CEILING_Y := 7.6
const SIGN_POS := Vector3(5.7, 2.3, -213.0)


func _build_lever_room() -> void:
	_slab(-7, 7, -209.0, -222.4)
	_temple_roof(-7.2, 7.2, -208.4, -222.0)
	for d in [211.0, 215.0, 219.0]:
		for side in [-1, 1]:
			_wall(side * 6.4, d, -side * PI / 2)
	for side in [-1, 1]:
		_wall(side * 4.4, 208.8, PI)
		_brazier(Vector3(side * 5.0, 0, -210.6))
	_lintel(-208.8, 2.4)
	ceiling = Node3D.new()
	ceiling.name = "Senkdecke"
	ceiling.position = Vector3(0, CEILING_Y, -215.4)
	add_child(ceiling)
	_block(Vector3(-5.7, 0, -5.9), Vector3(5.7, 1.0, 5.9), _stone("wall", 6.0, Vector3(0.8, 0.72, 0.6), 0.0, true), false, ceiling)
	var spike := CylinderMesh.new()
	spike.top_radius = 0.16
	spike.bottom_radius = 0.0
	spike.height = 0.5
	spike.radial_segments = 6
	for i in 5:
		for j in 5:
			_mesh_part(ceiling, spike, Vector3((i - 2) * 2.1, -0.25, (j - 2) * 2.1), _iron_mat)
	for i in LEVERS.size():
		var at: Vector3 = LEVERS[i].pos
		_model(LEVER_BASE, at)
		_solid(at + Vector3.UP * 0.4, Vector3(1.0, 0.8, 1.0))
		lever_arms.append(_model(LEVER_ARM, at + Vector3.UP * 0.8))
		_set_lever(i, false, 0.0)
		# Zeichen des Hebels an der Wand dahinter
		var side := at.x < -4.0 and at.z > -216.0
		var spot := Vector3(-5.68, 2.5, at.z) if side else Vector3(at.x, 2.5, -220.7)
		_symbol(LEVERS[i].sign, self, spot, 0.95, _gold_mat, Vector3(0, PI / 2 if side else 0.0, 0))
		light(at + Vector3(0.6 if side else 0.0, 2.6, 0.0 if side else 1.2), GOLD, 4, 1.1)
	# Reihenfolge: Zeichen mit einem, zwei, drei Punkten
	var pip := SphereMesh.new()
	for i in LEVER_ORDER.size():
		var z := SIGN_POS.z - 1.35 + i * 1.35
		_symbol(LEVER_ORDER[i], self, Vector3(SIGN_POS.x, SIGN_POS.y + 0.25, z), 0.95, _jade_mat, Vector3(0, -PI / 2, 0))
		for k in i + 1:
			_mesh_part(self, pip, Vector3(SIGN_POS.x, SIGN_POS.y - 0.6, z + (k - i / 2.0) * 0.26), _jade_mat, Vector3.ZERO, Vector3(0.08, 0.15, 0.15))
	light(SIGN_POS + Vector3(-1.4, 0.6, 0), JADE, 5, 1.0)
	# Rückwand mit Steintür (gemeinsam mit der Altarkammer)
	for side in [-1, 1]:
		_wall(side * 4.0, 221.6)
		_wall(side * 8.0, 221.6)
	_lintel(-221.6, 2.0)
	lever_door = AnimatableBody3D.new()
	lever_door.name = "Steintuer"
	lever_door.sync_to_physics = false
	lever_door.position = Vector3(0, 0, -221.6)
	add_child(lever_door)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.2, 5.0, 0.6)
	shape.shape = box
	shape.position.y = 2.5
	lever_door.add_child(shape)
	_block(Vector3(-2.05, 0, -0.3), Vector3(2.05, 4.9, 0.3), _stone("floor", 5.0, Vector3(0.85, 0.75, 0.6), 0.0, true), false, lever_door)
	_symbol("auge", lever_door, Vector3(0, 2.7, 0.34), 2.0, _gold_mat)


# ---------- Bau: Altarkammer ----------

func _build_altar_room() -> void:
	_slab(-11, 11, -221.2, PIT_Z.x)
	_slab(-11, 11, PIT_Z.y, -251.0)
	# Schacht: Wände, tief unten schwarzes Wasser
	_block(Vector3(-11, -14, PIT_Z.x), Vector3(11, -0.6, PIT_Z.x + 1.0), _rock_mat)
	_block(Vector3(-11, -14, PIT_Z.y - 1.0), Vector3(11, -0.6, PIT_Z.y), _rock_mat)
	for side in [-1, 1]:
		_block(Vector3(side * 10.2, -14, PIT_Z.y), Vector3(side * 11.4, 0.0, PIT_Z.x), _rock_mat)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.01, 0.05, 0.05)
	water.roughness = 0.08
	_block(Vector3(-11, -9.2, PIT_Z.y), Vector3(11, -9.0, PIT_Z.x), water, false)
	light(Vector3(0, -4.5, -236.5), JADE, 9, 0.8)
	_temple_roof(-11.2, 11.2, -221.2, -251.0)
	for d in range(224, 250, 4):
		for side in [-1, 1]:
			_wall(side * 10.4, d, -side * PI / 2, d % 12 == 8)
	_wall(-10.4, 249.5, PI / 2, false, 3.0)
	_wall(10.4, 249.5, -PI / 2, false, 3.0)
	for side in [-1, 1]:
		_wall(side * 4.0, 222.3, PI)
		_wall(side * 8.0, 222.3, PI)
		_wall(side * 4.0, 250.6)
		_wall(side * 8.0, 250.6)
		_brazier(Vector3(side * 8.4, 0, -224.4))
		_brazier(Vector3(side * 3.4, 0, -246.4))
		_pillar(Vector3(side * 7.6, 0, -230.2))
		_solid(Vector3(side * 7.6, 4, -230.2), Vector3(1.4, 8, 1.4))
		prop(STATUE, Vector3(side * 6.6, 0, -246.6), 4.6, 0.0)
		_solid(Vector3(side * 6.6, 1.5, -246.6), Vector3(2.0, 3.0, 1.6))
		# Goldene Augen der Steinwächter
		light(Vector3(side * 6.6, 3.6, -245.0), GOLD, 3.5, 1.2)
	_lintel(-250.6, 2.0)
	light(Vector3(0, 6.2, -226.5), Color("ffb36b"), 10, 0.7)
	# Steinbrücke im Schacht
	bridge = AnimatableBody3D.new()
	bridge.name = "Steinbruecke"
	bridge.sync_to_physics = false
	bridge.position = Vector3(0, -7.0, (PIT_Z.x + PIT_Z.y) / 2)
	add_child(bridge)
	var half := (PIT_Z.x - PIT_Z.y) / 2
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.2, 0.8, half * 2)
	shape.shape = box
	shape.position.y = -0.4
	bridge.add_child(shape)
	_block(Vector3(-1.6, -0.8, -half + 0.02), Vector3(1.6, -0.002, half - 0.02), _stone("floor", 5.0, Vector3(0.95, 0.88, 0.76), 0.0, true), false, bridge)
	_block(Vector3(-1.1, -8.0, -1.2), Vector3(1.1, -0.8, 1.2), _stone("rock", 5.0, Vector3(0.8, 0.76, 0.68), 0.0, true), false, bridge)
	winch2 = Winch.new()
	winch2.name = "AltarWinde"
	winch2.pawl = true
	winch2.raise_time = 4.5
	winch2.position = WINCH2_POS
	add_child(winch2)
	winch2.changed.connect(func(k: float) -> void: bridge.position.y = lerpf(-7.0, 0.0, k))
	winch2.finished.connect(_bridge_up)
	light(WINCH2_POS + Vector3(-0.6, 2.8, 0.8), GOLD, 5, 1.2)
	# Altar mit dem Schatz
	_block(ALTAR + Vector3(-1.7, 0, -1.0), ALTAR + Vector3(1.7, 0.3, 1.0), _floor_mat)
	_block(ALTAR + Vector3(-1.2, 0.3, -0.65), ALTAR + Vector3(1.2, 1.1, 0.65), _wall_mat)
	_symbol("auge", self, ALTAR + Vector3(0, 0.72, 0.68), 0.9, _gold_mat)
	treasure = Node3D.new()
	treasure.name = "Tempelschatz"
	treasure.position = ALTAR + Vector3.UP * 1.1
	add_child(treasure)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.1
	disc.bottom_radius = 0.1
	disc.height = 0.022
	disc.radial_segments = 16
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = disc
	mm.instance_count = 190
	for i in mm.instance_count:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf())
		var y := (1.0 - r) * 0.42 * rng.randf_range(0.55, 1.0)
		var tilt := Basis(Vector3(cos(a + PI / 2), 0, sin(a + PI / 2)), -0.5 * r - rng.randf_range(-0.25, 0.25))
		mm.set_instance_transform(i, Transform3D(tilt, Vector3(cos(a) * r * 0.85, y + 0.02, sin(a) * r * 0.48)))
	var pile := MultiMeshInstance3D.new()
	pile.multimesh = mm
	pile.material_override = _gold_mat
	treasure.add_child(pile)
	light(ALTAR + Vector3(0, 2.6, 0.6), GOLD, 5, 1.6)


# ---------- Bau: Tempeltreppe ----------

func _build_stairs() -> void:
	# Terrasse vor dem Tempelausgang und Fassade
	_block(Vector3(-11, -16, -250.4), Vector3(11, 0, STAIR_Z.x), _floor_mat)
	for side in [-1, 1]:
		_block(Vector3(side * 10.4, 0, -251.2), Vector3(side * 11.0, 1.1, STAIR_Z.x), _wall_mat)
		_block(Vector3(side * STAIR_HALF, 0, STAIR_Z.x - 0.1), Vector3(side * 11.0, 1.1, STAIR_Z.x + 0.5), _wall_mat)
		prop("nature/liana_long", Vector3(side * 9.4, 3.4, -251.5), 5.0, PI)
	_block(Vector3(-11.4, 0, -251.4), Vector3(-2.0, 9.4, -250.9), _wall_mat)
	_block(Vector3(2.0, 0, -251.4), Vector3(11.4, 9.4, -250.9), _wall_mat)
	_block(Vector3(-2.0, 4.8, -251.4), Vector3(2.0, 9.4, -250.9), _wall_mat)
	_symbol("auge", self, Vector3(0, 6.9, -251.46), 2.8, _gold_mat)
	# Simse in der Fassade: nur mit Supersprung, oben das zweite Juwel
	for ledge: Array in [[6.2, 9.0, 3.6, 2.0], [2.4, 5.2, 6.8, 1.8]]:
		var front: float = -251.4 - ledge[3]
		_block(Vector3(ledge[0], ledge[2] - 0.5, front), Vector3(ledge[1], ledge[2], -251.4), _floor_mat)
		_block(Vector3(ledge[0] - 0.04, ledge[2] - 0.34, front - 0.04), Vector3(ledge[1] + 0.04, ledge[2] - 0.2, -251.4), _gold_mat, false)
	_jewel(Vector3(3.6, 7.5, -252.3), "jewel_l7_2")
	# Treppe in drei Stücken zwischen den Bruchstellen: schräge Kollision, sichtbare Stufen
	var starts := [STAIR_Z.x, GAPS[0].y, GAPS[1].y]
	var ends := [GAPS[0].x, GAPS[1].x, STAIR_Z.y]
	for i in 3:
		_stair_piece(starts[i], ends[i])
	for gap: Vector2 in GAPS:
		_block(Vector3(-5.4, stair_y(gap.x) - 12, gap.y), Vector3(5.4, stair_y(gap.x) - 11, gap.x), _rock_mat, false)
	_stair_walls()
	# Platz am Fuß der Treppe, Sims, Weg zum Portal
	_block(Vector3(-7, CITY_Y - 1.5, STAIR_Z.y), Vector3(7, CITY_Y, END_Z), _floor_mat)
	for side in [-1, 1]:
		_block(Vector3(side * 5.4, CITY_Y - 2, STAIR_Z.y), Vector3(side * 7.0, CITY_Y + 6.4, END_Z - 0.4), _wall_mat)
		_block(Vector3(side * 5.4, CITY_Y - 2, END_Z), Vector3(side * 7.0, SIMS_Y + 1.2, -346), _wall_mat)
		prop("ruins/pillar", Vector3(side * 4.4, SIMS_Y, -331.5), 4.4)
		_solid(Vector3(side * 4.4, SIMS_Y + 2, -331.5), Vector3(1, 4, 1))
	_block(Vector3(-7, CITY_Y - 2, END_Z), Vector3(7, SIMS_Y, -346), _wall_mat)
	_block(Vector3(-5.4, SIMS_Y, END_Z - 0.01), Vector3(5.4, SIMS_Y + 0.02, -346), _floor_mat, false)
	_coin(Vector3(4.2, CITY_Y, -326))
	light(Vector3(0, SIMS_Y + 3, -338), Color("9fe8ff"), 8, 0.8)
	# Die Kugel liegt oben auf dem Tempeldach
	ball = StoneBall.new()
	ball.name = "Steinkugel"
	add_child(ball)
	ball.setup(PackedVector3Array([Vector3(0, 9.4, -249.2), Vector3(0, 9.2, -251.8), Vector3(0, 0.3, -254.6),
		Vector3(0, 0.05, STAIR_Z.x), Vector3(0, CITY_Y + 0.15, STAIR_Z.y), Vector3(0, CITY_Y, END_Z + 2.2)]),
		_stone("rock", 3.5, Vector3(1.0, 0.92, 0.78), 0.0, true))
	ball.crashed.connect(_ball_crashed)
	ball_rubble = Node3D.new()
	ball_rubble.name = "Kugeltruemmer"
	add_child(ball_rubble)
	for part: Array in [[Vector3(-2.6, 0, 2.4), 1.05, 2.2], [Vector3(-0.6, 0, 1.4), 2.1, 2.2], [Vector3(1.8, 0, 1.8), 0.7, 1.8]]:
		var at: Vector3 = Vector3(0, CITY_Y, END_Z) + part[0]
		var high: float = part[1]
		var half: float = part[2] / 2
		_block(at + Vector3(-half, 0, -half), at + Vector3(half, high, half), null, true, ball_rubble)
		_fitted(preload("res://assets/props/stone_rubble.glb"), AABB(Vector3(-half * 1.15, 0, -half * 1.15), Vector3(half * 2.3, high + 0.05, half * 2.3)), at, 0.0, ball_rubble)


func _stair_piece(z0: float, z1: float) -> void:
	var y0 := stair_y(z0)
	var y1 := stair_y(z1)
	var long := Vector2(z0 - z1, y0 - y1).length()
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10.8, 1.0, long)
	shape.shape = box
	body.add_child(shape)
	add_child(body)
	var angle := atan2(y0 - y1, z0 - z1)
	body.rotation.x = -angle
	body.position = Vector3(0, (y0 + y1) / 2, (z0 + z1) / 2) - body.basis.y * 0.5
	# Stufen als ein Mesh; ihre Oberkanten liegen um die Rampe herum
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := roundi((z0 - z1) / 0.62)
	var deep := (z0 - z1) / count
	var cube := BoxMesh.new()
	cube.size = Vector3(10.8, 3.0, deep)
	for i in count:
		var z := z0 - (i + 0.5) * deep
		var chip := rng.randf_range(-0.03, 0.02)
		st.append_from(cube, 0, Transform3D(Basis(), Vector3(0, stair_y(z) + 0.04 + chip - 1.5, z)))
	var mesh := MeshInstance3D.new()
	mesh.name = "Stufen"
	mesh.mesh = st.commit()
	mesh.material_override = _floor_mat
	add_child(mesh)


## Seitenmauern, in den Nischen unterbrochen. Hinter den Nischen läuft die Außenmauer durch.
func _stair_walls() -> void:
	for side in [-1, 1]:
		var cuts: Array[float] = []
		for niche: Array in NICHES:
			if niche[0] == side:
				cuts.append(niche[1])
		var z := STAIR_Z.x
		while z > STAIR_Z.y + 0.01:
			var next := maxf(z - 3.0, STAIR_Z.y)
			var open := false
			for c in cuts:
				if z <= c + NICHE_HALF + 0.001 and z > c - NICHE_HALF + 0.001:
					open = true
					next = c - NICHE_HALF
				elif z > c + NICHE_HALF and next < c + NICHE_HALF:
					next = c + NICHE_HALF
			var top := stair_y((z + next) / 2) + 3.0
			if not open:
				_block(Vector3(side * STAIR_HALF, top - 9.0, next), Vector3(side * 5.0, top, z), _wall_mat)
			else:
				_brazier(Vector3(side * 4.4, stair_y((z + next) / 2) - 0.1, next + 0.55))
			_block(Vector3(side * 5.0, top - 12.0, next), Vector3(side * 5.9, top + 0.7, z), _wall_mat)
			z = next
	for i in 14:
		var at := rng.randf_range(STAIR_Z.y, STAIR_Z.x)
		var side := 1 if i % 2 else -1
		tuft(Vector3(side * 5.4, stair_y(at) + 3.6, at), rng.randf_range(0.8, 1.7))


## Helle Öffnungen: Drinnen ist die ganze Umgebung dunkel, durch Tor und Ausgang sähe man sonst
## in die Nacht. Der Schein verblasst, wenn man hinaustritt.
func _build_daylight() -> void:
	_day_mat = StandardMaterial3D.new()
	_day_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_day_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_day_mat.albedo_color = Color(0.82, 0.68, 0.52, 0.0)
	_day_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_day_mat.disable_fog = true
	var quad := QuadMesh.new()
	quad.size = Vector2(4.2, 5.2)
	for z in [GATE_Z + 0.6, -250.95]:
		var node := _mesh_part(self, quad, Vector3(0, 2.5, z), _day_mat)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_city() -> void:
	var city := CityFar.new()
	city.name = "Jakulo"
	city.position = Vector3(0, CITY_Y, -420)
	add_child(city)
	($MagicPortal as Node3D).position = Vector3(0, SIMS_Y, -342.5)
