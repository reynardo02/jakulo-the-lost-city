extends SceneTree
## Prüft Baros Befreiung, den geheimen Pfad und den Gaspfad in Level 3 sowie den Höhleneingang,
## der erst beim zweiten Besuch da ist.
## godot --headless --path . --script res://tools/level3/test_rescue_paths.gd

var failures := 0
var player: CharacterBody3D
var state: Node


func check(ok: bool, text: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + text)
	if not ok:
		failures += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	_run()


func _release_all() -> void:
	for a in ["move_left", "move_right", "move_forward", "move_backward"]:
		Input.action_release(a)


## Steuert den Spieler wie mit dem Stick zu einem Punkt (wie tools/level2/test_monkey_gorge.gd).
func _steer(target: Vector3) -> float:
	var d := target - player.global_position
	d.y = 0.0
	var dist := d.length()
	_release_all()
	if dist < 0.25:
		return dist
	d = d.normalized()
	var b := (player.get_node("CameraPivot") as Node3D).global_transform.basis
	var bx := Vector3(b.x.x, 0, b.x.z).normalized()
	var bz := Vector3(b.z.x, 0, b.z.z).normalized()
	var ix := -d.dot(bx)
	var iy := -d.dot(bz)
	if ix > 0.0:
		Input.action_press("move_right", ix)
	else:
		Input.action_press("move_left", -ix)
	if iy > 0.0:
		Input.action_press("move_backward", iy)
	else:
		Input.action_press("move_forward", -iy)
	return dist


func _walk(points: Array, max_frames := 1500) -> bool:
	for p: Vector3 in points:
		var reached := false
		for i in max_frames:
			if _steer(p) < 0.4:
				reached = true
				break
			await physics_frame
		if not reached:
			_release_all()
			return false
	_release_all()
	return true


func _skip(cutscene: Node) -> void:
	await frames(3)
	(cutscene.get_node("AnimationPlayer") as AnimationPlayer).stop()
	cutscene.call("_end")


