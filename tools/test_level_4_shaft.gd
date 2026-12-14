extends SceneTree
## Level 4, Pflichtschacht: Wer bei z -84 hineinfällt, landet auf der Unteren Sohle (y -6)
## und kann nach -z weiterlaufen. Früher fehlte der Boden und die Rückwand war geschlossen.
## Aufruf: godot --headless --path . -s res://tools/test_level_4_shaft.gd

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FAIL ") + text)
	if not ok:
		_failed = true


func _run() -> void:
	root.get_node("GameState").clear_checkpoint()
	# Mit Fackel (brennt) starten: dann läuft die Begrüßungs-Cutscene nicht.
	root.get_node("GameState").grant_torch()
	var scene: Node3D = load("res://scenes/level_4.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	# Hier zählt nur der Weg: Skorpione würden den Spieler zurückstoßen.
	for node in scene.get_children():
		if node.get_script() == load("res://scripts/giant_scorpion.gd"):
			node.free()
	for i in 3:
		await physics_frame
	player.global_position = Vector3(0, 0.3, -84)
	player.velocity = Vector3.ZERO
	for i in 180:
		await physics_frame
	_check(player.is_inside_tree() and absf(player.global_position.y + 6.0) < 0.3,
		"Landung im Schacht auf y -6 (ist %s)" % player.global_position)
	# nach -z laufen
	var pivot := player.get_node("CameraPivot") as Node3D
	pivot.global_rotation = Vector3(0, PI, 0)
	Input.action_press("move_forward")
	var start_z := player.global_position.z
	for i in 60:
		await physics_frame
	if player.global_position.z > start_z:
		pivot.global_rotation = Vector3(0, 0, 0)
	for i in 240:
		await physics_frame
	Input.action_release("move_forward")
	_check(player.global_position.z < -88.0 and absf(player.global_position.y + 6.0) < 0.3,
		"Weiterlaufen in die Untere Sohle (ist %s)" % player.global_position)
	quit(1 if _failed else 0)
