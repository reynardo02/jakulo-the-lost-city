extends SceneTree
## Bilder aus der Schaltkammer: Höhle mit James, Gang, Kammer, Schalter-Falle, Kampf, Käfig,
## Ausgang. Aufruf (Forward+ mit lavapipe):
## xvfb-run godot --path . -s res://tools/preview_switch_chamber.gd -- <ordner>

var folder := "/tmp"
var level: Node3D
var state: Node


func _initialize() -> void:
	_run.call_deferred()


func _shot(name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/sk_%s.png" % [folder, name])
	print("Bild ", name)


func _load() -> void:
	if level:
		level.queue_free()
		await process_frame
	level = (load("res://scenes/switch_chamber.tscn") as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
	for i in 5:
		await process_frame


func _stand(pos: Vector3, yaw: float, pitch := -0.18) -> void:
	var player: CharacterBody3D = level.player
	player.global_position = pos + Vector3.UP * 0.05
	player.visuals.global_rotation.y = yaw + PI
	var pivot := player.get_node("CameraPivot") as Node3D
	pivot.global_rotation = Vector3(pitch, yaw, 0)
	player.reset_physics_interpolation()
	for i in 6:
		await physics_frame


func _gear() -> void:
	state.reset()
	for id in ["sling", "dynamite", "shield"]:
		state.add_item(id)
	state.grant_torch(false)
	state.coins = 30


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		folder = args[0]
	state = root.get_node("GameState")
	_gear()
	await _load()
	await _stand(Vector3(0, 0, -6), 0.0)
	await _shot("01_hoehle_james")
	level._meet()
	await create_timer(4.2).timeout
	await _shot("02_begegnung")
	await create_timer(9.0).timeout
	await _shot("03_auswahl")
	# Allein gehen: Gang mit scharfen Fallen
	var picked := false
	while not picked:
		await process_frame
		for child in level.get_children():
			if child.has_signal("chosen") and child.visible:
				child.call("_pick", false)
				picked = true
	await create_timer(0.3).timeout
	await _stand(Vector3(0, 0, -27), 0.0, -0.1)
	await create_timer(1.8).timeout
	await _shot("04_gang_pfeile")
	await _stand(Vector3(4.6, 0, -51.5), -PI / 2 + 0.4, -0.1)
	await _shot("05_logbuch_nische")
	# Kammer von oben
	var cam := Camera3D.new()
	level.add_child(cam)
	cam.global_position = Vector3(0, 7.2, -74)
	cam.look_at(Vector3(0, 0.5, -96))
	cam.fov = 62
	cam.make_current()
	await _shot("06_kammer")
	level.player.get_node("CameraPivot/SpringArm3D/Camera3D").make_current()
	cam.queue_free()
	# Hinterhalt und Kampf
	await _stand(Vector3(0, 0, -78), 0.0)
	await create_timer(1.0).timeout
	await _shot("07_hinterhalt")
	while level.stage != "fight":
		await process_frame
	await _stand(Vector3(0, 0, -84), 0.0)
	for i in 200:
		await physics_frame
		if level.james_state == "windup" and level.james_timer > 0.45:
			break
	await _shot("08_kampf_ausholen")
	for i in 3:
		level.james.kick_hit(level.player.global_position)
		await create_timer(0.7).timeout
	await create_timer(0.5).timeout
	await _shot("09_vernichtender_schlag")
	await create_timer(3.4).timeout
	await _shot("10_kaefig_erwachen")
	await create_timer(12.0).timeout
	await _shot("11_gestaendnis")
	while level.stage != "cage":
		await create_timer(0.5).timeout
		if level.gate.position.y > 8.0 and not FileAccess.file_exists("%s/sk_12_tuer_offen.png" % folder):
			await _shot("12_tuer_offen")
	await _stand(level.CAGE_POS + Vector3(0.6, 0, 0.6), -PI / 2 + 0.3)
	await _shot("13_im_kaefig")
	await _stand(level.CAGE_POS + Vector3(3.6, 0, 2.6), PI / 2 + 0.6, -0.25)
	await _shot("14_kaefig_aussen")
	# Gefolgt: James auf der Platte, dann der Schlag
	_gear()
	await _load()
	state.set_flag("james_followed")
	level._restore_stage()
	level.route_index = level.ROUTE.size()
	level.james.global_position = level.PLATE_POS
	await _stand(level.LEVER_POS + Vector3(2.5, 0, 5.0), 0.4)
	await _shot("15_james_auf_platte")
	level._trap_scene()
	await create_timer(5.6).timeout
	await _shot("16_falle_ausholen")
	await create_timer(1.95).timeout
	await _shot("17_falle_schlag")
	# Ausgang
	_gear()
	await _load()
	await _stand(Vector3(0, 0, -level.CHAMBER_END - 2.5), 0.0, -0.25)
	await _shot("18_spur")
	quit()
