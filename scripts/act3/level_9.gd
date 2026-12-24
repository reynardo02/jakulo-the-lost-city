extends "res://scripts/act3/ruins_kit.gd"
## Level 9 „Das Herz der Pyramide“ nach dem Akt-3-Plan (Version 2). Ablauf und Szenen:
##
## 1. Abstieg (pyramid_descent.gd): Wendeltreppe mit Reliefs und den bekannten Fallen.
## 2. Augenkammer (guardian_hall.gd): James hebt das goldene Auge aus der Fassung, der Steinjaguar
##    (stone_jaguar.gd) erwacht und schleudert ihn unter eine Säule.
## 3. Kampf in drei Phasen mit Checkpoint dazwischen. Nach der ersten fragt eine eigene Auswahl
##    (_decide_james), ob Leo James unter der Säule hervorholt (james_freed) oder ihn liegen lässt
##    (james_left). Befreit hilft er in der dritten Phase mit Pfeilen.
## 4. James greift nach dem Auge und verrät Leo wieder: Kampf gegen James (james_boss.gd). Er stirbt.
##    Befreit verrät er sein Geheimnis (james_secret).
## 5. Entscheidung am Auge (eye_choice_dialog.gd): eye_choice_taken, _returned oder _given.
## 6. Flucht nach oben (pyramid_escape.gd), dann das Ende (scenes/level_9_end.tscn, epilogue.gd).
##
## Stand: Flags l9_eye_seen, l9_p1, l9_p2, l9_jaguar, l9_james und die Wahl. pin() hält sie auch
## über ein Game Over fest. Wer das Level neu betritt (Levelwahl), fängt von vorn an und kann
## anders entscheiden. Test: tools/test_level_9.gd, Bilder: tools/preview_level_9.gd.

const PlayerTorch := preload("res://scripts/player_torch.gd")
const Descent := preload("res://scripts/act3/pyramid_descent.gd")
const Hall := preload("res://scripts/act3/guardian_hall.gd")
const Escape := preload("res://scripts/act3/pyramid_escape.gd")
const Jaguar := preload("res://scripts/act3/stone_jaguar.gd")
const JamesBoss := preload("res://scripts/act3/james_boss.gd")
const EyeChoice := preload("res://scripts/act3/eye_choice_dialog.gd")
const BossBar := preload("res://scripts/act3/boss_bar.gd")
const RED_ARROW := preload("res://scenes/props/red_arrow.tscn")
const HISS := preload("res://assets/music/sounds/steam_hiss.wav")
const SPLASH := preload("res://assets/music/sounds/stone_splash.wav")
const END_SCENE := "res://scenes/level_9_end.tscn"

enum Stage { DESCENT, BOSS_1, BOSS_2, BOSS_3, JAMES, CHOICE, ESCAPE, DONE }

const FLOOR := Hall.FLOOR
const FIGHT_SPOT := Vector3(0, FLOOR, -43.0)
const BY_THE_EYE := Hall.CENTER + Vector3(-0.85, 0, 0.35)   ## hier greift James nach dem Auge
const HIT_SPOT := Hall.CENTER + Vector3(1.35, 0, 2.2)       ## hier trifft sein Pfeil Leo
const HELP_SPOT_ANGLE := 304.0       ## Von hier schießt James auf den Jaguar
const HELP_EVERY := 6.5
const BEG_FROM := 11.6             ## Ab hier streckt er in "ProneHelp" die Hand am weitesten aus
const CALLS := ["Leo! Du kannst mich nicht hier liegen lassen!", "Ich komme hier raus, Leo. Und dann komme ich zu dir!", "Meine Beine! Du elender Feigling!"]
const WARM := Color(0.82, 0.74, 0.7)
const COLD := Color(0.55, 0.75, 1.0)
## Felder, die in den Phasen wegbrechen (beim Laden sind sie schon fort).
const DROPS_2 := ["b2", "b14", "b4", "b12", "b6", "b10"]
const DROPS_JAMES := ["a1", "a5", "a3", "a7"]

var descent: Node3D
var hall: Node3D
var escape: Node3D
var parts: Array[Node3D] = []
var jaguar: Node3D
var james: Node3D
var bar: CanvasLayer
var dialog: CanvasLayer
var stage := Stage.DESCENT
var _env: Environment
var _busy := false
var _safe := Vector3(0, 0.1, 2)
var _fall_lock := false
var _entry_block: StaticBody3D
var _entry_rubble: Node3D
var _help_wait := HELP_EVERY
var _call_wait := 0.0
var _calls := 0
var _cold := 0.0
var _glide_tween: Tween
var _stuck: BoneAttachment3D         ## James' Pfeil in Leos Schulter


func _ready() -> void:
	rng.seed = 909
	_env = ($WorldEnvironment as WorldEnvironment).environment
	if not GameState.checkpoint_id.begins_with("l9_"):
		_fresh_start()
	_build_materials()
	# Rotbrauner Stein, warmes Gold
	_wall_mat.set_shader_parameter("tint", Vector3(0.86, 0.72, 0.6))
	_floor_mat.set_shader_parameter("tint", Hall.FLOOR_TINT)
	_rock_mat.set_shader_parameter("tint", Vector3(0.5, 0.44, 0.4))
	_setup_tools()
	prompt.outline_size = 14
	prompt.outline_modulate = Color(0.08, 0.05, 0.02)
	descent = _add_part(Descent, "Abstieg")
	hall = _add_part(Hall, "Augenkammer")
	escape = _add_part(Escape, "Fluchtgang")
	escape.reached.connect(_leave)
	for pillar: Node3D in hall.pillars.values():
		pillar.broken.connect(_pillar_broken)
	var torch := PlayerTorch.new()
	torch.name = "SpielerFackel"
	torch.energy = 2.8
	torch.range_m = 13.0
	torch.attenuation = 0.8
	add_child(torch)
	jaguar = Jaguar.new()
	jaguar.name = "Steinjaguar"
	jaguar.hall = hall
	jaguar.level = self
	jaguar.position = Hall.STATUE
	add_child(jaguar)
	jaguar.phase_done.connect(_phase_done)
	jaguar.struck.connect(func(left: int) -> void: bar.set_left(left))
	james = JamesBoss.new()
	james.name = "James"
	james.hall = hall
	james.level = self
	add_child(james)
	james.wounded.connect(_james_wounded)
	james.beaten.connect(_james_beaten)
	james.strained.connect(hall.strain_column)
	james.global_position = Hall.ALTAR + Vector3(0, 0, 1.75)
	james.face(Hall.ALTAR)
	bar = BossBar.new()
	add_child(bar)
	dialog = EyeChoice.new()
	add_child(dialog)
	dialog.chosen.connect(_chosen)
	_build_entry_block()
	_safe = player.global_position
	_restore()
	_update_view(10.0)


## Neu betreten: Fortschritt und Entscheidung von früher zählen nicht mehr.
func _fresh_start() -> void:
	for flag: String in GameState.flags.keys():
		if flag.begins_with("l9_") or flag.begins_with(Decisions.EYE_CHOICE):
			GameState.set_flag(flag, false)
	for flag in [Decisions.JAMES_FREED, Decisions.JAMES_LEFT, Decisions.JAMES_SECRET]:
		if GameState.has_flag(flag):
			GameState.set_flag(flag, false)


