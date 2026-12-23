extends SceneTree
## Mit dem Rücken zur Wand rutscht die Kamera in den Kopf: Dann muss die Figur ausgeblendet sein.
## Danach Treibsand in der Höhlenfabrik: sofort schwarz, Leo taucht nicht wieder auf.
## Aufruf: godot --headless --fixed-fps 60 --path . -s res://tools/test_camera_wall.gd [-- <bilderordner>]

var failures := 0
var folder := ""


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame


func _shot(name: String) -> void:
	if folder == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [folder, name])


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		folder = args[0]
	var state := root.get_node("GameState")
	state.reset()
	state.set_flag("james_refused")
	change_scene_to_file("res://scenes/switch_chamber.tscn")
	await _frames(20)
	var level: Node = current_scene
	level._set_traps(false)
	level.stage = "free"
	var player: CharacterBody3D = level.player
	var pivot := player.get_node("CameraPivot") as Node3D
	var fade := player.get_node("KameraNah")
	var body := player.visuals.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var near := 0
	var bad := 0
	# An allen vier Kammerwänden und im Gang, die Kamera ringsum gedreht.
	for spot: Vector3 in [Vector3(11.5, 0.05, -95), Vector3(-11.5, 0.05, -95), Vector3(6, 0.05, -72.5),
			Vector3(1.8, 0.05, -30), Vector3(-1.8, 0.05, -30)]:
		player.global_position = spot
		for i in 12:
			pivot.global_rotation = Vector3(0, i * TAU / 12, 0)
			await _frames(5)   # bis Federarm und Blende zur Ruhe gekommen sind
			var camera := root.get_camera_3d()
			var distance := camera.global_position.distance_to(player.spring_arm_3d.global_position)
			if distance < 0.8:
				near += 1
				if near % 3 == 1:
					await _shot("nah_%02d" % near)
				if body.transparency < 0.99:
					bad += 1
			elif distance > 1.0 and body.transparency > 0.01:
				bad += 1
	check(near >= 5, "Kamera kommt an den Wänden nahe heran (%d Stellungen)" % near)
	check(bad == 0, "Figur nur dann ausgeblendet (%d falsch)" % bad)
	player.global_position = Vector3(0, 0.05, -90)
	pivot.global_rotation = Vector3.ZERO
	await _frames(20)
	check(fade.fade == 0.0 and body.transparency == 0.0, "Mitten im Raum ist die Figur ganz da")

	# Treibsand
	state.reset()
	change_scene_to_file("res://scenes/cave_factory.tscn")
	await _frames(20)
	level = current_scene
	player = level.player
	player.global_position = Vector3(4, 0.4, -70)
	var sand: Area3D = level.get_node("TreibsandFoerderhalle")
	var lives: int = state.lives
	for i in 300:
		if sand._dead:
			break
		await _frames(1)
	check(sand._dead and state.lives == lives - 1, "Treibsand kostet ein Leben")
	var deepest: float = sand._visuals.position.y
	var rose := false
	var black_after := -1
	for i in 60:
		await _frames(1)
		if current_scene != level or not is_instance_valid(sand):
			break
		rose = rose or sand._visuals.position.y > deepest + 0.001
		deepest = minf(deepest, sand._visuals.position.y)
		if i == 8:
			await _shot("sand")
		if black_after < 0 and state._blackout.visible and state._blackout.color.a > 0.99:
			black_after = i + 1
	check(not rose, "Leo taucht nach dem Tod nicht wieder auf")
	check(black_after > 0 and black_after <= 20, "Bild ist nach %d Bildern schwarz" % black_after)
	await _frames(90)
	check(current_scene != null and not state._blackout.visible, "Danach neu geladen und wieder sichtbar")
	print("CAMERA WALL TEST FAILURES: ", failures)
	quit(1 if failures else 0)
