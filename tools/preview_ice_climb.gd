extends SceneTree
## Bilder vom Klettern mit zwei Eispickeln an Wand 1 in Level 6 (Seite und hinten).
## Aufruf (mit Fenster): godot --path . --script res://tools/preview_ice_climb.gd -- <ordner>

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if not args.is_empty() else "res://screenshots/_test"
	var state := root.get_node("GameState")
	state.clear_checkpoint()
	state.add_item("ice_axe")
	var scene: Node3D = load("res://scenes/level_6.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	var wall = scene.get_node("Wand1")
	player.global_position = wall.to_global(Vector3(0, 0, 1.0))
	for i in 10:
		await physics_frame
	var cam := Camera3D.new()
	scene.add_child(cam)
	cam.make_current()
	wall.climb_step()
	var n := 0
	while wall._busy:
		await process_frame
	# Ein Schwung, angehalten in der Mitte: die untere Hand holt aus
	var hand: int = wall._lower_hand()
	var keep: Vector3 = wall._anchor[hand]
	var feet: Vector3 = wall.to_local(player.global_position) + Vector3(0, 0.6, 0)
	wall._swing_from[hand] = keep
	wall._anchor[hand] = wall._anchor_for(feet, hand)
	wall._swing_t[hand] = 0.5
	wall.set_process(false)
	wall._pose_axes()
	await _shot(cam, player, wall, folder, "schwung", 90)
	wall._anchor[hand] = keep
	wall._swing_from[hand] = keep
	wall._swing_t[hand] = 1.0
	wall.set_process(true)
	# Seitlich und hinten, während eines Schwungs und danach
	for k in 3:
		while wall._busy:
			# mitten im Schwung ein Bild
			if wall._swing_t[0] > 0.45 and wall._swing_t[0] < 0.7 or wall._swing_t[1] > 0.45 and wall._swing_t[1] < 0.7:
				await _shot(cam, player, wall, folder, "z%d_schwung" % k, n)
				n += 1
				break
			await process_frame
		while wall._busy:
			await process_frame
		for i in 6:
			await process_frame
		await _shot(cam, player, wall, folder, "z%d_haengt" % k, n)
		n += 1
		wall.climb_step()
	quit()


func _shot(cam: Camera3D, player: Node3D, wall: Node3D, folder: String, label: String, n: int) -> void:
	var focus := player.global_position + Vector3.UP * 1.4
	state_hide()
	for view in [["seite", wall.global_basis * Vector3(2.2, 0.2, 1.6)], ["hinten", wall.global_basis * Vector3(0.5, -0.2, 2.6)]]:
		cam.global_position = focus + (view[1] as Vector3)
		cam.look_at(focus)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/kletter_%02d_%s_%s.png" % [folder, n, label, view[0]])


func state_hide() -> void:
	root.get_node("GameState").show_message("")
