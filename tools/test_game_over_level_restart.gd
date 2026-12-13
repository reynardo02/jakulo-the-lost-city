extends SceneTree
## Game Over startet nur das aktuelle Level neu (Checkpoint am Levelanfang).
## Run: godot --headless --path . --script res://tools/test_game_over_level_restart.gd
var failures := 0

const LEVEL_2 := "res://scenes/level_2.tscn"
const LEVEL_3 := "res://scenes/level_3.tscn"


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

	# Letztes Leben: Game Over -> zurück an den Anfang von Level 2, nicht Level 1.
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

	print("GAME OVER LEVEL RESTART FAILURES: ", failures)
	quit(1 if failures else 0)
