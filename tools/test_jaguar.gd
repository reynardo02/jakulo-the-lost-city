extends SceneTree
## Level 1, Jaguar im neuen Revier: jagt nur im Revier, duckt sich vor dem Sprung (roter Ring),
## trifft einen stillstehenden Spieler und gibt erst nach drei rechtzeitigen Rollen auf.
## Außerdem: Ruine samt Portal und Buch liegt hinter
## dem Revier, und der Weg dorthin hat Boden.
## Aufruf: godot --headless --path . -s res://tools/test_jaguar.gd

var _failed := false
var _state: Node
var _scene: Node3D
var _player: CharacterBody3D
var _jaguar: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FAIL ") + text)
	if not ok:
		_failed = true


func _run() -> void:
	_state = root.get_node("GameState")
	_state.clear_checkpoint()
	_scene = load("res://scenes/level_1.tscn").instantiate()
	root.add_child(_scene)
	current_scene = _scene
	_player = _scene.get_node("Player") as CharacterBody3D
	_jaguar = _scene.get_node("Umgebung/JaguarRevier/Spiel/Jaguar") as CharacterBody3D
	var JS: GDScript = _jaguar.get_script()
	for i in 3:
		await physics_frame

	# Ruine verschoben
	var portal := _scene.get_node("MagicPortal") as Node3D
	var book := _scene.get_node("Umgebung/ruins/BookInteraction") as Node3D
	_check(absf(portal.global_position.x - 110.0) < 0.5, "Portal steht jetzt bei x = 110 (%.1f)" % portal.global_position.x)
	_check(absf(book.global_position.x - 104.0) < 0.5, "Buch steht jetzt bei x = 104 (%.1f)" % book.global_position.x)
	var space := _scene.get_world_3d().direct_space_state
	var gate_ray := PhysicsRayQueryParameters3D.create(Vector3(83, 1, -117), Vector3(88, 1, -117), 1)
	var entrance_ray := PhysicsRayQueryParameters3D.create(Vector3(41, 1, -117), Vector3(45, 1, -117), 1, [_player.get_rid()])
	_check(space.intersect_ray(entrance_ray).is_empty(), "Zugang zur Lichtung vor dem Kampf offen")
	_check(not space.intersect_ray(gate_ray).is_empty(), "Tempelzugang vor dem Kampf gesperrt")

	# Spieler außerhalb des Reviers: Jaguar jagt nicht
	_player.global_position = Vector3(40, 0.1, -117)
	for i in 90:
		await physics_frame
	_check(_jaguar.state == JS.State.ROAM, "jagt nicht, solange man im Zugang steht")

	# Der Spieler wartet hinter der Deckung. Auch direkt am Hindernis muss der
	# Jaguar selbst einen Umweg finden, ohne dass der Spieler auf ihn zuläuft.
	for route in [
		[Vector3(68, 0, -128), Vector3(78, 0, -128), "Stamm 2"],
		[Vector3(55, 0, -136), Vector3(55, 0, -126), "Stamm 4"],
		[Vector3(62.18, 0, -124.61), Vector3(59, 0, -120), "Wurzeln am Kapokbaum"],
		[Vector3(83, 0, -129), Vector3(83, 0, -119), "Baum am Tempel"],
	]:
		_player.global_position = route[1]
		_player.velocity = Vector3.ZERO
		_jaguar.global_position = route[0]
		_jaguar.velocity = Vector3.ZERO
		_jaguar._set_state(JS.State.ROAM)
		for i in 240:
			await physics_frame
			if _jaguar.state == JS.State.CROUCH:
				break
		_check(_jaguar.state == JS.State.CROUCH and _jaguar._sees(_player), "Verfolgung um %s" % route[2])

	# Stillstehen: wird getroffen
	_jaguar._set_state(JS.State.STALK)
	_player.global_position = Vector3(64, 0.1, -112)
	_jaguar.global_position = Vector3(64, 0.1, -100)
	for i in 300:
		await physics_frame
		if _jaguar.state == JS.State.CROUCH and _jaguar._t >= _jaguar.crouch_time - 0.04:
			break
	_check(_jaguar.state == JS.State.CROUCH and _jaguar.global_position.distance_to(_player.global_position) <= _jaguar.pounce_range,
		"Jaguar verfolgt den Spieler bis auf kurze Distanz")
	_player.global_position = Vector3(64, 0.1, -119)
	for i in 3:
		await physics_frame
	_check(_jaguar.state == JS.State.STALK and not _jaguar._ring.visible and _jaguar.dodges == 0,
		"Bei zu großem Abstand vor dem Absprung bricht er ab und läuft weiter")
	_jaguar.global_position = _player.global_position + Vector3.RIGHT
	_jaguar.velocity = Vector3.ZERO
	var lives: int = _state.lives
	var saw_crouch := false
	var saw_ring := false
	for i in 600:
		await physics_frame
		if _jaguar.state == JS.State.CROUCH:
			saw_crouch = true
			saw_ring = saw_ring or _jaguar._ring.visible
		if _state.lives < lives:
			break
	_check(saw_crouch, "duckt sich vor dem Sprung")
	_check(saw_ring, "zeigt den roten Ring")
	_check(not space.intersect_ray(entrance_ray).is_empty(), "Rückweg während der Jagd gesperrt")
	_check(_state.lives == lives - 1, "Nahkampf ohne Rolle kostet genau ein Leben")
	_check(_player.is_knocked_down(), "Spieler fällt um")
	await create_timer(1.0).timeout
	_check(_state.lives == lives - 1, "Kein zweiter Treffer beim Landen")
	_check(_jaguar.state != JS.State.CROUCH and _jaguar.state != JS.State.LEAP, "springt nicht auf den liegenden Spieler")
	for i in 300:
		await physics_frame
		if not _player.is_knocked_down():
			break
	_check(not _player.is_knocked_down(), "Spieler steht nach gut 3 s wieder auf")
	_state.lives = 3
	_check(_jaguar.dodges == 0, "Treffer bringt keinen Fortschritt")
	# Ein kompletter Fehlsprung ohne Tastendruck darf den Weg nicht öffnen.
	for i in 600:
		await physics_frame
		if _jaguar.state == JS.State.LEAP:
			_player.global_position = Vector3(54, 0.1, -130)
			break
	for i in 90:
		await physics_frame
		if _jaguar.state == JS.State.RECOVER:
			break
	_check(_jaguar.state == JS.State.RECOVER and _jaguar.dodges == 0, "Fehlsprung ohne Rolle zählt nicht")
	_player.global_position = Vector3(64, 0.1, -117)
	_player.velocity = Vector3.ZERO
	_jaguar.global_position = _player.global_position - Vector3.RIGHT
	_jaguar.velocity = Vector3.ZERO
	for attempt in 3:
		lives = _state.lives
		var rolled := false
		var takeoff := Vector3.ZERO
		var previous := _jaguar.global_position
		for i in 600:
			await physics_frame
			if _jaguar.state == JS.State.LEAP and takeoff == Vector3.ZERO:
				takeoff = previous
				_check(takeoff.distance_to(_player.global_position) <= _jaguar.pounce_range + 0.15, "Absprung in Reichweite")
				if attempt == 0:
					_check(takeoff.distance_to(_player.global_position) < _jaguar.hit_radius, "Jaguar springt im Nahkampf")
					rolled = _player.get_node("Rolle").start_roll(Vector3.RIGHT)
					_check(rolled, "Rolle direkt beim Absprung gestartet")
			previous = _jaguar.global_position
			if attempt > 0 and _jaguar.state == JS.State.CROUCH and _jaguar._t > 0.4 and not rolled:
				var direction := Vector3.RIGHT if attempt != 1 else Vector3.LEFT
				rolled = _player.get_node("Rolle").start_roll(direction)
			if rolled and _jaguar.state == JS.State.RECOVER:
				break
		_check(takeoff != Vector3.ZERO and takeoff.distance_to(_jaguar.global_position) <= _jaguar.pounce_range + 0.01,
			"Sprungweite begrenzt")
		_check(rolled and _state.lives == lives and _jaguar.dodges == attempt + 1, "Rolle %d zählt genau einmal" % (attempt + 1))
		if attempt < 2:
			_check(not space.intersect_ray(gate_ray).is_empty(), "Tempel bleibt gesperrt")
	for i in 180:
		await physics_frame
		if not is_instance_valid(_jaguar) or _jaguar.state == JS.State.LEAVE:
			break
	_check(not is_instance_valid(_jaguar) or _jaguar.state == JS.State.LEAVE, "gibt nach drei Rollen auf")
	await physics_frame
	_check(space.intersect_ray(gate_ray).is_empty() and _state.has_flag("jaguar_evaded"), "Tempelzugang freigegeben")
	_check(space.intersect_ray(entrance_ray).is_empty(), "Rückweg wieder frei")
	# Boden auf dem ganzen Weg vom Pfadende bis in die Ruine (Strahl nach unten alle 2 m)
	var holes := []
	var x := 30.0
	while x <= 100.0:
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 3, -117), Vector3(x, -3, -117), 1, [_player.get_rid()])
		var hit := space.intersect_ray(q)
		if hit.is_empty() or absf(hit.position.y) > 0.6:
			holes.append(x)
		x += 2.0
	_check(holes.is_empty(), "durchgehender Boden auf der Mittelachse (Lücken: %s)" % [holes])

	await create_timer(13.0).timeout
	_check(not is_instance_valid(_jaguar), "verschwindet im Dickicht")
	_check(_state.has_note("jaguar"), "Notiz \"Der Jaguar\" freigeschaltet")
	_scene.queue_free()
	await process_frame
	_scene = load("res://scenes/level_1.tscn").instantiate()
	root.add_child(_scene)
	current_scene = _scene
	for i in 3:
		await physics_frame
	_check(_scene.get_world_3d().direct_space_state.intersect_ray(gate_ray).is_empty()
		and not _scene.has_node("Umgebung/JaguarRevier/Spiel/Jaguar"), "Nach dem Neuladen bleibt der Weg frei")
	root.get_node("Menu").quit_game(1 if _failed else 0)
