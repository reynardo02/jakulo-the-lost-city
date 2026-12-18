extends SceneTree
## Bilder der Lianen über den Gruben in Level 2.
## xvfb-run godot --path . --script res://tools/level2/preview_vines.gd -- <ordner>

func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	var level: Node = load("res://scenes/level_2.tscn").instantiate()
	root.add_child(level)
	var player := level.get_node_or_null("Player")
	if player:
		player.process_mode = Node.PROCESS_MODE_DISABLED
		player.position = Vector3(0, -50, 0)
	var cam := Camera3D.new()
	cam.fov = 60
	root.add_child(cam)
	cam.current = true
	root.size = Vector2i(1600, 900)
	var shots := {
		"links_seite": [Vector3(-2, 4, -142), Vector3(-12, 3.5, -142)],
		"links_weg": [Vector3(-12, 3, -124), Vector3(-12, 4, -142)],
		"rechts_seite": [Vector3(2, 4, -142), Vector3(12, 3.5, -142)],
	}
	for i in 10:
		await process_frame
	for name in shots:
		cam.global_position = shots[name][0]
		cam.look_at(shots[name][1])
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	quit()
