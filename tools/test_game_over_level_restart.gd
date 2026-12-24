extends SceneTree
## Game Over: Im Hardmode startet nur das aktuelle Level neu (Checkpoint am Levelanfang), im
## Standardmodus geht es mit vollen Leben am letzten Checkpoint weiter.
## Run: godot --headless --path . --script res://tools/test_game_over_level_restart.gd
var failures := 0

const LEVEL_2 := "res://scenes/level_2.tscn"
const LEVEL_3 := "res://scenes/level_3.tscn"
const LEVEL_9 := "res://scenes/level_9.tscn"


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


func load_level(path: String) -> void:
	change_scene_to_file(path)
	await frames(6)


func scene_path() -> String:
	return current_scene.scene_file_path if current_scene else ""


func _run() -> void:
	var state := root.get_node("GameState")
	state.reset()
	check(not state.hard_mode, "Standardmodus ist voreingestellt")

	# Stand beim Betreten von Level 2: Fackel aus, Flasche voll, ein Dynamit, Münzen.
	state.grant_bottle()
	state.has_torch = true
	state.torch_on = false
	state.add_item("dynamite")
	state.set_flag("before_level")
	state.coins = 4
	state.score = 900
	state._level_start_id = ""
	await load_level(LEVEL_2)
	check(scene_path() == LEVEL_2, "Level 2 geladen")
	check(state._level_start_id == "level_2", "Levelanfang von Level 2 gemerkt")

	# Im Level: Dynamit verbraucht, Flag gesetzt, Zwischen-Checkpoint, Münzen, Flasche leer.
	state.use_item("dynamite")
	state.set_flag("dynamite_lit")
	state.set_checkpoint("mid", Vector3(5, 1, 5))
	state.add_coin(3)
	state.bottle_full = false
	state.torch_on = true

	# Normaler Tod: Leben weg, Fortschritt im Level bleibt.
	state.lives = 3
	state.player_died(null, 0.1)
	await create_timer(0.6).timeout
	await frames(6)
	check(state.lives == 2, "Normaler Tod kostet ein Leben")
	check(state.has_checkpoint(), "Normaler Tod behält den Zwischen-Checkpoint")
	check(state.has_flag("dynamite_lit"), "Normaler Tod behält Flags")
	check(state._level_start_id == "level_2", "Neuladen nach Tod merkt keinen neuen Levelanfang")

	# Standardmodus: Game Over -> volle Leben, weiter am Checkpoint, Fortschritt bleibt.
	state.lives = 1
	state.player_died(null, 0.1)
	await create_timer(2.6).timeout
	await frames(8)
	check(scene_path() == LEVEL_2, "Standard: Game Over bleibt in Level 2 (%s)" % scene_path())
	check(state.lives == state.max_lives, "Standard: Leben wieder voll")
	check(state.checkpoint_id == "mid", "Standard: Zwischen-Checkpoint bleibt")
	var player := get_first_node_in_group("player") as Node3D
	check(player != null and Vector2(player.global_position.x - 5.0, player.global_position.z - 5.0).length() < 1.5,
		"Standard: Spieler steht am Checkpoint (%s)" % [player.global_position if player else "kein Spieler"])
	check(state.has_flag("dynamite_lit") and state.get_item_count("dynamite") == 0, "Standard: Flags und Items bleiben")
	check(state.coins == 4 and state.score == 900, "Standard: Münzen und Punkte wie nach jedem Tod")

	# Hardmode: Game Over -> zurück an den Anfang von Level 2, nicht Level 1.
	state.hard_mode = true
	state.lives = 1
	state.player_died(null, 0.1)
	await create_timer(2.6).timeout
	await frames(8)
	check(scene_path() == LEVEL_2, "Game Over bleibt in Level 2 (%s)" % scene_path())
	check(state.lives == state.MAX_LIVES, "Leben wieder voll")
	check(not state.has_checkpoint(), "Zwischen-Checkpoint gelöscht, Start am Levelanfang")
	check(state.get_item_count("dynamite") == 1, "Dynamit wie beim Betreten")
	check(not state.has_flag("dynamite_lit"), "Flags aus dem Level zurückgesetzt")
	check(state.has_flag("before_level"), "Flags von vorher bleiben")
	check(state.coins == 4 and state.score == 900, "Münzen und Punkte wie beim Betreten")
	check(state.has_bottle and state.bottle_full, "Flasche wie beim Betreten (voll)")
	check(state.has_torch and not state.torch_on, "Fackel wie beim Betreten (aus)")
	check(state.is_level_unlocked("level_1"), "Freigeschaltete Level bleiben")

	# Nächstes Level: neuer Levelanfang wird gemerkt.
	state.add_item("dynamite")
	state.level_completed(null, LEVEL_3, 0.1)
	await create_timer(0.6).timeout
	await frames(8)
	check(scene_path() == LEVEL_3, "Level 3 nach Abschluss geladen")
	check(state._level_start_id == "level_3", "Levelanfang von Level 3 gemerkt")
	state.use_item("dynamite", 2)
	state.lives = 1
	state.player_died(null, 0.1)
	await create_timer(2.6).timeout
	await frames(8)
	check(scene_path() == LEVEL_3, "Game Over in Level 3 startet Level 3 neu")
	check(state.get_item_count("dynamite") == 2, "Items wie beim Betreten von Level 3")

	# Standardmodus ohne Checkpoint: Start am Levelanfang, mit vollen Leben.
	state.hard_mode = false
	state.clear_checkpoint()
	state.lives = 1
	state.player_died(null, 0.1)
	await create_timer(2.6).timeout
	await frames(8)
	check(scene_path() == LEVEL_3 and not state.has_checkpoint() and state.lives == state.max_lives,
		"Standard ohne Checkpoint: Level 3 vom Anfang, volle Leben")

	# Level 9 löscht seine l9_-Flags beim Neubetreten: Nach einem Game Over im Standardmodus muss
	# der Kampf trotzdem am erreichten Checkpoint weitergehen, auch was seit pin() dazukam.
	state.clear_checkpoint()
	await load_level(LEVEL_9)
	var hall: Vector3 = current_scene.player.global_position
	for flag: String in ["l9_p1", "l9_eye_seen", "james_freed"]:
		state.set_flag(flag)
	state.set_checkpoint("l9_kampf2b", hall)
	state.lives = 1
	state.player_died(null, 0.1)
	await create_timer(2.6).timeout
	await frames(8)
	check(scene_path() == LEVEL_9 and state.checkpoint_id == "l9_kampf2b" and state.lives == state.max_lives,
		"Standard: Level 9 weiter am Checkpoint, volle Leben")
	check(state.has_flag("l9_p1") and state.has_flag("james_freed") and current_scene.stage == 2,
		"Standard: Level 9 bleibt in Phase 2, James bleibt frei (Phase %d)" % current_scene.stage)

	print("GAME OVER LEVEL RESTART FAILURES: ", failures)
	quit(1 if failures else 0)
