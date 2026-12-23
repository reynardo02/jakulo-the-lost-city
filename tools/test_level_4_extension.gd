extends SceneTree
## Level 4, neue Teile: Leiter im Pflichtschacht (hinauf und hinunter) und Treibsand
## (wer stehen bleibt, wird eingesogen; auf den Steininseln passiert nichts).
## Aufruf: godot --headless --path . -s res://tools/test_level_4_extension.gd

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FAIL ") + text)
	if not ok:
		_failed = true


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _press(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await process_frame
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)


func _run() -> void:
	var gs := root.get_node("GameState")
	gs.clear_checkpoint()
	gs.grant_torch()
	var scene: Node3D = load("res://scenes/level_4.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	for node in scene.get_children():
		if node.get_script() == load("res://scripts/giant_scorpion.gd"):
			node.free()
	await _wait(3)

	# Leiter: unten einsteigen, oben ankommen
	var ladder := scene.get_node("Leiter") as Node3D
	player.global_position = ladder.to_global(ladder.bottom_exit + Vector3(0, 0.3, 0))
	player.velocity = Vector3.ZERO
	await _wait(30)
	await _press("interact")
	await _wait(20)
	_check(ladder.is_climbing(), "Leiter: BENUTZEN unten startet das Klettern")
	await _wait(400)
	_check(not ladder.is_climbing() and player.global_position.y > -0.5,
		"Leiter: oben angekommen (ist %s)" % player.global_position)
	# und wieder hinunter
	await _wait(20)
	await _press("interact")
	await _wait(400)
	_check(absf(player.global_position.y + 6.0) < 0.5,
		"Leiter: wieder unten (ist %s)" % player.global_position)

	# Treibsand: auf einer Insel stehen ist sicher
	var lives: int = gs.lives
	var ext = load("res://tools/act2/level4_extension.gd")
	var island: Array = ext.ISLANDS[0]
	player.global_position = Vector3(island[0], ext.ISLAND_TOP + 0.4, island[1])
	player.velocity = Vector3.ZERO
	await _wait(150)
	_check(gs.lives == lives, "Treibsand: auf der Steininsel passiert nichts")
	# mitten im Sand stehen bleiben -> eingesogen
	player.global_position = Vector3(5.5, 0.4, -151.0)
	player.velocity = Vector3.ZERO
	await _wait(150)
	_check(gs.lives == lives - 1, "Treibsand: stehen bleiben kostet ein Leben (%d -> %d)" % [lives, gs.lives])
	quit(1 if _failed else 0)
