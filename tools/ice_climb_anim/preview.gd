extends SceneTree
## Bilder einer übertragenen Animation am Spielermodell (Seite und hinten).
## Aufruf (mit Fenster): godot --path . --script res://tools/ice_climb_anim/preview.gd -- <anim.res> <ausgabe.png> [bilder]

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	root.size = Vector2i(400, 500)
	var anim := load(args[0]) as Animation
	var count := int(args[2]) if args.size() > 2 else 6
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.75, 0.82, 0.9)
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.6
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	world.add_child(sun)
	var model := (load("res://assets/character/Meshy_AI_Adventure_Scout_All_Animations(1).glb") as PackedScene).instantiate()
	world.add_child(model)
	var wall := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(3, 4, 0.2)
	wall.mesh = box
	wall.position = Vector3(0, 1.5, 0.55)
	world.add_child(wall)
	var player: AnimationPlayer = model.get_node("AnimationPlayer")
	var lib := AnimationLibrary.new()
	lib.add_animation("a", anim)
	player.add_animation_library("x", lib)
	player.play("x/a")
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.make_current()
	var shots: Array[Image] = []
	for view in [Vector3(3.2, 1.2, 0.3), Vector3(0.4, 1.4, -3.2)]:
		for k in count:
			player.seek(anim.length * float(k) / float(count), true)
			cam.global_position = view
			cam.look_at(Vector3(0, 1.1, 0.2))
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			shots.append(root.get_texture().get_image())
	var w := shots[0].get_width()
	var h := shots[0].get_height()
	var sheet := Image.create(w * count, h * 2, false, shots[0].get_format())
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(0, 0, w, h), Vector2i((i % count) * w, (i / count) * h))
	sheet.save_png(args[1])
	quit()
