extends SceneTree
## Rundgang durch Level 5 aus der echten Spielerkamera (Federarm, Fackel, Licht).
## Aufruf (mit Fenster): godot --path . --script res://tools/preview_level_5_tour.gd -- <ordner>
## Bilder: <ordner>/tour_<nr>_<name>.png (Standard: screenshots/_test)

# Name, Spielerposition (Füße), Blickrichtung (Gierwinkel in Grad, 0 = nach -z), Neigung (Grad)
const SHOTS := [
	["einfahrt_start", Vector3(0, 0, 6), 0.0, -8.0],
	["einfahrt_hunt", Vector3(0, 0, -7), 0.0, -8.0],
	["hoehle", Vector3(0, 0, -19), 0.0, -8.0],
	["hoehle_kapitaen", Vector3(-4, 0, -21), 90.0, -12.0],
	["hoehle_zurueck", Vector3(-2, 0, -27), 180.0, -8.0],
	["sprengwand1", Vector3(0, 0, -25), 0.0, -4.0],
	["lab_eingang_west", Vector3(0, 0, -32.25), 90.0, -8.0],
	["lab_eingang_sued", Vector3(0, 0, -32.25), 0.0, -8.0],
	["skorpion_a", Vector3(9, 0, -41.25), 0.0, -10.0],
	["sprengwand2_offen", Vector3(4.5, 0, -41.25), 0.0, -8.0],
	["bereich_b", Vector3(4.5, 0, -50.25), 90.0, -8.0],
	["kammer_wand4", Vector3(-4.5, 0, -50.25), 180.0, -8.0],
	["sprengwand3", Vector3(-13.5, 0, -50.25), 0.0, -8.0],
	["bereich_c", Vector3(-9, 0, -63.75), 180.0, -8.0],
	["skorpion_c", Vector3(-9, 0, -59.25), -90.0, -8.0],
	["ausgang", Vector3(0, 0, -59.25), 0.0, -8.0],
	["portalhalle", Vector3(0, 0, -68), 0.0, -6.0],
	["halle_zurueck", Vector3(0, 0, -77), 180.0, -10.0],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if not args.is_empty() else "res://screenshots/_test"
	var state := root.get_node("GameState")
	state.clear_checkpoint()
	var scene: Node3D = load("res://scenes/level_5.tscn").instantiate()
	for area in scene.find_children("*", "Area3D", true, false):
		area.collision_mask = 0
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	for body in scene.find_children("Skorpion*", "CharacterBody3D", false, false):
		body.set_physics_process(false)
	# Eine Sprengwand offen zeigen (Sprengwand 2), die anderen zu.
	var open_wall := scene.get_node_or_null("Sprengwand2")
	if open_wall:
		open_wall.call("_open", false)
	var pivot := player.get_node("CameraPivot") as Node3D
	var arm := player.get_node("CameraPivot/SpringArm3D") as Node3D
	for i in 5:
		await process_frame
	state.show_message("")
	var n := 0
	for shot in SHOTS:
		player.global_position = shot[1] + Vector3(0, 0.05, 0)
		player.global_rotation = Vector3(0, deg_to_rad(180.0 + shot[2]), 0)
		pivot.global_rotation = Vector3(0, deg_to_rad(180.0 + shot[2]), 0)
		arm.rotation.x = deg_to_rad(shot[3])
		for i in 12:
			await physics_frame
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/tour_%02d_%s.png" % [folder, n, shot[0]])
		n += 1
	quit()
