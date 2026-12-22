extends SceneTree
## Bilder zu den Dorfwachen in Level 2: Sichtkegel endet an Häusern, Alarmruf.
## Aufruf: xvfb-run godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility \
##   --script res://tools/level2/preview_village_guards.gd -- <ordner>


func _initialize() -> void:
	_run.call_deferred()


func _shot(dir: String, name: String, cam_pos: Vector3, target: Vector3, setup: Callable) -> void:
	var state := root.get_node("GameState")
	state.reset()
	state.clear_checkpoint()
	var scene: Node3D = load("res://scenes/level_2.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for we in scene.find_children("*", "WorldEnvironment", true, false):
		(we as WorldEnvironment).environment.fog_enabled = false
	var cam := Camera3D.new()
	cam.fov = 60
	scene.add_child(cam)
	cam.global_position = cam_pos
	cam.look_at(target)
	cam.current = true
	for k in 6:
		await physics_frame
	await setup.call(scene)
	state.show_message("")
	for k in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [dir, name])
	scene.queue_free()
	await process_frame


func _face(guard: Node3D, target: Vector3) -> void:
	guard.set("look_sweep", 0.0)
	guard.set("patrol_offset", Vector3.ZERO)
	var d := target - guard.global_position
	guard.rotation.y = atan2(d.x, d.z)
	guard.set("_base_yaw", guard.rotation.y)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var dir: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(dir)
	# 1: Sichtkegel der Feuerwache endet an den Hütten rechts
	await _shot(dir, "01_kegel_endet_an_huetten", Vector3(-1, 13, -207), Vector3(6, 0, -215), func(scene: Node3D) -> void:
		var player := scene.get_node("Player") as Node3D
		player.set_physics_process(false)
		player.global_position = Vector3(-14, 0.1, -190)
		var fire := scene.get_node("Umgebung/Dorf/wachen/WacheFeuer")
		_face(fire, Vector3(10, 0, -216))
		for k in 20:
			await physics_frame
		# kräftiger einfärben, damit man den Kegel auf dem Bild sieht
		(fire.get("_cone_material") as ShaderMaterial).set_shader_parameter("alert", 0.7))
	# 2: Feuerwache entdeckt den Spieler, ruft, die Wache vorn rennt los
	await _shot(dir, "02_alarmruf", Vector3(-7, 4.5, -196), Vector3(0, 1, -212), func(scene: Node3D) -> void:
		var player := scene.get_node("Player") as Node3D
		var fire := scene.get_node("Umgebung/Dorf/wachen/WacheFeuer") as Node3D
		var spot := Vector3(0, player.global_position.y, -203)
		_face(fire, spot)
		for k in 120:
			player.global_position = spot
			await physics_frame
			if int(fire.get("awareness")) == 2:
				break
		for k in 12:
			player.global_position = Vector3(-3, player.global_position.y, -196)
			await physics_frame)
	quit()