func _add_part(script: GDScript, title: String) -> Node3D:
	var part := script.new() as Node3D
	part.name = title
	part.level = self
	part.rng.seed = 900 + parts.size()
	part._wall_mat = _wall_mat
	part._floor_mat = _floor_mat
	part._rock_mat = _rock_mat
	part._iron_mat = _iron_mat
	part._gold_mat = _gold_mat
	part._jade_mat = _jade_mat
	add_child(part)
	part.build()
	parts.append(part)
	return part


## Geröll, das ab dem Beben den Rückweg versperrt.
func _build_entry_block() -> void:
	_entry_rubble = Node3D.new()
	add_child(_entry_rubble)
	for i in 3:
		for x in [-1.9, 0.0, 1.9]:
			hall._rubble_pile(_entry_rubble, Vector3(x, FLOOR + i * 1.35, -30.4 - 0.3 * i), 5, 1.3)
	_entry_block = _solid(Vector3(0, FLOOR + 2.4, -30.6), Vector3(6.4, 4.8, 1.6))
	_close_entry(false)


func _close_entry(on: bool) -> void:
	_entry_rubble.visible = on
	(_entry_block.get_child(0) as CollisionShape3D).set_deferred("disabled", not on)


# ---------- Stand laden ----------

func _restore() -> void:
	if not GameState.has_flag("l9_eye_seen"):
		return
	stage = Stage.BOSS_1
	_close_entry(true)
	hall.eye.position = Hall.eye_middle()
	hall.topple(false)
	_pin_james()
	jaguar.global_position = Vector3(0, FLOOR, -67.0)
	if GameState.has_flag("l9_p1"):
		stage = Stage.BOSS_2
	if GameState.has_flag("l9_p2"):
		stage = Stage.BOSS_3
		for id in DROPS_2:
			hall.drop_now(id)
	if GameState.has_flag(Decisions.JAMES_FREED):
		hall.push_column(1.0)
		_james_ready_to_help()
	if GameState.has_flag("l9_jaguar"):
		stage = Stage.JAMES
		jaguar.hide()
		jaguar.collision_layer = 0
		hall.push_column(1.0)
		hall.eye.hide()
		james.play("Idle")
		james.global_position = hall.fields["a4"].mid
		james.face(FIGHT_SPOT)
	if GameState.has_flag("l9_james"):
		stage = Stage.CHOICE
		_drop_james_fields(true)
		james.global_position = Hall.CENTER + Vector3(-2.6, 0, -1.2)
		james.play_from("Death", 3.4, 0.0)
		james.anim.pause()
		hall.eye.show()
	for choice in ["taken", "returned", "given"]:
		if GameState.has_flag(Decisions.EYE_CHOICE + choice):
			stage = Stage.ESCAPE
			hall.door.position.y -= 7.0
			hall.eye.visible = choice == "returned"
			hall.eye.position = Hall.eye_home()
	_start_stage.call_deferred()


func _start_stage() -> void:
	_busy = true
	jaguar.hold()
	await get_tree().create_timer(1.0, false).timeout
	if not is_inside_tree():
		return
	_busy = false
	match stage:
		Stage.BOSS_1, Stage.BOSS_2, Stage.BOSS_3:
			if stage != Stage.BOSS_1 and not Decisions.james_rescue_decided():
				await _decide_before_fight()
			_begin_phase(int(stage) - int(Stage.BOSS_1) + 1)
		Stage.JAMES:
			_begin_james()
		Stage.CHOICE:
			GameState.flash_event("Das Auge liegt in der Mitte der Halle.", 3.0)
		Stage.ESCAPE:
			escape.start(GameState.has_flag(Decisions.EYE_CHOICE + "taken"), Escape.START_Z if player.global_position.y < -12.0 else player.global_position.z + 14.0)
			GameState.flash_event("Raus hier! Hinter dem Altar geht es nach oben.", 3.0)


## Alles, was in Level 9 erreicht ist, übersteht ab jetzt auch ein Game Over.
func pin(id: String, at: Vector3) -> void:
	var keep: Array = [Decisions.JAMES_FREED, Decisions.JAMES_LEFT, Decisions.JAMES_SECRET]
	for flag: String in GameState.flags:
		if flag.begins_with("l9_") or flag.begins_with(Decisions.EYE_CHOICE):
			keep.append(flag)
	GameState.pin_checkpoint(id, at + Vector3.UP * 0.15, keep)


# ---------- Ablauf ----------

func scene_free() -> bool:
	return not _busy and not in_scene and player.is_physics_processing()


func _physics_process(delta: float) -> void:
	_update_view(delta)
	for part in parts:
		part.tick(delta)
	if not in_scene:
		_progress()
		_james_calls(delta)
		_james_helps(delta)
	_update_prompt()


## Was man nicht sehen kann, wird nicht gezeichnet. Dazu Licht: warm, nach dem Raub eiskalt.
func _update_view(delta: float) -> void:
	var p := view.global_position if in_scene else player.global_position
	descent.visible = p.z > -40.0 and p.z > -80.0 and (p.y > FLOOR - 1.0 or p.z > -32.0)
	hall.visible = p.z < -14.0 and p.y < FLOOR + 16.0 and p.z > -96.0
	escape.visible = p.z < -58.0 and (stage >= Stage.CHOICE or p.z < -80.0)
	var want := 1.0 if GameState.has_flag(Decisions.EYE_CHOICE + "taken") else 0.0
	_cold = move_toward(_cold, want, delta * 0.5)
	_env.ambient_light_color = WARM.lerp(COLD, _cold)
	_env.fog_light_color = Color(0.09, 0.05, 0.03).lerp(Color(0.2, 0.3, 0.42), _cold)
	# Von innen gesehen legt sich der Lichtkegel wie Milch über das Bild: dort fast ausblenden
	var eye_at := get_viewport().get_camera_3d().global_position
	hall.shaft_mat.set_shader_parameter("strength", lerpf(0.02, 0.2, smoothstep(5.0, 13.0, Hall.radius_of(eye_at))))
	hall.heart_light.light_color = Color("ffc48a").lerp(COLD, _cold)


func _progress() -> void:
	if descent.crashed:
		return   # sonst zählte der Checkpoint noch, neben dem er aufschlägt
	var p := player.global_position
	for part in parts:
		if not part.visible:
			continue
		if part.has_method("checkpoints"):
			for c: Array in part.checkpoints():
				if GameState.checkpoint_id != c[0] and absf(p.y - c[1].y) < 2.0 and Vector2(p.x - c[1].x, p.z - c[1].z).length() < c[2]:
					if part == escape:
						pin(c[0], c[1])
					elif stage == Stage.DESCENT and player.is_on_floor():
						GameState.set_checkpoint(c[0], c[3])
		var text: String = part.fallen(p)
		if text != "" and not _fall_lock and player.is_physics_processing():
			_fall(part, text)
			return
		if player.is_on_floor():
			for point: Vector3 in part.safe_points():
				if point.distance_to(p) < 3.0:
					_safe = point
	if p.y < -40.0 or p.y > 40.0:
		GameState.player_died(player)
	if stage == Stage.DESCENT and scene_free() and p.y < FLOOR + 3.0 and p.z < -33.4:
		_eye_scene()


