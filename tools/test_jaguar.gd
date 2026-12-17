extends SceneTree
## Level 1, Jaguar im neuen Revier: jagt nur im Revier, duckt sich vor dem Sprung (roter Ring),
## trifft einen stillstehenden Spieler, verfehlt einen, der zur Seite ausweicht oder rollt, und
## gibt nach drei Fehlsprüngen auf. Außerdem: Ruine samt Portal und Buch liegt jetzt hinter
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
	# Boden auf dem ganzen Weg vom Pfadende bis in die Ruine (Strahl nach unten alle 2 m)
	var holes := []
	var space := _scene.get_world_3d().direct_space_state
	var x := 30.0
	while x <= 100.0:
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 3, -117), Vector3(x, -3, -117), 1)
		var hit := space.intersect_ray(q)
		if hit.is_empty() or absf(hit.position.y) > 0.6:
			holes.append(x)
		x += 2.0
	_check(holes.is_empty(), "durchgehender Boden auf der Mittelachse (Lücken: %s)" % [holes])

	# Spieler außerhalb des Reviers: Jaguar jagt nicht
	_player.set_physics_process(false)
	_player.global_position = Vector3(40, 0.1, -117)
	for i in 90:
		await physics_frame
	_check(_jaguar.state == JS.State.ROAM, "jagt nicht, solange man im Zugang steht")

	# Stillstehen: wird getroffen
	_player.global_position = Vector3(64, 0.1, -112)
	_jaguar.global_position = Vector3(64, 0.1, -100)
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
	_check(_state.lives < lives, "trifft den stillstehenden Spieler")
	_check(_player.is_knocked_down(), "Spieler fällt um")
	await create_timer(1.0).timeout
	_check(_jaguar.state != JS.State.CROUCH and _jaguar.state != JS.State.LEAP, "springt nicht auf den liegenden Spieler")
	for i in 300:
		await physics_frame
		if not _player.is_knocked_down():
			break
	_check(not _player.is_knocked_down(), "Spieler steht nach gut 3 s wieder auf")
	_state.lives = 3
	_jaguar.misses = 0

	# Dreimal ausweichen (zur Seite springen, als die Landestelle feststeht)
	var dodged := 0
	for round in 3:
		_player.global_position = Vector3(64, 0.1, -112)
		lives = _state.lives
		var moved := false
		for i in 900:
			await physics_frame
			if _jaguar.state == JS.State.CROUCH and _jaguar._t > _jaguar.crouch_time * 0.7 and not moved:
				var side := (_player.global_position - _jaguar.global_position).cross(Vector3.UP).normalized()
				_player.global_position += side * 3.5
				moved = true
			if moved and _jaguar.state == JS.State.RECOVER:
				break
		if moved and _state.lives == lives:
			dodged += 1
		_state.lives = 3
	_check(dodged == 3, "drei Sprünge verfehlt, als der Spieler auswich (%d)" % dodged)
	_check(_jaguar.misses >= 3, "zählt Fehlsprünge (%d)" % _jaguar.misses)
	for i in 180:
		await physics_frame
		if not is_instance_valid(_jaguar) or _jaguar.state == JS.State.LEAVE:
			break
	_check(not is_instance_valid(_jaguar) or _jaguar.state == JS.State.LEAVE, "gibt nach drei Fehlsprüngen auf")
	await create_timer(13.0).timeout
	_check(not is_instance_valid(_jaguar), "verschwindet im Dickicht")
	_check(_state.has_note("jaguar"), "Notiz \"Der Jaguar\" freigeschaltet")
	quit(1 if _failed else 0)
