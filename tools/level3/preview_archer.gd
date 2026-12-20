extends SceneTree
## Bilder vom Bogenschützen (Meshy) mit Bogen: Schuss-Animation zu mehreren Zeitpunkten,
## von der Seite und von vorn. Zum Einstellen von BOW_OFFSET/BOW_ROTATION und SHOOT_RELEASE.
## xvfb-run godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility \
##   --script res://tools/level3/preview_archer.gd -- <ordner> [animation] [zeiten,...]

var out := "/tmp/archer"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	var anim_name := args[1] if args.size() > 1 else "Shoot"
	var times: Array = []
	for t in (args[2] if args.size() > 2 else "0,0.5,1,1.5,2,2.5,3,4").split(","):
		times.append(float(t))
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(640, 720)
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.6, 0.65)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.7)
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	world.add_child(sun)
	var archer := Node3D.new()
	archer.set_script(load("res://scripts/tree_archer.gd"))
	archer.name = "Schuetze"
	world.add_child(archer)
	archer.set_physics_process(false)
	await process_frame
	var anim := archer.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var full: StringName = archer.call("_anim_name", StringName(anim_name))
	var cam := Camera3D.new()
	cam.fov = 40
	world.add_child(cam)
	for t: float in times:
		anim.play(full)
		anim.seek(t, true)
		anim.pause()
		for view in [["seite", Vector3(4.2, 1.2, 0.0)], ["vorn", Vector3(0.6, 1.3, 4.2)]]:
			cam.global_position = view[1]
			cam.look_at(Vector3(0, 1.0, 0))
			cam.make_current()
			for i in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out.path_join("%s_%s_%.1f.png" % [anim_name, view[0], t]))
	quit()
