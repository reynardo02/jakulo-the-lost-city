extends SceneTree
## Bilder vom Tritt gegen den Eiswicht, vom gebrochenen Panzer, vom Eiszapfen-Wurf und vom Sturz.
## Aufruf: xvfb-run -a godot --path . --script res://tools/preview_ice_wraith_kick.gd -- <ordner>

var _dir := "/tmp"
var _cam: Camera3D
var _n := 0


func _initialize() -> void:
	_run.call_deferred()


func _snap(label: String) -> void:
	root.get_node("GameState").show_message("")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%02d_%s.png" % [_dir, _n, label])
	_n += 1


func _side(a: Vector3, b: Vector3, dist := 4.2, height := 1.5) -> void:
	var mid := (a + b) * 0.5
	var line := b - a
	line.y = 0.0
	var side := line.normalized().cross(Vector3.UP)
	# auf die Seite zur Passmitte (x = 0), nicht in die Felswand
	if absf((mid + side * dist).x) > absf((mid - side * dist).x):
		side = -side
	_cam.global_position = mid + side * dist + Vector3(0, height, 0)
	_cam.look_at(mid + Vector3(0, 0.9, 0))


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _run() -> void:
	root.size = Vector2i(800, 500)
	if OS.get_cmdline_user_args().size() > 0:
		_dir = OS.get_cmdline_user_args()[0]
	var gs := root.get_node("GameState")
	gs.clear_checkpoint()
	gs.lives = 99
	var scene: Node3D = load("res://scenes/level_6.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for bird in scene.get_tree().get_nodes_in_group("snowball_bird"):
		bird.process_mode = Node.PROCESS_MODE_DISABLED
	_cam = Camera3D.new()
	_cam.fov = 60.0
	scene.add_child(_cam)
	_cam.make_current()
	var player := scene.get_node("Player") as CharacterBody3D
	var kick := player.get_node("Tritt")
	# Tritt
	var w := scene.get_node("Eiswicht1") as CharacterBody3D
	player.global_position = w.global_position + Vector3(0, 0.1, 6)
	await _wait(0.2)
	w.emerge()
	await _wait(1.2)
	w.set_physics_process(false)
	w.velocity = Vector3.ZERO
	player.global_position = w.global_position + Vector3(0.0, 0.1, 1.35)
	await _wait(0.6)
	_side(w.global_position, player.global_position)
	kick.start_kick()
	await _wait(kick.IMPACT - 0.3)
	await _snap("tritt_holt_aus")
	await _wait(0.3)
	await _snap("tritt_trifft")
	w.set_physics_process(true)
	await _wait(0.3)
	await _snap("eiswicht_taumelt")
	await _wait(kick.KICK_TIME - kick.IMPACT)
	w.set_physics_process(false)
	kick.start_kick()
	await _wait(kick.IMPACT + 0.1)
	w.set_physics_process(false)
	player.global_position += Vector3(0, 0, 2.0)
	await _wait(0.4)
	var fwd: Vector3 = w.call("_forward")
	_cam.global_position = w.global_position + fwd * 2.4 + fwd.cross(Vector3.UP) * 1.2 + Vector3(0, 1.5, 0)
	_cam.look_at(w.global_position + Vector3(0, 1.1, 0))
	await _snap("kern_leuchtet")
	# Sturz
	_side(w.global_position, player.global_position)
	w.set_physics_process(true)
	w.kick_hit(player.global_position)
	await _wait(0.5)
	await _snap("sturz")
	await _wait(0.65)
	await _snap("zerspringt")
	# Eiszapfen-Wurf
	var w3 := scene.get_node("Eiswicht3") as CharacterBody3D
	scene.get_node("Eiswicht4").process_mode = Node.PROCESS_MODE_DISABLED
	player.global_position = w3.global_position + Vector3(0, 0.1, 6.5)
	await _wait(0.2)
	w3.emerge()
	w3.set("_throw_cool", 1.0)
	player.set_physics_process(false)
	for i in 400:
		await physics_frame
		if w3.state == w3.State.THROW:
			break
	_side(w3.global_position, player.global_position, 6.5, 2.2)
	await _wait(0.45)
	await _snap("wurf_ring")
	for i in 200:
		await physics_frame
		if w3.get("_released"):
			break
	await _wait(0.3)
	await _snap("eiszapfen_fliegt")
	quit()
