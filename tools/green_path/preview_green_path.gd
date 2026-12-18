extends SceneTree
## Vorschaubilder vom Grünen Pfad aus festen Kamerapositionen.
##   xvfb-run godot --path . --script res://tools/green_path/preview_green_path.gd -- <ordner>
## Mit Forward+ (lavapipe) sieht es aus wie im Spiel; ohne Grafiktreiber-Flags starten.

const SHOTS := [
	["01_ufer", Vector3(-2.5, 2.4, 4.0), Vector3(1.5, 0.2, -22.0)],
	["02_baro", Vector3(0.6, 1.3, -7.2), Vector3(3.0, 0.7, -11.0)],
	["03_insel_a", Vector3(-3.0, 3.0, -36.0), Vector3(2.0, 0.0, -56.0)],
	["04_liane", Vector3(-1.0, 3.2, -50.0), Vector3(4.0, 3.0, -66.0)],
	["05_ende_see", Vector3(-3.0, 2.8, -73.5), Vector3(0.5, 0.0, -95.0)],
	["06_bluetenpfad", Vector3(0.0, 2.2, -98.0), Vector3(0.0, 0.5, -140.0)],
	["07_prinzessin", Vector3(0.6, 1.5, -146.6), Vector3(0.0, 1.2, -150.0)],
	["08_portal", Vector3(-2.0, 2.5, -140.0), Vector3(0.0, 2.0, -166.0)],
	["09_grube", Vector3(1.0, 2.0, -100.0), Vector3(0.0, -0.5, -110.0)],
	["10_nebenweg_links", Vector3(-9.0, 2.0, -116.5), Vector3(-20.0, 0.6, -114.0)],
	["11_nebenweg_rechts", Vector3(14.5, 1.9, -141.5), Vector3(24.0, 0.8, -140.0)],
	["12_seeufer", Vector3(6.0, 3.0, -20.0), Vector3(-10.0, 0.0, -40.0)],
	["13_nebenweg_innen", Vector3(-24.0, 1.8, -116.0), Vector3(-27.0, 0.6, -126.0)],
	["14_grube_nah", Vector3(3.0, 1.6, -102.5), Vector3(0.0, -2.5, -107.0)],
	["15_rand_wiese", Vector3(4.0, 1.8, -118.0), Vector3(14.0, 2.5, -126.0)],
	["16_rand_see", Vector3(-4.0, 2.0, -30.0), Vector3(-16.0, 2.5, -22.0)],
	["17_grube_seite", Vector3(6.0, 1.3, -126.8), Vector3(1.0, -2.8, -130.0)],
	["19_grube_oben", Vector3(-2.0, 2.4, -103.0), Vector3(1.0, -2.5, -107.5)],
	["20_falter", Vector3(7.2, 1.9, -116.6), Vector3(6.07, 1.55, -117.9)],
	["18_nebenweg_ende", Vector3(-26.5, 1.8, -120.0), Vector3(-23.0, 1.2, -134.0)],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var out := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var state := root.get_node("GameState")
	state.clear_checkpoint()
	var scene: Node3D = load("res://scenes/green_path.tscn").instantiate()
	for area in scene.find_children("*", "Area3D", true, false):
		area.collision_mask = 0
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	player.global_position = Vector3(0, 0.1, 2.0)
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
