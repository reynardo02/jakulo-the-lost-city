extends SceneTree
## Prüft die Rückkehr zum großen Baum (scenes/level_3_return.tscn): Levelkette, keine Affen,
## Bogenschützen unten und oben im Baum, Pfeile treffen ohne Schild und prallen mit Schild ab,
## ein Tritt besiegt einen Schützen (bleibt nach Neustart besiegt), vom Ast gestürzt ist er weg,
## das Wespennest vertreibt den Schützen auf dem Ast, und der Kronenhebel startet die alte
## Abschluss-Cutscene mit dem Dorfbewohner; das Höhlenportal führt nach Level 4.
## godot --headless --path . --script res://tools/level3/test_tree_return.gd

const SCENE := "res://scenes/level_3_return.tscn"

var failures := 0
var player: CharacterBody3D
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


func _load_level() -> Node3D:
	var level: Node3D = load(SCENE).instantiate()
	root.add_child(level)
	current_scene = level
	await frames(8)
	player = get_first_node_in_group("player") as CharacterBody3D
	return level


## Spieler hinstellen, Blick auf `look` (Schild zeigt dorthin).
func _place(pos: Vector3, look: Vector3) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	var flat := look - pos
	flat.y = 0.0
	var yaw := atan2(flat.x, flat.z)
	player.get_node("visuals").global_rotation.y = yaw


func _archer(level: Node3D, archer_name: String) -> Node3D:
	return level.get_node("Rueckkehr/Bogenschuetzen/" + archer_name) as Node3D


## Alle anderen Schützen still, damit nur einer schießt.
func _only(level: Node3D, keep: Node3D) -> void:
	for a in level.get_node("Rueckkehr/Bogenschuetzen").get_children():
		a.set_physics_process(a == keep)


