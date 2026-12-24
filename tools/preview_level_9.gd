extends SceneTree
## Bilder von Level 9. Aufruf: godot --path . -s res://tools/preview_level_9.gd -- <Ordner> [Filter,Filter]
## Jedes Bild gehört zu einem Spielstand (treppe, kampf1, kampf2, kampf3, james, wahl, flucht, eis).

const HF := -18.0
## Stand -> Flags
const STATES := {
	"filmauge": [],
	"filmjaguar": ["l9_eye_seen", "l9_p1", "l9_p2", "james_freed"],
	"filmtod": ["l9_eye_seen", "l9_p1", "l9_p2", "l9_jaguar", "james_freed"],
	"zuege": ["l9_eye_seen", "l9_p1", "l9_p2", "james_left"],
	"treppe": [],
	"kampf1": ["l9_eye_seen"],
	"kampf2": ["l9_eye_seen", "l9_p1", "james_left"],
	"wahljames": ["l9_eye_seen", "l9_p1"],
	"kampf3": ["l9_eye_seen", "l9_p1", "l9_p2", "james_freed"],
	"james": ["l9_eye_seen", "l9_p1", "l9_p2", "l9_jaguar", "james_left"],
	"wahl": ["l9_eye_seen", "l9_p1", "l9_p2", "l9_jaguar", "l9_james", "james_freed", "james_secret"],
	"flucht": ["l9_eye_seen", "l9_p1", "l9_p2", "l9_jaguar", "l9_james", "eye_choice_returned"],
	"eis": ["l9_eye_seen", "l9_p1", "l9_p2", "l9_jaguar", "l9_james", "eye_choice_taken"],
}

# Erst in _run geladen: Vorher gibt es die Autoloads noch nicht
var Descent: GDScript
var Hall: GDScript
var level: Node3D
var state: Node
var out := ""
var only := PackedStringArray()
var cam := Camera3D.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	if args.size() > 1:
		only = args[1].split(",")
	# Zwischen den Bildern nichts zeichnen: Ohne Grafikkarte dauert jedes Bild Sekunden
	RenderingServer.render_loop_enabled = false
	root.size = Vector2i(1920, 1080)
	Descent = load("res://scripts/act3/pyramid_descent.gd")
	Hall = load("res://scripts/act3/guardian_hall.gd")
	state = root.get_node("GameState")
	for title: String in STATES:
		if only.is_empty() or Array(only).any(func(o: String) -> bool: return o.begins_with(title)):
			await _load(title)
			await call("_" + title)
	for choice in ["taken", "returned", "given"]:
		if only.is_empty() or Array(only).any(func(o: String) -> bool: return o.begins_with("ende_" + choice)):
			await _ending(choice)
	quit()


