extends SceneTree
## Checkpoints, Musik, Münze, Krokodile in Level 2, Trinkflasche und Brunnen.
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


func hud_message() -> String:
	var info := root.get_node("GameState/HUD/Info") as Label
	return info.text if info.visible else ""


func _run() -> void:
	var state := root.get_node("GameState")
	await _test_music()
	await _test_checkpoint(state)
	await _test_book_crouch()
	await _test_bottle(state)
	await _test_reward(state)
	await _test_levels(state)
	print("LEVEL FIX TEST FAILURES: ", failures)
	quit(1 if failures else 0)


func _test_music() -> void:
	var music := root.get_node("Music") as AudioStreamPlayer
	check(music.stream != null and music.stream.loop, "Background music loops")
	var length := music.stream.get_length() if music.stream else 0.0
	check(length > 170.0 and length < 190.0, "Music length stays about 177 s (got %.1f)" % length)


func _test_checkpoint(state) -> void:
	state.clear_checkpoint()
	state.show_message("")
	var arena := Node3D.new()
	root.add_child(arena)
	var floor := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20, 1, 20)
	floor_shape.shape = box
	floor_shape.position = Vector3(0, -0.5, 0)
	floor.add_child(floor_shape)
	arena.add_child(floor)
	var cp = load("res://scenes/checkpoint.tscn").instantiate()
	cp.checkpoint_id = "test_cp"
	arena.add_child(cp)
	var body := CharacterBody3D.new()
	body.add_to_group("player")
	body.collision_layer = 2
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.6
	shape.shape = capsule
	shape.position = Vector3(0, 0.9, 0)
	body.add_child(shape)
	body.position = Vector3(0, 0.2, 6)
	arena.add_child(body)
	await frames(3)
	check(not cp.get_node("Model").is_visible_in_tree(), "Inactive marker stays hidden")
	body.global_position = Vector3(0, 0.2, 0)
	await frames(8)
	check(state.checkpoint_id == "test_cp", "Checkpoint saves without a visible marker")
	check(hud_message().is_empty(), "First checkpoint saves silently")
	check(not cp.get_node("Model").is_visible_in_tree() and not cp.get_node("ActiveLight").is_visible_in_tree(),
		"Active marker and light stay hidden")
	var second = load("res://scenes/checkpoint.tscn").instantiate()
	second.checkpoint_id = "next_cp"
	second.position.x = 6
	arena.add_child(second)
	body.position.x = 6
	await frames(8)
	check(state.checkpoint_id == "next_cp" and hud_message().is_empty(), "Next checkpoint saves silently")
	check(state.get_respawn_position().is_equal_approx(second.get_node("SpawnPoint").global_position),
		"Respawn moves to the second checkpoint")
	state.flash_message("B")
	state.flash_message("A")
	state.flash_message("B")
	check(hud_message() == "A", "A repeated hint does not replace a new one")
	state.reset()
	state.flash_message("B")
	check(hud_message() == "B", "New game shows the info again")
	state.reset()
	arena.queue_free()
	await frames(2)
	state.clear_checkpoint()
	state.show_message("")


func _test_book_crouch() -> void:
	var book = root.get_node("Book")
	var arena := Node3D.new()
	root.add_child(arena)
	var floor := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8, 1, 8)
	floor_shape.shape = box
	floor_shape.position = Vector3(0, -0.5, 0)
	floor.add_child(floor_shape)
	arena.add_child(floor)
	var player = load("res://scenes/player.tscn").instantiate()
	player.position = Vector3(0, 0.2, 0)
	arena.add_child(player)
	await frames(12)
	check(player.is_on_floor(), "Player stands on the test floor")

	book.open()
	check(book.is_open, "Book opens")
	var circle := InputEventJoypadButton.new()
	circle.device = 0
	circle.button_index = JOY_BUTTON_B
	circle.pressed = true
	book._unhandled_input(circle)
	check(not book.is_open, "Circle closes the book")
	check(root.get_node("GameState").ui_just_closed(), "Closing the book is noted")
	Input.action_press("dodge")
	await frames(1)
	check(not player.get_node("Rolle").rolling, "Closing the book with Circle does not roll")
	Input.action_release("dodge")

	book.open()
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	book._unhandled_input(escape)
	check(not book.is_open, "Escape still closes the book")
	await frames(6)
	check(not root.get_node("GameState").ui_just_closed(), "A few frames later the press is over")
	Input.action_press("crouch")
	player.update_sneak(0.016)
	check(player.is_sneaking, "Keyboard crouch still toggles")
	Input.action_release("crouch")
	player.queue_free()
	arena.queue_free()
	await frames(2)


