extends SceneTree
## Level 2: Das Portal öffnet erst, wenn der Schlüssel benutzt ist UND die Trinkflasche
## eingesteckt ist. Aufruf: godot --headless --path . -s res://tools/test_level_2_bottle_portal.gd

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FAIL ") + text)
	if not ok:
		_failed = true


func _run() -> void:
	var gs := root.get_node("GameState")
	gs.reset()
	change_scene_to_file("res://scenes/level_2.tscn")
	await scene_changed
	for i in 10:
		await process_frame
	var portal := current_scene.get_node("MagicPortal")
	_check(not gs.has_bottle and not portal.is_active(), "Ohne Schlüssel zu")
	gs.set_flag("l2_key_used")
	await process_frame
	_check(not portal.is_active(), "Schlüssel benutzt, aber ohne Flasche zu")
	var player := current_scene.get_node("Player") as Node3D
	var bottle := current_scene.find_children("Trinkflasche", "Area3D", true, false)
	_check(bottle.size() == 1 and (bottle[0] as Node3D).visible, "Flasche liegt vor dem Portal")
	player.global_position = (bottle[0] as Node3D).global_position + Vector3.DOWN * 1.0
	for i in 20:
		await physics_frame
	_check(gs.has_bottle, "Flasche eingesteckt")
	_check(portal.is_active(), "Mit Flasche offen")
	quit(1 if _failed else 0)
