extends SceneTree
## Bilder vom Eiswicht (Level 6): herausgebrochen auf dem Gletscher und beim Ausholen.
## Aufruf: xvfb-run -a godot --path . --script res://tools/preview_ice_wraith.gd -- <ordner>

func _initialize() -> void:
	_run.call_deferred()


func _shot(scene: Node3D, cam_pos: Vector3, look: Vector3, file: String) -> void:
	var cam := Camera3D.new()
	cam.fov = 65.0
	scene.add_child(cam)
	cam.global_position = cam_pos
	cam.look_at(look)
	cam.make_current()
	for k in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(file)
	cam.queue_free()


## Seitenblick auf Eiswicht und Spieler zugleich.
func _side(w: Node3D, player: Node3D) -> Array:
	var mid := (w.global_position + player.global_position) * 0.5
	var line := player.global_position - w.global_position
	line.y = 0.0
	var side := line.normalized().cross(Vector3.UP)
	return [mid + side * 4.8 + Vector3(0, 1.7, 0), mid + Vector3(0, 0.9, 0)]


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var dir := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	var state := root.get_node("GameState")
	state.clear_checkpoint()
	state.lives = 9
	var scene: Node3D = load("res://scenes/level_6.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for bird in scene.get_tree().get_nodes_in_group("snowball_bird"):
		bird.process_mode = Node.PROCESS_MODE_DISABLED
	var player := scene.get_node("Player") as CharacterBody3D
	var w := scene.get_node("Eiswicht1") as CharacterBody3D
	player.global_position = w.global_position + Vector3(3.5, 0.2, 5.5)
	player.visuals.global_rotation.y = PI + 0.6
	for k in 100:
		await physics_frame
	player.set_physics_process(false)
	state.show_message("")
	await _shot(scene, w.global_position + Vector3(4.5, 2.0, 0.5), w.global_position + Vector3(0, 1.1, 1.0), dir + "/eiswicht_geht.png")
	# Ausholen: Warnring füllt sich, Fäuste leuchten
	for k in 400:
		await physics_frame
		if w.state == w.State.WINDUP and w.get("_timer") < 0.45:
			break
	state.show_message("")
	var view := _side(w, player)
	await _shot(scene, view[0], view[1], dir + "/eiswicht_holt_aus.png")
	# Aufschlag mit Druckwelle
	for k in 200:
		await physics_frame
		if w.state == w.State.STRIKE:
			break
	for k in 4:
		await physics_frame
	view = _side(w, player)
	await _shot(scene, view[0], view[1], dir + "/eiswicht_schlag.png")
	# aus Spielersicht: hinter dem Spieler, der vor ihm steht
	for k in 200:
		await physics_frame
		if w.state == w.State.WINDUP and w.get("_timer") < 0.5:
			break
	var back: Vector3 = (player.global_position - w.global_position)
	back.y = 0.0
	back = back.normalized()
	await _shot(scene, player.global_position + back * 3.2 + Vector3(0, 1.9, 0), w.global_position + Vector3(0, 1.0, 0), dir + "/eiswicht_spielersicht.png")
	quit()
