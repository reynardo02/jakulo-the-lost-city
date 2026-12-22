extends SceneTree
## Bilder von der Kapitän-Cutscene, einer Sprengwand und einer Explosion in Level 5.
## Aufruf (mit Fenster): godot --path . --script res://tools/preview_level_5_scenes.gd -- <ordner>


func _initialize() -> void:
	_run.call_deferred()


func _shot(folder: String, name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/szene_%s.png" % [folder, name])


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if not args.is_empty() else "res://screenshots/_test"
	var state := root.get_node("GameState")
	state.reset()
	var scene: Node3D = load("res://scenes/level_5.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	for body in scene.find_children("Skorpion*", "CharacterBody3D", false, false):
		body.set_physics_process(false)
	for i in 5:
		await process_frame
	player.global_position = Vector3(-1.5, 0.1, -18.5)
	var cut := scene.get_node("KapitaenSzene")
	cut.play()
	var anim := cut.get_node("AnimationPlayer") as AnimationPlayer
	for t in [2.0, 7.0, 15.0, 19.5]:
		anim.seek(t, true)
		await _shot(folder, "kapitaen_%04.1f" % t)
	# Ab der Warnung in Echtzeit, damit Pfeil, Zusammensacken und Schatten (Tweens) laufen
	anim.seek(22.0, true)
	var shots := [22.5, 24.1, 24.6, 25.6, 27.0, 28.6, 31.5]
	for t in shots:
		while anim.current_animation_position < t and cut.is_playing:
			await process_frame
		await _shot(folder, "kapitaen_%04.1f" % t)
	while cut.is_playing:
		await process_frame
	await create_timer(0.3).timeout
	# Sprengwand 1 aus der Höhle, dann eine Explosion davor
	player.set_physics_process(false)
	player.global_position = Vector3(0, 0.05, -23.5)
	player.global_rotation = Vector3(0, PI, 0)
	var pivot := player.get_node("CameraPivot") as Node3D
	pivot.global_rotation = Vector3(0, PI, 0)
	state.show_message("")
	await _shot(folder, "sprengwand")
	state.add_item("dynamite")
	var dyn := root.get_node("Dynamite")
	var wall := scene.get_node("Sprengwand1")
	dyn.explode(wall.get_landing_point(player.global_position))
	await create_timer(0.12).timeout
	await _shot(folder, "explosion")
	await create_timer(1.2).timeout
	await _shot(folder, "nach_explosion")
	quit()