func _load_level() -> Node3D:
	var level: Node3D = load("res://scenes/level_3.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	await frames(8)
	player = get_first_node_in_group("player") as CharacterBody3D
	return level


func _floor_ok(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> int:
	var missing := 0
	for k in 21:
		var p := a.lerp(b, k / 20.0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3, p + Vector3.DOWN * 3, 1))
		if hit.is_empty() or absf(hit.position.y) > 0.1:
			missing += 1
	return missing


func _run() -> void:
	await process_frame
	state = root.get_node("GameState")
	state.reset()
	var level := await _load_level()
	var rescue := level.get_node("Ausbau")
	var flow := level.get_node("Ablauf")

	# ---------- erster Besuch ----------
	check(state.visit_count("level_3") == 1, "Erster Besuch gezählt (%d)" % state.visit_count("level_3"))
	check(not flow.call("cave_visible"), "Weg zur Höhle beim ersten Besuch verborgen")
	check(level.get_node_or_null("Abschluss/MagicPortal") == null and level.get_node_or_null("Abschluss/HoehleLinks") == null,
		"Höhlenportal und Felsen am Eingang fehlen")
	check(not (level.get_node("Abschluss/Dorfbewohner") as Node3D).visible, "Dorfbewohner nicht zu sehen")
	check((rescue.get_node("Kaefig/BaroImKaefig") as Node3D).visible and not (rescue.get_node("Baro") as Node3D).visible,
		"Baro sitzt im Käfig")

	var space := level.get_world_3d().direct_space_state
	check(_floor_ok(space, Vector3(-24, 0, -132.4), Vector3(-44, 0, -132.4)) == 0
		and _floor_ok(space, Vector3(-44, 0, -132.4), Vector3(-44, 0, -152.4)) == 0
		and _floor_ok(space, Vector3(-44, 0, -152.4), Vector3(-64, 0, -152.4)) == 0
		and _floor_ok(space, Vector3(-64, 0, -152.4), Vector3(-64, 0, -149.8)) == 0,
		"Boden im ganzen geheimen Pfad")
	check(_floor_ok(space, Vector3(24, 0, -146.2), Vector3(54, 0, -146.2)) == 0, "Boden im Gaspfad und in der Grotte")
	# Ranken versperren den Pfad
	var block := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-18, 1, -132.4), Vector3(-26, 1, -132.4)))
	check(not block.is_empty() and block.position.x > -23.5, "Ranken versperren den geheimen Pfad")
	# Gang A hat Wände
	var north := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-34, 1, -132.4), Vector3(-34, 1, -126)))
	var south := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-34, 1, -132.4), Vector3(-34, 1, -139)))
	check(not north.is_empty() and not south.is_empty(), "Gang A hat Wände links und rechts")

	# Käfig vor dem Hebel: geht nicht auf
	rescue.call("_on_cage_talked")
	check(not state.has_flag("l3_baro_freed"), "Käfig bleibt vor dem Kronenhebel zu")

	check(level.get_node("Regen").call("is_raining"), "Vor dem Kronenhebel regnet es")

	# Kronenhebel: Baro ruft
	player.global_position = Vector3(-0.8, 18.3, -126.6)
	await frames(5)
	level.get_node("Teil2_Baum/KronenHebel").call("pull")
	await frames(2)
	var ruf := rescue.get_node("Cutscenes/BaroRuf")
	check(ruf.get("is_playing"), "Nach dem Hebel ruft Baro (Cutscene)")
	check(not level.get_node("EndeCutscene").get("is_playing"), "Alte Abschluss-Cutscene läuft beim ersten Besuch nicht")
	await _skip(ruf)
	await frames(3)
	check(state.checkpoint_id == "l3_kaefig", "Checkpoint in der Krone (%s)" % state.checkpoint_id)
	check(not level.get_node("Regen").call("is_raining"), "Nach dem Kronenhebel hört der Regen auf")

	# Befreiung, ganz angesehen
	rescue.call("_on_cage_talked")
	var free_scene := rescue.get_node("Cutscenes/BaroBefreiung")
	check(free_scene.get("is_playing"), "Befreiung startet")
	await free_scene.finished
	await frames(3)
	check(state.has_flag("l3_baro_freed"), "Baro ist frei")
	check(player.global_position.y < 1.0 and player.global_position.distance_to(Vector3(0, 0.3, -142)) < 1.5,
		"Spieler steht am Baumfuß (%s)" % player.global_position)
	check(state.checkpoint_id == "l3_ende", "Checkpoint am Baumfuß")
	var baro := rescue.get_node("Baro") as Node3D
	check(baro.visible and baro.global_position.distance_to(Vector3(-19.4, 0, -131.2)) < 0.5, "Baro wartet an den Ranken")
	var cage := rescue.get_node("Kaefig") as Node3D
	check(cage.position.y > 20.0, "Käfig hochgezogen (y %.1f)" % cage.position.y)

	# Baro zeigt den Pfad
	var path_scene := rescue.get_node("Cutscenes/GeheimerPfad")
	var shown := [false]
	path_scene.started.connect(func() -> void: shown[0] = true)
	await _walk([Vector3(-8, 0, -136), Vector3(-16.5, 0, -133.5)])
	check(shown[0], "Baro zeigt den geheimen Pfad, sobald man bei ihm ist")
	if path_scene.get("is_playing"):
		await path_scene.finished
	await frames(10)
	check(state.has_flag("l3_secret_open"), "Pfad offen")
	block = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-18, 1, -132.4), Vector3(-26, 1, -132.4)))
	check(block.is_empty(), "Ranken sind weg")
	check(baro.global_position.distance_to(Vector3(-62.5, 0, -148.0)) < 0.5, "Baro wartet am Ende")
	# Baro steht frei: vom Kopf (1,4 m vor der Mitte) bis zum Schwanz trifft kein Strahl eine Wand
	var fwd := Vector3(sin(baro.rotation.y), 0, cos(baro.rotation.y))
	var body := space.intersect_ray(PhysicsRayQueryParameters3D.create(baro.global_position + Vector3.UP * 0.7 - fwd * 1.4, baro.global_position + Vector3.UP * 0.7 + fwd * 1.5))
	check(body.is_empty(), "Baro steckt am Ende nicht in der Wand")

	# Ohne Schild trifft der Pfeil
	var lives_before: int = state.lives
	player.global_position = Vector3(-34, 0.2, -132.4)
	for i in 150:
		await physics_frame
		if state.lives < lives_before:
			break
	check(state.lives == lives_before - 1, "Ohne Schild trifft ein Pfeil (Leben %d -> %d)" % [lives_before, state.lives])
	player.global_position = Vector3(-12, 0.2, -136)   # raus aus der Schusslinie
	state.lives = 3
	await frames(100)   # Schonfrist nach dem Treffer abwarten
	# Auch dicht an der Wand treffen die Pfeile: sie zielen auf die Seite des Spielers
	lives_before = state.lives
	player.global_position = Vector3(-34, 0.2, -132.4 + 1.7)
	for i in 200:
		await physics_frame
		if state.lives < lives_before:
			break
	check(state.lives == lives_before - 1, "Am Gassenrand trifft der Pfeil trotzdem (Leben %d -> %d)" % [lives_before, state.lives])
	player.global_position = Vector3(-12, 0.2, -136)
	state.lives = 3
	await frames(100)

	# Mit erhobenem Schild durch alle drei Gänge
	player.global_position = Vector3(-22.5, 0.2, -132.4)
	await frames(30)   # landen
	Input.action_press("block")
	await frames(10)
	check(player.call("is_blocking"), "Schild ist oben (am Boden: %s)" % player.is_on_floor())
	var walked := await _walk([Vector3(-43.6, 0, -132.4), Vector3(-44, 0, -151.8), Vector3(-61.5, 0, -152.4)], 3000)
	check(walked, "Mit Schild bis zum Ende des Pfads gelaufen (%s)" % player.global_position)
	check(state.lives == 3, "Alle Pfeile geblockt (Leben %d)" % state.lives)
	Input.action_release("block")
	await frames(5)
	var portal := rescue.get_node("GeheimerPfad/MagicPortal")
	check(portal.call("is_active"), "Portal am Ende ist offen")

	# Gaspfad ohne Maske
	player.global_position = Vector3(24.5, 0.2, -146.2)
	await frames(2)
	var walked_gas := await _walk([Vector3(34, 0, -146.2)], 200)
	await frames(30)
	check(not walked_gas and player.global_position.x < 27.0, "Ohne Gasmaske kommt man nicht ins Gas (x %.1f)" % player.global_position.x)
	state.add_item(state.GAS_MASK_ITEM)
	player.global_position = Vector3(24.5, 0.2, -146.2)
	player.get_node("Gasmaske").call("toggle")   # aufsetzen (Taste M / Steuerkreuz oben)
	await frames(30)
	walked_gas = await _walk([Vector3(34, 0, -146.2), Vector3(48, 0, -146.2)], 1500)
	check(walked_gas, "Mit Gasmaske durch den Gaspfad bis in die Grotte")
	player.get_node("Gasmaske").call("toggle")
	state.use_item(state.GAS_MASK_ITEM)

	# Pfeile leuchten (Spitze, Spur, Licht)
	var trap := rescue.get_node("GeheimerPfad").find_children("*", "Node3D", true, false).filter(
		func(n: Node) -> bool: return n.has_method("_make_dart"))[0] as Node
	var dart := trap.call("_make_dart") as Node3D
	check(dart.get_node_or_null("Leuchtspitze") != null and dart.get_node_or_null("Leuchtspur") != null
		and dart.get_node_or_null("Pfeillicht") != null, "Pfeile haben Leuchtspitze, Leuchtspur und Licht")
	dart.free()

	# Neustart an einem späteren Checkpoint: es bleibt trocken
	var cp: String = state.checkpoint_id
	level.queue_free()
	await frames(2)
	level = await _load_level()
	check(cp != "" and not level.get_node("Regen").call("is_raining") and not (level.get_node("Regen") as GPUParticles3D).emitting,
		"Nach Neustart am Checkpoint %s regnet es nicht" % cp)

	# ---------- zweiter Besuch ----------
	state.clear_checkpoint()
	level.queue_free()
	await frames(2)
	state.set("_level_start_id", "level_4")   # wie nach dem Portal in Level 4
	level = await _load_level()
	flow = level.get_node("Ablauf")
	check(state.visit_count("level_3") == 2, "Zweiter Besuch gezählt (%d)" % state.visit_count("level_3"))
	check(flow.call("cave_visible"), "Weg zur Höhle beim zweiten Besuch sichtbar")
	check(level.get_node_or_null("Abschluss/MagicPortal") != null, "Höhlenportal ist da")
	rescue = level.get_node("Ausbau")
	check(not (rescue.get_node("Kaefig/BaroImKaefig") as Node3D).visible, "Käfig ist leer")
	player.global_position = Vector3(-0.8, 18.3, -126.6)
	await frames(5)
	level.get_node("Teil2_Baum/KronenHebel").call("pull")
	await frames(2)
	var end_scene := level.get_node("EndeCutscene")
	check(end_scene.get("is_playing"), "Abschluss mit dem Dorfbewohner läuft beim zweiten Besuch")
	await _skip(end_scene)
	await frames(5)
	check((level.get_node("Abschluss/Dorfbewohner") as Node3D).visible, "Dorfbewohner zeigt den Höhleneingang")

	print("Fehler: %d" % failures)
	quit(1 if failures > 0 else 0)
