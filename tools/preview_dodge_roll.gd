extends SceneTree
## Bilderfolge der Ausweichrolle von der Seite.
## Aufruf: xvfb-run -a godot --path . --script res://tools/preview_dodge_roll.gd -- <ordner>

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(640, 420)
	var dir := "/tmp"
	if OS.get_cmdline_user_args().size() > 0:
		dir = OS.get_cmdline_user_args()[0]
	var gs := root.get_node("GameState")
	gs.clear_checkpoint()
	var scene: Node3D = load("res://scenes/level_6.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for bird in scene.get_tree().get_nodes_in_group("snowball_bird"):
		bird.process_mode = Node.PROCESS_MODE_DISABLED
	var player := scene.get_node("Player") as CharacterBody3D
	var roll := player.get_node("Rolle")
	player.global_position = Vector3(0, 16.1, -98)
	for i in 40:
		await physics_frame
	var cam := Camera3D.new()
	cam.fov = 55.0
	scene.add_child(cam)
	cam.make_current()
	cam.global_position = player.global_position + Vector3(5.0, 1.3, -1.4)
	cam.look_at(player.global_position + Vector3(0, 0.7, -1.4))
	roll.start_roll(Vector3(0, 0, -1))
	for n in 8:
		gs.show_message("")
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/rolle_%02d.png" % [dir, n])
		await create_timer(roll.ROLL_TIME / 8.0).timeout
	quit()
