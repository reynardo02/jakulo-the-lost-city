extends SceneTree
## Bilder von der Rückkehr zum großen Baum: Bogenschütze spannt, Spieler blockt mit Schild,
## Schützen oben im Baum, Tritt, besiegter Schütze, Schütze im Wipfel am Hebel.
## xvfb-run godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility \
##   --script res://tools/level3/preview_tree_return.gd -- <ordner>

var out := "/tmp/tree_return"
var level: Node3D
var player: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _shot(file: String, from: Vector3, to: Vector3, fov := 55.0, wait := 4) -> void:
	var cam := Camera3D.new()
	cam.fov = fov
	cam.far = 400
	level.add_child(cam)
	cam.global_position = from
	cam.look_at(to)
	cam.make_current()
	# Software-Rendering ist langsam: ohne Pause liefen zwischen zwei Bildern viele Physikschritte.
	Engine.time_scale = 0.0
	for i in wait:
		await process_frame
	root.get_node("GameState").show_message("")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(file))
	Engine.time_scale = 1.0
	cam.queue_free()


## Kamera seitlich zur Linie Spieler–Schütze, damit man beide sieht.
func _side(a: Vector3, b: Vector3, dist := 4.5, up := 1.4) -> Array:
	var mid := (a + b) * 0.5
	var perp := Vector3.UP.cross(b - a).normalized()
	return [mid + perp * dist + Vector3.UP * up, mid + Vector3.UP * 0.9]


func _face(node: Node3D, target: Vector3) -> void:
	var flat := target - node.global_position
	node.get_node("visuals").global_rotation.y = atan2(flat.x, flat.z)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	var state := root.get_node("GameState")
	state.reset()
	state.clear_checkpoint()
	state.add_item(state.SHIELD_ITEM)
	level = load("res://scenes/level_3_return.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	for i in 10:
		await physics_frame
	player = level.get_node("Player") as CharacterBody3D
	level.get_node("Regen").call("stop", 0.0)
	var archers := level.get_node("Rueckkehr/Bogenschuetzen")
	for a in archers.get_children():
		a.set_physics_process(false)

	# 0) Sonne über dem Baum, die Wache ruft auf der Lichtung
	await _shot("00_sonne.png", Vector3(6.0, 4.0, -92.0), Vector3(0.0, 9.0, -128.0), 60.0, 8)
	player.global_position = Vector3(0, 0.3, -101)
	for i in 10:
		await physics_frame
	player.global_position = Vector3(0, 0.3, -106)
	var shout: Node = null
	for i in 60:
		await physics_frame
		shout = level.get_node_or_null("WacheRuft")
		if shout:
			break
	for i in 30:
		await physics_frame
	Engine.time_scale = 0.0
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join("00_wache_ruft.png"))
	Engine.time_scale = 1.0
	if shout:
		(shout.get_node("AnimationPlayer") as AnimationPlayer).stop()
		shout.call("_end")
	for i in 10:
		await physics_frame

	# 1) Sumpf: Schütze spannt, Spieler hält den Schild hoch
	var a1 := archers.get_node("SumpfSchuetze1") as Node3D
	for a in archers.get_children():
		a.set_physics_process(a == a1)
	player.global_position = Vector3(2.0, 0.1, -26.0)
	for i in 20:
		await physics_frame
	Input.action_press("block")
	for i in 400:
		_face(player, a1.global_position)
		await physics_frame
		if a1.get("_drawing") and float(a1.get("_draw_left")) < 0.25:
			break
	var view := _side(player.global_position, a1.global_position, 6.5)
	await _shot("01_sumpf_spannt.png", view[0], view[1])
	for i in 40:
		_face(player, a1.global_position)
		await physics_frame
		if not (a1.get("_arrows") as Array).is_empty():
			var arrow := (a1.get("_arrows") as Array)[0].node as Node3D
			if arrow.global_position.distance_to(player.global_position) < 4.0:
				break
	await _shot("02_pfeil_auf_schild.png", view[0], view[1])
	Input.action_release("block")
	for i in 30:
		await physics_frame

	# 2) Tritt
	a1.set_physics_process(false)
	player.global_position = a1.global_position + (Vector3(2.0, 0, -26.0) - a1.global_position).normalized() * 1.6 + Vector3.UP * 0.1
	for i in 40:
		await physics_frame
	a1.set_physics_process(true)
	player.get_node("Tritt").call("start_kick")
	for i in 14:
		await physics_frame
	view = _side(player.global_position, a1.global_position, 4.0, 1.0)
	await _shot("03_tritt.png", view[0], view[1], 50.0, 1)
	for i in 120:
		await physics_frame
	await _shot("04_bewusstlos.png", a1.global_position + Vector3(0.5, 3.2, 2.5), a1.global_position + Vector3(0, 0.2, 0), 50.0)

	# Randnebel: Blick von der Krone und vom Sumpf nach außen
	player.global_position = Vector3(0, -30, 0)
	await _shot("08_randnebel_krone.png", Vector3(1.0, 19.5, -125.0), Vector3(30.0, 8.0, -95.0), 70.0, 8)
	await _shot("09_randnebel_sumpf.png", Vector3(0.0, 2.0, -60.0), Vector3(-40.0, 2.0, -40.0), 70.0, 8)

	# 3) Schützen oben im Baum (vom Baumfuß aus)
	player.global_position = Vector3(0, -30, 0)
	player.set_physics_process(false)
	for a in archers.get_children():
		a.set_physics_process(false)
	(level.get_node("Wasser") as Node).call("drain_now")
	await _shot("05_baum_schuetzen.png", Vector3(-6.0, 4.0, -112.0), Vector3(0.0, 11.0, -129.0), 60.0, 8)
	await _shot("06_ast_schuetze.png", Vector3(-9.0, 9.5, -122.0), Vector3(-2.5, 8.0, -128.5), 45.0)
	await _shot("07_wipfel_hebel.png", Vector3(-4.5, 20.0, -121.0), Vector3(0.8, 18.6, -127.0), 55.0)
	quit()
