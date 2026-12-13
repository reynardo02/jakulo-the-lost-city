extends SceneTree
## Fackel in der Hand: sichtbar wenn ausgerüstet, Flamme nur wenn sie brennt, weg wenn aus.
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
	_check(not model.visible, "ohne Fackel nichts in der Hand")
	state.grant_torch()
	_check(model.visible and flame.is_visible_in_tree(), "genommen: in der Hand, brennt")
	state.toggle_torch()
	_check(not model.visible, "ausgeschaltet: weggesteckt")
	state.toggle_torch()
	state.douse_torch()
	_check(model.visible and not flame.is_visible_in_tree(), "nass: in der Hand, ohne Flamme")
	state.relight_torch()
	_check(flame.is_visible_in_tree(), "wieder angezündet: Flamme da")
	quit(1 if _failed else 0)
