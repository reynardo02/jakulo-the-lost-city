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

func crossing(cat: CharacterBody3D, goal: Vector3) -> void:
	var start := cat.position
	var jumped := false
	for frame in 130:
		var offset := goal - cat.position
		var axis := Vector2(offset.x,offset.z).normalized()
		for action in ["move_forward","move_right","move_left","jump"]:
			Input.action_release(action)
		if offset.z < -0.75:
			Input.action_press("move_forward",-axis.y)
			Input.action_press("move_left" if axis.x < 0 else "move_right",absf(axis.x))
		if not jumped and start.z-cat.position.z >= 2.45:
			Input.action_press("jump")
			jumped = true
		await physics_frame
		if jumped and offset.z >= -0.75 and cat.is_on_floor():
			break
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
	await frames(80)
	check(not player.visible and is_instance_valid(shrine.trial), "Verwandlung")
	if not is_instance_valid(shrine.trial):
		root.get_node("Menu").quit_game(1)
		return
	press("dodge")
	await frames(80)
	check(player.visible and state.coins == coins and root.get_camera_3d() == cam, "Abbruch ohne Gewinn")
	press("interact")
	await frames(80)
	var trial: Node = shrine.trial
	var cat: CharacterBody3D = trial.cat
	check(not trial.portal.is_active(), "Portal wartet auf die Zeichen")
	for i in range(1, trial.LEDGES.size()):
		await crossing(cat,trial.LEDGES[i])
		check(cat.is_on_floor() and cat.position.distance_to(trial.LEDGES[i])<2.2, "Sprung %d bei %s" % [i, cat.position])
		if i in trial.MARKS:
			Input.action_press("kick")
			await frames(2)
			Input.action_release("kick")
			await frames(26)
			check(trial.checkpoint == i, "Krallenhieb %d" % i)
		if i == 1:
			cat.position.y = -6
			await frames(16)
			check(state.lives == lives and cat.position.distance_to(trial.LEDGES[i])<0.2,"Rücksetzpunkt")
		if failures:
			break
	check(trial.portal.is_active(), "Portal ist offen")
	Input.action_press("move_forward")
	await frames(24)
	Input.action_release("move_forward")
	await frames(90)
	check(player.visible and player.is_physics_processing() and root.get_camera_3d() == cam, "Wieder Mensch")
	check(state.coins == coins+15 and state.has_flag(shrine.REWARD), "Belohnung")
	press("interact")
	await frames(65)
	check(not shrine.busy and state.coins == coins+15 and not state.has_flag("temple_sun"), "Einmalig und unabhängig vom Portal")
	print("Fehler: ", failures)
	root.get_node("Menu").quit_game(failures)
