extends SceneTree
## Bilder: leuchtende Pfeile im geheimen Pfad, Level 3 mit und ohne Regen.
## xvfb-run godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility \
##   --script res://tools/level3/preview_darts_rain.gd -- <ordner>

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


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	var state := root.get_node("GameState")
	state.reset()
	state.clear_checkpoint()
	for f in ["l3_flood_stopped", "l3_baro_freed", "l3_secret_open"]:
		state.set_flag(f)
	var level: Node3D = load("res://scenes/level_3.tscn").instantiate()
	for area in level.find_children("*", "Area3D", true, false):
		area.collision_mask = 0
	root.add_child(level)
	current_scene = level
	for i in 6:
		await physics_frame
	(level.get_node("Wasser") as Node).call("drain_now")
	var player := level.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	player.global_position = Vector3(0, -30, 0)

	# Regen (noch an) über der Lichtung
	await _shot(level, "01_regen_an.png", Vector3(6.0, 3.0, -112.0), Vector3(-8.0, 3.0, -128.0), 60.0, 30)
	level.get_node("Regen").call("stop", 0.0)
	await _shot(level, "02_regen_aus.png", Vector3(6.0, 3.0, -112.0), Vector3(-8.0, 3.0, -128.0), 60.0, 30)

	# Pfeile im Gang A
	for t in level.get_node("Ausbau/GeheimerPfad/Fallen").get_children():
		t.set("active", false)
	var trap := level.get_node("Ausbau/GeheimerPfad/Fallen/FalleA")
	player.global_position = Vector3(-30.0, 0.0, -132.4)
	trap.call("_shoot")
	for i in 40:
		await physics_frame
	trap.call("_shoot")
	for i in 22:
		await physics_frame
	player.global_position = Vector3(0, -30, 0)
	await _shot(level, "03_gang_a_pfeile.png", Vector3(-24.0, 2.6, -131.2), Vector3(-44.0, 1.2, -132.4), 60.0, 1)
	var darts := trap.get("_darts") as Array
	if not darts.is_empty():
		var dn := (darts[darts.size() - 1] as Dictionary).node as Node3D
		await _shot(level, "04_pfeil_nah.png", dn.global_position + (trap as Node3D).global_basis.x * 1.4 + Vector3.UP * 0.3 + (trap as Node3D).global_basis.z * 0.6, dn.global_position, 45.0, 1)
	# Vorwarnung: Maul glüht
	trap.set_physics_process(false)
	trap.call("_set_warning", 1.0)
	await _shot(level, "05_vorwarnung.png", Vector3(-40.5, 1.7, -132.0), Vector3(-45.2, 1.4, -132.4), 55.0, 5)
	quit()