## Abgestürzt: ein Leben, und zurück auf den nächsten festen Stein.
func _fall(part: Node3D, text: String) -> void:
	_fall_lock = true
	sound(player.global_position, SPLASH, 0.0)
	GameState.hurt(player, text)
	if GameState.lives > 0 and player.is_physics_processing():
		var best := _safe
		var near := INF
		for point: Vector3 in part.safe_points():
			if point.distance_to(_safe) < near:
				near = point.distance_to(_safe)
				best = point
		player.global_position = best + Vector3.UP * 0.1
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
	await get_tree().create_timer(0.5, false).timeout
	_fall_lock = false


func _spots() -> Array[Spot]:
	var list: Array[Spot] = []
	if _busy:
		return list
	if stage == Stage.DESCENT:
		list.append_array(descent.spots())
	if stage == Stage.CHOICE:
		list.append(_spot(Hall.CENTER, 2.4, "Das goldene Auge", _ask))
	return list


func _begin_phase(which: int) -> void:
	stage = [Stage.BOSS_1, Stage.BOSS_2, Stage.BOSS_3][which - 1]
	jaguar.begin(which)
	bar.start("Der Steinjaguar  ·  %s" % ["Der Ansprung", "Die Halle bricht", "Der Nahkampf"][which - 1], Jaguar.max_hits(which))


func _pillar_broken(number: int) -> void:
	hall.break_pillar(number)
	jaguar.blasted_off()


func _drop_james_fields(now := false) -> void:
	for id in DROPS_2 + DROPS_JAMES:
		if now:
			hall.drop_now(id)
		else:
			hall.drop(id)


# ---------- James unter der Säule ----------

## Liegen gelassen ruft er im Kampf noch nach Leo.
func _james_calls(delta: float) -> void:
	if stage not in [Stage.BOSS_2, Stage.BOSS_3] or not GameState.has_flag(Decisions.JAMES_LEFT):
		return
	_call_wait -= delta
	if _call_wait <= 0.0 and scene_free():
		_call_wait = 14.0
		GameState.flash_message("James: %s" % CALLS[_calls % CALLS.size()], 2.8)
		_calls += 1


## Die Wahl: James bittet, Leo entscheidet, und man sieht gleich, was daraus wird. Läuft in einer
## Szene. Abbrechen gibt es nicht, die Frage kommt dann noch einmal.
func _decide_james() -> void:
	await _james_begs()
	var id := ""
	while id == "":
		dialog.ask("James unter der Säule", "Er hat mich verraten, mehr als einmal. Jetzt streckt er die Hand nach mir aus. Allein kommt er dort nicht heraus.", [
			{"id": "free", "title": "James befreien", "text": "Ich drücke die Säule von ihm herunter. Er hat seinen Bogen noch und könnte mir gegen den Jaguar helfen.", "locked": ""},
			{"id": "leave", "title": "James liegen lassen", "text": "Der Jaguar ist gleich wieder da. Ich kämpfe allein weiter, und das wird James mir nicht verzeihen.", "locked": ""},
		])
		id = await dialog.chosen
	Decisions.choose_james_rescue(id == "free")
	skipping = false   # Was die Wahl auslöst, soll man sehen, auch wenn davor übersprungen wurde
	if id == "free":
		await _rescue_james()
	else:
		await _leave_james()


## James unter der Säule fleht um sein Leben: Er stemmt sich hoch, der Stein gibt nicht nach. Leo
## kommt näher, James streckt die Hand nach ihm aus.
func _james_begs() -> void:
	var side := Hall.side_of_column()
	var at := Hall.james_spot()
	var inward := _column_in()
	_pin_james()
	# Etwas Licht von vorn, sonst liegt sein Gesicht im Schatten der Säule
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffbf85")
	lamp.light_energy = 1.3
	lamp.omni_range = 5.0
	add_child(lamp)
	lamp.global_position = at - side * 2.6 - inward * 1.2 + Vector3.UP * 1.5
	_put_leo(at - side * 6.2 + inward * 1.6, at)
	_cam_column()
	_quake(1.0)
	hall.strain_column()
	hall.dust(at + side * 0.5 + Vector3.UP * 1.2, 14, 1.6)
	await _say("James", "Leo! Meine Beine! Ich komme hier nicht raus!", 3.0)
	# Leo kommt heran, über James hinweg gesehen
	_cam(at + side * 1.5 - inward * 0.9 + Vector3.UP * 1.55, at - side * 3.4 + inward * 0.5 + Vector3.UP * 0.8)
	_walk_leo(at - side * 3.3 + inward * 0.6, 2.2)
	await _wait(2.4)
	# Dicht vor seinem Gesicht, langsam näher
	james.play_from("ProneHelp", BEG_FROM, 0.4)
	_cam(at - side * 3.0 + inward * 0.75 + Vector3.UP * 0.62, at - side * 0.85 + Vector3.UP * 0.32)
	_glide(at - side * 2.45 + inward * 0.6 + Vector3.UP * 0.5, 5.0)
	await _say("James", "Leo, ich flehe dich an. Rette mich. Bitte!", 5.0)
	lamp.queue_free()
	_cam(at - side * 0.5 - inward * 1.0 + Vector3.UP * 0.8, at - side * 3.3 + inward * 0.6 + Vector3.UP * 1.3)
	await _wait(1.3)


## Leo geht in einer Szene zu `to` und bleibt dort stehen.
func _walk_leo(to: Vector3, seconds: float) -> void:
	_face_player(to)
	player.playback.travel("Walking")
	await _move(player, "global_position", to + Vector3.UP * 0.02, seconds)
	player.reset_to_idle()
	_face_player(Hall.james_spot())


## Leo drückt die Säule weg, James kriecht hervor und kommt auf die Beine.
func _rescue_james() -> void:
	var side := Hall.side_of_column()
	var at := Hall.james_spot()
	_put_leo(Hall.push_spot(), Hall.push_spot() + side)
	_cam(at - side * 3.3 - _column_in() * 1.7 + Vector3.UP * 1.7, at + side * 0.2 - _column_in() * 0.6 + Vector3.UP * 0.6)
	await _say("Leo", "Halt still. Ich hab dich.", 1.5)
	sound(at, STONE, 0.0)
	hall.strain_column()
	await _wait(0.5)
	sound(at, RUMBLE, 0.0)
	hall.dust(at + side * 0.5 + Vector3.UP * 0.3, 18, 2.2)
	_leo_shows("PushLow")
	_move(player, "global_position", Hall.push_spot() + side * 0.9 + Vector3.UP * 0.02, 1.5)
	await _roll_column(0.0, 0.5, 1.5)
	player.reset_to_idle()
	await _roll_column(0.5, 1.0, 0.7)
	sound(at, STONE, 4.0)
	# James zieht sich hervor
	james.play("CrawlBack", 0.7)
	_glide(at - side * 4.2 - _column_in() * 1.2 + Vector3.UP * 1.5, 2.4)
	await _wait(0.5)
	await _move(james, "global_position", at - side * 1.1, 1.9)
	_cam(at - side * 4.4 + _column_in() * 1.5 + Vector3.UP * 1.6, at - side * 1.1 + Vector3.UP * 1.0)
	james.play("Breath", 0.8)
	_put_leo(Hall.push_spot() - side * 0.7, at - side * 1.1)
	await _wait(1.2)
	await _say("James", "Du... du hast mich rausgezogen.", 2.4)
	james.play("Idle", 0.5)
	james.face(Hall.CENTER)
	await _say("James", "Ich halte dir den Rücken frei!", 2.2)
	hall.push_column(1.0)
	_james_ready_to_help()


