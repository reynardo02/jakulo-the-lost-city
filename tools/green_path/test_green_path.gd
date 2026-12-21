extends SceneTree
## Grüner Pfad: Baro-Treffen, Falter fangen (nicht beim Rennen), Prinzessin, Schild, Portal,
## Blocken mit dem Schild und die Steuerung L1 / L1 + R1.
##   godot --headless --path . -s res://tools/green_path/test_green_path.gd

var _failed := false
var _state: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FAIL ") + text)
	if not ok:
		_failed = true


func _frames(n: int) -> void:
	for k in n:
		await physics_frame


func _skip(scene: Node) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = JOY_BUTTON_A  # Kreuz auf PS5
	ev.pressed = true
	scene.get_viewport().push_input(ev)
	await create_timer(1.1).timeout
	ev.pressed = false
	root.push_input(ev)
	await _frames(2)


func _press(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await process_frame
	ev = InputEventAction.new()
	ev.action = action
	ev.pressed = false
	Input.parse_input_event(ev)
	await process_frame


func _end_closed(path: Node3D, bend: Node3D) -> bool:
	var walls := path.get_node("Waende")
	var cap := walls.get_node("Ende") as CollisionShape3D
	var space := path.get_world_3d().direct_space_state
	var start := bend.global_position + Vector3.UP
	var excluded: Array[RID] = []
	# Auch schräg durch beide Ecken darf kein Weg hinter die Hecke führen.
	for angle in range(-90, 91):
		var direction := cap.global_basis.z.rotated(Vector3.UP, deg_to_rad(angle))
		var ray := PhysicsRayQueryParameters3D.create(start, start + direction * 4.5)
		# Dekoration mit eigener Kollision kann die Wand verdecken.
		ray.exclude = excluded
		var hit := space.intersect_ray(ray)
		while hit.get("collider") != walls:
			if hit.is_empty():
				return false
			excluded.append(hit.rid)
			ray.exclude = excluded
			hit = space.intersect_ray(ray)
	return true


func _run() -> void:
	_state = root.get_node("GameState")
	_state.reset()
	_state.clear_checkpoint()

	# Kette der Level
	var gi: int = _state.level_index("green_path")
	_check(gi == _state.level_index("level_2") + 1 and gi + 1 == _state.level_index("level_3"), "Grüner Pfad liegt zwischen Level 2 und Level 3")
	_check(FileAccess.get_file_as_string("res://scenes/level_2.tscn").contains('next_scene = "res://scenes/green_path.tscn"'), "Portal von Level 2 führt in den Grünen Pfad")

	var scene: Node3D = load("res://scenes/green_path.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await _frames(5)
	for path in scene.get_node("Nebenwege").get_children():
		_check(_end_closed(path, scene.get_node("Wiese/%sBiegung5" % path.name)), "%s ist bis in beide Ecken geschlossen" % path.name)
	var player := scene.get_node("Player") as CharacterBody3D
	var baro := scene.get_node("Baro") as Node3D
	var portal := scene.get_node("MagicPortal")
	_check(baro.find_children("*", "AnimationPlayer", true, false).size() > 0, "Baro hat ein Modell mit Animationen")
	var pap := scene.get_node("Prinzessin").find_children("*", "AnimationPlayer", true, false)
	_check(pap.size() > 0 and (pap[0] as AnimationPlayer).has_animation("Talk"), "Prinzessin hat Animationen (Talk)")
	_check(scene.get_node("Bluetenpfad/Falter").get_child_count() == 5, "fünf Falter im Blütenpfad")
	var in_side := 0
	for f in scene.get_node("Bluetenpfad/Falter").get_children():
		var all_side := true
		for a in (f.get("anchors") as PackedVector3Array):
			if absf(a.x) < 13.0:
				all_side = false
		if all_side:
			in_side += 1
	_check(in_side == 4, "vier Falter sitzen in den Nebenwegen und bleiben dort (%d)" % in_side)
	_check(scene.get_node("Nebenwege").get_child_count() == 2, "zwei Nebenwege")
	_check(scene.get_node("Gruben").find_children("KillZone", "Area3D", true, false).size() == 3, "drei Gruben mit Todeszone")
	_check(not portal.call("is_active"), "Portal am Anfang verschlossen")

	# Am Start nach hinten laufen: man bleibt auf dem Boden und kann wieder nach vorn
	player.global_position = Vector3(0, 0.3, 7.0)
	await _frames(5)
	Input.action_press("move_backward")
	await create_timer(1.5).timeout
	Input.action_release("move_backward")
	var back_pos := player.global_position
	Input.action_press("move_forward")
	await create_timer(0.8).timeout
	Input.action_release("move_forward")
	print("hinten: ", back_pos, " danach ", player.global_position)
	_check(back_pos.y > -0.2 and player.is_on_floor() and player.global_position.z < back_pos.z - 1.5,
		"nach hinten gelaufen: auf dem Boden, kann wieder nach vorn")

	# Baro-Treffen am Ufer
	var meet := scene.get_node("Cutscenes/BaroTreffen")
	player.global_position = Vector3(0, 0.3, -5.0)
	await _frames(4)
	_check(meet.get("is_playing"), "Cutscene BaroTreffen läuft beim Betreten des Ufers")
	_check(_state.has_note("baro"), "Notiz Baro im Buch")
	await _skip(meet)
	_check(not meet.get("is_playing") and player.is_physics_processing(), "Treffen überspringbar, Spieler wieder frei")
	await create_timer(11.0).timeout
	var spot_a := (scene.get_node("BaroPlaetze/InselA") as Node3D).global_position
	_check(baro.global_position.distance_to(spot_a) < 0.5, "Baro ist über die Steine auf Insel A gesprungen (%.1f m)" % baro.global_position.distance_to(spot_a))

	# Sturz auf Insel B
	player.global_position = Vector3(3, 0.3, -68.0)
	await _frames(4)
	var flop := scene.get_node("Cutscenes/BaroSturz")
	_check(flop.get("is_playing"), "Cutscene BaroSturz läuft auf Insel B")
	await create_timer(3.9).timeout
	var stone := scene.get_node("BaroWege/ZumUfer/P0") as Node3D
	var splash_gap := baro.global_position - stone.global_position
	_check(baro.global_position.y < -1.0 and Vector2(splash_gap.x, splash_gap.z).length() > 3.0,
		"Baro taucht deutlich neben dem Stein unter")
	await create_timer(2.6).timeout
	_check(baro.global_position.distance_to(scene.get_node("BaroPlaetze/InselB").global_position) < 0.1,
		"Baro ist auf Insel B zurück")
	await _skip(flop)
	# Abschied
	player.global_position = Vector3(0, 0.3, -93.0)
	await _frames(4)
	var bye := scene.get_node("Cutscenes/BaroAbschied")
	_check(bye.get("is_playing"), "Cutscene BaroAbschied am anderen Ufer")
	await _skip(bye)
	_check(not baro.visible, "Baro ist vorausgelaufen")

	# Linker Weg: weiter Sprung von Insel A auf Baros Felsen, mit der linken Liane zu Insel B
	var kills := scene.find_children("KillZone*", "Area3D", true, false)
	for kz in kills:
		kz.set_deferred("monitoring", false)
	player.global_position = Vector3(-2.0, 0.3, -45.5)
	player.velocity = Vector3.ZERO
	await _frames(20)
	Input.action_press("move_forward")
	var step := 0
	for k in 300:
		await physics_frame
		if step == 0 and player.global_position.z < -48.8:
			Input.action_press("jump")
			step = 1
		elif step >= 1 and step < 6:
			step += 1
			if step == 3:
				Input.action_release("jump")
			if step == 5:
				Input.action_press("jump")
		elif step == 6:
			Input.action_release("jump")
			step = 7
		elif step == 7 and player.is_on_floor():
			break
	Input.action_release("move_forward")
	_check(player.global_position.y > 0.1 and player.global_position.z < -53.0, "weiter Sprung von Insel A auf Baros Felsen (%s)" % player.global_position)
	var vine_l := scene.get_node("See/Parcours/LianeLinks")
	player.global_position = Vector3(-2.0, 0.5, -54.0)
	player.velocity = Vector3.ZERO
	await _frames(20)
	Input.action_press("move_forward")
	var v_jumped := false
	var v_grabbed := false
	var v_released := false
	var prev_av := 0.0
	for k in 600:
		await physics_frame
		if not v_jumped and player.global_position.z < -55.8:
			Input.action_press("jump")
			v_jumped = true
		elif v_jumped and not v_grabbed:
			Input.action_release("jump")
		if vine_l.get("has_player"):
			v_grabbed = true
		if v_grabbed and not v_released:
			var av: float = vine_l.get("angular_velocity")
			if prev_av != 0.0 and signf(av) != signf(prev_av) and k > 30:
				Input.action_press("jump")
				v_released = true
			prev_av = av
		elif v_released:
			Input.action_release("jump")
			if player.is_on_floor():
				break
	Input.action_release("move_forward")
	Input.action_release("jump")
	_check(v_grabbed and v_released and player.global_position.y > -0.2 and player.global_position.z < -65.0,
		"linke Liane: vom Felsen auf Insel B (%s)" % player.global_position)
	for kz in kills:
		kz.set_deferred("monitoring", true)
	await _frames(2)

	# Falter sind zu sehen: Flügel liegen beim Falter, nicht irgendwo im Level
	for f in scene.get_node("Bluetenpfad/Falter").get_children():
		var near := true
		for m in f.find_children("*", "MeshInstance3D", true, false):
			if (m as MeshInstance3D).global_position.distance_to((f as Node3D).global_position) > 0.5:
				near = false
		_check(near and f.find_children("*", "MeshInstance3D", true, false).size() >= 3, "%s: Körper und Flügel am Falter" % f.name)

	# Falter: Rennen scheucht auf, Anschleichen und BENUTZEN fängt
	var falter := scene.get_node("Bluetenpfad/Falter/Falter2") as Node3D
	var spot := falter.global_position
	player.set_physics_process(false)
	player.global_position = Vector3(spot.x, 0.05, spot.z + 3.0)
	player.velocity = Vector3(0, 0, -6.0)
	await _frames(3)
	_check(falter.get("state") == 1, "Falter fliegt auf, wenn man auf ihn zurennt")
	await create_timer(3.0).timeout
	var caught_before: int = _state.get_item_count("butterfly")
	var falter2 := scene.get_node("Bluetenpfad/Falter/Falter1") as Node3D
	var p2 := falter2.global_position
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(p2.x, 0.05, p2.z + 6.0)
	player.set_physics_process(true)
	await _frames(15)
	_check(falter2.get("state") == 0, "Falter 2 sitzt noch (Spieler steht 6 m weg)")
	# langsam heranschleichen (Schritte von 4 cm je Physikschritt = 2,4 m/s)
	for k in 135:
		player.global_position.z -= 0.04
		await physics_frame
	print("Falter2 Zustand ", falter2.get("state"), " in Reichweite ", falter2.get("_in_reach"), " Abstand ", Vector2(player.global_position.x - falter2.global_position.x, player.global_position.z - falter2.global_position.z).length())
	await _press("interact")
	await _frames(2)
	_check(_state.get_item_count("butterfly") == caught_before + 1, "langsam heran und BENUTZEN fängt einen Falter")
	var grab := player.get_node("Greifen")
	_check(grab.get("grabbing") and (player.get("action_anim") == "Greifen" or not ResourceLoader.exists(grab.ANIM_RES)), "beim Fangen greift der Spieler zu")
	_check(not ResourceLoader.exists(grab.ANIM_RES) or (player.get("playback") as AnimationNodeStateMachinePlayback).get_travel_path().has(&"Greifen") \
		or (player.get("playback") as AnimationNodeStateMachinePlayback).get_current_node() == &"Greifen", "Greif-Animation läuft")
	await _frames(int(grab.GRAB_TIME * 60.0) + 10)
	_check(not is_instance_valid(falter2), "Falter ist nach dem Greifen in der Hand verschwunden")
	_check(player.get("action_anim") == "", "nach dem Greifen kann man wieder laufen")

	# Gruben: in der Mitte kein Boden, mit Anlauf kommt man hinüber
	var space := scene.get_world_3d().direct_space_state
	for pz in [-106.0, -130.0, -158.0]:
		for px in [-11.8, 2.0, 11.8]:   # auch ganz am Rand: keine Brücke über die Grube
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(px, 5.0, pz), Vector3(px, -1.4, pz)))
			if not hit.is_empty(): print("Treffer ", hit.position, " ", (hit.collider as Node).get_path())
			_check(hit.is_empty(), "Grube bei z %.0f, x %.1f: kein Boden über der Todeszone" % [pz, px])
	var lives_pit: int = _state.lives
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(0.5, 0.3, -100.0)
	await _frames(10)
	Input.action_press("move_forward")
	var jumped := false
	for k in 240:
		await physics_frame
		if not jumped and player.global_position.z < -103.9:
			Input.action_press("jump")
			jumped = true
		elif jumped:
			Input.action_release("jump")
		if jumped and player.is_on_floor() and player.global_position.z < -108.0:
			break
	Input.action_release("move_forward")
	Input.action_release("jump")
	print("Grube: z %.2f y %.2f" % [player.global_position.z, player.global_position.y])
	_check(jumped and player.global_position.z < -108.0 and player.global_position.y > -0.3 and _state.lives == lives_pit,
		"mit Anlauf über die erste Grube gesprungen")

	# Prinzessin: Auftrag, dann mit fünf Faltern das Schild
	var talk := scene.get_node("Prinzessin/Sprechen")
	talk.emit_signal("talked")
	var quest := scene.get_node("Cutscenes/PrinzessinAuftrag")
	_check(quest.get("is_playing") and _state.has_flag("gp_quest"), "Prinzessin gibt den Auftrag")
	await _skip(quest)
	_state.add_item("butterfly", 5 - _state.get_item_count("butterfly"))
	talk.emit_signal("talked")
	var gift := scene.get_node("Cutscenes/PrinzessinSchild")
	_check(gift.get("is_playing"), "mit fünf Faltern: Schild-Szene")
	await _skip(gift)
	_check(_state.has_item("shield") and _state.has_flag("gp_shield"), "Schild im Inventar, Flag gesetzt")
	_check(_state.get_item_count("butterfly") == 0, "Falter abgegeben")
	_check(portal.call("is_active"), "Portal zu Level 3 offen")
	_check(_state.has_note("shield"), "Notiz Schild im Buch")

	# Blocken
	player.global_position = Vector3(0, 0.1, -120)
	player.velocity = Vector3.ZERO
	await _frames(10)
	var shield_node := player.find_child("SchildArmHalter", true, false) as Node3D
	_check(shield_node != null, "Schild hängt am linken Unterarm")
	var shield_model := shield_node.get_node("Griff/Schild") as Node3D if shield_node else null
	_check(shield_model != null and not shield_model.visible, "ohne Blocken kein Schild zu sehen")
	var sk := player.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var hand_probe := BoneAttachment3D.new()   # folgt der Hand samt Schild-Haltung
	hand_probe.bone_name = "mixamorig_LeftHand"
	sk.add_child(hand_probe)
	Input.action_press("block")
	await _frames(14)
	_check(player.call("is_blocking"), "X / L1 gehalten: Schild oben")
	_check(shield_model != null and shield_model.visible, "beim Blocken ist der Schild zu sehen")
	if shield_model:
		var gap := shield_model.global_position.distance_to(hand_probe.global_position)
		_check(gap < 0.2, "Faust am Schild (Handgelenk %.2f m von der Mitte)" % gap)
		var face := shield_model.global_basis.z.normalized()
		var fwd0: Vector3 = player.call("get_visual_forward")
		_check(face.dot(fwd0) > 0.8, "Schild zeigt nach vorn")
	var fwd: Vector3 = player.call("get_visual_forward")
	var lives: int = _state.lives
	_check(_state.try_block(player, player.global_position + fwd * 3.0), "Treffer von vorn wird geblockt")
	_check(not _state.try_block(player, player.global_position - fwd * 3.0), "Treffer von hinten nicht")
	_check(_state.lives == lives, "Blocken kostet kein Leben")
	var z0 := player.global_position.z
	Input.action_press("move_forward")
	await _frames(30)
	var blocked_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	Input.action_release("move_forward")
	_check(blocked_speed > 0.5 and blocked_speed < 2.5, "mit Schild langsam (%.1f m/s)" % blocked_speed)
	await _press("jump")
	await _frames(3)
	_check(player.is_on_floor(), "mit Schild kein Sprung")
	Input.action_release("block")
	await _frames(14)
	_check(not player.call("is_blocking"), "losgelassen: Schild runter")
	_check(shield_model != null and not shield_model.visible, "losgelassen: Schild nicht mehr zu sehen")
	hand_probe.queue_free()
	_check(not Input.is_action_pressed("crouch"), "L1 ist nicht mehr Schleichen")
	print("z", z0)

	if _failed:
		print("TEST FEHLGESCHLAGEN")
	else:
		print("ALLE TESTS OK")
	root.get_node("Menu").quit_game(1 if _failed else 0)
