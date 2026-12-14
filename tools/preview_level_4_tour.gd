extends SceneTree
## Rundgang durch Level 4 aus der echten Spielerkamera (Federarm, Fackel, Licht).
## Aufruf (mit Fenster): godot --path . --script res://tools/preview_level_4_tour.gd -- <ordner>
## Bilder: <ordner>/tour_<nr>_<name>.png (Standard: screenshots/_test)

# Name, Spielerposition (Füße), Blickrichtung (Gierwinkel in Grad, 0 = nach -z), Neigung (Grad)
const SHOTS := [
	["mund", Vector3(0, 0, -2), 0.0, -10.0],
	["lehre", Vector3(0, 0, -24), 0.0, -10.0],
	["lehre_seite", Vector3(0, 0, -24), 90.0, -10.0],
	["quelle", Vector3(0, 0, -40), 0.0, -10.0],
	["dunkelgang", Vector3(0, 0, -58), 0.0, -10.0],
	["dunkelgang_seite", Vector3(0, 0, -58), -90.0, -10.0],
	["dunkelgang_oben", Vector3(0, 0, -58), 0.0, -45.0],
	["vorschacht", Vector3(0, 0, -80), 0.0, -20.0],
	["untere_sohle", Vector3(0, -6, -92), 0.0, -10.0],
	["untere_seite", Vector3(0, -6, -92), 90.0, -10.0],
	["rampe_unten", Vector3(0, -6, -107), 0.0, -5.0],
	["rampe_mitte", Vector3(0, -3, -114), 0.0, -10.0],
	["rampe_oben", Vector3(0, 0, -119.5), 0.0, -10.0],
	["rampe_zurueck", Vector3(0, 0, -121), 180.0, -20.0],
	["stollen", Vector3(0, 0, -124), 0.0, -10.0],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if not args.is_empty() else "res://screenshots/_test"
	var state := root.get_node("GameState")
	state.clear_checkpoint()
	# Mit Fackel (brennt) starten: dann läuft die Begrüßungs-Cutscene nicht.
	root.get_node("GameState").grant_torch()
	var scene: Node3D = load("res://scenes/level_4.tscn").instantiate()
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
