extends SceneTree
## PS5-Belegung (Paul, 14.12.): Viereck kurz = Tritt, lang = Wirbel; Dreieck kurz = Benutzen,
## lang = Fackel; Kreis = Rolle; L3 = Sprinten; Kreuz/Kreis im Menü.
## Aufruf: godot --headless --path . -s res://tools/test_controller_layout.gd

var _fails := 0


func _check(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FAIL ") + text)
	if not ok:
		_fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame


func _pad(button: int, pressed: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = 0
	ev.button_index = button
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _has_button(action: String, button: int) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and ev.button_index == button:
			return true
	return false


func _run() -> void:
	_check(_has_button("ui_accept", JOY_BUTTON_A), "Kreuz wählt im Menü")
	_check(_has_button("ui_cancel", JOY_BUTTON_B), "Kreis geht im Menü zurück")
	_check(not _has_button("ui_select", JOY_BUTTON_Y), "Dreieck wählt im Menü nichts mehr")
	_check(_has_button("dodge", JOY_BUTTON_B), "Kreis = Rolle")
	_check(_has_button("sprint", JOY_BUTTON_LEFT_STICK), "L3 = Sprinten")
	_check(_has_button("block", JOY_BUTTON_LEFT_SHOULDER), "L1 = Schild")
	_check(not _has_button("crouch", JOY_BUTTON_LEFT_SHOULDER), "Schleichen ist L1 + R1, nicht L1 allein")
	_check(not _has_button("interact", JOY_BUTTON_X) and not _has_button("torch", JOY_BUTTON_LEFT_STICK), "Viereck und L3 sind frei")
	var gs := root.get_node("GameState")
	gs.clear_checkpoint()
	var scene: Node3D = load("res://scenes/level_6.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for bird in scene.get_tree().get_nodes_in_group("snowball_bird"):
		bird.process_mode = Node.PROCESS_MODE_DISABLED
	for child in scene.get_children():
		if child.name.begins_with("Eiswicht"):
			child.process_mode = Node.PROCESS_MODE_DISABLED
	var player := scene.get_node("Player") as CharacterBody3D
	player.global_position = Vector3(0, 16.1, -100)
	await _frames(30)
	# Viereck kurz: Tritt
	var kick := player.get_node("Tritt")
	_pad(JOY_BUTTON_X, true)
	await _frames(4)
	_check(not kick.kicking, "Viereck gedrückt: noch kein Tritt (kurz oder lang?)")
	_pad(JOY_BUTTON_X, false)
	await _frames(3)
	_check(kick.kicking, "Viereck kurz: Tritt")
	await create_timer(kick.KICK_TIME + 0.3).timeout
	# Viereck lang: Wirbel
	gs.add_item("ice_axe")
	gs.add_item(gs.SPIN_ITEM)
	var spin := player.get_node("Wirbel")
	_pad(JOY_BUTTON_X, true)
	await create_timer(0.5).timeout
	await _frames(2)
	_check(spin.spinning, "Viereck lang: Wirbel")
	_check(not kick.kicking, "... und kein Tritt")
	_pad(JOY_BUTTON_X, false)
	await _frames(3)
	_check(not kick.kicking, "Loslassen nach dem Wirbel tritt nicht")
	await create_timer(1.0).timeout
	# Dreieck lang: Fackel (in Level 6 ist es hell, also nur die Aktion prüfen)
	var saw_torch := false
	var saw_interact := false
	_pad(JOY_BUTTON_Y, true)
	var until := Time.get_ticks_msec() + 600
	while Time.get_ticks_msec() < until:
		await process_frame
		saw_torch = saw_torch or Input.is_action_pressed("torch")
		saw_interact = saw_interact or Input.is_action_pressed("interact")
	_pad(JOY_BUTTON_Y, false)
	for i in 6:
		await process_frame
		saw_interact = saw_interact or Input.is_action_pressed("interact")
	_check(saw_torch and not saw_interact, "Dreieck lang: Fackel, nicht Benutzen")
	_pad(JOY_BUTTON_Y, true)
	await _frames(3)
	_pad(JOY_BUTTON_Y, false)
	saw_torch = false
	saw_interact = false
	for i in 6:
		await process_frame
		saw_torch = saw_torch or Input.is_action_pressed("torch")
		saw_interact = saw_interact or Input.is_action_pressed("interact")
	_check(saw_interact and not saw_torch, "Dreieck kurz: Benutzen")
	# Kreis: Rolle
	var roll := player.get_node("Rolle")
	_pad(JOY_BUTTON_B, true)
	await _frames(2)
	_check(roll.rolling, "Kreis: Rolle")
	_pad(JOY_BUTTON_B, false)
	await create_timer(roll.ROLL_TIME + 0.4).timeout
	# L3: Sprinten
	player.global_position = Vector3(0, 16.1, -96)
	await _frames(10)
	Input.action_press("move_forward")
	await _frames(10)
	var walk := Vector2(player.velocity.x, player.velocity.z).length()
	_pad(JOY_BUTTON_LEFT_STICK, true)
	await _frames(2)
	_pad(JOY_BUTTON_LEFT_STICK, false)
	await _frames(10)
	var run := Vector2(player.velocity.x, player.velocity.z).length()
	_check(player.is_sprinting and run > walk * 1.5, "L3: sprintet (%.1f statt %.1f m/s)" % [run, walk])
	_check(str(player.playback.get_current_node()) == player.SPRINT_ANIM, "Sprint-Animation läuft")
	Input.action_release("move_forward")
	await _frames(6)
	_check(not player.is_sprinting, "stehen bleiben beendet den Sprint")
	print("CONTROLLER TEST FAILURES: %d" % _fails)
	quit()