func _roll_column(from: float, to: float, seconds: float) -> void:
	if not skipping:
		var tween := create_tween()
		tween.tween_method(hall.push_column, from, to, seconds).set_trans(Tween.TRANS_SINE)
		while tween.is_running() and not skipping:
			await get_tree().process_frame
		tween.kill()
	hall.push_column(to)


## Leo dreht sich um. James bleibt liegen.
func _leave_james() -> void:
	var side := Hall.side_of_column()
	var at := Hall.james_spot()
	_put_leo(at - side * 2.6 + _column_in() * 0.8, at)
	_cam(at + side * 1.9 - _column_in() * 1.5 + Vector3.UP * 1.9, at - side * 2.0 + _column_in() * 0.4 + Vector3.UP * 0.8)
	await _say("Leo", "Du hast mich auch liegen lassen, James.", 2.6)
	_face_player(Hall.CENTER)
	player.playback.travel("Walking")
	_move(player, "global_position", at - side * 3.4 + _column_in() * 4.6 + Vector3.UP * 0.02, 3.0)
	await _wait(0.8)
	_cam_column()
	await _say("James", "Leo? Leo! Das zahle ich dir heim!", 2.6)
	player.reset_to_idle()


## Stand ohne Entscheidung geladen (Tod oder Abbruch genau davor): erst fragen, dann kämpfen.
func _decide_before_fight() -> void:
	_busy = true
	await _scene_begin()
	await _decide_james()
	_put_leo(FIGHT_SPOT, Hall.CENTER)
	_aim_camera(Hall.CENTER)
	await _scene_end()
	pin("l9_kampf%d" % (int(stage) - int(Stage.BOSS_1) + 1), FIGHT_SPOT)
	_busy = false
	_call_wait = 9.0


func _pin_james() -> void:
	james.global_position = Hall.james_spot()
	james.global_rotation = Vector3(0, atan2(-Hall.side_of_column().x, -Hall.side_of_column().z), 0)
	james.bow_out(false)
	if not james.pinned():
		james.play_from("ProneHelp", 3.0, 0.3)


func _james_ready_to_help() -> void:
	james.global_position = Hall.ground(HELP_SPOT_ANGLE, 21.2)
	james.face(Hall.CENTER)
	james.bow_out(true)
	james.play("Aim")


func _james_helps(delta: float) -> void:
	if stage != Stage.BOSS_3 or not GameState.has_flag(Decisions.JAMES_FREED) or not scene_free():
		return
	_help_wait -= delta
	if _help_wait <= 0.0 and jaguar.state == Jaguar.State.CLOSE_IN and jaguar.hp > 1:
		_help_wait = HELP_EVERY
		james.help(jaguar)


# ---------- Szenen ----------

func _scene_begin() -> void:
	await super()
	GameState.hud_layer.hide()


func _scene_end() -> void:
	GameState.hud_layer.show()
	await super()


func _exit_tree() -> void:
	GameState.hud_layer.show()


