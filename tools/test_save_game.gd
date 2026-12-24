extends SceneTree
## Spielstand: speichern beim Betreten, am Checkpoint und beim Levelwechsel; Weiterspielen
## am Checkpoint; Levelwahl startet ein altes Level von vorn und behält Items; Hauptmenü.
## Run: godot --headless --path . --script res://tools/test_save_game.gd
var failures := 0

const LEVEL_2 := "res://scenes/level_2.tscn"
const GREEN_PATH := "res://scenes/green_path.tscn"
const MAIN_MENU := "res://scenes/main_menu.tscn"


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


func scene_path() -> String:
	return current_scene.scene_file_path if current_scene else ""


func menu_buttons(menu: Node) -> Array[String]:
	var texts: Array[String] = []
	for child in menu._main_buttons.get_children():
		if child is Button:
			texts.append((child as Button).text)
	return texts


func _run() -> void:
	var state := root.get_node("GameState")
	var menu := root.get_node("Menu")
	check(not state.saving_enabled, "Testskripte speichern ohne Zutun nicht")
	state.save_path = "user://test_savegame.json"
	state.saving_enabled = true
	state.delete_save()
	state.reset()
	check(not state.has_save(), "Kein Spielstand am Anfang")

	# Hauptmenü ohne Spielstand: "Neues Spiel" oben, kein Weiterspielen.
	change_scene_to_file(MAIN_MENU)
	await frames(4)
	var texts := menu_buttons(menu)
	check(texts[0] == "Neues Spiel" and not ("Weiterspielen" in texts), "Ohne Spielstand: Neues Spiel oben (%s)" % [texts])
	menu.close()

	# Level 2 betreten: Stand wird gespeichert.
	state.unlock_level("level_2")
	state.coins = 7
	state.score = 1200
	change_scene_to_file(LEVEL_2)
	await frames(8)
	check(state._level_start_id == "level_2", "Level 2 als Levelanfang gemerkt")
	check(state.has_save(), "Beim Betreten gespeichert")
	var visits: int = state.level_visits.get("level_2", 0)

	# Im Level: Item, Flag, Notiz, Münzen, Checkpoint.
	state.add_item("shield")
	state.set_flag("villager_freed")
	state.unlock_note("monkey")
	state.add_coin(3)
	state.lives = 2
	state.hard_mode = true
	state.set_checkpoint("l2_mitte", Vector3(4, 1, -20))
	check(state.save_summary().hard_mode, "Menüinfo nennt den Hardmode")
	check(state.save_summary().level == "Das Dorf im Dschungel", "Menüinfo nennt das Level")

	# Spiel "neu starten": alles vergessen, dann Weiterspielen.
	state.reset()
	state.hard_mode = false
	change_scene_to_file(MAIN_MENU)
	await frames(4)
	texts = menu_buttons(menu)
	check(texts[0] == "Neues Spiel" and texts[1] == "Weiterspielen" and not ("Level wählen" in texts),
		"Mit Spielstand: Neues Spiel oben, Weiterspielen, noch keine Levelwahl (%s)" % [texts])
	menu._continue_game("")
	await create_timer(0.3).timeout
	await frames(8)
	check(scene_path() == LEVEL_2, "Weiterspielen lädt Level 2 (%s)" % scene_path())
	check(state.checkpoint_id == "l2_mitte", "Checkpoint wiederhergestellt")
	var player := current_scene.find_child("Player", true, false) as Node3D
	if player == null:
		player = get_first_node_in_group("player") as Node3D
	check(player != null and player.global_position.distance_to(Vector3(4, 1, -20)) < 1.5,
		"Spieler steht am Checkpoint (%s)" % [player.global_position if player else "kein Spieler"])
	check(state.has_item("shield") and state.has_flag("villager_freed") and state.has_note("monkey"),
		"Items, Flags und Notizen geladen")
	check(state.coins == 7 and state.score == 1200, "Münzen/Punkte wie beim Betreten (%d/%d)" % [state.coins, state.score])
	check(state.lives == 2, "Leben geladen")
	check(state.hard_mode, "Hardmode geladen")
	check(state.level_visits.get("level_2", 0) == visits, "Weiterspielen zählt keinen neuen Besuch")
	check(state.is_level_unlocked("level_2"), "Freigeschaltete Level geladen")

	# Game Over nach dem Laden: zurück an den Levelanfang mit dem gespeicherten Startstand.
	state.add_item("dynamite")
	state.lives = 1
	state.player_died(null, 0.1)
	await create_timer(2.6).timeout
	await frames(8)
	check(scene_path() == LEVEL_2 and not state.has_item("dynamite"), "Game Over nach dem Laden setzt auf den Levelanfang zurück")

	# Levelwechsel: Der Spielstand zeigt gleich aufs neue Level.
	state.level_completed(null, GREEN_PATH, 0.1)
	await create_timer(0.3).timeout
	await frames(8)
	check(scene_path() == GREEN_PATH, "Grüner Pfad geladen")
	var data: Dictionary = state._read_save()
	check(data.get("level_id") == "green_path" and data.get("checkpoint_id") == "", "Spielstand zeigt auf den Grünen Pfad ohne Checkpoint")
	check("green_path" in data.get("unlocked_levels", []), "Grüner Pfad freigeschaltet gespeichert")

	# Levelwahl erst, wenn alle spielbaren Level geschafft sind (Level 9 freigeschaltet).
	state.add_item("gas_mask")
	state.save_game()
	check(not state.all_levels_completed(), "Noch nicht alle Level geschafft")
	for level: Dictionary in state.LEVELS:
		if str(level.scene) != "":
			state.unlock_level(level.id)
	state.unlock_level("level_9")
	state.save_game()
	check(not state.all_levels_completed(), "Level 9 muss auch geschafft sein")
	state.set_flag("game_completed")
	state.save_game()
	check(state.all_levels_completed(), "Alle spielbaren Level geschafft")
	menu.show_main_menu()
	await frames(2)
	texts = menu_buttons(menu)
	check("Level wählen" in texts, "Nach dem Durchspielen: Level wählen (%s)" % [texts])
	menu.close()
	state.reset()
	menu._continue_game("level_2")
	await create_timer(0.3).timeout
	await frames(8)
	check(scene_path() == LEVEL_2, "Levelwahl lädt Level 2")
	check(not state.has_checkpoint(), "Levelwahl startet am Levelanfang")
	check(state.has_item("gas_mask"), "Levelwahl behält Items")
	check(state._level_start_id == "level_2", "Levelwahl merkt neuen Levelanfang")
	check(state.lives == state.max_lives, "Levelwahl mit vollen Leben")
	check(state._read_save().get("level_id") == "level_2", "Levelwahl speichert das gewählte Level")

	# Alter Spielstand ohne Modus: Standardmodus.
	var old: Dictionary = state._read_save()
	old.erase("hard_mode")
	state._apply_save(old)
	check(not state.hard_mode, "Alter Spielstand läuft im Standardmodus")

	# Neues Spiel fragt nach dem Modus und löscht den Spielstand erst mit der Wahl.
	menu.show_main_menu()
	await frames(2)
	(menu._main_buttons.get_child(0) as Button).pressed.emit()
	await frames(4)
	var modes: Array = menu._pages["modes"].get_children().filter(func(n: Node) -> bool: return n is Button)
	check(menu._pages["modes"].visible and state.has_save(), "Neues Spiel zeigt die Moduswahl, Spielstand noch da")
	check(modes[0].text == "Standardmodus" and modes[1].text == "Hardmode" and modes[0].has_focus(),
		"Standardmodus steht oben und ist vorgewählt")
	(modes[1] as Button).pressed.emit()
	await frames(4)
	check(state.hard_mode, "Hardmode gewählt")
	check(not state.has_save(), "Neues Spiel löscht den Spielstand")

	menu.show_main_menu()
	menu._show_page("modes")
	(modes[0] as Button).pressed.emit()
	await frames(4)
	check(not state.hard_mode, "Standardmodus gewählt")

	state.delete_save()
	print("FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