## Der Abspann: je Abschnitt ein Bild
func _ending(choice: String) -> void:
	state.reset()
	for flag: String in ["villager_freed", "baro_helped", "james_freed", "eye_choice_" + choice]:
		state.set_flag(flag)
	if is_instance_valid(level):
		level.queue_free()
		await process_frame
	level = (load("res://scenes/level_9_end.tscn") as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
	var last := ""
	for i in 60000:
		await process_frame
		if level.part == last or level.part == "":
			continue
		last = level.part
		for k in (540 if last == "abspann" else 210):
			await process_frame
		only = []
		await _shot("ende_%s_%s" % [choice, last])
		if last == "abspann":
			return


func _load(title: String) -> void:
	state.reset()
	for item in ["sling", "ice_axe", "shield", "dynamite", "gas_mask", "super_jump"]:
		state.add_item(item)
	state.grant_torch(false)
	for flag: String in ["villager_freed", "baro_helped", "james_followed"] + STATES[title]:
		state.set_flag(flag)
	if title != "treppe":
		state.set_checkpoint_silently("l9_bild", Vector3(0, HF + 0.15, -43))
	if is_instance_valid(level):
		cam.get_parent().remove_child(cam)
		level.queue_free()
		await process_frame
	level = (load("res://scenes/level_9.tscn") as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
	level.add_child(cam)
	cam.fov = 60
	state.lives = 90
	await _frames(5)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
	await process_frame


func _shot(id: String) -> void:
	if not only.is_empty() and not Array(only).any(func(o: String) -> bool: return id.begins_with(o)):
		return
	RenderingServer.render_loop_enabled = true
	for i in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(id + ".png"))
	RenderingServer.render_loop_enabled = false
	print("%s  draws %d" % [id, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])


## Freie Kamera
func _view(id: String, from: Vector3, to: Vector3, wait := 6) -> void:
	cam.global_position = from
	cam.look_at(to)
	cam.make_current()
	await _frames(wait)
	await _shot(id)


## Spielerkamera: Leo steht bei `at` und schaut nach `look`
func _stand(id: String, at: Vector3, look: Vector3, pitch := -12.0, wait := 25) -> void:
	level.player.global_position = at + Vector3.UP * 0.1
	level.player.velocity = Vector3.ZERO
	level._face_player(look)
	level._aim_camera(look)
	(level.player.get_node("CameraPivot/SpringArm3D") as Node3D).rotation.x = deg_to_rad(-pitch)
	level.chase.make_current()
	await _frames(wait)
	await _shot(id)


## Läuft, bis der Jaguar in `want` ist (höchstens `limit` Schritte).
func _until(want: int, extra := 0, limit := 1500) -> void:
	for i in limit:
		if level.jaguar.state == want:
			break
		await physics_frame
	await _frames(extra)


func _treppe() -> void:
	await _stand("treppe_1_eingang", Vector3(0, 0, 3), Vector3(0, -2, -12))
	await _stand("treppe_2_relief", Descent.at(12, 9.5), Descent.at(24, 12.4))
	level.player.global_position = Descent.at(20) + Vector3.UP * 0.1
	await _view("treppe_3_schacht", Vector3(-3, 6, -4.5), Vector3(2, -12, -14))
	await _view("treppe_3b_mauer", Vector3(4.5, 2.6, -6.5), Vector3(-3.5, 1.4, -1.5))
	await _stand("treppe_4_platten", Descent.at(108), Descent.at(140))
	await _stand("treppe_5_winde", Descent.at(236), Descent.at(262))
	await _stand("treppe_6_luecke", Descent.at(284), Descent.at(312))
	await _stand("treppe_7_stacheln", Descent.at(340), Descent.at(366))
	await _stand("treppe_8_sprengwand", Descent.at(478), Descent.at(505))
	await _stand("treppe_9_halle", Vector3(0, HF, -28.5), Vector3(0, HF, -60))


func _kampf1() -> void:
	await _view("kampf1_0_halle", Vector3(9, HF + 9, -36), Vector3(0, HF, -62))
	await _frames(70)
	await _stand("kampf1_1_schleicht", Vector3(0, HF, -47), Vector3(0, HF, -62), -10.0, 50)
	await _until(level.Jaguar.State.CROUCH, 40)
	level._aim_camera(level.jaguar.global_position)
	await _shot("kampf1_2_ring")
	await _until(level.Jaguar.State.LEAP, 16)
	await _view("kampf1_3_sprung", level.jaguar.global_position + Vector3(5, 0.4, 3), level.jaguar.global_position, 1)
	await _until(level.Jaguar.State.STUN, 25)
	var at: Vector3 = level.jaguar.global_position
	level.player.global_position = at + Vector3(2, 0.1, 5.5)
	await _view("kampf1_4_adern", at + Vector3(3.6, 1.8, 5.0), at + Vector3.UP * 1.0)


func _kampf2() -> void:
	await _frames(70)
	await _until(level.Jaguar.State.PERCH, 60)
	var at: Vector3 = level.jaguar.global_position
	var foot := Vector3(at.x, HF, at.z)
	await _stand("kampf2_1_saeule", foot + (Hall.CENTER - foot).normalized() * 9.0, at, 8.0, 45)
	var out_: Vector3 = -Hall.side_of_column()
	for k in 6:
		await _view("kampf2_2_james%d" % k, Hall.james_spot() + out_ * 2.6 + Vector3(0.6, 1.5, 1.6), Hall.james_spot() + out_ * 0.3 + Vector3.UP * 0.25, 54)


## Die Auswahl zu James und was danach geschieht. `out` je Bild: Sekunden nach der Antwort
func _wahljames() -> void:
	await _choose_james("free", [0.8, 2.2, 3.0, 3.8, 4.6, 5.4, 6.2, 7.0, 8.4, 10.6])
	await _load("wahljames")
	await _choose_james("leave", [1.0, 2.9, 4.0, 5.0])


func _choose_james(id: String, times: Array) -> void:
	for i in 1500:
		if level.dialog.visible:
			break
		if i > 60 and i % 75 == 0:
			await _shot("wahljames_%s_vor%04d" % [id, i])
		await physics_frame
	await _shot("wahljames_%s_frage" % id)
	level.dialog.pick(id)
	await _film("wahljames_" + id, times)


func _kampf3() -> void:
	await _stand("kampf3_0_halle", Vector3(0, HF, -47.5), Vector3(0, HF, -60), -10.0, 90)
	for i in 3:
		await _until(level.Jaguar.State.STRIKE, 36)
		var at: Vector3 = level.jaguar.global_position
		await _view("kampf3_%d_pranke" % (i + 1), at + level.jaguar.forward().cross(Vector3.UP) * 5.0 + Vector3(0, 1.8, 0), at + Vector3.UP, 1)
		await _until(level.Jaguar.State.PAUSE, 20)
		level.player.get_node("Tritt").start_kick()
		at = level.jaguar.global_position
		await _view("kampf3_%d_tritt" % (i + 1), at + level.jaguar.forward() * 2.0 + level.jaguar.forward().cross(Vector3.UP) * 5.0 + Vector3(0, 1.6, 0), at + level.jaguar.forward() * 1.4 + Vector3.UP, 24)
	await _view("kampf3_4_james_hilft", level.james.global_position + Vector3(2.8, 1.9, 1.2), level.james.global_position + Vector3.UP * 1.3, 30)


func _james() -> void:
	level.player.global_position = Hall.CENTER + Vector3(0, 0.1, 4.0)
	await _frames(70)
	var james: Node3D = level.james
	await _frames(30)
	await _view("james_1_zieht", james.global_position + james.global_basis.x * 2.4 + james.global_basis.z * 2.0 + Vector3.UP * 1.6, james.global_position + Vector3.UP * 1.2, 40)
	await _stand("james_2_zielt", Hall.CENTER + Vector3(0, 0, 4.0), james.global_position, -8.0, 30)
	level.player.global_position = james.global_position + Vector3(0, 0.1, 1.9)
	for i in 400:
		if james.mode == james.Mode.SWING:
			break
		await physics_frame
	await _view("james_3_knueppel", james.global_position + james.global_basis.x * 3.6 + Vector3.UP * 1.6, james.global_position + Vector3.UP * 1.1, 36)
	level.player.global_position = Hall.CENTER + Vector3(0, 0.1, 9.0)
	for i in 900:
		if james.mode == james.Mode.RELOAD:
			break
		await physics_frame
	await _view("james_4_luft", james.global_position + Vector3(2.6, 1.5, 3.0), james.global_position + Vector3.UP * 0.9, 30)


func _wahl() -> void:
	level.player.global_position = Hall.CENTER + Vector3(0, 0.1, 3.4)
	await _view("wahl_0_nah", level.hall.eye.position + Vector3(0.45, 0.55, 1.25), level.hall.eye.position, 20)
	await _view("wahl_1_auge", Hall.CENTER + Vector3(3.0, 2.0, 4.6), Hall.CENTER + Vector3(-0.6, 0.4, 0), 30)
	await _frames(60)
	level._ask()
	await process_frame
	await process_frame
	await _shot("wahl_2_frage")
	level.dialog.pick("")


func _flucht() -> void:
	await _run_up("flucht")


func _eis() -> void:
	await _run_up("eis")


func _run_up(title: String) -> void:
	await _stand(title + "_0_tor", Vector3(1.9, HF, -70.5), Vector3(0, HF, -80), -8.0, 80)
	level.escape.running = false
	for s: Array in [["1_treppe", Vector3(0, -17, -90.5)], ["2_spalten", Vector3(0, -10, -108)], ["3_wand", Vector3(0, -10, -123.4)], ["4_saeulen", Vector3(0, -6.6, -133)], ["5_licht", Vector3(0, 3.4, -175.5)]]:
		await _stand(title + "_" + s[0], s[1], s[1] + Vector3(0, 0, -10), -6.0, 30)
	level.escape.running = true
	level.escape.front_z = -99.0
	level.escape._delay = 0.0
	level.player.global_position = Vector3(0.6, -10, -109)
	await _view(title + "_6_front", Vector3(-1.4, -8.3, -114.5), Vector3(0.3, -8.6, -100), 40)


## Szene mitfilmen: Bilder nach `times` Sekunden (mit --fixed-fps 60).
func _film(id: String, times: Array) -> void:
	var clock := 0.0
	for t: float in times:
		while clock < t:
			await process_frame
			clock += 1.0 / 60.0
		await _shot("%s_%04.1f" % [id, t])


func _filmauge() -> void:
	level.player.global_position = Vector3(0, HF + 0.1, -34.0)
	await _film("filmauge", [13.2, 14.4, 15.8, 23.6, 25.4, 26.4])


func _filmjaguar() -> void:
	await _frames(70)
	level.jaguar.hold()
	level._phase_done(3)
	await _film("filmjaguar", [1.0, 1.6, 2.1, 2.6, 3.4, 4.6, 6.5, 9.6, 11.6, 13.0] + range(14, 62).map(func(t: int) -> float: return t))


func _filmtod() -> void:
	await _frames(70)
	level.james.stop_fight()
	level._james_beaten()
	await _film("filmtod", [1.0, 2.0, 3.2, 4.6, 8.0, 20.0, 30.0])


## Leos Kampfbewegungen gegen den Jaguar
func _zuege() -> void:
	state.grant_purchase("spin_attack")
	await _frames(70)
	level.jaguar.hold("Stunned")
	level.jaguar.global_position = Vector3(0, HF, -60)
	level.player.global_position = Vector3(0, HF + 0.05, -56.9)
	level._face_player(level.jaguar.global_position)
	cam.global_position = Vector3(4.2, HF + 1.5, -57.2)
	cam.look_at(Vector3(0, HF + 1.0, -57.9))
	cam.make_current()
	level.player.get_node("Kampf").show_state("FightIdle")
	await _film("zuege_0_stand", [0.6])
	level.player.reset_to_idle()
	var kick: Node = level.player.get_node("Tritt")
	for i in 3:
		level.player.global_position = Vector3(0, HF + 0.02, -56.9)
		level._face_player(level.jaguar.global_position)
		kick.chain = i - 1
		kick._chain_left = 0.4 if i > 0 else 0.0
		kick.start_kick()
		await _film("zuege_1_tritt%d" % kick.chain, [kick.CHAIN[kick.chain].impact])
		await _frames(70)
	await _frames(60)
	level.player.global_position = Vector3(0, HF + 0.02, -57.2)
	level.player.get_node("Wirbel").start_spin()
	await _film("zuege_2_wirbel", [0.15, 0.35, 0.5])
	await _frames(60)
	level.player.stagger(Vector3(0, 0, 3), 0.4)
	await _film("zuege_3_getroffen", [0.2])
	await _frames(60)
	level.player.get_node("Kampf").flash("PitchThrow")
	await _film("zuege_4_wurf", [0.2, 0.4])
	await _frames(60)
	Input.action_press("block")
	await _film("zuege_5_schild", [0.4])
	Input.action_release("block")
