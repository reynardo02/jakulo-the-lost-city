extends "res://tools/preview_switch_chamber_cage.gd"
## Bilder vom Sprung über die Falltür (h…) und vom Ende des Kampfs (f…): dritter Treffer,
## Leo erstarrt, James kommt heran und schlägt ihn nieder.
## godot --path . --rendering-driver vulkan -s res://tools/preview_switch_chamber_finisher.gd -- <ordner>


func _side_cam(pos: Vector3, look: Vector3) -> void:
	level.view.fov = 60.0
	level.view.global_position = pos
	level.view.look_at(look)
	level.view.make_current()


func _hop() -> void:
	await _load()
	level._set_traps(false)
	state.set_flag("james_followed")
	level.stage = "lead"
	level.route_index = 4
	level.james.show()
	level.james.global_position = Vector3(0, 0, -31.2)
	await _stand(Vector3(0, 0, -29.5), 0.0)
	while level.hop_phase < 0:
		await physics_frame
	var n := 0
	while level.hop_phase >= 0:
		_side_cam(Vector3(1.7, 1.5, -30.2), Vector3(0, 0.9, -34.3))
		await _shot("h%02d" % n)
		n += 1
		for i in 3:
			await physics_frame


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		folder = args[0]
	state = root.get_node("GameState")
	_gear()
	await _hop()
	_gear()
	state.set_flag("james_refused")
	await _load()
	level._set_traps(false)
	await _stand(Vector3(0, 0, -84), 0.0)
	while level.stage != "fight":
		level.skipping = level.in_scene
		await process_frame
	level.fight_hits = 2
	level.james.global_position = Vector3(0.6, 0, -88.5)
	await _stand(Vector3(0, 0, -83.5), 0.0)
	level.james.kick_hit(level.player.global_position)
	await _shot("f00_dritter_treffer")
	var n := 1
	while level.stage == "fight" and n < 30:
		for i in 8:
			await physics_frame
		await _shot("f%02d_%s" % [n, level.james_state])
		n += 1
	for i in 5:
		await create_timer(0.3, true, false, true).timeout
		await _shot("g%02d_schluss" % i)
	quit()