## Kamerafahrt. Ein Schnitt (_cam) bricht sie ab, sonst zöge sie das neue Bild weiter mit.
func _glide(to: Vector3, seconds: float) -> void:
	if skipping:
		return
	_glide_tween = create_tween()
	_glide_tween.tween_property(view, "global_position", to, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _cam(pos: Vector3, look: Vector3) -> void:
	if _glide_tween:
		_glide_tween.kill()
	super(pos, look)


## Von der gestürzten Säule aus zur Mitte der Halle.
func _column_in() -> Vector3:
	return ((Hall.CENTER - Hall.james_spot()) * Vector3(1, 0, 1)).normalized()


## Blick auf James unter der Säule, von der Seite, auf der er herausschaut.
func _cam_column() -> void:
	var at := Hall.james_spot()
	var inward := _column_in()
	_cam(at - Hall.side_of_column() * 3.6 + inward * 1.6 + Vector3.UP * 1.9, at + Vector3.UP * 0.35)


func _quake(seconds: float) -> void:
	sound(view.global_position if in_scene else player.global_position, RUMBLE, 3.0)
	var tween := create_tween()
	for i in int(seconds / 0.05):
		var k := 1.0 - i * 0.05 / seconds
		tween.tween_property(view, "h_offset", rng.randf_range(-0.09, 0.09) * k, 0.05)
		tween.parallel().tween_property(view, "v_offset", rng.randf_range(-0.06, 0.06) * k, 0.05)
	tween.tween_property(view, "h_offset", 0.0, 0.05)
	tween.parallel().tween_property(view, "v_offset", 0.0, 0.05)


func _white_flash() -> void:
	if scene_ui == null:
		return
	var white := ColorRect.new()
	white.set_anchors_preset(Control.PRESET_FULL_RECT)
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scene_ui.add_child(white)
	white.create_tween().tween_property(white, "color:a", 0.0, 0.35)


func _put_leo(at: Vector3, look: Vector3) -> void:
	player.global_position = at + Vector3.UP * 0.02
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	_face_player(look)


func _leo_shows(state: String) -> void:
	player.get_node("Kampf").show_state(state)


## Beim Übergang in den Kampf schaut die Kamera auf den Gegner.
func _aim_camera(target: Vector3) -> void:
	var way := target - player.global_position
	(player.get_node("CameraPivot") as Node3D).global_rotation = Vector3(0, atan2(way.x, way.z), 0)


## James hebt das Auge aus der Fassung. Der Steinjaguar erwacht.
func _eye_scene() -> void:
	_busy = true
	var bold := Decisions.james_followed()
	await _scene_begin()
	_fade(1.0, 0.0)
	_put_leo(Vector3(0, FLOOR, -36.0), Hall.CENTER)
	_cam(Vector3(2.6, FLOOR + 2.2, -31.6), Vector3(-0.6, FLOOR + 1.9, -60))
	_fade(0.0, 0.8)
	_glide(Vector3(0.9, FLOOR + 1.9, -57.0), 4.0)
	await _wait(1.4)
	await _say("Leo", "Das goldene Auge. Und davor steht James.", 2.8)
	_cam(Vector3(3.4, FLOOR + 1.9, -67.6), Vector3(-0.2, FLOOR + 1.7, -72.4))
	james.play("Idle")
	if bold:
		await _say("James", "Du kommst genau richtig, Leo. Ich wollte, dass du das siehst.", 3.4)
	else:
		await _say("James", "Keinen Schritt näher! Diesmal war ich schneller!", 3.0)
	_cam(Vector3(-1.4, FLOOR + 1.6, -39.4), Vector3(0.1, FLOOR + 1.5, -36.2))
	await _say("Leo", "Lass es liegen, James. Es hält das Tal warm. Du hast die Bilder auf der Treppe gesehen!", 4.2)
	_cam(Vector3(-3.4, FLOOR + 1.7, -68.6), Vector3(0.1, FLOOR + 1.25, -71.0))
	james.face(Hall.ALTAR)
	# Arme nach vorn, das Auge aus der Fassung und zwei Schritte zurück
	james.play_from("Push", 1.3, 0.3)
	await _wait(0.45)
	james.anim.speed_scale = 0.0
	await _wait(0.3)
	sound(Hall.ALTAR, STONE, 0.0)
	var held := Vector3(0, 1.32, -0.72)
	await _move(hall.eye, "position", james.global_position + held, 0.8)
	james.anim.speed_scale = -0.8
	_move(hall.eye, "position", Hall.ALTAR + Vector3(0, 0, 2.9) + held, 1.2)
	await _move(james, "global_position", Hall.ALTAR + Vector3(0, 0, 2.9), 1.2)
	james.anim.speed_scale = 0.0
	await _say("James", "Bilder! Es ist Gold, Leo. Mehr, als wir je tragen könnten.", 3.2)
	# Beben: Die Statue öffnet die Augen
	_quake(1.6)
	_close_entry(true)
	jaguar.state = Jaguar.State.WAIT
	_cam(Vector3(1.9, FLOOR + 0.9, -73.4), Hall.STATUE + Vector3(0, 0.9, 1.4))
	jaguar.play("Awaken", 0.0)
	jaguar.glow(1.8)
	_glide(Vector3(2.6, FLOOR + 1.6, -72.2), 2.7)
	await _wait(2.7)
	jaguar.voice(Jaguar.ROAR, 8.0, 0.7)
	_quake(1.4)
	await _wait(1.6)
	# Der Sprung über den Altar, der Prankenhieb
	_cam(Vector3(5.4, FLOOR + 2.0, -65.6), Hall.ALTAR + Vector3(-0.8, 1.3, 1.6))
	james.anim.speed_scale = 1.0
	james.face(Hall.STATUE)
	james.play("BowBack")
	jaguar.play("Leap", 0.05)
	_move(james, "global_position", Hall.ALTAR + Vector3(0, 0, 4.6), 0.9)
	_move(hall.eye, "position", Hall.ALTAR + Vector3(0.3, 1.2, 4.0), 0.9)
	await _move(jaguar, "global_position", Hall.ALTAR + Vector3(0.0, 1.8, 0.2), 0.4)
	await _move(jaguar, "global_position", Hall.ALTAR + Vector3(0.2, 0, 2.1), 0.3)
	jaguar.voice(Jaguar.SLAM, 6.0, 0.8)
	jaguar.replay("SwipeL", 1.5)
	await _wait(0.55)
	_white_flash()
	sound(james.global_position, STONE, 8.0)
	james.play_from("FlyUp", 0.0)
	_roll_eye()
	var foot := Hall.ground(Hall.JAMES_PILLAR * 22.5, Hall.PILLAR_R) - Hall.side_of_column() * 1.35
	_cam(Hall.james_spot() - Hall.side_of_column() * 4.2 + Vector3(6.0, 2.3, -2.0), foot + Vector3.UP * 1.7)
	await _move(james, "global_position", foot + Vector3.UP * 0.9, 0.55)
	sound(foot, STONE, 6.0)
	await _move(james, "global_position", Hall.james_spot(), 0.35)
	_pin_james()
	await hall.topple(not skipping)
	_quake(0.8)
	await _wait(0.5)
	_cam_column()
	await _say("Leo", "James!", 1.6)
	_cam(Vector3(-2.4, FLOOR + 1.9, -40.6), Vector3(0.4, FLOOR + 1.5, -56.0))
	jaguar.play("Walk", 0.2, 2.0)
	jaguar.global_position = Vector3(0, FLOOR, -67.0)
	await _move(jaguar, "global_position", Vector3(0, FLOOR, -62.0), 1.6)
	jaguar.replay("Roar")
	jaguar.voice(Jaguar.ROAR, 8.0, 0.8)
	_quake(1.0)
	await _wait(1.5)
	# Endstand (auch nach dem Überspringen)
	GameState.set_flag("l9_eye_seen")
	GameState.unlock_note("pyramid_jaguar")
	_pin_james()
	hall.eye.position = Hall.eye_middle()
	hall.eye.rotation = Vector3(-0.5, 0, 0)
	jaguar.global_position = Vector3(0, FLOOR, -62.0)
	jaguar.global_rotation.y = 0.0
	_put_leo(FIGHT_SPOT, Hall.CENTER)
	_aim_camera(Hall.CENTER)
	await _scene_end()
	pin("l9_kampf1", FIGHT_SPOT)
	_busy = false
	_begin_phase(1)
	GameState.flash_event("Springt er, roll aus dem roten Ring (%s)!" % GameState.action_label("dodge"), 3.5)


## Das Auge springt über den Boden bis in die Mitte.
func _roll_eye() -> void:
	var from: Vector3 = hall.eye.position
	var to := Hall.eye_middle()
	var tween := create_tween().set_parallel()
	tween.tween_method(func(k: float) -> void:
		hall.eye.position = from.lerp(to, k) + Vector3.UP * absf(sin(k * PI * 3.0)) * 0.8 * (1.0 - k), 0.0, 1.0, 1.7)
	tween.tween_property(hall.eye, "rotation", Vector3(-0.5 - TAU * 2.0, 0, 0), 1.7)


func _phase_done(which: int) -> void:
	bar.hide()
	match which:
		1:
			_after_leap_phase()
		2:
			_after_pillar_phase()
		3:
			_jaguar_falls()


## Zwischen Phase 1 und 2: Er weicht auf die Säulen aus, James ruft.
func _after_leap_phase() -> void:
	_busy = true
	GameState.set_flag("l9_p1")
	await _scene_begin()
	var at: Vector3 = jaguar.global_position
	_cam(at + jaguar.forward() * 5.0 + Vector3(1.5, 1.8, 0), at + Vector3.UP * 1.3)
	jaguar.replay("Roar")
	jaguar.voice(Jaguar.ROAR, 8.0, 0.75)
	_quake(1.3)
	await _wait(1.5)
	await _decide_james()
	_put_leo(FIGHT_SPOT, Hall.CENTER)
	_aim_camera(Hall.CENTER)
	await _scene_end()
	pin("l9_kampf2", FIGHT_SPOT)
	_busy = false
	_call_wait = 9.0
	_begin_phase(2)
	GameState.flash_event("Der Jaguar springt auf die Säulen. Spreng sie unter ihm weg!", 4.0)


func _after_pillar_phase() -> void:
	_busy = true
	GameState.set_flag("l9_p2")
	for id in DROPS_2:
		hall.drop(id, 0.8)
	await _scene_begin()
	var at: Vector3 = jaguar.global_position
	_cam(at + (Hall.CENTER - at).normalized() * 5.5 + Vector3(0.8, 1.7, 0), at + Vector3.UP * 1.1)
	jaguar.play("Stunned")
	jaguar._shatter(30)
	_quake(1.2)
	await _wait(1.6)
	jaguar.play("Limp")
	jaguar.voice(Jaguar.GROWL, 5.0, 0.6)
	if GameState.has_flag(Decisions.JAMES_FREED):
		_cam(james.global_position + Vector3(2.6, 1.8, 1.4), james.global_position + Vector3.UP * 1.4)
		await _say("James", "Er lahmt, Leo! Geh ran, ich ziele auf das Gold!", 3.0)
	else:
		await _say("Leo", "Er lahmt. Der Stein bricht ihm von den Rippen.", 2.6)
	jaguar.global_position = Vector3(0, FLOOR, -61.0)
	jaguar.global_rotation.y = 0.0
	_put_leo(Vector3(0, FLOOR, -46.5), Hall.CENTER)
	_aim_camera(Hall.CENTER)
	await _scene_end()
	pin("l9_kampf3", FIGHT_SPOT)
	_busy = false
	_help_wait = 4.0
	_begin_phase(3)
	GameState.flash_event("Weich den Pranken aus und schlag zu, sobald er erschöpft ist!", 3.5)


## Letzter Schlag, der Jaguar zerfällt, James greift nach dem Auge.
func _jaguar_falls() -> void:
	_busy = true
	GameState.set_flag("l9_jaguar")
	var freed := GameState.has_flag(Decisions.JAMES_FREED)
	await _scene_begin()
	jaguar.global_position = Hall.CENTER + Vector3(0, 0, -3.0)
	jaguar.global_rotation.y = 0.0
	jaguar.play("Stunned", 0.0)
	_put_leo(Hall.CENTER + Vector3(0, 0, 3.0), jaguar.global_position)
	_cam(Hall.CENTER + Vector3(5.6, 1.5, 0.6), Hall.CENTER + Vector3(0, 1.4, -0.6))
	await _wait(0.5)
	_leo_shows("JumpAttack")
	await _wait(0.45)
	await _move(player, "global_position", Hall.CENTER + Vector3(0, 0.02, -0.7), 0.5)
	_white_flash()
	jaguar.voice(Jaguar.ROAR, 9.0, 0.6)
	jaguar._shatter(40)
	jaguar.glow(2.4)
	_quake(0.7)
	jaguar.replay("Collapse")
	await _wait(1.4)
	jaguar.glow(0.0)
	_cam(Hall.CENTER + Vector3(3.8, 2.4, 3.6), Hall.CENTER + Vector3(0, 0.7, -2.4))
	await _wait(1.8)
	jaguar._shatter(50)
	sound(jaguar.global_position, RUMBLE, 6.0)
	jaguar.hide()
	jaguar.collision_layer = 0
	hall._rubble_pile(hall, jaguar.global_position, 9, 1.0)
	_leo_shows("Victory")
	await _say("Leo", "Schlaf weiter, alter Wächter.", 2.6)
	if freed:
		await _james_betrays()
	else:
		await _james_breaks_free()
	james.face(Hall.CENTER)
	james.play_from("Take", 1.0)
	await _wait(1.2)
	sound(Hall.CENTER, CHIME, 2.0)
	hall.eye.hide()
	_quake(1.8)
	await _wait(0.9)
	_cam(Hall.CENTER + Vector3(2.6, 1.8, 5.9), Hall.CENTER + Vector3(-0.7, 1.45, 0.2))
	james.face(player.global_position)
	james.play("Rage")
	if freed:
		await _say("James", "Du hast mich rausgezogen. Das vergesse ich dir nicht, Leo.", 3.2)
		await _say("James", "Aber das Auge teile ich nicht. Mit keinem. Auch nicht mit dir.", 3.6)
	else:
		await _say("James", "Du hast mich schreien hören! Du hast mich da liegen lassen!", 3.4)
		await _say("James", "Jetzt gehört es mir. Und du kommst hier nicht mehr raus!", 3.2)
	if freed:
		_leo_shows("KneelUp")
	await _say("Leo", "James. Die Halle stürzt ein. Leg es zurück!", 2.6)
	if Decisions.james_followed():
		await _say("James", "Du bist mir doch immer gefolgt, Leo. Folg mir noch ein letztes Mal!", 3.4)
	else:
		await _say("James", "Hör auf, mir Befehle zu geben! Hör endlich auf damit!", 3.0)
	_quake(1.0)
	_pull_arrow()
	player.reset_to_idle()
	james.global_position = hall.fields["a4"].mid
	james.face(FIGHT_SPOT)
	_put_leo(Hall.CENTER + Vector3(0, 0, 8.5), Hall.CENTER)
	_aim_camera(Hall.CENTER)
	hall.eye.hide()
	await _scene_end()
	pin("l9_james_kampf", Hall.CENTER + Vector3(0, 0, 8.5))
	_busy = false
	_begin_james()


## Nicht befreit: James wuchtet die Säule selbst weg und humpelt zum Auge.
func _james_breaks_free() -> void:
	_quake(1.8)
	player.reset_to_idle()
	_cam_column()
	sound(Hall.james_spot(), STONE, 2.0)
	_roll_column(0.0, 1.0, 1.1)
	james.play("CrawlBack", 0.5)
	_move(james, "global_position", Hall.james_spot() - Hall.side_of_column() * 0.9, 2.2)
	await _say("James", "Dann eben... allein. Wie immer!", 2.4)
	_cam(Hall.CENTER + Vector3(-1.0, 1.9, 5.4), Hall.CENTER + Vector3(-3.4, 1.2, 0.0))
	hall.push_column(1.0)
	james.global_position = Hall.ground(292.0, 9.5)
	james.face(Hall.CENTER)
	james.play("Limp")
	await _move(james, "global_position", BY_THE_EYE, 2.6)
	_put_leo(Hall.CENTER + Vector3(1.2, 0, 4.6), Hall.CENTER)


## Befreit: James jubelt mit Leo und gratuliert ihm. Sobald Leo sich zum Auge dreht, schießt er.
func _james_betrays() -> void:
	var leo := Hall.CENTER + Vector3(0.75, 0, 4.4)
	var friend := Hall.CENTER + Vector3(-0.75, 0, 4.7)
	hall.push_column(1.0)
	# Jubel
	player.reset_to_idle()
	james.anim.speed_scale = 1.0
	james.bow_out(false)
	james.global_position = Hall.CENTER + Vector3(-5.6, 0, 6.6)
	james.face(friend)
	james.play("Limp" if james.limping else "Run")
	_put_leo(leo, james.global_position)
	_cam(Hall.CENTER + Vector3(0.9, 1.6, 9.2), Hall.CENTER + Vector3(-0.5, 1.15, 4.4))
	_glide(Hall.CENTER + Vector3(0.3, 1.5, 8.4), 5.0)
	_move(james, "global_position", friend, 1.3)
	_after(1.3, func() -> void:
		james.face(Hall.CENTER + Vector3(0.6, 0, 8.4))
		james.play_from("Cheer", 1.0)
		_face_player(Hall.CENTER + Vector3(-0.6, 0, 8.4))
		_leo_shows("Victory"))
	_after(3.0, func() -> void: _leo_shows("Victory"))
	await _say("James", "Leo! Wir haben es geschafft! Der Steinjaguar ist besiegt!", 4.6)
	# Glückwunsch
	_put_leo(leo, friend)
	james.face(leo)
	james.play_from("Praise", 1.6, 0.3)
	_cam(Hall.CENTER + Vector3(2.3, 1.65, 6.6), friend + Vector3(0.35, 1.35, 0))
	await _say("James", "Glückwunsch, mein Freund! Das hätte kein anderer geschafft als du!", 3.8)
	_cam(Hall.CENTER + Vector3(-1.9, 1.65, 6.7), leo + Vector3(-0.2, 1.35, 0))
	james.play_from("Cheer", 6.0, 0.4)
	await _say("Leo", "Ohne deine Pfeile wäre ich jetzt tot. Danke, James.", 3.2)
	# Leo geht zum Auge, James bleibt zurück und nimmt den Bogen vom Rücken
	james.global_position = Hall.CENTER + Vector3(-0.9, 0, 7.4)
	james.face(HIT_SPOT)
	james.play_from("Cheer", 6.0, 0.0)
	_cam(Hall.CENTER + Vector3(-0.1, 1.75, 9.3), Hall.CENTER + Vector3(0.5, 1.0, 0.6))
	_face_player(HIT_SPOT)
	player.playback.travel("Walking")
	await _move(player, "global_position", HIT_SPOT + Vector3.UP * 0.02, 1.7)
	player.reset_to_idle()
	_face_player(Hall.CENTER)
	await _wait(0.5)
	james.take_aim(HIT_SPOT, 4.4)
	_cam(james.global_position + Vector3(1.15, 1.35, -2.3), james.global_position + Vector3.UP * 1.45)
	_glide(james.global_position + Vector3(0.95, 1.4, -1.75), 4.0)
	await _say("James", "Jetzt, da der Steinjaguar tot ist, gehört das Auge mir.", 4.0)
	# Der Schuss
	_put_leo(HIT_SPOT, james.global_position)
	_cam(HIT_SPOT + Vector3(2.7, 1.35, 0.9), HIT_SPOT + Vector3(-0.1, 1.05, 0.7))
	await _wait(0.55)
	james.release(HIT_SPOT + Vector3(0.12, 1.3, 0))
	await _wait(0.2)
	_white_flash()
	_quake(0.35)
	sound(HIT_SPOT, STONE, 5.0)
	_stick_arrow()
	_leo_shows("ArrowShot")
	await _wait(0.6)
	_leo_shows("KneelHurt")
	await _wait(1.0)
	_cam(HIT_SPOT + Vector3(-1.0, 1.0, 2.9), HIT_SPOT + Vector3(0.0, 0.85, 0))
	_glide(HIT_SPOT + Vector3(-0.85, 0.98, 2.35), 3.0)
	await _say("Leo", "Wieso hast du mich wieder verraten?", 3.0)
	# Von unten, wie Leo ihn sieht
	james.global_position = HIT_SPOT + Vector3(-1.2, 0, 2.7)
	james.face(HIT_SPOT)
	james.play_from("Rage", 1.0)
	_cam(HIT_SPOT + Vector3(-0.1, 0.75, 0.5), james.global_position + Vector3.UP * 1.3)
	_after(3.0, func() -> void: james.play_from("Taunt", 1.2, 0.3))
	await _say("James", "Weil ich klüger als du bin, weil ich stärker als du bin und weil ich es verdient habe, endlich meinen Ruhm zu erlangen, der mir zusteht.", 8.6)
	# An Leo vorbei zum Auge
	james.bow_out(false)
	james.play("Limp" if james.limping else "Walk")
	james.face(BY_THE_EYE)
	_cam(Hall.CENTER + Vector3(-3.9, 1.5, 3.4), Hall.CENTER + Vector3(0.1, 0.85, 1.2))
	await _move(james, "global_position", BY_THE_EYE, 2.4)


## Etwas später in einer Szene, während der Text weiterläuft. Beim Überspringen entfällt es.
func _after(seconds: float, what: Callable) -> void:
	await _wait(seconds)
	if not skipping:
		what.call()


## James' Pfeil steckt in Leos Schulter, bis der Kampf beginnt.
func _stick_arrow() -> void:
	var skeletons := player.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty() or skipping:
		return
	var skeleton := skeletons[0] as Skeleton3D
	_stuck = BoneAttachment3D.new()
	_stuck.bone_name = "mixamorig_LeftArm"
	skeleton.add_child(_stuck)
	var arrow := RED_ARROW.instantiate() as Node3D
	_stuck.add_child(arrow)
	arrow.top_level = false
	var at := HIT_SPOT + Vector3(0.12, 1.3, 0)
	var way: Vector3 = (at - james.muzzle()).normalized()
	arrow.global_transform = Transform3D(Basis.looking_at(way).scaled(Vector3.ONE * 1.1), _stuck.global_position + way * 0.08)


func _pull_arrow() -> void:
	if is_instance_valid(_stuck):
		_stuck.queue_free()
	_stuck = null


# ---------- Kampf gegen James ----------

func _begin_james() -> void:
	stage = Stage.JAMES
	james.begin()
	bar.start("James", JamesBoss.HITS)
	GameState.flash_event("Schild hoch oder rollen! Tritt zu, wenn er nach Luft ringt.", 3.5)


func _james_wounded(left: int) -> void:
	bar.set_left(left)
	# Die ersten beiden Treffer nehmen dem Boden je zwei Felder, die übrigen vier braucht James
	if left > 0:
		for id: String in [["a1", "a5"], ["a3", "a7"], []][JamesBoss.HITS - 1 - left]:
			hall.drop(id, 1.6)
	hall.falling_rock(player.global_position + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3)), 1.6)


