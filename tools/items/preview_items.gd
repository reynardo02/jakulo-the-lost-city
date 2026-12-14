extends SceneTree
## Studiobild der Meshy-Gegenstände (Brunnen, Fackel, Schlinge, Dynamit) in Spielgröße.
## Aufruf: xvfb-run godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility
##         --script res://tools/items/preview_items.gd -- <datei.png>


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1600, 900)
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "screenshots/items.png"
	var scene := Node3D.new()
	root.add_child(scene)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.32, 0.36, 0.42)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.75, 0.8)
	env.environment.ambient_light_energy = 0.6
	scene.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.shadow_enabled = true
	scene.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20, 20)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.4, 0.33)
	plane.material = mat
	ground.mesh = plane
	scene.add_child(ground)
	_add(scene, "res://scenes/brunnen.tscn", Vector3(-1.4, 0, 0), 1.0, 20.0)
	_add(scene, "res://scenes/props/fackel.tscn", Vector3(0.45, 0, 0.2), 1.0, 0.0)
	_add(scene, "res://scenes/props/schlinge.tscn", Vector3(1.3, 0.55, 0.2), 0.368, -20.0)
	_add(scene, "res://scenes/props/dynamite.tscn", Vector3(2.1, 0, 0.4), 1.0, 20.0)
	_add(scene, "res://scenes/props/dynamite.tscn", Vector3(2.5, 0, 0.6), 2.5, -30.0)
	var cam := Camera3D.new()
	scene.add_child(cam)
	cam.position = Vector3(0.4, 1.5, 4.2)
	cam.look_at(Vector3(0.4, 0.6, 0))
	cam.current = true
	for k in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	quit()


func _add(parent: Node3D, path: String, pos: Vector3, s: float, yaw: float) -> void:
	var node := (load(path) as PackedScene).instantiate() as Node3D
	parent.add_child(node)
	node.position = pos
	node.scale = Vector3.ONE * s
	node.rotation_degrees.y = yaw
