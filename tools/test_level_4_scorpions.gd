extends SceneTree
## Level 4, große Skorpione: kriechen auf den Spieler zu (auch wenn er still steht oder
## schleicht), stechen aus der Nähe und verschwinden nach einem Schlingentreffer.
## Aufruf: godot --headless --path . -s res://tools/test_level_4_scorpions.gd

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
	# Mit Fackel (brennt) starten: dann läuft die Begrüßungs-Cutscene nicht.
	root.get_node("GameState").grant_torch()
	var scene: Node3D = load("res://scenes/level_4.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	var scorpion := scene.get_node("SkorpionDunkel") as CharacterBody3D
	for i in 3:
		await physics_frame
	# Spieler steht still im Dunkelgang, 10 m vor dem Skorpion
	player.set_physics_process(false)
	player.global_position = Vector3(0, 0.1, -62)
	var start := scorpion.global_position
	for i in 120:
		await physics_frame
	var moved := start.z - scorpion.global_position.z
	_check(scorpion.global_position.z > start.z + 1.5, "kriecht auf den stillen Spieler zu (%.1f m)" % -moved)
	_check(scorpion.global_position.distance_to(start) < 4.0, "langsam (%.1f m in 2 s)" % scorpion.global_position.distance_to(start))
	# Bis er sticht
	var lives: int = state.lives
	for i in 600:
		await physics_frame
		if state.lives < lives:
			break
	_check(state.lives < lives, "sticht, wenn er heran ist")
	# Schlinge
	_check(scorpion.is_in_group("sling_target") and scorpion.can_be_hit(), "ist ein Schlingenziel")
	scorpion.sling_hit()
	_check(not scorpion.is_in_group("sling_target"), "nach dem Treffer kein Ziel mehr")
	await create_timer(1.0).timeout
	_check(not is_instance_valid(scorpion), "verschwindet nach dem Treffer")
	var count := 0
	for node in scene.get_children():
		if node.get_script() == load("res://scripts/giant_scorpion.gd"):
			count += 1
			print("     noch da: ", node.name, " ", node.global_position)
	_check(count == 2, "übrig: 2 von 3 (%d)" % count)
	quit(1 if _failed else 0)
