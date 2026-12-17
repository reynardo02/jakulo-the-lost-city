extends SceneTree
## Bilder vom Portal in Level 1 vor und nach dem Öffnen.
## Aufruf: xvfb-run godot --path . --script res://tools/preview_magic_portal.gd -- <ordner>

func _initialize() -> void:
	_run.call_deferred()


func _shot(path: String) -> void:
	for k in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var out := OS.get_cmdline_user_args()[0]
	var state := root.get_node("GameState")
	state.clear_checkpoint()
	var scene: Node3D = load("res://scenes/level_1.tscn").instantiate()
	for area in scene.find_children("*", "Area3D", true, false):
		area.collision_mask = 0
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	var portal := scene.get_node("MagicPortal") as Node3D
	var n := portal.global_basis.z.normalized()
	var cam := Camera3D.new()
	scene.add_child(cam)
	cam.fov = 60
	var target := portal.global_position + Vector3(0, 3.2, 0)
	cam.global_position = portal.global_position - n * 9.0 + Vector3(0, 2.6, 0) + n.cross(Vector3.UP) * 2.5
	cam.look_at(target)
	cam.current = true
	player.global_position = portal.global_position - n * 2.0
	for k in 20:
		await physics_frame
	state.show_message("")
	await _shot(out + "/portal_verschlossen.png")
	state.set_flag("book_read")
	await create_timer(0.7).timeout
	await _shot(out + "/portal_oeffnet.png")
	await create_timer(1.5).timeout
	state.show_message("")
	await _shot(out + "/portal_offen.png")
	await create_timer(0.8).timeout
	await _shot(out + "/portal_offen_2.png")
	quit()
