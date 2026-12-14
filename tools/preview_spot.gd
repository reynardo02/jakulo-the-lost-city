extends SceneTree
## Ein Bild aus der Spielerkamera an beliebiger Stelle in einem beliebigen Level.
## Aufruf (mit Fenster): godot --path . --script res://tools/preview_spot.gd -- <level.tscn> <datei.png> x y z gier neigung
## Gier in Grad (0 = Blick nach -z), Neigung in Grad.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var args := OS.get_cmdline_user_args()
	var level := args[0]
	args = args.slice(1)
	var state := root.get_node("GameState")
	state.clear_checkpoint()
	var scene: Node3D = load(level).instantiate()
	for area in scene.find_children("*", "Area3D", true, false):
		area.collision_mask = 0
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	var pivot := player.get_node("CameraPivot") as Node3D
	var arm := player.get_node("CameraPivot/SpringArm3D") as Node3D
	var i := 1
	while i + 5 <= args.size():
		var pos := Vector3(float(args[i]), float(args[i + 1]), float(args[i + 2]))
		var yaw := float(args[i + 3])
		player.global_position = pos + Vector3(0, 0.05, 0)
		player.global_rotation = Vector3(0, deg_to_rad(180.0 + yaw), 0)
		pivot.global_rotation = Vector3(0, deg_to_rad(180.0 + yaw), 0)
		arm.rotation.x = deg_to_rad(float(args[i + 4]))
		for k in 12:
			await physics_frame
		for k in 4:
			await process_frame
		state.show_message("")
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[0].replace(".png", "_%d.png" % ((i - 1) / 5)))
		i += 5
	quit()
