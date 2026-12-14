extends SceneTree
## Level 6, Eisfall: zwei Eiswände übereinander (Wand3, Wand4). Wer beim Hochziehen über die
## Kante der unteren Wand schon wieder R drückt, darf nicht an der oberen hängen bleiben
## (Glitch 14.12.: obere Pickel steckten in der Luft, der Spieler lief frei herum).
## Aufruf: godot --headless --path . -s res://tools/test_ice_fall_walls.gd

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FAIL ") + text)
	if not ok:
		_failed = true


func _press() -> void:
	var down := InputEventAction.new()
	down.action = "ice_axe"
	down.pressed = true
	Input.parse_input_event(down)
	await process_frame
	var up := InputEventAction.new()
	up.action = "ice_axe"
	up.pressed = false
	Input.parse_input_event(up)
	await process_frame


func _axes_visible(wall: Node) -> bool:
	for axe in wall.get("_axes"):
		if is_instance_valid(axe) and (axe as Node3D).visible:
			return true
	return false


func _run() -> void:
	var state := root.get_node("GameState")
	state.reset()
	state.clear_checkpoint()
	state.add_item("ice_axe")
	state.lives = 9
	var scene: Node3D = load("res://scenes/level_6.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for node in scene.get_tree().get_nodes_in_group("snowball_bird"):
		node.process_mode = Node.PROCESS_MODE_DISABLED
	for node in scene.get_tree().get_nodes_in_group("ice_wraith"):
		node.process_mode = Node.PROCESS_MODE_DISABLED
	var player := scene.get_node("Player") as CharacterBody3D
	var w3 := scene.get_node("Wand3")
	var w4 := scene.get_node("Wand4")
	player.global_position = Vector3(0.5, 16.1, -146.6)
	for i in 30:
		await physics_frame
	# Wand3 hoch, bis der letzte Zug (über die Kante) läuft
	for k in 12:
		await _press()
		for i in 25:
			await physics_frame
		if w3.get("_step") >= w3.get("_path").size():
			break
	_check(w3.is_climbing and w3.get("_busy"), "zieht sich über die Kante von Wand 3")
	# Während des Hochziehens hektisch weiterdrücken
	var grabbed := false
	while w3.is_climbing:
		await _press()
		grabbed = grabbed or w4.is_climbing
		for i in 4:
			await physics_frame
	_check(not grabbed, "Wand 4 greift nicht, solange er an Wand 3 hängt")
	for i in 20:
		await physics_frame
	_check(not w4.is_climbing and not _axes_visible(w4), "danach keine Pickel von Wand 4 in der Luft")
	_check(player.is_physics_processing(), "Spieler steht frei auf dem Absatz")
	# Auf dem Absatz: R greift Wand 4 richtig
	player.global_position = Vector3(0.5, 20.6, -149.0)
	for i in 20:
		await physics_frame
	await _press()
	for i in 30:
		await physics_frame
	_check(w4.is_climbing and not player.is_physics_processing() and _axes_visible(w4), "R auf dem Absatz: hängt an Wand 4")
	quit(1 if _failed else 0)
