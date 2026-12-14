extends SceneTree
## Bilder vom verschütteten Eingang zur Schamanenhöhle (Level 6): zu, mit Dynamit im Flug, offen.
## Aufruf: xvfb-run -a godot --path . --script res://tools/preview_shaman_wall.gd -- <ordner>

func _initialize() -> void:
	_run.call_deferred()


func _shot(scene: Node3D, cam_pos: Vector3, look: Vector3, file: String) -> void:
	var cam := Camera3D.new()
	cam.fov = 65.0
	scene.add_child(cam)
	cam.global_position = cam_pos
	cam.look_at(look)
	cam.make_current()
	for k in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(file)
	cam.queue_free()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var dir := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	var state := root.get_node("GameState")
	state.clear_checkpoint()
	state.flags.erase("l6_schamane_gesprengt")
	var scene: Node3D = load("res://scenes/level_6.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var wall := scene.get_node("SprengwandSchamane") as Node3D
	var player := scene.get_node("Player") as CharacterBody3D
	player.global_position = Vector3(-2.2, 9.9, -63.4)
	player.visuals.global_rotation.y = PI * 0.5
	for k in 60:
		await physics_frame
	state.show_message("")
	var center := wall.global_position + Vector3(0, 1.4, 0)
	await _shot(scene, Vector3(0.8, 11.6, -61.2), center, dir + "/eingang_zu.png")
	await _shot(scene, Vector3(-3.6, 10.9, -63.0), center, dir + "/eingang_nah.png")
	root.get_node("Dynamite").explode(wall.get_landing_point(player.global_position))
	for k in 4:
		await process_frame
	await _shot(scene, Vector3(0.8, 11.6, -61.2), center, dir + "/eingang_explosion.png")
	for k in 90:
		await process_frame
	state.show_message("")
	await _shot(scene, Vector3(-3.6, 10.9, -63.0), center + Vector3(-3, 0, 0), dir + "/eingang_offen.png")
	quit()
