extends "res://tools/preview_switch_chamber.gd"
## Bilder vom Aufwachen im Käfig, vom Ausbruch und vom Kisteschieben.
## xvfb-run godot --path . -s res://tools/preview_switch_chamber_cage.gd -- <ordner>


func _wait_text(part: String) -> void:
	for i in 4000:
		if level.text_label and str(level.text_label.text).contains(part):
			return
		await process_frame


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		folder = args[0]
	state = root.get_node("GameState")
	_gear()
	state.set_flag("james_followed")
	await _load()
	level.stage = "trap"
	await level._scene_begin()
	await level._knock_out()
	level._cage_scene(true)
	await _wait_text("„…“")
	await _shot("c01_schwarz")
	await _wait_text("Wo … bin ich")
	await _shot("c02_blinzeln")
	await _wait_text("Mein Kopf")
	await _shot("c03_aufsetzen")
	await _wait_text("Gespielt")
	await _shot("c04_james_vor_dem_kaefig")
	await _wait_text("Ausrüstung kommt")
	await _shot("c05_truhe")
	await _wait_text("verrottest")
	await _shot("c06_tuer_aus_dem_kaefig")
	while level.stage != "cage":
		await process_frame
	await _stand(level.CAGE_POS + Vector3(0.9, 0, 0.2), -PI / 2 - 0.6, -0.35)
	await _shot("c07_im_kaefig_stroh_kette")
	# Frei, Kiste schieben
	state.set_flag("sk_bars_open")
	state.set_flag("sk_gear_back")
	level.stage = "free"
	level._open_bars(true)
	var crate: Node3D = level.crate
	await _stand(crate.global_position + Vector3(2.2, 0, 1.6), PI / 2 + 0.9, -0.25)
	level.player.global_position = crate.global_position + Vector3(1.3, 0, 0)
	level._grab_crate()
	Input.action_press("move_forward")
	var pivot := level.player.get_node("CameraPivot") as Node3D
	pivot.global_rotation = Vector3(-0.3, PI / 2 + 0.7, 0)
	for i in 40:
		await physics_frame
	await _shot("c08_kiste_schieben")
	for i in 40:
		await physics_frame
	await _shot("c09_kiste_schieben_2")
	Input.action_release("move_forward")
	level.view.make_current()
	level.view.global_position = level.JAMES_NOTE_POS + Vector3(-1.2, 1.5, 1.6)
	level.view.look_at(level.JAMES_NOTE_POS)
	await _shot("c10_james_zettel")
	quit()
