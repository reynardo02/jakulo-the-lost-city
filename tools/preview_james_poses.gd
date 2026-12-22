extends SceneTree
## Bilder von James in der Schaltkammer: stehen, Knüppel hoch, zugeschlagen, Sand werfen.
## Aufruf: xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility --path . -s res://tools/preview_james_poses.gd -- <ordner>

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "/tmp"
	root.size = Vector2i(900, 600)
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.2, 0.22, 0.25)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.7)
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.6, 0)
	world.add_child(sun)
	var james := preload("res://scripts/act2/james_npc.gd").new()
	world.add_child(james)
	james.club.visible = true
	var cam := Camera3D.new()
	world.add_child(cam)
	for view in [["vorn", Vector3(2.2, 1.4, 3.2)], ["seite", Vector3(-3.6, 1.3, 0.4)]]:
		cam.position = view[1]
		cam.look_at(Vector3(0, 1.1, 0))
		var poses := [[0, "steht"], [1, "hoch"], [2, "schlag"], [3, "sand"]]
		for p in poses:
			james.pose(p[0], 0.0)
			for i in 20:
				await process_frame
			var img := root.get_texture().get_image()
			img.save_png("%s/james_%s_%s.png" % [out, view[0], p[1]])
	quit()