## James liegt im Sterben. Reue, das Geheimnis, der Münzbeutel.
func _james_beaten() -> void:
	_busy = true
	bar.hide()
	GameState.set_flag("l9_james")
	var freed := GameState.has_flag(Decisions.JAMES_FREED)
	if freed:
		GameState.set_flag(Decisions.JAMES_SECRET)
	await _scene_begin()
	var lie := Hall.CENTER + Vector3(-2.6, 0, -1.2)
	james.global_position = lie
	james.bow_out(false)
	james.face(Hall.CENTER + Vector3(0, 0, 3.0))
	_put_leo(Hall.CENTER + Vector3(-1.0, 0, 1.8), lie)
	_cam(Hall.CENTER + Vector3(2.8, 1.7, 3.6), lie + Vector3.UP * 0.9)
	_quake(1.4)
	james.play_from("Death", 0.0)
	await _wait(2.6)
	hall.eye.position = lie + Vector3(1.0, 0.4, 0.4)
	hall.eye.show()
	sound(lie, STONE, -4.0)
	await _move(hall.eye, "position", Hall.eye_middle(), 1.4)
	_drop_james_fields()
	_put_leo(lie + Vector3(1.35, 0, 0.9), lie)
	_leo_shows("Kneel")
	_cam(lie + Vector3(0.9, 1.4, 3.3), lie + Vector3(0.35, 0.5, 0.2))
	await _wait(0.8)
	await _say("James", "Leo... ich war neidisch. Mein ganzes Leben lang.", 3.4)
	await _say("James", "Du bist losgelaufen, und ich bin dir nur hinterher. Das Schiff, der Kapitän... das war alles ich.", 4.8)
	if freed:
		await _say("James", "Du bist zurückgekommen, um mich unter der Säule rauszuziehen. Ich hätte das nie für dich getan.", 4.8)
		await _say("James", "Meine Karte. Im Dorf von Amarus Volk gibt es eine zweite Fassung. Auch von dort wärmt das Auge das Tal.", 5.2)
	else:
		await _say("James", "Und du hättest mich rausziehen können. Aber ich... hätte es auch nicht getan.", 4.4)
	if Decisions.james_followed():
		await _say("James", "Und hier. Dein Geld. Ich habe nie eine Münze davon ausgegeben.", 3.6)
	await _say("Leo", "Bleib wach, James. James?", 2.4)
	await _wait(1.0)
	james.play_from("Death", 3.4, 0.0)
	james.anim.pause()
	await _wait(1.2)
	player.reset_to_idle()
	_put_leo(Hall.CENTER + Vector3(0, 0, 3.4), Hall.CENTER)
	hall.eye.show()
	hall.eye.position = Hall.eye_middle()
	await _scene_end()
	_coins_back()
	GameState.unlock_note("james_farewell" if freed else "james_end")
	stage = Stage.CHOICE
	pin("l9_wahl", Hall.CENTER + Vector3(0, 0, 3.4))
	_busy = false
	GameState.flash_event("Die Halle bebt. Das Auge liegt vor dir, und du musst dich entscheiden.", 4.0)


