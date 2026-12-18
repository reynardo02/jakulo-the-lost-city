extends SceneTree
## Altes Buch in der Ruine von Level 1: B öffnet es erst nach dem Fund. Die Fundkiste
## "Ruinenlager" steht jetzt im Grünen Pfad.
## Aufruf: godot --headless --path . -s res://tools/test_book_found.gd

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FAIL ") + text)
	if not ok:
		_failed = true


func _press(action: String) -> void:
	for pressed in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = pressed
		Input.parse_input_event(ev)
		for i in 3:
			await process_frame


func _run() -> void:
	var state := root.get_node("GameState")
	state.clear_checkpoint()
	var book_ui := root.get_node("Book")

	var gp: Node3D = load("res://scenes/green_path.tscn").instantiate()
	_check(gp.get_node_or_null("Ruinenlager") != null, "Fundkiste steht im Grünen Pfad")
	_check(gp.find_child("BookInteraction", true, false) == null, "Kein Buch im Grünen Pfad")
	gp.free()

	var scene: Node3D = load("res://scenes/level_1.tscn").instantiate()
	_check(scene.find_child("Ruinenlager", true, false) == null, "Fundkiste nicht mehr in Level 1")
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	var interaction := scene.get_node("Umgebung/ruins/BookInteraction") as Node3D
	for i in 3:
		await physics_frame

	await _press("open_book")
	_check(not book_ui.is_open, "B öffnet das Buch vor dem Fund nicht")

	player.global_position = interaction.global_position + Vector3(1.2, 0.3, 0)
	for i in 4:
		await physics_frame
	await _press("interact")
	_check(state.has_flag("book_found") and book_ui.is_open, "Buch in der Ruine gefunden und offen")
	book_ui.close()
	for i in 3:
		await process_frame
	_check(state.has_flag("book_read"), "Schließen setzt book_read (Portal erwacht)")
	await _press("open_book")
	_check(book_ui.is_open, "Nach dem Fund öffnet B das Buch")
	book_ui.close()

	print("FERTIG: " + ("FEHLER" if _failed else "alles ok"))
	quit(1 if _failed else 0)
