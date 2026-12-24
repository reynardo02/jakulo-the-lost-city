extends SceneTree
## Schießstand im Dorf: 30 s für beide Runden zusammen, nach dem Sieg nur drei Wiederholungen.
##   godot --headless --fixed-fps 60 --path . -s res://tools/test_village_range.gd

var state: Node
var village: Node3D
var player: CharacterBody3D
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("OK   " if ok else "FAIL ", what)


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func load_village() -> void:
	if current_scene:
		current_scene.queue_free()
		await process_frame
	village = (load("res://scenes/peaceful_village.tscn") as PackedScene).instantiate()
	root.add_child(village)
	current_scene = village
	await frames(5)
	player = village.get_node("Player")


## Zum Stand gehen, ansprechen und das Gespräch beenden. true, wenn danach eine Runde läuft.
func talk() -> bool:
	village.result_time = 0.01
	player.global_position = village.stand.global_position + Vector3(0, 0.1, 1.5)
	await frames(5)
	var event := InputEventAction.new()
	event.action = "interact"
	event.pressed = true
	root.push_input(event)
	await frames(3)
	var scene := village.get_node_or_null("Gespraech")
	check(scene != null, "Spielleiter spricht")
	if scene:
		scene.call("_skip")
	await frames(5)
	return village.round_number > 0


func hit_all() -> void:
	for target in village.targets:
		target.sling_hit()


func run() -> void:
	state = root.get_node("GameState")
	state.reset()
	state.clear_checkpoint()
	await load_village()

	check(await talk() and village.round_number == 1, "Runde 1 läuft")
	check(village.remaining > 29.0 and village.remaining <= 30.0, "30 Sekunden am Start")
	await frames(600)
	hit_all()
	check(village.round_number == 2, "Runde 2 folgt")
	check(village.remaining > 19.0 and village.remaining < 20.5, "Runde 2 behält die Restzeit (%.1f s)" % village.remaining)
	await frames(1230)
	check(village.round_number == 0 and "Zeit um" in village.counter.text, "Nach 30 Sekunden insgesamt ist Schluss")
	check(state.coins == 5, "Fünf Münzen für Runde 1")

	for i in 4:
		check(await talk(), "Vor dem Sieg beliebig oft: Versuch %d" % (i + 2))
		village._finish("")
	check(village._replays_left() == 3, "Fehlversuche kosten keine Wiederholung")

	check(await talk(), "Siegversuch")
	hit_all()
	hit_all()
	check(village.round_number == 0 and state.coins == 10, "Beide Runden geschafft, zehn Münzen insgesamt")
	check("Noch 3 Wiederholungen" in village.counter.text, "Anzeige: " + village.counter.text.replace("\n", " / "))

	check(await talk() and village._replays_left() == 2, "Wiederholung 1")
	hit_all()
	hit_all()
	check(state.coins == 10, "Wiederholung bringt keine Münzen")
	check(await talk() and village._replays_left() == 1, "Wiederholung 2")
	player.global_position += Vector3(0, 0, 8)
	await frames(3)
	check(village.round_number == 0 and "Noch 1 Wiederholung." in village.counter.text, "Anzeige: " + village.counter.text.replace("\n", " / "))
	await load_village()
	check(village._replays_left() == 1, "Zähler bleibt nach dem Neuladen")
	check(await talk() and village._replays_left() == 0, "Wiederholung 3")
	hit_all()
	hit_all()
	check("Keine Wiederholung" in village.counter.text, "Anzeige: " + village.counter.text.replace("\n", " / "))
	check(not await talk(), "Vierte Wiederholung wird abgelehnt")
	check(player.is_physics_processing(), "Spieler kann sich danach bewegen")
	print("FEHLER: %d" % failures if failures else "ALLES OK")
	quit(1 if failures else 0)
