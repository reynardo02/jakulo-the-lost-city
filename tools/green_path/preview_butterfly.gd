extends SceneTree
## Nahaufnahme des Meshy-Falters (scripts/butterfly.gd) mit Flügelschlag.
##   xvfb-run godot --path . --script res://tools/green_path/preview_butterfly.gd -- <ordner>

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(960, 540)
	var out := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var scene := Node3D.new()
	root.add_child(scene)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.35, 0.5, 0.3)
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.7)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	scene.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.5, 0)
	scene.add_child(sun)
	var b := Node3D.new()
	b.set_script(load("res://scripts/butterfly.gd"))
	b.set("butterfly_id", "vorschau")
	scene.add_child(b)
	b.set_physics_process(false)
	var cam := Camera3D.new()
	scene.add_child(cam)
	cam.fov = 40
	var k := 0
	for shot in [[Vector3(0.0, 0.55, 0.25), 0.2], [Vector3(0.35, 0.25, 0.35), 0.9], [Vector3(0.0, 0.08, 0.5), 1.3]]:
		b.global_position = Vector3.ZERO
		b.rotation = Vector3.ZERO
		cam.global_position = shot[0]
		cam.look_at(Vector3.ZERO)
		var wl := b.get("_wing_l") as Node3D
		var wr := b.get("_wing_r") as Node3D
		var sign: float = b.get("_flap_sign")
		wl.rotation.z = shot[1] * sign
		wr.rotation.z = -shot[1] * sign
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("falter_%d.png" % k))
		k += 1
	quit()
