extends SceneTree
## Draufsicht auf Level 6 (orthografisch, ohne Nebel), um Lücken in den Felswänden zu finden.
## Aufruf (mit Fenster): godot --path . --script res://tools/preview_level_6_top.gd -- <datei.png>
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	root.size = Vector2i(700, 1800)
	var scene: Node3D = load("res://scenes/level_6.tscn").instantiate()
	root.add_child(scene)
	scene.get_node("PassWetter").queue_free()
	for n in scene.find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).visibility_range_end = 0.0
	var we := scene.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment
	we.environment.fog_enabled = false
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 126.0
	cam.far = 200
	scene.add_child(cam)
	cam.global_position = Vector3(0, 60, -51)
	cam.global_rotation = Vector3(-PI / 2, 0, 0)
	cam.make_current()
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