## Leo bekommt die Münzen zurück, die James ihm in der Schaltkammer abgenommen hat.
func _coins_back() -> void:
	var bag := GameState.get_item_count("james_coin_bag")
	if GameState.has_flag("l9_coins_back") or (bag <= 0 and not Decisions.james_followed()):
		return
	GameState.set_flag("l9_coins_back")
	if bag > 0:
		GameState.use_item("james_coin_bag", bag)
	else:
		bag = 15
	GameState.add_kept_coins(bag)
	sound(player.global_position, CHIME, 2.0)


# ---------- Entscheidung ----------

func _ask() -> void:
	var missing: Array[String] = []
	if not Decisions.villager_freed():
		missing.append("Aus Amarus Volk vertraut mir niemand.")
	if not GameState.has_flag(Decisions.BARO_HELPED):
		missing.append("Baro habe ich nicht geholfen.")
	if not GameState.has_flag(Decisions.JAMES_SECRET):
		missing.append("James wusste noch etwas, aber er hat es mitgenommen.")
	dialog.ask("Das goldene Auge", "Es ist warm wie ein Herz. Über dir brechen Steine aus der Kuppel. Was tust du?", [
		{"id": "taken", "title": "Das Auge mitnehmen", "text": "Reich für ein ganzes Leben. Aber ohne das Auge kommt das Eis zurück.", "locked": ""},
		{"id": "returned", "title": "Das Auge zurücklegen", "text": "Es gehört hierher. Ich gehe mit leeren Händen, und Jakulo bleibt verborgen und warm.", "locked": ""},
		{"id": "given", "title": "Das Auge Amarus Volk bringen", "text": "James' Karte zeigt eine zweite Fassung im Dorf. Von dort wärmt es das Tal, und sein Volk kann heimkehren.",
			"locked": "" if missing.is_empty() else "Es gäbe noch einen dritten Weg. " + " ".join(missing)},
	])


