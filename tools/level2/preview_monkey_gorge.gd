extends SceneTree
## Bilder aus der Affenschlucht (Level 2) aus der Spielerkamera.
## Aufruf: xvfb-run godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility \
##   --script res://tools/level2/preview_monkey_gorge.gd -- <ordner>
## Ein Bild zeigt einen wachen Affen beim Werfen.

const SHOTS := [
	# name, Position, Gier (0 = Blick nach -z), Neigung, Affe zum Wecken, Wartezeit in Frames
	["01_eingang", Vector3(0, 0, 84), 0.0, -12.0, "", 0],
	["02_brocken", Vector3(0, 0, 70.5), 0.0, -16.0, "", 0],
	["03_ast", Vector3(0, 0, 59), 0.0, -18.0, "", 0],
	["04_bande", Vector3(0, 0, 24), 0.0, -16.0, "", 0],
	["05_wach", Vector3(-1.6, 0, 44.5), 165.0, -6.0, "Affe05", 170],
	["07_wach_wurf", Vector3(-1.6, 0, 44.5), 165.0, -6.0, "Affe05", 235],
	["06_absatz", Vector3(0.5, 0, 30), -60.0, -4.0, "", 0],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var dir: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(dir)
	var state := root.get_node("GameState")
	for shot in SHOTS:
		state.clear_checkpoint()
		var scene: Node3D = load("res://scenes/level_2.tscn").instantiate()
		for area in scene.find_children("*", "Area3D", true, false):
			area.collision_mask = 0
		root.add_child(scene)
		current_scene = scene
		var player := scene.get_node("Player") as CharacterBody3D
		player.set_physics_process(false)
		player.global_position = shot[1] + Vector3(0, 0.05, 0)
		var yaw := deg_to_rad(180.0 + shot[2])
		player.global_rotation = Vector3(0, yaw, 0)
		(player.get_node("CameraPivot") as Node3D).global_rotation = Vector3(0, yaw, 0)
		(player.get_node("CameraPivot/SpringArm3D") as Node3D).rotation.x = deg_to_rad(shot[3])
		for k in 12:
			await physics_frame
		if shot[4] != "":
			# der Spieler muss für den Affen "da" sein: Physik an, aber ohne Eingaben
			player.set_physics_process(true)
			scene.get_node("Affenschlucht/Affen/" + shot[4]).wake()
			for k in shot[5]:
				await physics_frame
		for k in 4:
			await process_frame
		state.show_message("")
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [dir, shot[0]])
		scene.queue_free()
		await process_frame
	quit()
