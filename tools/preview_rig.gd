extends SceneTree
## Bildreihe einer Animation an einem geriggten Modell (zum Prüfen von Rig und Animation).
## Aufruf: xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility \
##   --path . -s res://tools/preview_rig.gd -- <modell.glb> <animation> <bild.png> [bilder=6]
##   [zubehör.tscn knochen] [kamera-gier in grad]
## Die Einzelbilder liegen nebeneinander in einem PNG, Kamera schräg von vorn.


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var path: String = args[0]
	var anim_name := StringName(args[1])
	var out: String = args[2]
	var count := int(args[3]) if args.size() > 3 else 6
	await process_frame   # erst dann gibt es die Autoloads
	DisplayServer.window_set_size(Vector2i(480, 640))
	root.size = Vector2i(480, 640)

	var world := Node3D.new()
	root.add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.62, 0.7)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.8, 0.85)
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.6, 0.0)
	world.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(8, 8)
	floor_mesh.mesh = plane
	world.add_child(floor_mesh)

	var model := (load(path) as PackedScene).instantiate() as Node3D
	world.add_child(model)
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if args.size() > 5:
		var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
		var attach := BoneAttachment3D.new()
		attach.bone_name = args[5]
		skeleton.add_child(attach)
		attach.add_child((load(args[4]) as PackedScene).instantiate())
	var yaw := deg_to_rad(float(args[6])) if args.size() > 6 else 0.0
	for layer in root.get_node("GameState").find_children("*", "CanvasLayer", false, false):
		(layer as CanvasLayer).visible = false   # HUD aus
	var cam := Camera3D.new()
	cam.fov = 40.0
	world.add_child(cam)
	cam.position = Vector3(2.6, 1.6, 4.6).rotated(Vector3.UP, yaw)
	cam.look_at(Vector3(0, 1.0, 0))
	cam.make_current()

	var length := player.get_animation(anim_name).length
	var sheet := Image.create(480 * count, 640, false, Image.FORMAT_RGBA8)
	for i in count:
		player.play(anim_name)
		player.seek(length * float(i) / float(maxi(count - 1, 1)), true)
		player.pause()
		await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(480, 640)
		sheet.blit_rect(img, Rect2i(0, 0, 480, 640), Vector2i(480 * i, 0))
	sheet.save_png(out)
	print("gespeichert ", out, " (", length, " s)")
	quit()
