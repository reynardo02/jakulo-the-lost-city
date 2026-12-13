extends SceneTree
## Run: godot --headless --path . --script res://tools/test_drink_bottle.gd
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures += 1


func frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame


func _make_player() -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.add_to_group("player")
	body.collision_layer = 2
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.6
	shape.shape = capsule
	shape.position = Vector3(0, 0.8, 0)
	body.add_child(shape)
	return body


func _run() -> void:
	var state := root.get_node("GameState")
	var arena := Node3D.new()
	root.add_child(arena)
	current_scene = arena

	var bottle = load("res://scenes/pickups/drink_bottle.tscn").instantiate()
	bottle.position = Vector3(0, 0.9, 0)
	arena.add_child(bottle)
	var player := _make_player()
	player.position = Vector3(0, 0, 4)
	arena.add_child(player)
	state.lives = 1
	await frames(3)
	check(bottle.visible and bottle.monitoring, "Bottle waits until the player arrives")
	player.global_position = Vector3(0, 0, 0)
	await frames(8)
	check(state.lives == 2, "Reduced health rises by one life (1 -> 2)")
	check(is_instance_valid(bottle) and not bottle.monitoring, "Pickup stops monitoring once collected")
	await create_timer(1.0).timeout
	check(not is_instance_valid(bottle), "Collected bottle is freed")

	bottle = load("res://scenes/pickups/drink_bottle.tscn").instantiate()
	bottle.position = Vector3(3, 0.9, 0)
	bottle.heal_amount = 3
	arena.add_child(bottle)
	state.lives = 2
	player.global_position = Vector3(3, 0, 3)
	await frames(2)
	player.global_position = Vector3(3, 0, 0)
	await frames(8)
	check(state.lives == state.MAX_LIVES, "Heal amount clamps at max lives (2 + 3 -> 3)")
	await create_timer(1.0).timeout
	check(not is_instance_valid(bottle), "Bottle is consumed when it actually heals")

	bottle = load("res://scenes/pickups/drink_bottle.tscn").instantiate()
	bottle.position = Vector3(6, 0.9, 0)
	arena.add_child(bottle)
	state.lives = state.MAX_LIVES
	player.global_position = Vector3(6, 0, 3)
	await frames(2)
	player.global_position = Vector3(6, 0, 0)
	await frames(8)
	check(state.lives == state.MAX_LIVES, "Full health does not rise past the maximum")
	check(is_instance_valid(bottle) and bottle.monitoring, "Full health leaves the bottle in place")

	arena.queue_free()
	await frames(3)
	state.lives = state.MAX_LIVES
	state.clear_checkpoint()
	var level = load("res://scenes/level_2.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	await frames(12)
	var placed := get_nodes_in_group("drink_bottle")
	check(placed.size() == 4, "Level 2 places four drink bottles, found %d" % placed.size())
	var quest = level.get_node_or_null("Umgebung/Dorf/Trinkflasche")
	check(quest != null and not quest.is_in_group("drink_bottle"), "Quest flask on the pedestal is unchanged")
	var spots := {
		"FlascheNachKrokodilen": Vector3(0, 0.9, -60),
		"FlascheVorGrubeLinks": Vector3(-12, 0.9, -121.5),
		"FlascheVorGrubeRechts": Vector3(12, 0.9, -121.5),
		"FlascheVorDorf": Vector3(0, 0.9, -172),
	}
	for spot_name in spots:
		var node = level.get_node_or_null("Umgebung/Trinkflaschen/" + spot_name)
		check(node != null and node.global_position.distance_to(spots[spot_name]) < 0.05, "Placement " + spot_name)
	var level_player = get_first_node_in_group("player")
	check(level_player != null, "Level 2 player is in the scene")
	level.queue_free()
	await frames(3)
	print("DRINK BOTTLE TEST FAILURES: ", failures)
	quit(1 if failures else 0)
