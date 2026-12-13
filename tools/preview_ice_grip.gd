extends SceneTree
## Nahaufnahme der Hände am Eispickel-Griff (Wand 1, Level 6).
## Aufruf (mit Fenster): godot --path . --script res://tools/preview_ice_grip.gd -- <bild.png>

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if not args.is_empty() else "res://screenshots/_grip.png"
	var state := root.get_node("GameState")
	state.clear_checkpoint()
	state.add_item("ice_axe")
	var scene: Node3D = load("res://scenes/level_6.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	var wall = scene.get_node("Wand1")
	player.global_position = wall.to_global(Vector3(0, 0, 1.0))
	for i in 10:
		await physics_frame
	var cam := Camera3D.new()
	cam.fov = 40.0
	scene.add_child(cam)
	cam.make_current()
	for k in 3:
		wall.climb_step()
		while wall._busy:
			await process_frame
	for i in 8:
		await process_frame
	var shots := [Vector3(-0.5, -0.3, 0.7), Vector3(0.5, -0.3, 0.7), Vector3(-0.3, 0.5, 0.6), Vector3(0.9, 0.0, 0.1)]
	for k in shots.size():
		var h := k % 2
		# Griffpunkt des Pickels (die Knochenpose außerhalb von skeleton_updated ist ohne IK)
		var hand: Vector3 = wall._axes[h].global_transform * wall.AXE_GRIP
		var off: Vector3 = shots[k]
		cam.global_position = hand + wall.global_basis * off
		cam.look_at(hand, Vector3.UP)
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.replace(".png", "_%d.png" % k))
	quit()
