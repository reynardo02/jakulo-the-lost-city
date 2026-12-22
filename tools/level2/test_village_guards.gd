extends SceneTree
## Prüft die Wachen im Dorf von Level 2 (scripts/guard.gd): hinten rechts ist der Weg zur Truhe
## frei, Häuser verdecken die Sicht (auch den Sichtkegel), Hören allein führt nicht zur
## Verfolgung, eine entdeckende Wache rennt, ruft und holt die anderen.
## godot --headless --path . --script res://tools/level2/test_village_guards.gd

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


func _load() -> Node3D:
	if current_scene:
		current_scene.queue_free()
		await frames(2)
	state.reset()
	state.clear_checkpoint()
	var level: Node3D = load("res://scenes/level_2.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	await frames(8)
	return level


func _guard(level: Node3D, name: String) -> Node3D:
	return level.get_node("Umgebung/Dorf/wachen/" + name)


## Wache bleibt stehen und schaut auf `target`.
func _freeze_facing(guard: Node3D, target: Vector3) -> void:
	guard.set("look_sweep", 0.0)
	guard.set("patrol_offset", Vector3.ZERO)
	var d := target - guard.global_position
	guard.rotation.y = atan2(d.x, d.z)
	guard.set("_base_yaw", guard.rotation.y)


func _park(player: Node3D, pos: Vector3) -> void:
	player.global_position = pos
	player.set("velocity", Vector3.ZERO)


func _run() -> void:
	state = root.get_node("GameState")

	# --- hinten rechts: Truhe ohne Wache ---
	var level := await _load()
	var guards := level.get_node("Umgebung/Dorf/wachen").get_children()
	check(guards.size() == 3, "3 Wachen im Dorf (2 hinten rechts entfernt), sind %d" % guards.size())
	var chest: Node3D = level.get_node("Umgebung/Dorf/TruheWachen")
	var free := true
	for g in guards:
		var a: Vector3 = g.global_position
		var b: Vector3 = a + g.get("patrol_offset")
		var nearest := Geometry3D.get_closest_point_to_segment(chest.global_position, a, b)
		if nearest.distance_to(chest.global_position) <= float(g.get("view_distance")) + 1.0:
			free = false
			print("  sieht die Truhe: ", g.name)
	check(free, "keine Wache kann die Truhe von ihrem Posten aus sehen")

	# --- Haus verdeckt Sicht und Sichtkegel ---
	var player: Node3D = get_first_node_in_group("player")
	var fire := _guard(level, "WacheFeuer")
	var hut: Node3D = level.get_node("Umgebung/Dorf/huetten/Huette6")
	var behind := fire.global_position + (hut.global_position - fire.global_position).normalized() * 10.5
	behind.y = player.global_position.y
	_freeze_facing(fire, hut.global_position)
	_park(player, behind)
	await frames(10)
	var cone: MeshInstance3D = fire.get("_cone")
	var max_len := 0.0
	var center_len := 99.0
	var arrays := (cone.mesh as ArrayMesh).surface_get_arrays(0)
	for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		max_len = maxf(max_len, v.length())
		if absf(v.x) < 0.6 and v.length() > 0.1:
			center_len = minf(center_len, v.length())
	check(center_len < 8.5, "Sichtkegel endet am Haus (Mitte %.1f m von 13.5 m)" % center_len)
	check(max_len > 13.0, "neben dem Haus reicht der Kegel weit (%.1f m)" % max_len)
	for i in 120:
		_park(player, behind)
		await physics_frame
	check(float(fire.get("detection")) < 0.01, "hinter dem Haus wird der Spieler nicht gesehen (Anzeige %.2f)" % fire.get("detection"))

	# --- nur gehört: nachsehen, aber keine Verfolgung ---
	for i in 120:
		_park(player, behind)
		fire.call("hear_noise", player.global_position, 20.0)
		await physics_frame
	check(float(fire.get("detection")) <= 0.61, "nur gehört: Anzeige bleibt bei %.2f (≤ 0,6)" % fire.get("detection"))
	check(int(fire.get("awareness")) != 2, "nur gehört: keine Verfolgung")

	# --- gesehen: rennt los, ruft, alarmiert die anderen ---
	level = await _load()
	player = get_first_node_in_group("player")
	fire = _guard(level, "WacheFeuer")
	var front := _guard(level, "WachePatrouilleVorn")
	front.set("patrol_offset", Vector3.ZERO)
	var spot := fire.global_position + Vector3(0, 0, -9.0)
	spot.y = player.global_position.y
	_freeze_facing(fire, spot)
	var t := 0
	while int(fire.get("awareness")) != 2 and t < 180:
		_park(player, spot)
		await physics_frame
		t += 1
	check(int(fire.get("awareness")) == 2, "auf 9 m frei sichtbar: Verfolgung nach %.2f s" % (t / 60.0))
	var shout: Label3D = fire.get("_shout")
	check(shout.visible and shout.text == "Da ist er!", "Wache ruft „Da ist er!“")
	check(bool(front.get("_hurry")) and int(front.get("awareness")) == 1, "Wache vorn wurde alarmiert und rennt zur Stelle")
	check(front.get("_last_known").distance_to(spot) < 1.5, "Wache vorn kennt die Position des Spielers")
	# Abstand halten, damit sie nicht sofort fängt; Tempo messen
	var away := spot + Vector3(0, 0, -6.0)
	var start: Vector3 = fire.global_position
	for i in 30:
		_park(player, away)
		await physics_frame
	var speed := start.distance_to(fire.global_position) / 0.5
	check(speed > 4.5, "Wache rennt bei der Verfolgung (%.1f m/s)" % speed)

	# --- um ein Haus herumlaufen statt stehen zu bleiben ---
	level = await _load()
	player = get_first_node_in_group("player")
	fire = _guard(level, "WacheFeuer")
	hut = level.get_node("Umgebung/Dorf/huetten/Huette5")
	_park(player, Vector3(0, player.global_position.y, -170))
	var past := hut.global_position - fire.global_position
	fire.call("hear_alarm", hut.global_position + past.normalized() * 3.0, true)
	var d0: float = fire.global_position.distance_to(fire.get("_last_known"))
	for i in 240:
		await physics_frame
		if i % 20 == 0 and OS.has_environment("DEBUG_GUARDS"):
			print("  ", fire.global_position.snapped(Vector3.ONE * 0.1), " ", fire.get("awareness"), " ", fire.get("_last_known").snapped(Vector3.ONE * 0.1))
	var d1: float = fire.global_position.distance_to(fire.get("_last_known"))
	check(d1 < 1.0 or int(fire.get("awareness")) == 3, "Wache läuft um das Haus herum zur gemeldeten Stelle (%.1f → %.1f m)" % [d0, d1])

	print("FERTIG: %d Fehler" % failures)
	quit(1 if failures else 0)