func _chosen(id: String) -> void:
	if id == "" or stage != Stage.CHOICE:
		return
	_busy = true
	stage = Stage.ESCAPE
	GameState.set_flag(Decisions.EYE_CHOICE + id)
	await _scene_begin()
	_put_leo(Hall.CENTER + Vector3(0, 0, 0.95), Hall.CENTER)
	_cam(Hall.CENTER + Vector3(2.4, 1.6, 3.2), Hall.CENTER + Vector3(0, 0.9, 0.2))
	_leo_shows("Greifen")
	await _wait(1.2)
	sound(Hall.CENTER, CHIME, 2.0)
	hall.eye.hide()
	await _wait(0.7)
	player.reset_to_idle()
	match id:
		"taken":
			await _say("Leo", "Du kommst mit mir.", 2.0)
			sound(Hall.CENTER, HISS, 6.0)
			_quake(1.8)
			_cam(Hall.CENTER + Vector3(0, 5.5, 13.0), Hall.CENTER + Vector3(0, 2.0, -8.0))
			await _say("Leo", "Es wird kalt. Das Wasser... es gefriert!", 2.8)
		"returned":
			_put_leo(Hall.ALTAR + Vector3(0, 0, 1.45), Hall.ALTAR)
			_cam(Hall.ALTAR + Vector3(2.6, 1.9, 3.2), Hall.ALTAR + Vector3(0, 1.4, 0))
			_leo_shows("Greifen")
			await _wait(1.0)
			hall.eye.position = Hall.eye_home()
			hall.eye.rotation = Vector3.ZERO
			hall.eye.show()
			sound(Hall.ALTAR, CHIME, 3.0)
			await _say("Leo", "Hier gehörst du hin. Halt sie warm.", 2.8)
			await _say("Leo", "Das Beben lässt nach. Nur der Eingang ist verschüttet.", 2.8)
		"given":
			await _say("Leo", "James, dein Geheimnis ist nicht verloren.", 2.6)
			_quake(1.4)
			await _say("Leo", "Amarus Volk soll wieder eine Heimat haben.", 2.8)
	_cam(Vector3(2.0, FLOOR + 2.0, -68.5), Vector3(0, FLOOR + 1.9, Hall.DOOR_Z))
	hall._open_door(hall.door, not skipping)
	await _wait(1.6)
	await _say("Leo", "Hinter dem Altar zieht Luft. Da geht es nach oben!", 2.4)
	if id == "returned":
		hall.eye.position = Hall.eye_home()
		hall.eye.show()
	_put_leo(Hall.ALTAR + Vector3(1.9, 0, 1.6), Vector3(0, FLOOR, Hall.DOOR_Z))
	_aim_camera(Vector3(0, FLOOR, Hall.DOOR_Z))
	await _scene_end()
	pin("l9_flucht", Hall.ALTAR + Vector3(1.9, 0, 1.6))
	_busy = false
	escape.start(id == "taken")
	GameState.flash_event("Lauf! Alles hinter dir %s." % ("gefriert" if id == "taken" else "stürzt ein"), 3.0)


func _leave() -> void:
	stage = Stage.DONE
	_busy = true
	GameState.level_completed(player, END_SCENE, 1.2)
