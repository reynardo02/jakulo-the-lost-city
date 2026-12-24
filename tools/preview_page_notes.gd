extends SceneTree
## Bilder aller Einblendungen auf der alten Buchseite über dem Dorf: Hinweise, Untertitel, Auswahl,
## Laden, Entscheidung am Auge, Zahlenschloss, Game Over.
## xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility --path . -s res://tools/preview_page_notes.gd -- <ordner> [1920x1080]


var folder := "res://screenshots"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var view := Vector2i(1280, 720)
	for arg in OS.get_cmdline_user_args():
		if "x" in arg and arg.split("x")[0].is_valid_int():
			view = Vector2i(int(arg.split("x")[0]), int(arg.split("x")[1]))
		else:
			folder = arg
	root.size = view
	var state := root.get_node("GameState")
	state.coins = 45
	state.set_flag("villager_freed")
	state.grant_bottle()
	var village: Node = load("res://scenes/peaceful_village.tscn").instantiate()
	root.add_child(village)
	current_scene = village
	for i in 30:
		await process_frame

	state.show_message("%s: mit dem Schamanen sprechen" % state.action_label("interact"))
	await _shot("01_hinweis")
	state.show_message("Gefangen, und James hat all deine Münzen! Sieh dich im Käfig genau um. (E)")
	state.flash_message("Notizen · Der Schamane", 60.0)
	village.counter.text = "Runde 1   •   3 / 5 Treffer   •   12 s"
	await _shot("02_drei_hinweise")
	village.counter.text = ""
	state._info_label.hide()
	state.show_message("")

	var layer := CanvasLayer.new()
	root.add_child(layer)
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		bar.custom_minimum_size = Vector2(0, 90)
		if not top:
			bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
		layer.add_child(bar)
	var note_script: GDScript = load("res://scripts/page_note.gd")
	var stack: Control = note_script.bottom_stack(56)
	layer.add_child(stack)
	var caption: Control = note_script.new(27)
	stack.add_child(caption)
	layer.add_child(load("res://scripts/cutscene_skip.gd").new())
	caption.show_line("James", "„Deine Ausrüstung kommt in die Truhe. Und die Münzen nehme ich als Lohn für die Führung.“")
	await _shot("03_untertitel")
	layer.queue_free()

	var choice: CanvasLayer = load("res://scripts/choice_dialog.gd").new()
	root.add_child(choice)
	choice.ask("Der Tempelschatz", "Goldmünzen, jede mit dem Auge darauf. Zwei steinerne Wächter sehen zu. Nimmst du den Schatz?",
		"Nehmen (15 Münzen)", "Liegen lassen")
	await _shot("04_auswahl")
	choice._no.grab_focus()
	await _shot("05_auswahl_andere_antwort")
	choice._pick(false)

	village.get_node("Schamane").open_shop()
	await _shot("06_laden")
	village.get_node("Schamane").choose("")

	var eye: CanvasLayer = load("res://scripts/act3/eye_choice_dialog.gd").new()
	root.add_child(eye)
	eye.ask("Das goldene Auge", "Es wiegt fast nichts. Darunter pocht es, wie ein Herz unter Stein.", [
		{"id": "taken", "title": "Das Auge mitnehmen", "text": "Reich für immer. Die Stadt verliert ihre Wärme.", "locked": ""},
		{"id": "returned", "title": "Das Auge zurücklegen", "text": "Leere Hände, und Jakulo bleibt verborgen.", "locked": ""},
		{"id": "given", "title": "Das Auge Amarus Volk geben", "text": "", "locked": "Dafür fehlt dir noch etwas: Amaru ist nicht frei."}])
	await _shot("07_drei_wege")
	eye.pick("")

	var lock: CanvasLayer = load("res://scripts/act2/code_lock_dialog.gd").new()
	root.add_child(lock)
	lock.ask([4, 2, 7] as Array[int])
	await _shot("08_zahlenschloss")
	lock._close(false)

	state._transitioning = true
	state._show_message("Game Over")
	await _shot("09_game_over")
	state._show_message("Level geschafft!\nZeit: 4:12   (Bestzeit!)")
	await _shot("10_level_geschafft")
	quit()


func _shot(file: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [folder, file])
	print(file)
