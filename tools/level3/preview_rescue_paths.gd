extends SceneTree
## Bilder von Baros Käfig, dem geheimen Pfad und dem Gaspfad in Level 3.
## xvfb-run godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility \
##   --script res://tools/level3/preview_rescue_paths.gd -- <ordner>

var out := "/tmp"


func _initialize() -> void:
	_run.call_deferred()


func _shot(level: Node3D, file: String, from: Vector3, to: Vector3, fov := 60.0, wait := 20) -> void:
	var cam := Camera3D.new()
	cam.fov = fov
	cam.far = 400
	level.add_child(cam)
	cam.global_position = from
	cam.look_at(to)
	cam.make_current()
	for i in wait:
		await process_frame
	root.get_node("GameState").show_message("")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(file))
	cam.queue_free()


func _load(flags: Array, visit := 0) -> Node3D:
	var state := root.get_node("GameState")
	state.reset()
	state.clear_checkpoint()
	for f in flags:
		state.set_flag(f)
	var level: Node3D = load("res://scenes/level_3.tscn").instantiate()
	if visit > 0:
		level.get_node("Ablauf").set("debug_visit", visit)
	for area in level.find_children("*", "Area3D", true, false):
		area.collision_mask = 0
	root.add_child(level)
	current_scene = level
	for i in 6:
		await physics_frame
	var player := level.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	player.global_position = Vector3(0, -30, 0)
	return level


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)

	# 1. Baro im Käfig in der Krone
	var level := await _load(["l3_flood_stopped"])
	(level.get_node("Wasser") as Node).call("drain_now")
	await _shot(level, "01_kaefig.png", Vector3(-2.6, 19.9, -121.4), Vector3(4.4, 18.9, -125.6), 55.0)
	await _shot(level, "01b_lichtung_waende.png", Vector3(8.0, 3.0, -112.0), Vector3(-22.0, 3.0, -128.0), 60.0)
	# 2. Ranken in der linken Felswand, Baro wartet davor
	await _shot(level, "02_ranken.png", Vector3(-13.0, 2.0, -133.4), Vector3(-22.4, 1.8, -132.4), 60.0)
	level.free()

	level = await _load(["l3_flood_stopped", "l3_baro_freed"])
	(level.get_node("Wasser") as Node).call("drain_now")
	await _shot(level, "03_baro_an_den_ranken.png", Vector3(-12.5, 2.2, -137.0), Vector3(-20.0, 1.0, -131.5), 55.0)
	level.free()

	# 3. Geheimer Pfad offen: Gang A mit Falle, Pfeil im Flug
	level = await _load(["l3_flood_stopped", "l3_baro_freed", "l3_secret_open"])
	(level.get_node("Wasser") as Node).call("drain_now")
	# Pfeile von Hand abschießen (der Spieler steht außerhalb)
	for t in level.get_node("Ausbau/GeheimerPfad/Fallen").get_children():
		t.set("active", false)
	var trap := level.get_node("Ausbau/GeheimerPfad/Fallen/FalleA")
	var player := level.get_node("Player") as Node3D
	player.global_position = Vector3(-30.0, 0.0, -132.4)   # Ziel der Pfeile
	trap.call("_shoot")
	for i in 40:
		await physics_frame
	trap.call("_shoot")
	for i in 20:
		await physics_frame
	player.global_position = Vector3(0, -30, 0)
	await _shot(level, "04_gang_a.png", Vector3(-24.0, 2.6, -131.2), Vector3(-44.0, 1.2, -132.4), 60.0, 1)
	var d: Dictionary = trap.get("_darts")[0] if not (trap.get("_darts") as Array).is_empty() else {}
	if not d.is_empty():
		var dn := d.node as Node3D
		await _shot(level, "04b_pfeil_nah.png", dn.global_position + Vector3(0.2, 0.25, 0.7), dn.global_position, 40.0, 1)
	await _shot(level, "05_falle_nah.png", Vector3(-41.0, 1.8, -131.0), Vector3(-45.2, 1.4, -132.4), 55.0)
	await _shot(level, "06_gang_b.png", Vector3(-44.0, 2.6, -136.0), Vector3(-44.0, 1.2, -153.6), 60.0)
	await _shot(level, "07_portal_baro.png", Vector3(-60.0, 2.4, -154.4), Vector3(-64.0, 1.4, -147.4), 60.0)
	# 4. Gaspfad
	await _shot(level, "08_gaspfad.png", Vector3(14.0, 2.8, -142.5), Vector3(30.0, 1.2, -146.2), 60.0, 40)
	await _shot(level, "09_grotte.png", Vector3(41.0, 2.6, -146.2), Vector3(54.0, 0.6, -146.2), 60.0, 40)
	# 5. Draufsicht
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 70.0
	cam.far = 300
	level.add_child(cam)
	cam.global_position = Vector3(-5, 120, -140)
	cam.global_rotation = Vector3(-PI / 2, 0, 0)
	for n in level.find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).visibility_range_end = 0.0
	for we in level.find_children("*", "WorldEnvironment", true, false):
		(we as WorldEnvironment).environment.fog_enabled = false
	cam.make_current()
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join("10_draufsicht.png"))
	level.free()

	# 6. Baumfuß: erster Besuch ohne, zweiter Besuch mit Höhleneingang
	level = await _load(["l3_flood_stopped", "l3_baro_freed"], 1)
	(level.get_node("Wasser") as Node).call("drain_now")
	await _shot(level, "11_baumfuss_besuch1.png", Vector3(3.0, 2.5, -146.0), Vector3(0.0, 1.5, -134.0), 60.0)
	level.free()
	level = await _load(["l3_flood_stopped", "l3_baro_freed"], 2)
	(level.get_node("Wasser") as Node).call("drain_now")
	await _shot(level, "12_baumfuss_besuch2.png", Vector3(3.0, 2.5, -146.0), Vector3(0.0, 1.5, -134.0), 60.0)
	level.free()
	quit()