func bottle_hud_visible() -> bool:
	var hud := root.get_node("GameState/HUD")
	for child in hud.get_children():
		if child is HBoxContainer:
			return child.visible
	return false


func _test_bottle(state) -> void:
	state.reset()
	state._transitioning = false
	check(not state.has_bottle and not state.bottle_full, "New game has no bottle")
	check(not bottle_hud_visible(), "HUD bottle indicator stays hidden")
	check(not state.drink(), "use_item does nothing useful without a bottle")
	check(state.lives == state.MAX_LIVES, "Drinking without a bottle does not change lives")
	check(hud_message() == "Du hast keine Trinkflasche.", "Missing bottle shows a short hint")
	check(not state.refill_bottle(), "Well does nothing without a bottle")
	check(hud_message() == "Dafür brauchst du eine Trinkflasche.", "Well says a bottle is required")

	check(state.grant_bottle(), "Finding the bottle grants it once")
	check(state.has_bottle and state.bottle_full, "Granted bottle starts full")
	check(bottle_hud_visible(), "HUD shows the bottle after it is found")
	check(not state.grant_bottle(), "A second grant does not stack")

	state.lives = state.MAX_LIVES
	check(not state.drink(), "Full health does not drink")
	check(state.bottle_full and state.lives == state.MAX_LIVES, "Full health leaves the bottle full")
	check(hud_message() == "Leben ist schon voll.", "Full health tells the player")

	state.lives = 1
	state.lives_changed.emit(state.lives)
	check(state.drink(), "Drinking at 1 life works")
	check(state.lives == 2 and not state.bottle_full and state.has_bottle, "Drink restores one life and empties the bottle")
	check(hud_message() == "Getrunken.", "Drinking shows a message")
	check(not state.drink(), "Empty bottle cannot be drunk")
	check(state.lives == 2, "Empty drink does not change lives")
	check(hud_message() == "Die Flasche ist leer.", "Empty bottle tells the player")

	check(state.refill_bottle(), "Well refills an empty bottle")
	check(state.bottle_full, "Bottle is full after the well")
	check(not state.refill_bottle(), "A full bottle is not refilled again")
	check(hud_message() == "Die Flasche ist schon voll.", "Full bottle at the well tells the player")

	state.bottle_full = false
	var remembered_full: bool = state.bottle_full
	var remembered_owned: bool = state.has_bottle
	state.lives = 2
	check(remembered_owned and not remembered_full, "Bottle ownership is a GameState field")
	state.reset()
	check(not state.has_bottle and not state.bottle_full and state.lives == state.MAX_LIVES, "reset removes the bottle")
	check(not bottle_hud_visible(), "HUD hides the bottle after a new game")


func _test_reward(state) -> void:
	state.reset()
	state._transitioning = false
	var arena := Node3D.new()
	root.add_child(arena)
	var reward = load("res://scenes/pickups/bottle_reward.tscn").instantiate()
	reward.required_flag = "villager_freed"
	arena.add_child(reward)
	await frames(3)
	check(is_instance_valid(reward) and not reward.visible, "Reward waits until the villager is freed")
	state.set_flag("villager_freed")
	state.lives = 1
	await frames(3)
	check(reward.visible and reward.monitoring, "Reward appears on the pedestal flag")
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
	body.position = Vector3(0, 0, 4)
	arena.add_child(body)
	await frames(2)
	body.global_position = Vector3.ZERO
	await frames(8)
	check(state.has_bottle and state.bottle_full, "Pedestal pickup grants a full bottle")
	check(state.lives == 1, "Picking up the bottle is not a heal")
	check(hud_message() == "Trinkflasche erhalten! Q / L2 zum Trinken", "Pickup names the drink keys")
	check(not is_instance_valid(reward), "Collected reward is removed")
	var again = load("res://scenes/pickups/bottle_reward.tscn").instantiate()
	arena.add_child(again)
	await frames(3)
	check(not is_instance_valid(again), "Owned bottle does not respawn")
	arena.queue_free()
	await frames(2)


