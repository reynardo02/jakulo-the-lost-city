extends SceneTree
## Orthografische Draufsicht auf ein beliebiges Level (ohne Nebel).
## Aufruf: xvfb-run godot --path . --script res://tools/preview_top.gd -- <level.tscn> <datei.png> mitte_x mitte_z breite höhe [px_pro_m]
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var cx := float(a[2]); var cz := float(a[3]); var w := float(a[4]); var h := float(a[5])
	var ppm := float(a[6]) if a.size() > 6 else 6.0
	root.size = Vector2i(int(w * ppm), int(h * ppm))
	root.get_node("GameState").clear_checkpoint()
	var scene: Node3D = load(a[0]).instantiate()
	for area in scene.find_children("*", "Area3D", true, false):
		area.collision_mask = 0
	root.add_child(scene)
	current_scene = scene
	for n in scene.find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).visibility_range_end = 0.0
	for we in scene.find_children("*", "WorldEnvironment", true, false):
		(we as WorldEnvironment).environment.fog_enabled = false
		(we as WorldEnvironment).environment.volumetric_fog_enabled = false
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = h
	cam.far = 300
	scene.add_child(cam)
	cam.global_position = Vector3(cx, 120, cz)
	cam.global_rotation = Vector3(-PI / 2, 0, 0)
	cam.make_current()
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[1])
	quit()
