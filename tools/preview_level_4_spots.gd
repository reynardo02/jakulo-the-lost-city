extends SceneTree
## Problemstellen in Level 4 (Übergänge, Schacht) aus der echten Spielerkamera (Federarm, Fackel, Licht).
## Aufruf (mit Fenster): godot --path . --script res://tools/preview_level_4_spots.gd -- <ordner>
## Bilder: <ordner>/tour_<nr>_<name>.png (Standard: screenshots/_test)

# Name, Spielerposition (Füße), Blickrichtung (Gierwinkel in Grad, 0 = nach -z), Neigung (Grad)
const SHOTS := [
	["mund_lehre", Vector3(0, 0, -9), 0.0, -25.0],
	["lehre_zurueck", Vector3(0, 0, -18), 180.0, -25.0],
	["quelle_lehre", Vector3(0, 0, -44), 180.0, -25.0],
	["quelle_dunkel", Vector3(0, 0, -46), 0.0, -25.0],
	["dunkel_zurueck", Vector3(0, 0, -56), 180.0, -25.0],
	["schacht_unten_hoch", Vector3(0, -6, -87), 0.0, 45.0],
	["schacht_unten_zurueck", Vector3(0, -6, -88), 180.0, 35.0],
	["schacht_unten_seite", Vector3(0, -6, -86.5), 90.0, 20.0],
	["sohle_zurueck", Vector3(0, -6, -95), 180.0, 10.0],
	["stollen_rampe", Vector3(0, 0, -126), 180.0, -25.0],
	["stollen_ende", Vector3(0, 0, -124), 0.0, -10.0],
	["vorschacht_zurueck", Vector3(0, 0, -88), 180.0, -20.0],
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
		root.get_texture().get_image().save_png("%s/spot_%02d_%s.png" % [folder, n, shot[0]])
		n += 1
	quit()
