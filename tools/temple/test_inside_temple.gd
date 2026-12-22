extends SceneTree
## godot --headless --fixed-fps 60 -s res://tools/temple/test_inside_temple.gd

var failed := false
var scene: Node
var player: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	print(("OK " if ok else "FAIL ") + message)
	failed = failed or not ok


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func walk(distance: float) -> void:
	Input.action_press("move_forward")
	for i in 400:
		await physics_frame
		if player.position.z <= -distance:
			break
	Input.action_release("move_forward")
	check(player.position.z <= -distance, "Lauf bis %s m: %s" % [distance, player.position])


func stick(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func walk_to(target: Vector3) -> bool:
	for i in 200:
		var offset := target - player.position
		var forward := absf(offset.z) > absf(offset.x)
		if maxf(absf(offset.z), absf(offset.x)) < 0.13:
			return player.is_on_floor()
		var axis := JOY_AXIS_LEFT_Y if forward else JOY_AXIS_LEFT_X
		stick(axis, signf(offset.z if forward else offset.x))
		await physics_frame
		stick(axis, 0)
		if player.position.y < -0.3:
			return false
	return false


func check_not_clipped(pos: Vector3) -> void:
	var pixel: Vector2 = scene.overhead.unproject_position(pos)
	if not root.get_visible_rect().has_point(pixel):
		check(false, "Außerhalb des Kamerabilds: %s" % pos)


func tap_triangle() -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_Y
		event.pressed = pressed
		Input.parse_input_event(event)
		await frames(3)


func _run() -> void:
	var state := root.get_node("GameState")
	state.reset()
	var exterior := load("res://scenes/forgotten_temple.tscn").instantiate() as Node
	root.add_child(exterior)
	current_scene = exterior
	player = exterior.get_node("Player")
	player.position = Vector3(0, 16.95, -260)
	Input.action_press("move_forward")
	await frames(60)
	Input.action_release("move_forward")
	await frames(150)
	scene = current_scene
	check(scene != null and scene.scene_file_path == "res://scenes/inside_temple.tscn" and scene.get_script() != null, "Gipfelportal ins Tempelinnere")
	if failed:
		root.get_node("Menu").quit_game(1)
		return
	player = scene.get_node("Player")
	var portal := scene.get_node("MagicPortal")
	await frames(10)
	check(not player.allow_long_jump and not portal.is_active(), "Weitsprung und Portal gesperrt")
	await walk(14)
	var solutions := [[1, 2, 3], [3, 3, 2, 1], [2, 1, 3, 0, 1]]
	for index in 3:
		var hall = scene.halls[index]
		player.position = Vector3(0, 0.1, -hall.end + 2)
		Input.action_press("move_forward")
		await frames(50)
		Input.action_release("move_forward")
		check(-player.position.z < hall.end, "Tor hält vor Lösung")
		player.position = Vector3(0, 0.1, -hall.pit - 2)
		await frames(68)
		check(abs(player.position.z + hall.start + 2) < 0.5, "Sturz setzt an Halleneingang zurück")
		scene.barrier_hint_at = -10.0
		player.position = Vector3(0, 0.1, -hall.pit + 2.2)
		Input.action_press("move_forward")
		await frames(70)
		Input.action_release("move_forward")
		check(-player.position.z < hall.pit and player.position.y > -0.3, "Ungelöst: Wand an der Abgrundkante hält %s" % player.position)
		check(state._message_label.text.begins_with("Die Brücke ist noch nicht"), "Hinweis an der gesperrten Brücke")
		player.position = Vector3(0, 0.1, -hall.start - 2)
		await frames(10)
		for i in hall.levers.size():
			var reached := await walk_to(hall.levers[i].position + Vector3(0, -0.8, 1.15))
			await frames(4)
			check(state.using_gamepad and scene.action_hint.text.begins_with("DREIECK kurz"), "PlayStation-Hinweis am Hebel")
			check(reached and scene._near_lever(hall) == i and root.get_camera_3d() == scene.overhead,
				"Hebel %d in Vogelperspektive erreicht" % (i + 1))
			if i == 0:
				var turn := InputEventMouseMotion.new()
				turn.relative = Vector2(240, 80)
				root.push_input(turn)
				stick(JOY_AXIS_RIGHT_X, 1)
				await frames(10)
				stick(JOY_AXIS_RIGHT_X, 0)
				check(player.camera_pivot.global_basis.z.is_equal_approx(Vector3.FORWARD), "Steuerung bleibt am Bild ausgerichtet")
				for piece in hall.pieces:
					check_not_clipped(piece.model.position)
				for lever in hall.levers:
					check_not_clipped(lever.position)
			for j in solutions[index][i]:
				await tap_triangle()
				await frames(44)
				for k in hall.levers.size():
					var expected: Vector3 = scene.TILTS[hall.turns[k]] * scene.TILT
					if not hall.levers[k].rotation.is_equal_approx(expected):
						check(false, "Hebel %d rastet nicht richtig ein" % k)
		await frames(20)
		check(not hall.solved or root.get_camera_3d() == scene.overhead, "Vogelperspektive zeigt kurz die fertige Brücke")
		await frames(100)
		check(hall.solved and root.get_camera_3d() == scene.chase and not player.fixed_camera, "Nach dem Lösen normale Kamera")
		check(hall.solved and hall.gate.position.y > 8, "Sonnentor %d offen %s" % [index + 1, hall.turns])
		check(portal.is_active() == (index == 2), "Portalstatus nach Halle %d" % (index + 1))
		player.position = Vector3(0, 0.1, -hall.start - 2)
		# Ein durchgehender unsichtbarer Boden würde diesen Versuch tragen.
		Input.action_press("move_forward")
		var fell := false
		for i in 420:
			await physics_frame
			if player.position.y < -1:
				fell = true
				break
		Input.action_release("move_forward")
		check(fell, "Geradeauslauf verfehlt die Kurve")
		await frames(60)
		player.position = Vector3(0, 0.1, -hall.start - 2)
		for piece in hall.pieces:
			if not await walk_to(piece.model.position):
				check(false, "Weg unterbrochen bei %s, Ziel %s" % [player.position, piece.model.position])
				break
			if root.get_camera_3d() != scene.chase:
				check(false, "Vogelperspektive auf der Brücke")
				break
		await walk(hall.end + 1)
		check(root.get_camera_3d() == scene.chase and not player.fixed_camera, "Normale Kamera im Gang")
		if index == 0:
			player.position = Vector3(1, 0.1, -scene.secret_depth)
			await frames(5)
			check(scene.prompt.text.begins_with("DREIECK kurz"), "PlayStation-Hinweis an der Geheimwand")
			await tap_triangle()
			await frames(83)
			check(scene.secret.position.y > 9, "Geheimwand offen")
			var coins: int = state.coins
			player.position = Vector3(7.5, 0.1, -scene.secret_depth)
			await frames(10)
			check(state.coins == coins + 15, "Schatz einmalig")
	check(portal.next_scene == "res://scenes/peaceful_village.tscn", "Ziel Dorf")
	Input.action_press("move_forward")
	await frames(95)
	Input.action_release("move_forward")
	await frames(320)
	check(current_scene != null and current_scene.scene_file_path == "res://scenes/peaceful_village.tscn", "Portalwechsel ins Dorf")
	root.get_node("Menu").quit_game(1 if failed else 0)
