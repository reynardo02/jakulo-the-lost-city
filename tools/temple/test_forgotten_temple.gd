extends SceneTree
## Vergessener Tempel: Platz in der Levelkette, Gorillamutter (aufrecht greift sie an, geduckt
## kommt man durch die Engstelle), schwebende Plattformen (erreichbar, tragen den Spieler),
## Lianen, Jaguare mit eigenen Flags, Portal.
##   godot --headless --path . -s res://tools/temple/test_forgotten_temple.gd

const BUILDER := preload("res://tools/temple/build_forgotten_temple.gd")
## Gemessen mit dem Spieler (19.12.): kurzer Sprung 4,6 m, weiter Sprung (zweimal SPRINGEN) 6,9 m,
## Scheitel 1,3 m über dem Absprung.
const MAX_GAP := 5.0
const MAX_RISE := 0.8

var _failed := false
var _state: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FAIL ") + text)
	if not ok:
		_failed = true


func _frames(n: int) -> void:
	for k in n:
		await physics_frame


func _run() -> void:
	_state = root.get_node("GameState")
	_state.reset()
	_state.clear_checkpoint()

	# Levelkette: Level 3 → Tempel → (bis es das Dorf gibt) Level 4
	var ti: int = _state.level_index("forgotten_temple")
	_check(ti == _state.level_index("level_3") + 1 and ti + 1 == _state.level_index("level_4"), "Tempel liegt zwischen Level 3 und Level 4")
	_check(FileAccess.get_file_as_string("res://scenes/level3/rescue_paths.tscn").contains('next_scene = "res://scenes/forgotten_temple.tscn"'),
		"Portal am geheimen Pfad in Level 3 führt in den Tempel")

	# Sprungweiten zwischen den Plattformen (auch in der ungünstigsten Stellung der gleitenden)
	var stops := [["Kante", Vector3(0, 0, BUILDER.COURT_END), 0.0, Vector3.ZERO]]
	var vine_i := 0
	for p in BUILDER.PLATFORMS:
		var top: Vector3 = p[1]
		if vine_i < BUILDER.VINES.size() and top.z < (BUILDER.VINES[vine_i][1] as Vector3).z:
			var v: Array = BUILDER.VINES[vine_i]
			stops.append([v[0], (v[1] as Vector3) - Vector3(0, v[2], 0) - Vector3(0, 1.6, 0), 0.0, Vector3.ZERO])
			vine_i += 1
		stops.append([p[0], top, (p[2] as float) * 0.45, p[3]])
	stops.append(["Ebene", Vector3(0, 0, BUILDER.LEDGE_Z), 0.0, Vector3.ZERO])
	for i in stops.size() - 1:
		var a: Array = stops[i]
		var b: Array = stops[i + 1]
		var best := INF
		for ta in [0.0, 1.0]:
			for tb in [0.0, 1.0]:
				var pa: Vector3 = (a[1] as Vector3) + (a[3] as Vector3) * ta
				var pb: Vector3 = (b[1] as Vector3) + (b[3] as Vector3) * tb
				best = minf(best, Vector2(pb.x - pa.x, pb.z - pa.z).length() - a[2] - b[2])
		var rise: float = (b[1] as Vector3).y - (a[1] as Vector3).y
		_check(best <= MAX_GAP and rise <= MAX_RISE, "%s → %s: Lücke %.1f m, Anstieg %.1f m" % [a[0], b[0], best, rise])

	var scene: Node3D = load("res://scenes/forgotten_temple.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await _frames(5)
	var player := scene.get_node("Player") as CharacterBody3D
	var mother := scene.get_node("Gorillas/Gorillamutter") as CharacterBody3D
	var ap := mother.find_children("*", "AnimationPlayer", true, false)
	_check(ap.size() > 0 and (ap[0] as AnimationPlayer).has_animation("ChestPound") and (ap[0] as AnimationPlayer).has_animation("Run"),
		"Gorillamutter hat Meshy-Animationen (ChestPound, Run, ...)")
	_check(scene.get_node("Abgrund/Plattformen").get_child_count() >= BUILDER.PLATFORMS.size(), "alle Plattformen gebaut")
	_check(scene.find_children("Liane*", "", true, false).size() == 2, "zwei Lianen im Abgrund")
	_check(scene.get_node("Abgrund").find_children("KillZoneAbgrund", "Area3D", true, false).size() == 1, "Todeszone unter dem Abgrund")
	var jaguars := scene.get_node("Jaguare").get_children()
	_check(jaguars.size() == 2, "zwei Jaguare auf der Ebene")
	var portal := scene.get_node("MagicPortal")
	_check(portal.get("next_scene") == "res://scenes/level_4.tscn", "Portal führt weiter zu Level 4")

	# Gorillamutter: geduckt im Streifen neben dem Nest ist man kein Eindringling, aufrecht schon
	player.global_position = Vector3(7.0, 0.2, BUILDER.BABY_POS.z)
	await _frames(2)
	player.set("is_sneaking", true)
	_check(not mother.call("is_intruder", player), "geduckt 7 m neben dem Kind: geduldet")
	player.set("is_sneaking", false)
	_check(mother.call("is_intruder", player), "aufrecht 7 m neben dem Kind: Eindringling")
	player.global_position = Vector3(12.0, 0.2, BUILDER.BABY_POS.z + 9.0)
	await _frames(2)
	_check(not mother.call("is_intruder", player), "am Hofrand vor der Engstelle: geduldet")

	# Engstelle: außen gesperrt, innen frei
	var space := scene.get_world_3d().direct_space_state
	for side in [-1.0, 1.0]:
		var ray := PhysicsRayQueryParameters3D.create(Vector3(side * 12.5, 1.0, _baby_z() + 9.0), Vector3(side * 12.5, 1.0, _baby_z() - 9.0))
		ray.exclude = [player.get_rid()]
		_check(not space.intersect_ray(ray).is_empty(), "Außenbahn %s an der Engstelle versperrt" % ("links" if side < 0 else "rechts"))
		var inner := PhysicsRayQueryParameters3D.create(Vector3(side * 7.0, 1.0, _baby_z() + 9.0), Vector3(side * 7.0, 1.0, _baby_z() - 9.0))
		inner.exclude = [player.get_rid()]
		_check(space.intersect_ray(inner).is_empty(), "Streifen %s neben dem Nest frei" % ("links" if side < 0 else "rechts"))

	# Aufrecht zu nahe: sie warnt, stürmt los und wirft den Spieler um
	var lives: int = _state.lives
	player.global_position = Vector3(6.5, 0.2, BUILDER.BABY_POS.z + 1.0)
	player.velocity = Vector3.ZERO
	var warned := false
	var hit := false
	for k in 360:
		await physics_frame
		if mother.get("state") == 1:
			warned = true
		if _state.lives < lives or player.call("is_knocked_down"):
			hit = true
			break
	_check(warned, "Gorillamutter warnt zuerst (Brusttrommeln)")
	_check(hit and _state.lives == lives - 1, "dann stürmt sie los: umgeworfen, ein Leben weg")
	await _frames(240)
	var home: Vector3 = BUILDER.MOTHER_POS
	for k in 400:
		if mother.get("state") == 0:
			break
		await physics_frame
	_check(mother.get("state") == 0 and Vector2(mother.global_position.x - home.x, mother.global_position.z - home.z).length() < 1.0,
		"danach geht sie zurück zu ihrem Kind")

	# Geduckt durch die Engstelle laufen: kein Angriff
	_state.lives = lives
	player.global_position = Vector3(-7.0, 0.2, BUILDER.BABY_POS.z + 9.0)
	player.velocity = Vector3.ZERO
	await _frames(20)
	Input.action_press("crouch")
	await _frames(2)
	Input.action_release("crouch")
	await _frames(5)
	_check(player.get("is_sneaking") == true, "Spieler ist geduckt")
	Input.action_press("move_forward")
	var start_z := player.global_position.z
	var attacked := false
	for k in 480:
		await physics_frame
		if mother.get("state") != 0:
			attacked = true
		if player.global_position.z < BUILDER.BABY_POS.z - 9.0:
			break
	Input.action_release("move_forward")
	print("geduckt von z %.1f bis %.1f" % [start_z, player.global_position.z])
	_check(player.global_position.z < BUILDER.BABY_POS.z - 6.0, "geduckt durch die Engstelle gekommen")
	_check(not attacked, "geduckt bleibt die Gorillamutter ruhig")
	Input.action_press("crouch")
	await _frames(2)
	Input.action_release("crouch")

	# Gleitende Plattform trägt den Spieler mit
	var p3 := scene.get_node("Abgrund/Plattformen/P3") as Node3D
	await _frames(2)
	player.global_position = p3.global_position + Vector3(0, 0.3, 0)
	player.velocity = Vector3.ZERO
	await _frames(30)
	var on_start := player.global_position
	var plat_start := p3.global_position
	await _frames(120)
	var moved := p3.global_position - plat_start
	var carried := player.global_position - on_start
	print("P3 bewegt ", moved, " Spieler ", carried)
	_check(moved.length() > 0.5 and player.global_position.y > 0.0 and (carried - moved).length() < 0.6,
		"gleitende Plattform trägt den Spieler")

	# Jaguare: eigene Flags, der Jaguar aus Level 1 lässt sie nicht verschwinden
	var flags := {}
	for j in jaguars:
		flags[j.get("cleared_flag")] = true
	_check(flags.size() == 2 and not flags.has("jaguar_evaded"), "jeder Jaguar hat ein eigenes Flag")

	scene.queue_free()
	await _frames(2)
	_state.set_flag("jaguar_evaded")
	var again: Node3D = load("res://scenes/forgotten_temple.tscn").instantiate()
	root.add_child(again)
	await _frames(3)
	_check(again.get_node("Jaguare").get_child_count() == 2, "Jaguar aus Level 1 geschafft: Tempel-Jaguare bleiben")
	again.queue_free()
	await _frames(2)

	print("FERTIG: ", "FEHLER" if _failed else "alles ok")
	quit(1 if _failed else 0)


func _baby_z() -> float:
	return BUILDER.BABY_POS.z
