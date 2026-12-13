extends SceneTree
## Bilder vom Schneegeier in Level 6: kreisend über dem Schneehang, Schneeball im Flug mit
## Schatten am Boden, und über dem Gletscher.
## Aufruf: xvfb-run -a godot --path . --script res://tools/preview_snowball_bird.gd -- <ordner>

func _initialize() -> void:
	_run.call_deferred()


func _shot(scene: Node3D, cam_pos: Vector3, look: Vector3, file: String) -> void:
	var cam := Camera3D.new()
	cam.fov = 70.0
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
	var scene: Node3D = load("res://scenes/level_6.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for wind in ["Wind1", "Wind2"]:
		scene.get_node(wind).process_mode = Node.PROCESS_MODE_DISABLED
	var player := scene.get_node("Player") as CharacterBody3D
	player.global_position = Vector3(0, 8.0, -50)
	var bird := scene.get_node("GeierGrat")
	bird.first_delay = 99.0
	for k in 200:
		await physics_frame
	bird.throw_now()
	for k in 40:
		await physics_frame
	state.show_message("")
	var mid: Vector3 = (player.global_position + bird.global_position) * 0.5
	await _shot(scene, player.global_position + Vector3(3.0, 2.5, 9.0), mid, dir + "/geier_hang.png")
	# nah am Geier (angehalten, damit er im Bild bleibt)
	bird.process_mode = Node.PROCESS_MODE_DISABLED
	var fwd: Vector3 = bird.global_basis.z
	await _shot(scene, bird.global_position - fwd * 1.0 + bird.global_basis.x * 4.5 + Vector3(0, -1.5, 0), bird.global_position, dir + "/geier_nah.png")
	bird.process_mode = Node.PROCESS_MODE_INHERIT
	for k in 60:
		await physics_frame
	# Gletscher
	player.global_position = Vector3(0, 16.2, -100)
	for k in 260:
		await physics_frame
	scene.get_node("GeierGletscher1").throw_now()
	for k in 45:
		await physics_frame
	state.show_message("")
	await _shot(scene, player.global_position + Vector3(-2.0, 3.0, 10.0), player.global_position + Vector3(0, 8, -3), dir + "/geier_gletscher.png")
	quit()