func _test_levels(state) -> void:
	state.reset()
	for path in ["res://scenes/level_1.tscn", "res://scenes/level_2.tscn", "res://scenes/level_3.tscn"]:
		var level = load(path).instantiate()
		root.add_child(level)
		current_scene = level
		await frames(6)
		check(level.get_child_count() > 0, "Loaded " + path)
		if path.ends_with("level_1.tscn"):
			_check_level_1_coin(level)
		if path.ends_with("level_2.tscn"):
			_check_level_2(level)
		level.queue_free()
		await frames(3)
	check(get_nodes_in_group("drink_bottle").is_empty(), "No heal-bottle pickups remain")
	# Direkt Level 3 öffnen (current_scene), ohne Portal: Flasche zum Testen geben.
	state.reset()
	var direct = load("res://scenes/level_3.tscn").instantiate()
	root.add_child(direct)
	current_scene = direct
	await frames(4)
	check(state.has_bottle and state.bottle_full, "Opening level 3 directly grants a full bottle")
	direct.queue_free()
	await frames(2)
	# Besitz und leere Ladung überleben einen Szenenwechsel. Level 3 reicht nicht nach.
	state.bottle_full = false
	state.lives = 2
	var again = load("res://scenes/level_3.tscn").instantiate()
	root.add_child(again)
	current_scene = again
	await frames(4)
	check(state.has_bottle and not state.bottle_full and state.lives == 2, "Owned empty bottle survives a level load")
	again.queue_free()
	await frames(2)
	# Portal ohne Fund: kein stilles Nachreichen.
	state.reset()
	state._skip_debug_bottle = true
	var skipped = load("res://scenes/level_3.tscn").instantiate()
	root.add_child(skipped)
	current_scene = skipped
	await frames(4)
	check(not state.has_bottle, "Portal exit without the pedestal bottle does not grant one")
	skipped.queue_free()
	await frames(2)


func _check_level_1_coin(level: Node) -> void:
	var coin := level.find_child("Coin", true, false) as Node3D
	check(coin != null, "Level 1 has a coin")
	if coin == null:
		return
	var node_scale := coin.transform.basis.get_scale()
	var uniform := absf(node_scale.x - node_scale.y) < 0.02 and absf(node_scale.y - node_scale.z) < 0.02
	check(uniform, "Level 1 coin collision node scale is uniform %s" % node_scale)
	var mesh := coin.get_node("coin") as Node3D
	var mesh_scale := mesh.scale
	check(mesh_scale.distance_to(Vector3(1.6, 1.6, 0.8)) < 0.05,
		"Level 1 coin keeps its wide proportions at 80 percent size")
	var shape := coin.get_node("CollisionShape3D").shape as SphereShape3D
	check(shape != null and absf(shape.radius - 1.0) < 0.05, "Level 1 coin uses sphere radius 1")
	var flat := Vector2(coin.global_position.x, coin.global_position.z)
	# Umgebung ist ein Node, erbt die 180°-Drehung der Levelwurzel nicht.
	# Der Laufweg liegt deshalb bei Welt-z negativ, die Münze auf dem ersten Abschnitt.
	check(flat.distance_to(Vector2(0, -20)) < 0.6, "Level 1 coin is on the path at %s" % str(coin.global_position))


func _check_level_2(level: Node) -> void:
	check(level.get_node_or_null("Umgebung/Trinkflaschen") == null, "Level 2 has no Trinkflaschen pickups")
	var reward = level.get_node_or_null("Umgebung/Dorf/Trinkflasche")
	check(reward != null and reward.is_in_group("bottle_reward"), "Pedestal bottle is the one-time reward")
	if reward:
		check(reward.global_position.distance_to(Vector3(0, 1.5, -228)) < 0.05, "Reward sits on the pedestal before the portal")
		check(reward.required_flag == "l2_key_used", "Reward appears once the key opened the cage or the chest")
		check(not reward.visible, "Reward stays hidden until the key is used")
	var state = root.get_node("GameState")
	check(not state.has_bottle, "Loading level 2 does not grant the bottle")
	var well := level.get_node_or_null("Umgebung/Dorf/Brunnen")
	check(well != null and well.is_in_group("brunnen"), "Level 2 village has a Brunnen")
	if well:
		check(well.global_position.distance_to(Vector3(-4, 0, -200)) < 0.05, "Brunnen stands left of the village checkpoint")
	var offsets: Array[float] = []
	var animals := level.get_node("Umgebung/animals")
	for croc in animals.get_children():
		check(croc.snap_interval > 2.5, "%s snaps on a timer" % croc.name)
		offsets.append(croc.snap_offset)
	check(offsets.size() == 4, "Level 2 still has four crocodiles")
	var unique := {}
	for offset in offsets:
		unique[offset] = true
	check(unique.size() == offsets.size(), "Level 2 crocodile offsets are staggered %s" % str(offsets))
