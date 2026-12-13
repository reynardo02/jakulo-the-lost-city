extends SceneTree
## Rundgang durch Level 6 aus der echten Spielerkamera, dazu der Spieler an der Eiswand.
## Aufruf (mit Fenster): godot --path . --script res://tools/preview_level_6_tour.gd -- <ordner>
## Bilder: <ordner>/tour_<nr>_<name>.png (Standard: screenshots/_test)

# Name, Spielerposition (Füße), Blickrichtung (Gierwinkel in Grad, 0 = nach -z), Neigung (Grad)
const SHOTS := [
	["stollenausgang", Vector3(0, 0, 6), 0.0, -6.0],
	["eispickel", Vector3(0, 0.2, 0), 0.0, -14.0],
	["anstieg", Vector3(0, 1.0, -11), 0.0, -6.0],
	["vor_wand1", Vector3(0, 2.0, -24), 0.0, 4.0],
	["plateau", Vector3(0, 5.0, -35), 0.0, -8.0],
	["grat", Vector3(0, 6.5, -45), 0.0, -10.0],
	["schneebrett", Vector3(0, 1.8, -50), 0.0, -4.0],
	["nach_bruecke", Vector3(0, 6.5, -60), 0.0, -4.0],
	["brunnen", Vector3(0.5, 6.5, -62), 50.0, -10.0],
	["vor_wand2", Vector3(0, 8.0, -66), 0.0, 6.0],
	["aussicht", Vector3(0, 12.2, -90), 0.0, -2.0],
	["stadtblick", Vector3(0, 12.2, -92), -8.0, 2.0],
	["stadtblick_rechts", Vector3(0, 12.2, -92), 8.0, 2.0],
	["rueckblick", Vector3(0, 12.2, -86), 180.0, -12.0],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if not args.is_empty() else "res://screenshots/_test"
	var state := root.get_node("GameState")
	state.clear_checkpoint()
	var scene: Node3D = load("res://scenes/level_6.tscn").instantiate()
	for area in scene.find_children("*", "Area3D", true, false):
		area.collision_mask = 0
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	var pivot := player.get_node("CameraPivot") as Node3D
	var arm := player.get_node("CameraPivot/SpringArm3D") as Node3D
	for i in 5:
		await process_frame
	state.show_message("")
	var n := 0
	for shot in SHOTS:
		await _shot(player, pivot, arm, shot[1], shot[2], shot[3])
		root.get_texture().get_image().save_png("%s/tour_%02d_%s.png" % [folder, n, shot[0]])
		n += 1
	# Am Pickel: zwei Züge an Wand 1, Kamera seitlich hinter dem Spieler.
	state.add_item("ice_axe")
	var wall = scene.get_node("Wand1")
	await _shot(player, pivot, arm, wall.to_global(Vector3(0, 0, 1.0)), 0.0, 0.0)
	for k in 2:
		wall.climb_step()
		while wall._busy:
			await process_frame
	pivot.global_rotation = Vector3(0, deg_to_rad(180.0 - 35.0), 0)
	arm.rotation.x = deg_to_rad(-10.0)
	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/tour_%02d_am_pickel.png" % [folder, n])
	quit()


func _shot(player: CharacterBody3D, pivot: Node3D, arm: Node3D, pos: Vector3, yaw: float, pitch: float) -> void:
	player.global_position = pos + Vector3(0, 0.05, 0)
	player.global_rotation = Vector3(0, deg_to_rad(180.0 + yaw), 0)
	pivot.global_rotation = Vector3(0, deg_to_rad(180.0 + yaw), 0)
	arm.rotation.x = deg_to_rad(pitch)
	for i in 12:
		await physics_frame
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
