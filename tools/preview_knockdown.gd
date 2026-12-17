extends SceneTree
## Bildfolge: Jaguar erwischt den Spieler, er fällt um und steht wieder auf (Level 1).
## Aufruf (mit Fenster): godot --path . --script res://tools/preview_knockdown.gd -- <ausgabe.png>

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(640, 400)
	var state := root.get_node("GameState")
	state.clear_checkpoint()
	var scene: Node3D = load("res://scenes/level_1.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	var jaguar := scene.get_node("Umgebung/JaguarRevier/Spiel/Jaguar") as CharacterBody3D
	player.global_position = Vector3(64, 0.1, -114)
	jaguar.global_position = Vector3(64, 0.1, -104)
	var cam := Camera3D.new()
	scene.add_child(cam)
	cam.global_position = Vector3(57.5, 1.8, -112)
	cam.look_at(Vector3(64, 0.6, -113))
	cam.fov = 55
	cam.make_current()
	var lives: int = state.lives
	for i in 900:
		await physics_frame
		if state.lives < lives:
			break
	var times := [0.1, 0.4, 0.8, 1.3, 1.9, 2.5, 3.0, 3.6]
	var sheet := Image.create(640 * 4, 400 * 2, false, Image.FORMAT_RGBA8)
	var frames := 0
	var hz := float(Engine.physics_ticks_per_second)
	for n in times.size():
		while frames / hz < times[n]:
			await physics_frame
			frames += 1
		cam.global_position = player.global_position + Vector3(-5.0, 1.6, 2.0)
		cam.look_at(player.global_position + Vector3(0, 0.7, 0))
		state.show_message("")
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i((n % 4) * 640, (n / 4) * 400))
	sheet.save_png(OS.get_cmdline_user_args()[0])
	quit()
