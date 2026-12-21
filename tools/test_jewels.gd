extends SceneTree
## Juwelen, Item-Tore (Gas, Schlinge, Dynamit), Belohnungen und Bestzeiten.
## Run: godot --headless --path . --script res://tools/test_jewels.gd
const Spots := preload("res://scripts/jewel_spots.gd")
var failures := 0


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


func load_level(state: Node, id: String) -> void:
	change_scene_to_file(state.LEVELS[state.level_index(id)].scene)
	await frames(10)


func take(stash: Node, player: Node3D) -> void:
	var jewel := stash.get_node_or_null("Juwel")
	if jewel and is_instance_valid(jewel):
		jewel.call("_on_body_entered", player)


func _run() -> void:
	var state := root.get_node("GameState")
	state.reset()

	# Registrierung: 24 Juwelen in Akt 1, jedes Akt-1-Level hat drei.
	check(Spots.act_1_flags().size() == 24, "24 Juwelen in Akt 1 (%d)" % Spots.act_1_flags().size())
	for id: String in Spots.ACT_1:
		check(state.level_jewels(id).y == 3, "%s hat 3 Juwelen" % id)
	var seen := {}
	var unique := true
	for f in Spots.all_flags():
		if seen.has(f):
			unique = false
		seen[f] = true
	check(unique, "Juwel-Flags sind eindeutig")

	# Level 1: frei liegendes Juwel aufheben.
	await load_level(state, "level_1")
	var player := get_first_node_in_group("player") as Node3D
	var free_stash := current_scene.get_node_or_null("Versteck_jewel_l1_1")
	check(free_stash != null, "Versteck in Level 1 eingesetzt")
	take(free_stash, player)
	check(state.has_flag("jewel_l1_1") and state.jewel_count() == 1, "Juwel gefunden, Zähler 1")
	check(state.level_jewels("level_1") == Vector2i(1, 3), "Level 1: 1/3")

	# Gas-Tor: gas_zone vorhanden, Hinweis ohne Maske.
	var gas_stash := current_scene.get_node_or_null("Versteck_jewel_l1_2")
	check(gas_stash != null and gas_stash.get_node_or_null("Gas") != null, "Gas-Tor in Level 1")
	if gas_stash:
		var zone := gas_stash.get_node("Gas") as Area3D
		check(zone.global_basis.z.dot(Vector3.RIGHT) > 0.9, "Gas schiebt zum Hauptweg (+x) hinaus")
		gas_stash.call("_on_hint_body", player)
		check(gas_stash.get("_hint_told"), "Hinweis ohne Gasmaske")

	# Nach dem Neuladen liegt das gefundene Juwel nicht mehr da.
	await load_level(state, "level_1")
	var again := current_scene.get_node_or_null("Versteck_jewel_l1_1")
	check(again == null or again.get_node_or_null("Juwel") == null, "Gefundenes Juwel liegt nicht wieder da")

	# Schlinge: Korb fällt, dann liegt das Juwel unten.
	await load_level(state, "level_2")
	player = get_first_node_in_group("player") as Node3D
	var basket := current_scene.get_node_or_null("Versteck_jewel_l2_2")
	check(basket != null and basket.is_in_group("sling_target"), "Korb ist Ziel der Schlinge")
	if basket:
		var jewel := basket.get_node("Juwel") as Area3D
		check(not jewel.call("is_available"), "Juwel im Korb noch nicht greifbar")
		basket.call("sling_hit")
		await create_timer(1.2).timeout
		check(state.has_flag("jewel_l2_2_frei") and jewel.call("is_available"), "Nach dem Treffer liegt das Juwel unten")
		take(basket, player)
		check(state.has_flag("jewel_l2_2"), "Juwel aus dem Korb gefunden")

	# Dynamit: Geröll sprengen.
	await load_level(state, "green_path")
	player = get_first_node_in_group("player") as Node3D
	var rubble := current_scene.get_node_or_null("Versteck_jewel_gp_3")
	check(rubble != null and rubble.get_node_or_null("Geroellhaufen") != null, "Geröll im Grünen Pfad")
	if rubble:
		var wall := rubble.get_node("Geroellhaufen")
		check(wall.is_in_group("blast_target"), "Geröll ist Sprengziel")
		wall.call("blast")
		await frames(4)
		check((rubble.get_node("Juwel") as Area3D).call("is_available"), "Nach dem Sprengen liegt das Juwel frei")

	# Belohnungen: 6 Juwelen -> Notiz, 12 -> ein Herz mehr, ganzes Level -> Punkte.
	var lives_before: int = state.max_lives
	var flags := Spots.all_flags()
	var i := 0
	while state.jewel_count() < 6:
		if not state.has_flag(flags[i]):
			state.set_flag(flags[i])
		i += 1
	check(state.has_note("jewel_gates"), "6 Juwelen: Notiz Juwelentore")
	check("level_full_level_1" in state.jewel_rewards or state.level_jewels("level_1").x < 3, "Volles Level wird gemerkt")
	while state.jewel_count() < 12:
		if not state.has_flag(flags[i]):
			state.set_flag(flags[i])
		i += 1
	check(state.max_lives == lives_before + 1, "12 Juwelen: ein Herz mehr (%d)" % state.max_lives)
	check(state.raise_max_lives() and state.max_lives == state.MAX_LIVES_POTION + 1, "Lebenstrank wirkt zusätzlich")
	var max_after: int = state.max_lives
	state.set_flag(flags[0], false)
	state.set_flag(flags[0])
	check(state.max_lives == max_after, "Belohnung nicht doppelt")

	# Bestzeit
	await load_level(state, "level_1")
	state.level_time = 75.0
	state.level_completed(null, "res://scenes/level_2.tscn", 0.1)
	await create_timer(0.4).timeout
	await frames(6)
	check(is_equal_approx(float(state.best_times.get("level_1", -1)), 75.0), "Bestzeit Level 1 gemerkt")
	check(state.level_time < 2.0, "Zeit läuft im neuen Level von vorn")
	await load_level(state, "level_1")
	state.level_time = 90.0
	var text: String = state._record_level_time()
	check(is_equal_approx(float(state.best_times.level_1), 75.0) and text.contains("1:15"), "Langsamere Zeit ändert die Bestzeit nicht (%s)" % text.strip_edges())
	check(state.format_time(125.0) == "2:05", "Zeitformat")

	# Buch: Erfolge-Seite zeigt Juwelen und Bestzeit
	var book := root.get_node("Book")
	var page: String = book.call("_achievements_bbcode")
	check(page.contains("Der Dschungelpfad") and page.contains("Bestzeit 1:15"), "Buch zeigt Juwelen und Bestzeit")

	print("FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
