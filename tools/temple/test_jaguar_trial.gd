extends SceneTree
## godot --headless --fixed-fps 60 -s res://tools/temple/test_jaguar_trial.gd
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("OK " if ok else "FAIL ", what)

func press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func enter(shrine: Node, player: CharacterBody3D) -> void:
	player.global_position = shrine.gate.global_position + Vector3(0, 0.1, 2)
	await frames(12)
	Input.action_press("move_forward")
	for i in 50:
		await physics_frame
		if shrine.busy:
			break
	Input.action_release("move_forward")
	await frames(75)


func walk(cat: CharacterBody3D, goal: Vector3, log_z := -999.0) -> void:
	var jumped := false
	for frame in 340:
		var offset := goal - cat.position
		var axis := Vector2(offset.x,offset.z).normalized()
		for action in ["move_forward","move_right","move_left","jump"]:
			Input.action_release(action)
		if offset.length() < 0.95:
			break
		if offset.z < -0.5:
			Input.action_press("move_forward",-axis.y)
		if absf(offset.x) > 0.3:
			Input.action_press("move_left" if axis.x < 0 else "move_right",absf(axis.x))
		if not jumped and cat.position.z - log_z < 4.1:
			Input.action_press("jump")
			jumped = true
		await physics_frame
	for action in ["move_forward","move_right","move_left","jump"]:
		Input.action_release(action)
	await frames(14)


func run() -> void:
	var state := root.get_node("GameState")
	state.reset()
	var temple := load("res://scenes/forgotten_temple.tscn").instantiate() as Node
	root.add_child(temple)
	current_scene = temple
	var shrine := temple.get_node("Landschaft/Jaguarschrein")
	var player := temple.get_node("Player") as CharacterBody3D
	var coins: int = state.coins
	var lives: int = state.lives
	player.position = Vector3(4.5, 0.1, 0)
	await frames(30)
	var cam := root.get_camera_3d()
	press("interact")
	await frames(2)
	check(not shrine.busy and shrine.gate.position.x > 0, "Hinweis bleibt, Einstieg nur rechts durchs Portal")
	await enter(shrine, player)
	check(not player.visible and is_instance_valid(shrine.trial), "Verwandlung")
	if not is_instance_valid(shrine.trial):
		root.get_node("Menu").quit_game(1)
		return
	press("dodge")
	await frames(80)
	check(player.visible and state.coins == coins and root.get_camera_3d() == cam, "Abbruch ohne Gewinn")
	await enter(shrine, player)
	var trial: Node = shrine.trial
	var cat: CharacterBody3D = trial.cat
	check(not trial.portal.is_active(), "Portal wartet auf die Zeichen")
	var lanes := [0, -3, 3, -2.1, -4.9]
	for i in trial.MARKS.size():
		var at: Vector3 = trial.MARKS[i]
		var log_z: float = -trial.LOGS[i]
		if i == 1:
			Input.action_press("move_forward")
			await frames(90)
			Input.action_release("move_forward")
			await frames(10)
			check(state.lives == lives and cat.position.distance_to(trial.MARKS[0])<2.8 and trial.remaining > 0,"Treffer setzt zum ersten Kristall zurück")
		await walk(cat, Vector3(lanes[i], 0, cat.position.z))
		await walk(cat, Vector3(lanes[i], 0, log_z-5.5), log_z)
		await walk(cat, at)
		check(cat.is_on_floor() and cat.position.distance_to(at)<2.2, "Abschnitt %d bei %s" % [i+1, cat.position])
		if cat.position.distance_to(at) >= 2.2:
			break
		Input.action_press("kick")
		await frames(2)
		Input.action_release("kick")
		await frames(26)
		check(trial.broken == i+1, "Krallenhieb %d" % (i+1))
	check(trial.portal.is_active() and state.coins == coins, "Portal ist offen, noch kein Gewinn")
	await walk(cat, Vector3(0,0,-trial.EXIT+2))
	Input.action_press("move_forward")
	await frames(24)
	Input.action_release("move_forward")
	await frames(90)
	check(player.visible and player.is_physics_processing() and root.get_camera_3d() == cam, "Wieder Mensch")
	check(state.coins == coins+15 and state.has_flag(shrine.REWARD), "Belohnung")
	await enter(shrine, player)
	check(not shrine.busy and state.coins == coins+15 and temple.get_node("MagicPortal").is_active(), "Einmalig und unabhängig vom Portal")
	print("Fehler: ", failures)
	root.get_node("Menu").quit_game(failures)
