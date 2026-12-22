extends SceneTree
## Bild eines Levels aus einer frei gewählten Kamera (für die hohen Vorsprünge).
## Aufruf: xvfb-run godot --path . --script res://tools/ledges/preview_spot.gd -- <level.tscn> <datei.png> cx cy cz tx ty tz [fov]
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	root.size = Vector2i(1280, 720)
	root.get_node("GameState").clear_checkpoint()
	var scene: Node3D = load(a[0]).instantiate()
	for area in scene.find_children("*", "Area3D", true, false):
		area.collision_mask = 0
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node_or_null("Player") as Node3D
	if player:
		player.process_mode = Node.PROCESS_MODE_DISABLED
		player.global_position = Vector3(float(a[5]), float(a[6]), float(a[7])) + Vector3(0, 0, 0)
	var cam := Camera3D.new()
	cam.fov = float(a[8]) if a.size() > 8 else 70.0
	cam.far = 400
	scene.add_child(cam)
	cam.global_position = Vector3(float(a[2]), float(a[3]), float(a[4]))
	cam.look_at(Vector3(float(a[5]), float(a[6]), float(a[7])))
	cam.make_current()
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[1])
	quit()
