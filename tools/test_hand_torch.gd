extends SceneTree
## Fackel in der Hand: vom Dorfbewohner in der Begrüßung (noch aus), senkrecht in der Hand, weg wenn aus.
## Aufruf: godot --headless --path . -s res://tools/test_hand_torch.gd

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FAIL ") + text)
	if not ok:
		_failed = true


func _run() -> void:
	var state := root.get_node("GameState")
	state.clear_checkpoint()
	var scene: Node3D = load("res://scenes/level_4.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 3:
		await process_frame
	var hand := scene.get_node("Player").find_child("FackelHand", true, false) as Node3D
	_check(hand != null, "Handfackel am Skelett")
	if hand == null:
		quit(1)
		return
	var model := hand.get_node("Fackel") as Node3D
	var flame := model.find_children("Flame*", "MeshInstance3D", true, false)[0] as Node3D
	var greeting := scene.get_node("Begruessung")
	_check(greeting.get("is_playing") and not state.has_torch, "Level 4 beginnt mit der Begrüßung, noch ohne Fackel")
	greeting.call("_end")   # wie Überspringen
	_check(state.has_torch and not state.is_torch_lit(), "Dorfbewohner gibt die Fackel, sie ist noch aus")
	_check(not model.visible, "aus: weggesteckt")
	state.toggle_torch()
	_check(model.visible and flame.is_visible_in_tree(), "angezündet: in der Hand, brennt")
	for i in 20:
		await process_frame
	var up := model.global_basis.y.normalized()
	_check(up.dot(Vector3.UP) > 0.999, "steht senkrecht (y-Achse %s)" % up)
	var hand_pos := hand.global_position
	_check(model.global_position.distance_to(hand_pos) < 0.3, "sitzt an der Hand (%.2f m)" % model.global_position.distance_to(hand_pos))
	state.toggle_torch()
	_check(not model.visible, "ausgeschaltet: weggesteckt")
	state.toggle_torch()
	_check(model.visible and flame.is_visible_in_tree(), "wieder an: in der Hand, Flamme da")
	_check(state.snuff_torch() and not state.is_torch_lit(), "Fledermäuse löschen die Fackel")
	_check(model.visible and not flame.visible and model.get_node("Rauch").emitting, "gelöscht: ohne Flamme und rauchend in der Hand")
	_check(not scene.get_node("SpielerFackel/Flame").visible, "gelöscht: kein Licht")
	_check(not state.snuff_torch(), "gelöscht: zweites Löschen tut nichts")
	state.toggle_torch()
	_check(state.is_torch_lit() and flame.visible and not model.get_node("Rauch").emitting, "Taste zündet sie wieder an")
	var player := scene.get_node("Player") as CharacterBody3D
	var light := scene.get_node("SpielerFackel/Flame") as OmniLight3D
	var low := INF
	var high := -INF
	var grip := model.transform
	var fixed_grip := true
	Input.action_press("move_forward")
	for mode in ["Gehen", "Sprint"]:
		if mode == "Sprint":
			Input.action_press("sprint")
		var front := -INF
		var back := INF
		for i in 60:
			await physics_frame
			low = minf(low, light.light_energy)
			high = maxf(high, light.light_energy)
			fixed_grip = fixed_grip and model.transform.is_equal_approx(grip)
			if i >= 12:
				var reach := (hand.global_position - player.global_position).dot(player.visuals.global_basis.z.normalized())
				front = maxf(front, reach)
				back = minf(back, reach)
		_check(front - back > 0.035 and front - back < 0.32, "%s: Hand schwingt %.2f m" % [mode, front - back])
	Input.action_release("sprint")
	Input.action_release("move_forward")
	_check(fixed_grip, "Griff bleibt in der Hand")
	_check(high - low > 0.05 and low >= 2.75 and high <= 3.05, "Licht flackert sanft (%.2f bis %.2f)" % [low, high])
	for i in 30:
		await physics_frame
	_check(model.global_basis.y.normalized().dot(Vector3.UP) > 0.999, "Fackel richtet sich im Stand wieder auf")
	quit(1 if _failed else 0)