func _run() -> void:
	state = root.get_node("GameState")
	state.reset()
	state.clear_checkpoint()

	# Levelkette: Dorf → Schwefelklamm → Rückkehr → Level 4
	var ri: int = state.level_index("tree_return")
	check(ri == state.level_index("sulfur_gorge") + 1 and ri + 1 == state.level_index("level_4"),
		"Rückkehr liegt zwischen Schwefelklamm und Level 4")
	check(state.LEVELS[ri].scene == SCENE, "LEVELS zeigt auf level_3_return.tscn")
	check(FileAccess.get_file_as_string("res://scenes/sulfur_gorge.tscn").contains('next_scene = "res://scenes/level_3_return.tscn"'),
		"Portal der Schwefelklamm führt zur Rückkehr")
	check(state.NOTES.has("archers"), "Notiz Bogenschützen vorhanden")

	var level := await _load_level()
	check(state.current_level_index() == ri, "Szene wird als Rückkehr erkannt")
	var flow := level.get_node("Ablauf")
	check(flow.get("return_mode") and flow.call("cave_visible"), "Höhlenweg ist bei der Rückkehr da")
	check(level.get_node("Abschluss/MagicPortal").get("next_scene") == "res://scenes/level_4.tscn", "Höhlenportal führt nach Level 4")
	var monkeys := level.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool:
		return n.get_script() != null and (n.get_script() as Script).resource_path.ends_with("sleeping_monkey.gd"))
	check(monkeys.is_empty(), "Keine schlafenden Affen mehr (%d)" % monkeys.size())
	check(level.get_node_or_null("Teil2_Baum/AffeAufAst") == null, "Affe auf dem Ast ist weg")
	var archers := level.get_node("Rueckkehr/Bogenschuetzen").get_children()
	var in_tree := archers.filter(func(a: Node3D) -> bool: return a.global_position.y > 5.0).size()
	check(archers.size() >= 6 and in_tree >= 3, "Bogenschützen unten und oben im Baum (%d, davon %d im Baum)" % [archers.size(), in_tree])
	check(not (level.get_node("Ausbau/Kaefig/BaroImKaefig") as Node3D).visible and not (level.get_node("Ausbau/Baro") as Node3D).visible,
		"Baro ist nicht mehr da, Käfig leer")
	var on_floor := 0
	var space := level.get_world_3d().direct_space_state
	for a: Node3D in archers:
		var q := PhysicsRayQueryParameters3D.create(a.global_position + Vector3.UP * 0.5, a.global_position + Vector3.DOWN * 0.3, 1)
		q.exclude = a.call("_excluded")
		if not space.intersect_ray(q).is_empty():
			on_floor += 1
	check(on_floor == archers.size(), "Alle Schützen stehen auf Boden (%d/%d)" % [on_floor, archers.size()])
	check(archers[0].call("has_animation", &"Shoot") and archers[0].call("has_animation", &"Down"),
		"Meshy-Animationen Schießen und Umfallen geladen")
	check(archers[0].find_child("Bogen", true, false) != null, "Bogen hängt an der Hand")

	# Schlinge schon im Gepäck, kein Wespennest, kein Nebel
	check(state.has_item("sling"), "Spieler hat die Schlinge schon")
	check(level.get_node_or_null("Teil2_Baum/Schlinge") == null, "Schlinge liegt nicht noch einmal im Baum")
	check(level.get_node_or_null("Teil2_Baum/Wespennest") == null and level.get_node_or_null("Teil2_Baum/NestAst") == null,
		"Kein Wespennest im Baum")
	check(String(level.get_node("Teil2_Baum/HinweisScheibe").get("hint")).begins_with("Ziel 2 von 2"), "Hinweise zählen 2 Ziele")
	var cut_anim := (level.get_node("EndeCutscene/AnimationPlayer") as AnimationPlayer)
	var water_line := false
	for an in cut_anim.get_animation_list():
		var a := cut_anim.get_animation(an)
		for t in a.get_track_count():
			if a.track_get_type(t) == Animation.TYPE_METHOD:
				for k in a.track_get_key_count(t):
					var ps: Array = a.method_track_get_params(t, k)
					if ps.size() >= 2 and String(ps[1]).contains("Wasser"):
						water_line = true
	check(not water_line, "Abschluss-Cutscene sagt nichts mehr vom abfließenden Wasser")
	check(level.get_node_or_null("EdgeFog") == null, "Kein Randnebel (Paul: ohne Nebel besser)")
	var env := (level.get_node("WorldEnvironment") as WorldEnvironment).environment
	check(not env.fog_enabled, "Kein Dunst im Level")

	# Sonne statt Regen, keine Flut
	check(not level.get_node("Regen").call("is_raining"), "Bei der Rückkehr regnet es nicht")
	check((level.get_node("DirectionalLight3D") as DirectionalLight3D).light_energy > 1.0, "Die Sonne scheint (Licht %.2f)" % (level.get_node("DirectionalLight3D") as DirectionalLight3D).light_energy)
	var water := level.get_node("Wasser")
	state.set_checkpoint("l3_wurzeln", Vector3(0, 1.3, -126.6))
	await frames(120)
	check(float(water.get("water_level")) < 0.0 and not water.call("is_rising"), "Kein steigendes Wasser (%.2f)" % float(water.get("water_level")))
	state.clear_checkpoint()

	# Die Wache ruft auf der Lichtung
	_only(level, null)
	player.global_position = Vector3(0, 0.3, -101)
	await frames(10)
	_place(Vector3(0, 0.3, -106), Vector3(0, 0, -120))
	var shout: Node = null
	for i in 60:
		await physics_frame
		shout = level.get_node_or_null("WacheRuft")
		if shout:
			break
	check(shout != null and shout.get("is_playing"), "Wache ruft auf der Lichtung (Untertitel-Szene)")
	check(state.has_flag("l3r_guard_called"), "Ruf ist gemerkt")
	check(not (level.get_node("Lichtung/Schleusentor") as Node3D).has_meta("opened"), "Schleuse bleibt zu")
	if shout:
		(shout.get_node("AnimationPlayer") as AnimationPlayer).stop()
		shout.call("_end")
	await frames(240)
	check(not (level.get_node("Lichtung/Wache") as Node3D).visible, "Wache rennt danach weg")

	# Ohne Schild trifft der Pfeil
	var a1 := _archer(level, "SumpfSchuetze1")
	_only(level, a1)
	var cry := a1.get("_cry") as AudioStreamPlayer3D
	check(not a1.get("_called") and not cry.playing, "Schütze schreit noch nicht, solange er den Spieler nicht sieht")
	_place(Vector3(0, 0.2, -28), a1.global_position)
	var cried := false
	for i in 40:
		await physics_frame
		cried = cried or cry.playing
	check(a1.get("_called") and cried and String(cry.stream.resource_path).contains("war_cry"),
		"Schütze stößt beim Entdecken einen Kampfschrei aus")
	var lives_before: int = state.lives
	for i in 400:
		await physics_frame
		if state.lives < lives_before:
			break
	check(state.lives == lives_before - 1, "Ohne Schild trifft ein Pfeil (Leben %d -> %d)" % [lives_before, state.lives])
	state.lives = 3
	await frames(90)

	# Mit Schild prallen die Pfeile ab
	state.add_item(state.SHIELD_ITEM)
	_place(Vector3(0, 0.2, -28), a1.global_position)
	await frames(10)
	Input.action_press("block")
	await frames(10)
	_place(player.global_position, a1.global_position)
	check(player.call("is_blocking"), "Schild ist oben")
	var shots := 0
	for i in 500:
		_place(player.global_position, a1.global_position)
		await physics_frame
		shots = maxi(shots, (a1.get("_arrows") as Array).size())
	check(state.lives == 3, "Mit Schild alle Pfeile geblockt (Leben %d)" % state.lives)
	check(shots > 0, "Der Schütze hat dabei geschossen")
	Input.action_release("block")
	await frames(60)

	# Spieler ganz nah: Der Schütze weicht langsam zurück
	var a2 := _archer(level, "SumpfSchuetze3")
	_only(level, a2)
	var a2_start := a2.global_position
	_place(a2_start + Vector3(0, 0.2, 2.0), a2_start)
	await frames(60)
	var moved := a2.global_position.distance_to(a2_start)
	check(moved > 0.3 and moved < 1.6, "Schütze weicht langsam zurück (%.2f m in 1 s)" % moved)
	check(a2.global_position.z < a2_start.z, "Er weicht vom Spieler weg aus")
	check(a2.get("_retreating"), "Er ist im Rückwärtsgang")
	_only(level, a1)

	# Tritt besiegt den Schützen
	var to_archer := a1.global_position - Vector3(0, 0, -28)
	to_archer.y = 0.0
	_place(a1.global_position - to_archer.normalized() * 1.6 + Vector3.UP * 0.2, a1.global_position)
	await frames(40)   # landen
	var kick0 := player.get_node("Tritt")
	check(kick0.call("start_kick"), "Tritt startet")
	await frames(90)
	check(a1.get("is_defeated"), "Tritt besiegt den Bogenschützen")
	check(state.has_flag(a1.call("defeated_flag")), "Besiegt-Flag gesetzt")
	check(not a1.is_in_group("kick_target"), "Besiegter Schütze ist kein Trittziel mehr")
	var lives_now: int = state.lives
	await frames(200)
	check(state.lives == lives_now, "Besiegter Schütze schießt nicht mehr")

	# Tritt auf dem Affenast: Der Schütze stürzt in die Tiefe
	var ast := _archer(level, "AstSchuetze")
	_only(level, null)
	var kick := player.get_node("Tritt")
	_place(Vector3(-1.36, 7.6, -127.36), ast.global_position)   # auf dem Affenast, 1,6 m vor ihm
	await frames(40)
	ast.set_physics_process(true)
	check(kick.call("start_kick"), "Tritt auf dem Ast startet")
	await frames(150)
	check(ast.get("is_defeated"), "Tritt schaltet den Schützen auf dem Ast aus")
	check(ast.global_position.y < 6.9 or not ast.visible, "Er ist vom Ast gestürzt (y %.1f)" % ast.global_position.y)
	var blocker_free := true
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-2.5, 8.2, -126.5), Vector3(-2.5, 8.2, -130.5), 1))
	if not hit.is_empty() and (hit.collider as Node).get_parent() == ast:
		blocker_free = false
	check(blocker_free, "Ast ist danach frei")

	# Tritt oben im Baum: Schütze fällt vom Kronenast
	var krone := _archer(level, "KronenastSchuetze")
	_only(level, krone)
	var krone_start := krone.global_position
	var dir := Vector3(3.46, 0, -127.5) - Vector3(krone.global_position.x, 0, krone.global_position.z)
	krone.set_physics_process(false)   # landen lassen, ohne dass er schon zurückweicht
	_place(krone.global_position + dir.normalized() * 1.5 + Vector3.UP * 0.2, krone.global_position)
	await frames(40)
	krone.set_physics_process(true)
	check(kick.call("start_kick"), "Tritt oben im Baum startet")
	await frames(180)
	check(krone.get("is_defeated"), "Kronenast-Schütze besiegt")
	check(krone.global_position.distance_to(krone_start) > 1.5 or not krone.visible,
		"Der Tritt schleudert ihn vom Kronenast (%s, sichtbar %s)" % [krone.global_position, krone.visible])

	# Neustart am Checkpoint: Besiegte bleiben besiegt
	state.set_checkpoint("l3_sumpf", Vector3(0, 0.3, -53))
	level.queue_free()
	await frames(2)
	level = await _load_level()
	await frames(5)
	check(_archer(level, "SumpfSchuetze1").get("is_defeated"), "Nach Neustart bleibt der Schütze besiegt")
	check(not _archer(level, "KronenastSchuetze").visible, "Abgestürzter Schütze ist nach Neustart weg")
	check(not _archer(level, "SumpfSchuetze2").get("is_defeated"), "Andere Schützen stehen noch")

	# Kronenhebel → alte Cutscene mit dem Dorfbewohner
	state.clear_checkpoint()
	level.queue_free()
	await frames(2)
	level = await _load_level()
	_only(level, null)
	player.global_position = Vector3(-0.8, 18.3, -126.6)
	await frames(5)
	level.get_node("Teil2_Baum/KronenHebel").call("pull")
	await frames(2)
	var end_scene := level.get_node("EndeCutscene")
	check(end_scene.get("is_playing"), "Kronenhebel startet die Abschluss-Cutscene mit dem Dorfbewohner")
	check(not level.get_node("Ausbau/Cutscenes/BaroRuf").get("is_playing"), "Baro ruft nicht")
	await frames(3)
	(end_scene.get_node("AnimationPlayer") as AnimationPlayer).stop()
	end_scene.call("_end")
	await frames(5)
	check((level.get_node("Abschluss/Dorfbewohner") as Node3D).visible, "Dorfbewohner zeigt den Höhleneingang")
	check(level.get_node("Abschluss/MagicPortal").call("is_active"), "Höhlenportal nach Akt 2 ist offen")

	print("Fehler: %d" % failures)
	quit(1 if failures > 0 else 0)
