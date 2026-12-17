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
	for shot in SHOTS:
		cam.global_position = shot[1]
		cam.look_at(shot[2])
		for k in 6:
			await process_frame
		state.show_message("")
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(shot[0] + ".png"))
	quit()
