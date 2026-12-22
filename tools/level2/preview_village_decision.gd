extends SceneTree
## Bilder zur Entscheidung in Level 2 (Schlüssel, Käfig, Truhe) und zum Freund im Dorf.
## Aufruf: xvfb-run godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility \
##   --script res://tools/level2/preview_village_decision.gd -- <ordner>

const SHOTS := [
	# name, Szene, Flag (oder ""), Kamera, Ziel, Auswahlfenster
	["01_schluessel_am_feuer", "res://scenes/level_2.tscn", "", Vector3(4.2, 1.5, -215.2), Vector3(1.8, 0.6, -218), ""],
	["02_kaefig_und_truhe", "res://scenes/level_2.tscn", "", Vector3(0, 3.2, -218.5), Vector3(-0.5, 0.6, -229), ""],
	["03_auswahl_truhe", "res://scenes/level_2.tscn", "", Vector3(6, 2.0, -225.5), Vector3(6, 0.4, -228.5), "chest"],
	["04_truhe_offen", "res://scenes/level_2.tscn", "villager_left", Vector3(6.4, 1.7, -226.4), Vector3(6, 0.4, -228.5), ""],
	["05_freund_im_dorf", "res://scenes/peaceful_village.tscn", "villager_freed", Vector3(5.6, 1.7, -1.6), Vector3(4.2, 1.2, -5.2), ""],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var dir: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(dir)
	var state := root.get_node("GameState")
	for shot in SHOTS:
		state.reset()
		state.clear_checkpoint()
		if shot[2] != "":
			state.set_flag(shot[2])
			state.set_flag("l2_key_used")
		var scene: Node3D = load(shot[1]).instantiate()
		root.add_child(scene)
		current_scene = scene
		var player := scene.get_node("Player") as Node3D
		player.set_physics_process(false)
		player.global_position = shot[3] + Vector3(0, -1.6, 1.2)
		var cam := Camera3D.new()
		cam.fov = 55
		scene.add_child(cam)
		cam.global_position = shot[3]
		cam.look_at(shot[4])
		cam.current = true
		for k in 20:
			await physics_frame
		state.show_message("")
		if shot[5] == "chest":
			var chest := scene.get_node("Umgebung/Dorf/TruheWachen")
			state.add_item("village_key")
			chest.call("_ask")
		for k in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [dir, shot[0]])
		paused = false
		scene.queue_free()
		await process_frame
	quit()
