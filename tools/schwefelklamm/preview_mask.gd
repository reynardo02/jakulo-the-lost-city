extends SceneTree
## Bilder: Jakulo hebt im Schwefelgas die Gasmaske mit der linken Hand vors Gesicht.
##   xvfb-run godot --path . --script res://tools/schwefelklamm/preview_mask.gd -- <ordner>
## Zeit wird in Physikschritten gemessen (Rendern ist langsam).

const SHOTS := [
	# Name, Physikschritte seit Betreten des Gases, Kamera relativ zum Spieler (vorn = +z)
	["mask_01_vorher", 0, Vector3(0.9, 1.7, 2.2)],
	["mask_02_heben", 9, Vector3(0.9, 1.7, 2.2)],
	["mask_03_vorn", 40, Vector3(0.6, 1.65, 1.5)],
	["mask_04_seite", 60, Vector3(1.6, 1.65, 0.3)],
	["mask_05_nah", 80, Vector3(0.35, 1.62, 0.8)],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(960, 720)
	var out := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var state := root.get_node("GameState")
	state.clear_checkpoint()
	state.add_item(state.GAS_MASK_ITEM)
	var scene: Node3D = load("res://scenes/sulfur_gorge.tscn").instantiate()
	for n in scene.find_children("*", "Node3D", true, false):
		if n.get_script() and (n.get_script().resource_path.ends_with("steam_vent.gd") or n.get_script().resource_path.ends_with("gas_wave.gd")):
			n.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.global_position = Vector3(0, 0.1, -4.0)
	var cam := Camera3D.new()
	cam.fov = 40.0
	scene.add_child(cam)
	cam.make_current()
	for k in 30:
		await physics_frame
	# In das Gas stellen (Gasbereich beginnt bei z = -6)
	player.global_position = Vector3(0, 0.1, -9.0)
	var steps := 0
	for shot in SHOTS:
		while steps < shot[1]:
			await physics_frame
			steps += 1
		var visuals := player.get_node("visuals") as Node3D
		var fwd := visuals.global_basis.z
		fwd.y = 0
		fwd = fwd.normalized()
		var right := Vector3.UP.cross(fwd).normalized()
		var off: Vector3 = shot[2]
		cam.global_position = player.global_position + right * off.x + Vector3.UP * off.y + fwd * off.z
		cam.look_at(player.global_position + Vector3.UP * 1.5)
		state.show_message("")
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(shot[0] + ".png"))
	quit()
