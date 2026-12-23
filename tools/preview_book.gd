extends SceneTree
## Vorschau: das alte Buch über Level 2, jedes Kapitel und Blättern auf der Steuerungsseite.
## Bilder nach screenshots/book_<n>.png
## Aufruf: godot --path . --script res://tools/preview_book.gd [-- 1920x1080]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var view := Vector2i(1152, 648)
	for arg in OS.get_cmdline_user_args():
		if "x" in arg:
			view = Vector2i(int(arg.split("x")[0]), int(arg.split("x")[1]))
	root.size = view
	var state := root.get_node("GameState")
	state.set_flag("book_found")
	for id in ["log_beach", "log_village", "vine", "crocodile", "jaguar", "lily_pad", "sling", "monkey"]:
		state.unlock_note(id)
	state.add_item("sling")
	state.add_item("jewel", 3)
	state.unlock_level("level_2")
	var scene: Node = load("res://scenes/level_2.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 20:
		await process_frame
	var book := root.get_node("Book")
	var names := ["mission", "karte", "wissen", "notizen", "erfolge", "steuerung"]
	book.open(0)
	for i in names.size():
		book.show_chapter(i)
		await _shot("book_%s" % names[i])
	book.show_chapter(5)
	book.scroll_lines(1000)
	await _shot("book_steuerung_ende")
	book.close()
	state.using_gamepad = true
	book.open(5)
	await _shot("book_steuerung_controller")
	quit()


func _shot(file: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://screenshots/%s.png" % file)
