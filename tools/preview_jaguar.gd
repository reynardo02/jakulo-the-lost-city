extends SceneTree
## Bilder vom Jaguar in Level 1 aus der Spielerkamera: Lichtung, Ducken mit rotem Ring, Sprung.
## Aufruf (mit Fenster): godot --path . --script res://tools/preview_jaguar.gd -- <ordner>

func _initialize() -> void:
	_run.call_deferred()


func _shot(dir: String, name: String) -> void:
	for k in 2:
		await process_frame
	root.get_node("GameState").show_message("")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir.path_join(name + ".png"))
	print("Bild: ", name)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var dir := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(dir)
	var state := root.get_node("GameState")
	state.clear_checkpoint()
	var scene: Node3D = load("res://scenes/level_1.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	var jaguar := scene.get_node("Umgebung/JaguarRevier/Spiel/Jaguar") as CharacterBody3D
	var JS: GDScript = jaguar.get_script()
	var pivot := player.get_node("CameraPivot") as Node3D
	var arm := player.get_node("CameraPivot/SpringArm3D") as Node3D
	player.set_physics_process(false)

	# 1) Blick vom Zugang auf die Lichtung (Jaguar noch weit weg)
	jaguar.set_physics_process(false)
	jaguar.global_position = Vector3(70, 0.1, -104)
	player.global_position = Vector3(44, 0.1, -117)
	_face(player, pivot, Vector3(1, 0, 0))
	arm.rotation.x = deg_to_rad(-12)
	for i in 10:
		await physics_frame
	await _shot(dir, "01_lichtung")

	# 2) Ducken mit Ring, 3) Sprung: Kamera seitlich hinter dem Spieler
	jaguar.set_physics_process(true)
	player.global_position = Vector3(62, 0.1, -114)
	jaguar.global_position = Vector3(70, 0.1, -110)
	_face(player, pivot, Vector3(0.6, 0, 0.8).normalized())
	_face(player, pivot, (jaguar.global_position - player.global_position).normalized().rotated(Vector3.UP, -0.35))
	arm.rotation.x = deg_to_rad(-14)
	var got_crouch := false
	for i in 900:
		await physics_frame
		if not got_crouch and jaguar.state == JS.State.CROUCH and jaguar._t > 0.6:
			got_crouch = true
			await _shot(dir, "02_ducken_ring")
		if got_crouch and jaguar.state == JS.State.LEAP and jaguar._t > 0.2:
			jaguar.set_physics_process(false)
			var side_cam := Camera3D.new()
			scene.add_child(side_cam)
			var mid := (jaguar.global_position + player.global_position) * 0.5
			var across := (player.global_position - jaguar.global_position).cross(Vector3.UP).normalized()
			side_cam.global_position = mid + across * 7.0 + Vector3(0, 1.4, 0)
			side_cam.look_at(mid + Vector3(0, 1.0, 0))
			side_cam.make_current()
			await _shot(dir, "03_sprung")
			side_cam.queue_free()
			break
	# 4) Nahaufnahme beim Schleichen
	jaguar.set_physics_process(false)
	player.global_position = Vector3(58, 0.1, -120)
	jaguar.global_position = Vector3(63, 0.1, -117)
	jaguar._model.rotation.y = atan2(-1.0, -0.4)
	for m in jaguar._materials:
		m.set_shader_parameter("gait_amount", 1.0)
		m.set_shader_parameter("gait_phase", 0.3)
		m.set_shader_parameter("crouch", 0.35)
		m.set_shader_parameter("stretch", 0.0)
	var cam := Camera3D.new()
	scene.add_child(cam)
	cam.global_position = Vector3(58.5, 1.6, -121.5)
	cam.look_at(jaguar.global_position + Vector3(0, 0.6, 0))
	cam.fov = 50
	cam.make_current()
	for i in 4:
		await physics_frame
	await _shot(dir, "04_schleichen")
	quit()


func _face(player: Node3D, pivot: Node3D, dir: Vector3) -> void:
	var yaw := atan2(dir.x, dir.z)
	player.global_rotation = Vector3(0, yaw, 0)
	pivot.global_rotation = Vector3(0, yaw, 0)
