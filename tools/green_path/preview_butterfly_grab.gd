extends SceneTree
## Bildfolge: Der Spieler schleicht an einen Falter heran und greift zu (Grüner Pfad).
## Aufruf (mit Fenster): godot --path . --script res://tools/green_path/preview_butterfly_grab.gd -- <ausgabe.png>

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(640, 400)
	var state := root.get_node("GameState")
	state.clear_checkpoint()
	var scene: Node3D = load("res://scenes/green_path.tscn").instantiate()
	for area in scene.find_children("*", "Area3D", true, false):
		area.collision_mask = 0
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	var falter := scene.get_node("Bluetenpfad/Falter/Falter1") as Node3D
	for i in 10:
		await physics_frame
	falter.set_physics_process(false)   # sitzt still, bis der Spieler steht
	var target := falter.global_position
	player.global_position = Vector3(target.x, 0.05, target.z + 1.4)
	player.velocity = Vector3.ZERO
	player.set("is_sneaking", true)
	player.visuals.global_rotation.y = PI
	var cam := Camera3D.new()
	scene.add_child(cam)
	cam.fov = 45
	cam.make_current()
	for i in 40:
		await physics_frame
	print("Abstand vor dem Greifen: ", Vector2(player.global_position.x - target.x, player.global_position.z - target.z).length())
	falter.call("catch")
	var times := [0.0, 0.2, 0.4, 0.6, 0.9, 1.2, 1.6, 2.2]
	var sheet := Image.create(640 * 4, 400 * 2, false, Image.FORMAT_RGBA8)
	var frames := 0
	var hz := float(Engine.physics_ticks_per_second)
	var center := Vector3(target.x, 0.5, target.z + 0.6)
	for n in times.size():
		while frames / hz < times[n]:
			await physics_frame
			frames += 1
		center = Vector3(player.global_position.x, 0.5, player.global_position.z - 0.3)
		cam.global_position = center + Vector3(-2.6, 0.7, 0.4)
		cam.look_at(center)
		state.show_message("")
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i((n % 4) * 640, (n / 4) * 400))
	sheet.save_png(OS.get_cmdline_user_args()[0])
	quit()
