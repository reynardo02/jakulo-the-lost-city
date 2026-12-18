extends SceneTree
## Das alte Buch liegt im Grünen Pfad (nicht mehr in Level 1): hinlaufen, lesen, schließen.
## Aufruf: godot --headless --path . -s res://tools/green_path/test_book.gd

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FAIL ") + text)
	if not ok:
		_failed = true


func _run() -> void:
	var state := root.get_node("GameState")
	state.clear_checkpoint()
	var book_ui := root.get_node("Book")

	var l1: Node3D = load("res://scenes/level_1.tscn").instantiate()
	_check(l1.find_child("BookInteraction", true, false) == null, "Level 1 hat kein Buch mehr")
	_check(l1.find_child("old_book", true, false) == null, "Level 1 hat kein Buchmodell mehr")
	l1.free()

	# Notiz vor dem Fund: still mitgeschrieben
	state.unlock_note("jaguar")
	_check(state.has_note("jaguar"), "Notiz aus Level 1 steht schon im Buch")

	var scene: Node3D = load("res://scenes/green_path.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	var ruin := scene.get_node("BuchRuine") as Node3D
	var model := ruin.get_node("old_book") as Node3D
	for i in 3:
		await physics_frame
	_check(ruin.global_position.z > -5.0, "Buch liegt vor Baros Auslöser (z %.1f)" % ruin.global_position.z)

	player.global_position = ruin.global_position + Vector3(1.2, 0.3, 0)
	for i in 4:
		await physics_frame
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	Input.parse_input_event(ev)
	for i in 3:
		await process_frame
	_check(state.has_flag("book_found"), "Lesen setzt book_found")
	_check(book_ui.is_open, "Buch ist offen")
	book_ui.close()
	for i in 3:
		await process_frame
	_check(state.has_flag("book_read"), "Schließen setzt book_read")
	_check(not model.visible, "Buchmodell verschwindet nach dem Lesen")

	print("FERTIG: " + ("FEHLER" if _failed else "alles ok"))
	quit(1 if _failed else 0)
