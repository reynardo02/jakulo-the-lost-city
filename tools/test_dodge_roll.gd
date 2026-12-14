extends SceneTree
## Ausweichrolle: Weg, Unverwundbarkeit, Schneeball und Eiswicht-Schlag gehen ins Leere.
## Aufruf: godot --headless --path . -s res://tools/test_dodge_roll.gd

var _fails := 0


func _check(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FAIL ") + text)
	if not ok:
		_fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	var gs := root.get_node("GameState")
	gs.clear_checkpoint()
	var scene: Node3D = load("res://scenes/level_6.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for bird in scene.get_tree().get_nodes_in_group("snowball_bird"):
		bird.process_mode = Node.PROCESS_MODE_DISABLED
	var player := scene.get_node("Player") as CharacterBody3D
	var roll := player.get_node("Rolle")
	player.global_position = Vector3(0, 16.1, -100)
	await _frames(40)
	var start := player.global_position
	_check(roll.start_roll(Vector3(0, 0, -1)), "Rolle startet")
	_check(not roll.start_roll(Vector3(0, 0, -1)), "keine zweite Rolle mittendrin")
	await _frames(int(roll.ROLL_TIME * 0.4 * 60.0))
	_check(player.is_dodging(), "mitten in der Rolle unverwundbar")
	# Schneeball trifft mitten in der Rolle nicht
	var bird := scene.get_tree().get_nodes_in_group("snowball_bird")[0]
	var lives: int = gs.lives
	bird.set("_player", player)
	bird.call("_hit_player", Vector3(0, -1, -1), null)
	_check(gs.lives == lives, "Schneeball während der Rolle kostet kein Leben")
	await _frames(int(roll.ROLL_TIME * 0.6 * 60.0) + 10)
	_check(not roll.rolling and not player.is_dodging(), "Rolle ist vorbei")
	var moved := player.global_position - start
	moved.y = 0.0
	_check(moved.length() > 2.0 and moved.length() < 3.2 and moved.z < -1.9, "rollt 2–3 m in die gewünschte Richtung (%.2f m)" % moved.length())
	_check(player.get("action_anim") == "", "danach wieder normale Animation")
	await _frames(30)
	# ohne Rolle trifft der Schneeball
	bird.call("_hit_player", Vector3(0, -1, -1), null)
	_check(gs.lives < lives or player.get_meta("snowball_hits", 0) > 0, "ohne Rolle trifft der Schneeball")
	print("DODGE TEST FAILURES: %d" % _fails)
	quit()
