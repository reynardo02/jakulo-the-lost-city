extends SceneTree
## Bildfolge vom ganzen Aufstieg an Wand 1 in Level 6 inkl. Hochziehen über die Kante (seitlich).
## Aufruf (mit Fenster): godot --path . --script res://tools/preview_ice_climb_seq.gd -- <ordner> [seite|hinten] [Wandname]

var _offset := Vector3(2.6, 0.2, 0.9)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(960, 540)
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if not args.is_empty() else "res://screenshots/_test"
	var state := root.get_node("GameState")
	state.clear_checkpoint()
	state.add_item("ice_axe")
	var scene: Node3D = load("res://scenes/level_6.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	var view: String = args[1] if args.size() > 1 else "seite"
	_offset = Vector3(0.5, 1.2, 3.2) if view == "hinten" else Vector3(2.6, 0.2, 0.9)
	var wall = scene.get_node(args[2] if args.size() > 2 else "Wand1")
	player.global_position = wall.to_global(Vector3(0.8, 0, 1.0))
	for i in 10:
		await physics_frame
	var cam := Camera3D.new()
	scene.add_child(cam)
	cam.make_current()
	var n := 0
	var presses := 0
	while presses < 20:
		wall.climb_step()
		presses += 1
		var f := 0
		while wall._busy:
			if f % 6 == 0:
				_place(cam, player, wall)
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg("%s/seq_%03d.jpg" % [folder, n], 0.85)
				n += 1
			else:
				await process_frame
			f += 1
		if not wall._climbing:
			break
	for i in 10:
		await process_frame
	_place(cam, player, wall)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/seq_%03d.jpg" % [folder, n], 0.85)
	print("presses ", presses, " frames ", n)
	quit()


func _place(cam: Camera3D, player: Node3D, wall: Node3D) -> void:
	var focus := player.global_position + Vector3.UP * 1.0
	cam.global_position = focus + wall.global_basis * _offset
	cam.look_at(focus)
