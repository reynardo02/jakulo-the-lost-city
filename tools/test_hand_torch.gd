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
	quit(1 if _failed else 0)
