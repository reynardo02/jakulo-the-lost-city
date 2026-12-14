extends SceneTree
## Bilder vom Schamanen (Level 6, Höhle hinter der Sprengwand), seinem Laden und dem Pickel-Wirbel.
## Aufruf: xvfb-run -a godot --path . --script res://tools/preview_shaman.gd -- <ordner>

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
	state.coins = 27
	state.grant_bottle()
	state.add_item("ice_axe")
	state.set_flag("l6_schamane_gesprengt")
	var scene: Node3D = load("res://scenes/level_6.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	var shaman := scene.get_node("Schamane") as Node3D
	player.global_position = shaman.global_position + Vector3(3.4, 0.1, 0.6)
	player.visuals.global_rotation.y = -PI * 0.5
	for k in 40:
		await physics_frame
	state.show_message("")
	await _shot(scene, shaman.global_position + Vector3(4.2, 1.7, 2.6), shaman.global_position + Vector3(0, 1.1, 0), dir + "/schamane.png")
	shaman.open_shop()
	await _shot(scene, shaman.global_position + Vector3(4.2, 1.7, 2.6), shaman.global_position + Vector3(0, 1.1, 0), dir + "/laden.png")
	shaman.choose("spin_attack")
	await process_frame
	await process_frame
	shaman.choose("")
	for k in 10:
		await physics_frame
	var spin := player.get_node("Wirbel")
	spin.start_spin()
	for k in 14:
		await physics_frame
	state.show_message("")
	await _shot(scene, player.global_position + Vector3(2.6, 1.6, 1.8), player.global_position + Vector3(0, 1.0, 0), dir + "/wirbel.png")
	quit()
