extends SceneTree
## Vorschaubilder vom Vergessenen Tempel aus festen Kamerapositionen.
##   xvfb-run godot --path . --script res://tools/temple/preview_forgotten_temple.gd -- <ordner>
## Mit Forward+ (lavapipe) sieht es aus wie im Spiel; ohne Grafiktreiber-Flags starten.

const SHOTS := [
	["01_eingang", Vector3(0.0, 2.2, 3.0), Vector3(0.0, 1.5, -20.0)],
	["02_hof", Vector3(-6.0, 3.5, -16.0), Vector3(1.0, 0.5, -42.0)],
	["03_gorillas", Vector3(3.0, 1.8, -34.0), Vector3(1.2, 0.8, -41.5)],
	["04_engstelle", Vector3(-7.0, 1.5, -32.0), Vector3(-7.0, 1.0, -48.0)],
	["05_hof_ende", Vector3(0.0, 3.0, -50.0), Vector3(0.0, 1.0, -80.0)],
	["06_abgrund", Vector3(0.0, 3.0, -72.0), Vector3(-2.0, 2.0, -110.0)],
	["07_statue", Vector3(-9.0, 4.0, -96.0), Vector3(0.0, 4.0, -115.0)],
	["08_plattformen", Vector3(6.0, 6.0, -100.0), Vector3(-6.0, 0.0, -116.0)],
	["09_liane", Vector3(-1.0, 4.0, -122.0), Vector3(6.0, 3.0, -138.0)],
	["10_ebene", Vector3(0.0, 2.5, -150.0), Vector3(0.0, 1.0, -190.0)],
	["11_schrein", Vector3(-4.0, 2.0, -160.0), Vector3(-13.0, 2.0, -170.0)],
	["12_portal", Vector3(0.0, 3.0, -225.0), Vector3(0.0, 4.0, -260.0)],
	["13_jaguar", Vector3(-6.0, 2.0, -170.0), Vector3(-12.0, 0.5, -178.0)],
	["14_ueberblick", Vector3(30.0, 40.0, -40.0), Vector3(0.0, 0.0, -130.0)],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var out := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var state := root.get_node("GameState")
	state.clear_checkpoint()
	var scene: Node3D = load("res://scenes/forgotten_temple.tscn").instantiate()
	for area in scene.find_children("*", "Area3D", true, false):
		area.collision_mask = 0
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	player.global_position = Vector3(0, 0.1, 4.0)
	var cam := Camera3D.new()
	cam.fov = 60.0
	scene.add_child(cam)
	cam.make_current()
	for k in 20:
		await physics_frame
	var only: PackedStringArray = OS.get_cmdline_user_args()[1].split(",") if OS.get_cmdline_user_args().size() > 1 else PackedStringArray()
	for shot in SHOTS:
		if not only.is_empty() and not (shot[0] as String).left(2) in only:
			continue
		cam.global_position = shot[1]
		cam.look_at(shot[2])
		for k in 6:
			await process_frame
		state.show_message("")
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(shot[0] + ".png"))
	quit()

