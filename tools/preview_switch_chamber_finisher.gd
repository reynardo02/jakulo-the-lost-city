extends "res://tools/preview_switch_chamber_cage.gd"
## Bilder vom Ende des Kampfs (allein gegangen): James holt zum vernichtenden Schlag aus.
## xvfb-run godot --path . -s res://tools/preview_switch_chamber_finisher.gd -- <ordner>


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		folder = args[0]
	state = root.get_node("GameState")
	_gear()
	state.set_flag("james_refused")
	await _load()
	level._set_traps(false)
	await _stand(Vector3(0, 0, -84), 0.0)
	# Hinterhalt läuft von selbst an; danach den Kampf gleich beenden.
	while level.stage != "fight":
		level.skipping = level.in_scene
		await process_frame
	for i in 30:
		await physics_frame
	level._end_fight()
	await _wait_text("Genug gespielt")
	await _shot("f01_genug_gespielt")
	await _wait_text("nicht …")
	await _shot("f02_ausholen")
	# Mitten im (langsamen) Schlag.
	while level.text_label and str(level.text_label.text).contains("nicht …"):
		await process_frame
	await create_timer(0.8).timeout
	await _shot("f03_schlag")
	quit()
