extends "res://tools/preview_switch_chamber.gd"
## Bilder der Gangfallen: Druckplatte mit Pfeilen aus der Wand, offene Falltür.
## xvfb-run godot --path . -s res://tools/preview_switch_chamber_traps.gd -- <ordner>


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
	var plate: Node3D = level.plate_traps[0]
	var pit: Node3D = level.pits[0]
	level.view.make_current()
	for cam in [[Vector3(0, 2.2, 3.4), Vector3(0, 1.2, -14), "t00_vorkammer"], [Vector3(-4.5, 2.6, -18.0), Vector3(3.5, 1.0, -4), "t00_vorkammer_zurueck"]]:
		level.view.global_position = cam[0]
		level.view.look_at(cam[1])
		await _shot(cam[2])
	var pit0: Node3D = level.pits[0]
	level.view.global_position = pit0.global_position + Vector3(0.5, 1.8, 3.2)
	level.view.look_at(pit0.global_position)
	await _shot("t00_falltuer_zu")
	level.view.global_position = plate.global_position + Vector3(0.6, 1.9, 3.2)
	level.view.look_at(plate.global_position + Vector3(0, 0.2, -5.0))
	level.player.global_position = Vector3(0, 0.05, -20)
	await _shot("t01_platte_und_falltuer")
	level.player.global_position = plate.global_position + Vector3(0.3, 0.05, -0.4)
	state.add_item("shield")
	while plate.fired == 0:
		await physics_frame
	for i in 40:
		await physics_frame
		if not plate._darts.is_empty() and plate._darts[0].node.position.x > -1.6:
			break
	await _shot("t02_pfeile_aus_der_wand")
	level.player.global_position = Vector3(0, 0.05, -20)
	pit.spring()
	for i in 40:
		await physics_frame
	level.view.global_position = pit.global_position + Vector3(0.4, 2.6, 3.4)
	level.view.look_at(pit.global_position + Vector3(0, -1.5, 0))
	await _shot("t03_falltuer_offen")
	# Neue Kiste in der Kammer
	level.view.global_position = level.CRATE_START + Vector3(-2.2, 1.6, 2.4)
	level.view.look_at(level.CRATE_START + Vector3(0, 0.4, 0))
	await _shot("t04_kiste")
	quit()
