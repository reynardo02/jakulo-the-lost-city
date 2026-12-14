extends SceneTree
## Bilder der versteckten Hinweise auf die Schamanenhöhle (Spuren, Flackern, Rauch).
## Aufruf: xvfb-run -a godot --path . --script res://tools/preview_shaman_hints.gd -- <ordner>

func _initialize() -> void:
	_run.call_deferred()


func _shot(scene: Node3D, from: Vector3, look: Vector3, file: String) -> void:
	var cam := Camera3D.new()
	cam.fov = 65.0
	scene.add_child(cam)
	cam.global_position = from
	cam.look_at(look)
	cam.make_current()
	for k in 30:
		await process_frame
	root.get_node("GameState").show_message("")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(file)
	cam.queue_free()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var dir := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	root.get_node("GameState").clear_checkpoint()
	var scene: Node3D = load("res://scenes/level_6.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for bird in scene.get_tree().get_nodes_in_group("snowball_bird"):
		bird.process_mode = Node.PROCESS_MODE_DISABLED
	var player := scene.get_node("Player") as Node3D
	player.global_position = Vector3(0, 9.0, -50)
	for k in 10:
		await physics_frame
	await _shot(scene, Vector3(-0.5, 12.0, -60.0), Vector3(-5.0, 9.6, -64.4), dir + "/hinweis_spuren.png")
	await _shot(scene, Vector3(0.5, 11.0, -66.5), Vector3(-6.0, 12.6, -64.2), dir + "/hinweis_rauch.png")
	await _shot(scene, Vector3(-1.5, 12.5, -61.0), Vector3(-4.0, 9.5, -64.0), dir + "/hinweis_nah.png")
	quit()
