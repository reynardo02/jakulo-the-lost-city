extends SceneTree
## Prüft die Entscheidung in Level 2 (scripts/decisions.gd): Schlüssel der Wachen, Käfig oder
## Truhe, Portal und Trinkflasche in beiden Fällen, und die Folgen im Grünen Pfad, im Dorf und
## bei der Rückkehr zum großen Baum.
## godot --headless --path . --script res://tools/level2/test_village_decision.gd

var failures := 0
var state: Node


func check(ok: bool, text: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + text)
	if not ok:
		failures += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	_run.call_deferred()


func _load(path: String) -> Node3D:
	if current_scene:
		current_scene.queue_free()
		await frames(2)
	var level: Node3D = load(path).instantiate()
	root.add_child(level)
	current_scene = level
	await frames(8)
	return level


func _fresh() -> void:
	state.reset()
	state.clear_checkpoint()


## Das Portal wartet noch auf die Trinkflasche (require_bottle). Der Spieler läuft hinein und
## danach muss der Weg wirklich frei sein, auch die Sperre im Tor.
func _take_bottle(portal: Node, bottle: Node3D, after: String) -> void:
	check(not portal.call("is_active"), "Nach der %s fehlt dem Portal nur noch die Flasche" % after)
	var player := current_scene.get_node("Player") as Node3D
	player.global_position = bottle.global_position + Vector3(0, 0.1, 0)
	await frames(10)
	check(state.has_bottle and portal.call("is_active"), "Mit der Flasche ist das Portal nach der %s offen" % after)
	check(portal.get_node("Barrier").find_children("*", "CollisionShape3D", true, false).all(
		func(shape: CollisionShape3D) -> bool: return shape.disabled), "Die Sperre im Tor ist nach der %s weg" % after)


func _run() -> void:
	state = root.get_node("GameState")

	# --- Level 2 ohne Schlüssel: alles zu ---
	_fresh()
	var level := await _load("res://scenes/level_2.tscn")
	var key := level.get_node_or_null("Umgebung/Dorf/SchluesselWachen")
	var chest := level.get_node_or_null("Umgebung/Dorf/TruheWachen")
	var cage := level.get_node_or_null("Umgebung/Dorf/Kaefig")
	var portal := level.get_node("MagicPortal")
	var bottle := level.get_node("Umgebung/Dorf/Trinkflasche")
	check(key != null and key.get("item_id") == "village_key", "Schlüssel der Wachen liegt im Dorf")
	check(chest != null and chest.is_in_group("guard_chest"), "Truhe der Wachen steht im Dorf")
	check(not portal.call("is_active"), "Portal ist ohne Entscheidung zu")
	check(not bottle.visible, "Flasche liegt noch nicht auf dem Podest")
	_fresh()
	level = await _load("res://scenes/level_2.tscn")
	chest = level.get_node("Umgebung/Dorf/TruheWachen")
	cage = level.get_node("Umgebung/Dorf/Kaefig")
	portal = level.get_node("MagicPortal")
	bottle = level.get_node("Umgebung/Dorf/Trinkflasche")
	key = level.get_node("Umgebung/Dorf/SchluesselWachen")

	# Schlüssel aufheben (Spieler läuft hinein)
	var player := get_first_node_in_group("player") as Node3D
	player.global_position = key.global_position + Vector3(0, 0.3, 0)
	await frames(10)
	check(state.has_item("village_key"), "Schlüssel aufgehoben")
	check(state.has_flag("l2_key_taken"), "Schlüssel liegt nach einem Tod nicht noch einmal da")

	# --- Weg A: Truhe ---
	var coins_before: int = state.coins
	check(chest.call("open_chest"), "Truhe geht mit dem Schlüssel auf")
	await frames(3)
	check(state.coins == coins_before + Decisions.CHEST_COINS, "Truhe gibt %d Münzen" % Decisions.CHEST_COINS)
	check(Decisions.villager_left() and not Decisions.villager_freed(), "Entscheidung: Gefangener bleibt im Käfig")
	check(not state.has_item("village_key"), "Schlüssel ist verbraucht")
	check(bottle.visible, "Flasche liegt auch nach der Truhe auf dem Podest")
	await _take_bottle(portal, bottle, "Truhe")
	check(not chest.call("open_chest"), "Truhe geht nur einmal auf")
	check(cage.get_node("Prisoner").visible, "Gefangener sitzt weiter im Käfig")
	check(Decisions.trust() == 0, "Vertrauen 0 ohne Hilfe")

	# Folgen ohne Befreiung
	var village := await _load("res://scenes/peaceful_village.tscn")
	check(village.get("friend") == null, "Ohne Befreiung kein Freund im Dorf")
	check(village.get_node("Schamane").get("discount") == 0, "Ohne Befreiung kein Rabatt")
	check(String(village.call("_chief_greeting")).contains("im Käfig gelassen"), "Häuptling erinnert sich an den Käfig")
	var tree := await _load("res://scenes/level_3_return.tscn")
	await frames(2)
	check(tree.get_node_or_null("Rueckkehr/Bogenschuetzen/WipfelSchuetze") != null, "Ohne Freund bleibt der Schütze im Wipfel")

	# --- Weg B: Käfig ---
	_fresh()
	level = await _load("res://scenes/level_2.tscn")
	chest = level.get_node("Umgebung/Dorf/TruheWachen")
	cage = level.get_node("Umgebung/Dorf/Kaefig")
	portal = level.get_node("MagicPortal")
	bottle = level.get_node("Umgebung/Dorf/Trinkflasche")
	state.add_item("village_key")
	cage.call("complete")
	await frames(3)
	check(Decisions.villager_freed() and not Decisions.villager_left(), "Entscheidung: Gefangener befreit")
	check(bottle.visible, "Flasche liegt nach der Befreiung auf dem Podest")
	await _take_bottle(portal, bottle, "Befreiung")
	check(not chest.call("open_chest"), "Truhe bleibt nach der Befreiung zu")
	check(Decisions.trust() == 1, "Vertrauen 1 nach der Befreiung")

	var green := await _load("res://scenes/green_path.tscn")
	var coins_gp: int = state.coins
	green.call("_villager_word")
	check(state.coins == coins_gp + 3, "Prinzessin schenkt 3 Münzen")
	green.call("_villager_word")
	check(state.coins == coins_gp + 3, "… nur einmal")

	village = await _load("res://scenes/peaceful_village.tscn")
	var friend = village.get("friend")
	check(friend != null and friend.is_inside_tree(), "Befreiter steht im Dorf")
	var shaman := village.get_node("Schamane")
	check(shaman.get("discount") == Decisions.FRIEND_DISCOUNT, "Schamane gibt Rabatt")
	var life_price: int = shaman.get("life_price")
	check(shaman.call("_price", life_price) == life_price - Decisions.FRIEND_DISCOUNT, "Lebenstrank kostet weniger")
	check(life_price == 40 and int(shaman.get("bottle_price")) == 20, "Preise noch einmal verdoppelt (Paul 24.12.)")
	check(friend != null and String(friend.get_child(0).scene_file_path).ends_with("villager_amaru.glb"), "Amaru hat eigenes Modell")
	check(String(village.call("_chief_greeting")).contains("aus dem Käfig geholt"), "Häuptling dankt")

	tree = await _load("res://scenes/level_3_return.tscn")
	await frames(2)
	check(tree.get_node_or_null("Rueckkehr/Bogenschuetzen/WipfelSchuetze") != null, "Schütze im Wipfel bleibt auch mit Freund (Paul 22.12.)")

	print("Fehler: %d" % failures)
	quit(1 if failures > 0 else 0)
