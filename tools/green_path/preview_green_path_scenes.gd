extends SceneTree
## Bilder aus den Szenen des Grünen Pfads: Baros Sturz, die Prinzessin, das Schild am Spieler.
##   xvfb-run godot --path . --script res://tools/green_path/preview_green_path_scenes.gd -- <ordner>

var _out := ""
var _state: Node


func _initialize() -> void:
	_run.call_deferred()


func _shot(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(file_name))


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_out)
	_state = root.get_node("GameState")
	_state.clear_checkpoint()
	_state.set_flag("gp_baro_met")
	_state.set_flag("gp_baro_island")
	var scene: Node3D = load("res://scenes/green_path.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.global_position = Vector3(2.0, 0.3, -67.5)
	for k in 10:
		await physics_frame
	var baro := scene.get_node("Baro") as Node3D
	baro.call("place", scene.get_node("BaroPlaetze/InselB").global_position, player.global_position)
	var flop := scene.get_node("Cutscenes/BaroSturz")
	flop.call("play")
	for entry in [[1.0, "10_baro_prahlt.png"], [2.0, "11_baro_springt.png"], [1.6, "12_baro_im_wasser.png"], [3.0, "13_baro_nass.png"]]:
		await create_timer(entry[0]).timeout
		await _shot(entry[1])
	await create_timer(5.0).timeout

	# Prinzessin beim Auftrag
	player.global_position = Vector3(0, 0.3, -147.5)
	for k in 5:
		await physics_frame
	scene.get_node("Prinzessin/Sprechen").emit_signal("talked")
	await create_timer(9.0).timeout
	await _shot("14_prinzessin_auftrag.png")
	await create_timer(9.0).timeout

	# Schild: ohne Blocken nicht zu sehen, beim Blocken am linken Arm
	_state.add_item("shield")
	player.global_position = Vector3(0, 0.1, -120)
	var cam := Camera3D.new()
	scene.add_child(cam)
	for k in 10:
		await physics_frame
	var fwd: Vector3 = player.call("get_visual_forward")
	cam.global_position = player.global_position - fwd * 2.6 + Vector3(1.2, 1.7, 0)
	cam.look_at(player.global_position + Vector3(0, 1.1, 0))
	cam.make_current()
	for k in 5:
		await process_frame
	await _shot("15_ohne_schild.png")
	cam.global_position = player.global_position + fwd * 2.6 + Vector3(1.0, 1.5, 0)
	cam.look_at(player.global_position + Vector3(0, 1.1, 0))
	Input.action_press("block")
	for k in 20:
		await physics_frame
	await _shot("16_schild_vorn.png")
	Input.action_release("block")
	quit()
