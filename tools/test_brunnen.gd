extends SceneTree
## Sprung in den Brunnen füllt alle Leben auf: in jedem Level mit Brunnen mit echter Sprungtaste.
## Aufruf: godot --headless --fixed-fps 60 --path . -s res://tools/test_brunnen.gd -- level_4
## (ohne Angabe: alle; mit "bild" als letztem Wort und Vulkan: Bilder nach user://brunnen_*.png)

const LEVELS := ["level_2", "level_4", "level_5", "cave_factory", "level_6", "level_7", "level_8", "level_9"]

var failures := 0
var state: Node


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures += 1


func _run() -> void:
	state = root.get_node("GameState")
	var args := OS.get_cmdline_user_args()
	for level: String in LEVELS:
		if args.is_empty() or level in args:
			await _level(level, "bild" in args)
	print("BRUNNEN TEST FAILURES: ", failures)
	quit(1 if failures else 0)


func _level(id: String, picture: bool) -> void:
	state.reset()
	# Begegnung am Tor (Level 7) ist schon vorbei
	for flag in ["villager_freed", "l7_james_gate", "l7_guard_talk", "l7_vista", "l7_golem", "l7_panther"]:
		state.set_flag(flag)
	var level := (load("res://scenes/%s.tscn" % id) as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
	# Wachen (Level 2) und Gegner würden den Spieler sonst mitten im Test erwischen
	for group in ["guards", "ice_wraith", "enemy"]:
		for node in get_nodes_in_group(group):
			node.queue_free()
	for node in level.find_children("*", "", true, false):
		var script := node.get_script() as Script
		if script and script.resource_path.get_file() in ["giant_scorpion.gd", "snowball_bird.gd", "crocodile.gd", "wind_gust.gd", "cave_spider.gd"]:
			node.queue_free()
	var player := get_first_node_in_group("player") as CharacterBody3D
	for i in 400:
		if level.get("in_scene"):
			level.set("skipping", true)
		for node in level.find_children("*", "", true, false) if i % 20 == 5 else []:
			if node.has_signal("finished") and node.has_method("_skip"):
				node.call("_skip")
		await physics_frame
		if i > 40 and player.is_physics_processing():
			break
	check(player.is_physics_processing(), "%s: Spieler ist frei" % id)
	var wells := get_nodes_in_group("brunnen")
	check(wells.size() == 1, "%s: ein Brunnen" % id)
	var well := wells[0] as Node3D
	var baths := [0]
	well.bathed.connect(func() -> void: baths[0] += 1)
	var worked := 0
	var out := 0
	var tried := 0
	for i in 8:
		var side := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0)
		# Nur Seiten mit freiem Stand
		player.global_position = well.global_position + side * 1.75 + Vector3.UP * 0.15
		player.velocity = Vector3.ZERO
		for f in 25:
			await physics_frame
		var stand := player.global_position - well.global_position
		if not player.is_on_floor() or absf(stand.y) > 0.3 or (stand - side * 1.75).slide(Vector3.UP).length() > 0.15:
			continue
		tried += 1
		print("   Start %d: %s" % [i, stand.snapped(Vector3.ONE * 0.01)])
		state.lives = 2
		await _jump(player, -side)
		if picture and worked == 0:
			await _picture(id, well)
		for f in 40:
			await physics_frame
		var in_pool: bool = Vector2(player.global_position.x - well.global_position.x, player.global_position.z - well.global_position.z).length() < 0.6
		if state.lives == state.max_lives and in_pool:
			worked += 1
			for f in 120:
				if player.is_on_floor():
					break
				await physics_frame
			await _jump(player, side)
			for f in 60:
				await physics_frame
			var away := player.global_position - well.global_position
			if Vector2(away.x, away.z).length() > 1.0:
				out += 1
		else:
			print("   Seite %d: Leben %d, Stand %s" % [i, state.lives, (player.global_position - well.global_position).snapped(Vector3.ONE * 0.01)])
	check(tried >= 2, "%s: Brunnen ist erreichbar (%d Seiten)" % [id, tried])
	check(worked == tried, "%s: Hineinspringen füllt alle Leben (%d von %d Seiten)" % [id, worked, tried])
	check(out == worked, "%s: Man kommt wieder heraus (%d von %d)" % [id, out, worked])
	check(baths[0] == worked, "%s: Pro Sprung wirkt es einmal (%d)" % [id, baths[0]])
	state.lives = 1
	player.global_position = well.global_position + Vector3(0, 0.1, 1.6)
	for f in 60:
		await physics_frame
	check(state.lives == 1, "%s: Danebenstehen füllt keine Leben" % id)
	level.queue_free()
	await process_frame
	await process_frame


## Schaut in Richtung `dir`, läuft und springt wie mit Taste.
func _jump(player: CharacterBody3D, dir: Vector3) -> void:
	(player.get_node("CameraPivot") as Node3D).global_rotation = Vector3(0, atan2(dir.x, dir.z), 0)
	Input.action_press("move_forward")
	await physics_frame
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	Input.action_release("jump")
	for f in 12:
		await physics_frame
		if "spur" in OS.get_cmdline_user_args() and f % 3 == 0:
			_trace(player)
	Input.action_release("move_forward")
	for f in 30:
		await physics_frame
		if "spur" in OS.get_cmdline_user_args() and f % 5 == 0:
			_trace(player)


func _trace(player: CharacterBody3D) -> void:
	var well := get_first_node_in_group("brunnen") as Node3D
	var hits := []
	for k in player.get_slide_collision_count():
		hits.append((player.get_slide_collision(k).get_collider() as Node).name)
	var info := root.get_node("GameState/HUD/Info") as Label
	print("      %s Leben %d %s '%s'" % [(player.global_position - well.global_position).snapped(Vector3.ONE * 0.01), state.lives, hits, info.text if info.visible else ""])


func _picture(id: String, well: Node3D) -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.look_at_from_position(well.global_position + Vector3(2.6, 2.4, 3.2), well.global_position + Vector3(0, 0.9, 0))
	camera.make_current()
	for f in 40:
		await physics_frame
		if f % 4 == 0:
			await process_frame
			root.get_texture().get_image().save_png("user://brunnen_%s_%02d.png" % [id, f])
	camera.queue_free()
