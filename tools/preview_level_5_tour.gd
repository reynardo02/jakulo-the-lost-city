extends SceneTree
## Rundgang durch Level 5 aus der echten Spielerkamera (Federarm, Fackel, Licht).
## Aufruf (mit Fenster): godot --path . --script res://tools/preview_level_5_tour.gd -- <ordner>
## Bilder: <ordner>/tour_<nr>_<name>.png (Standard: screenshots/_test)

# Name, Spielerposition (Füße), Blickrichtung (Gierwinkel in Grad, 0 = nach -z), Neigung (Grad)
const SHOTS := [
	["einfahrt_start", Vector3(0, 0, 6), 0.0, -8.0],
	["einfahrt", Vector3(0, 0, -1), 0.0, -8.0],
	["einfahrt_hunt", Vector3(0, 0, -7), 0.0, -8.0],
	["einfahrt_zurueck", Vector3(0, 0, -13), 180.0, -8.0],
	["kreuzung", Vector3(0, 0, -20), 0.0, -12.0],
	["abkuerzung_mund", Vector3(0, 0, -26), 0.0, -8.0],
	["abkuerzung", Vector3(0, 0, -36), 0.0, -8.0],
	["abkuerzung_lose", Vector3(0, 0, -42), 0.0, -8.0],
	["abkuerzung_ende", Vector3(0, 0, -52), 0.0, -8.0],
	["abkuerzung_zurueck", Vector3(0, 0, -60), 180.0, -8.0],
	["querschlag", Vector3(-14, -4, -38), 0.0, -12.0],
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
