extends SceneTree
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("OK " if ok else "FAIL ") + label)
	if not ok:
		failures += 1

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func run() -> void:
	root.get_node("GameState").clear_checkpoint()
	change_scene_to_file("res://scenes/level_6.tscn")
	await scene_changed
	for bird in get_nodes_in_group("snowball_bird"):
		bird.process_mode = Node.PROCESS_MODE_DISABLED
	var player := current_scene.get_node("Player") as CharacterBody3D
	for start in [Vector3(0, 1.8, -13), Vector3(0.2, 7.3, -43)]:
		player.global_position = start
		player.velocity = Vector3.ZERO
		await frames(24)
		Input.action_press("move_forward")
		var drift := 0.0
		for i in 96 if start.y < 2 else 148:
			await physics_frame
			drift = maxf(drift, absf(player.global_position.x - start.x))
		Input.action_release("move_forward")
		check(player.global_position.z < start.z - 7 and drift < 0.03, "Start %s Ende %s seitlicher Versatz %.3f m" % [start, player.global_position, drift])
		await frames(5)
	# Während des Ausholens trifft der Tritt, unterbricht den Gegenangriff aber nicht.
	var enemy := current_scene.get_node("Eiswicht2")
	player.global_position = enemy.global_position + Vector3(0, 0.1, 6)
	await frames(5)
	enemy.emerge()
	await frames(60)
	player.global_position = enemy.global_position + Vector3(0, 0.1, 1.4)
	for i in 120:
		await physics_frame
		if enemy.state == enemy.State.WINDUP and player.is_on_floor():
			break
	check(enemy.state == enemy.State.WINDUP, "Eiswicht holt aus")
	var kick := player.get_node("Tritt")
	var roll := player.get_node("Rolle")
	var lives: int = root.get_node("GameState").lives
	check(kick.start_kick(), "Tritt beginnt")
	await frames(26)
	check(enemy.health == 2 and kick.kicking, "Tritt trifft vor dem Ausweichen")
	Input.action_press("move_left")
	Input.action_press("dodge")
	await frames(2)
	Input.action_release("dodge")
	await frames(8)
	check(roll.rolling and not kick.kicking, "Eingabe beim Treffer startet direkt die Rolle")
	await frames(30)
	Input.action_release("move_left")
	await frames(20)
	check(root.get_node("GameState").lives == lives, "Gegenschlag ausgewichen")
	print("PASS TEST FAILURES: ", failures)
	quit(failures)
