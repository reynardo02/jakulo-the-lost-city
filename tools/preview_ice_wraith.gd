extends SceneTree
## Bilder vom Eiswicht (Level 6): herausgebrochen auf dem Gletscher und beim Ausholen.
## Aufruf: xvfb-run -a godot --path . --script res://tools/preview_ice_wraith.gd -- <ordner>

func _initialize() -> void:
	_run.call_deferred()


func _shot(scene: Node3D, cam_pos: Vector3, look: Vector3, file: String) -> void:
	var cam := Camera3D.new()
	cam.fov = 65.0
	scene.add_child(cam)
	cam.global_position = cam_pos
	cam.look_at(look)
	cam.make_current()
	for k in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(file)
	cam.queue_free()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var dir := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	var state := root.get_node("GameState")
	state.clear_checkpoint()
	state.lives = 9
	var scene: Node3D = load("res://scenes/level_6.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for bird in scene.get_tree().get_nodes_in_group("snowball_bird"):
		bird.process_mode = Node.PROCESS_MODE_DISABLED
	var player := scene.get_node("Player") as CharacterBody3D
	var w := scene.get_node("Eiswicht1") as CharacterBody3D
	player.global_position = w.global_position + Vector3(3.5, 0.2, 5.5)
	player.visuals.global_rotation.y = PI + 0.6
	for k in 100:
		await physics_frame
	player.set_physics_process(false)
	state.show_message("")
	await _shot(scene, w.global_position + Vector3(4.5, 2.0, 0.5), w.global_position + Vector3(0, 1.1, 1.0), dir + "/eiswicht_geht.png")
	for k in 400:
		await physics_frame
		if w.state == w.State.WINDUP and w.get("_timer") < 0.25:
			break
	state.show_message("")
	await _shot(scene, w.global_position + Vector3(3.0, 1.6, 2.5), w.global_position + Vector3(0, 1.2, 0), dir + "/eiswicht_holt_aus.png")
	quit()
