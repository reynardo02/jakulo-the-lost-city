extends SceneTree
## Prüft die Höhlenfabrik: Reihenfolge in LEVELS, Portal der Schaltkammer, Förderband, Stampfer,
## Treibsand, Leiter zum Brunnenraum, die drei Werke, Haupttor, Aufzug und Portal zu Level 6.
## Aufruf: godot --headless --fixed-fps 60 --path . -s res://tools/test_cave_factory.gd

const SCENE := "res://scenes/cave_factory.tscn"
const UP := 6.0

var failures := 0
var state: Node
var level: Node3D


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures += 1


func _run() -> void:
	state = root.get_node("GameState")
	check(state.level_index("cave_factory") == state.level_index("switch_chamber") + 1, "LEVELS: Höhlenfabrik nach der Schaltkammer")
	check(state.level_index("level_6") == state.level_index("cave_factory") + 1, "LEVELS: Level 6 nach der Höhlenfabrik")
	var sk := FileAccess.get_file_as_string("res://scenes/switch_chamber.tscn")
	check(sk.contains('next_scene = "res://scenes/cave_factory.tscn"'), "Portal der Schaltkammer führt in die Höhlenfabrik")
	for id in ["cf_james", "cf_foreman"]:
		check(state.NOTES.has(id), "Notiz %s" % id)
	state.reset()
	state.lives = 3
	await _load()
	var portal: Node3D = level.get_node("MagicPortal")
	check(portal.next_scene == "res://scenes/level_6.tscn", "Portal führt zu Level 6")
	check(level.get_tree().get_nodes_in_group("ladder").size() >= 2, "Zwei Leitern (Brunnenraum, Förderhalle)")
	await _walk_checks()
	await _route_checks()
	await _belt_checks()
	await _stamp_checks()
	await _pendulum_checks()
	await _sand_checks()
	await _werk_checks()
	await _restore_checks()
	print("CAVE FACTORY TEST FAILURES: ", failures)
	quit(1 if failures else 0)


## Spieler steht in der Halle auf festem Boden, die Galerie ist über die Gerüste erreichbar.
func _walk_checks() -> void:
	_teleport(Vector3(0, 0.3, -20))
	await _frames(40)
	check(level.player.is_on_floor() and absf(level.player.global_position.y) < 0.2, "Boden der Eingangshalle trägt")
	check(state.has_note("cf_james"), "Kreide von James freigeschaltet")
	check(state.has_flag("cf_james_seen"), "James zeigt sich auf der Galerie")
	var steps: Array = level.CLIMB
	var prev := Vector3(9, 0, -27)
	for step: Vector3 in steps:
		var gap := Vector2(step.x - prev.x, step.z - prev.z).length() - 2.6
		check(step.y - prev.y <= 1.05 and gap < 2.2, "Gerüststufe bei %s erreichbar" % step)
		prev = step
	_teleport(Vector3(-12.5, -6.8, -21.5))
	await _frames(30)
	check(absf(level.player.global_position.y + 7.0) < 0.3 and level.player.is_on_floor(), "Zwischenboden unter der Halle (erste Leiter)")
	_teleport(Vector3(-12.5, level.WELL_ROOM.position.y + 0.2, -27))
	await _frames(30)
	check(level.player.global_position.y < level.WELL_ROOM.position.y + 0.3 and level.player.is_on_floor(), "Brunnenraum eine Etage tiefer")
	check(state.lives == 3, "Brunnenraum ist keine Todeszone")
	_teleport(Vector3(-17.5, level.WELL_ROOM.position.y + 0.2, -22.4))
	await _frames(10)
	check(state.has_note("cf_foreman"), "Notiz des Vorarbeiters im Brunnenraum")
	var ladders := level.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n.get_script() == level.Ladder)
	check(ladders.size() >= 3, "Drei Leitern (zweimal hinab zum Brunnen, Förderhalle)")
	var hall: Vector2 = level.BIG_Z
	check(level.BOILER.z < hall.x and level.BOILER.z > hall.y and level.GEAR_MACHINE.z < hall.x and level.SAND_POOL.end.y <= hall.x, "Alle Werke stehen in der großen Halle")


## Deko, Säulen und Felsnasen dürfen nirgends den Weg versperren; alle Sprünge bleiben kurz genug.
func _route_checks() -> void:
	var foot: Array[Vector3] = [Vector3(0, 0, -1), Vector3(0, 0, -11), Vector3(0, 0, -22), Vector3(-9, 0, -23.5), Vector3(-12.5, 0, -26),
		Vector3(5, 0, -27), Vector3(0, UP, -49), Vector3(0, UP, -54), Vector3(-1.8, 0, -57.6), Vector3(0, UP, -78), Vector3(0, UP, -105),
		Vector3(0, UP, -118.5), Vector3(0, UP, -130.5), Vector3(0, UP, -142.5), Vector3(0, UP, -147), Vector3(0, UP, -158), Vector3(0, UP, -163),
		Vector3(-26.8, UP, -188), Vector3(-42.3, UP, -180), Vector3(27, UP, -185), Vector3(36.5, UP, -173), Vector3(36.5, UP, -180),
		Vector3(36.5, UP, -187), Vector3(5, UP, -200), Vector3(38.6, UP + 0.3, -228.6), Vector3(-46, UP, -211.7), Vector3(-60, UP, -211.7),
		Vector3(0, UP, -214), Vector3(0, UP, -219)]
	var mid: float = level.MID_ROOM.position.y
	var low: float = level.WELL_ROOM.position.y
	foot.append_array([Vector3(-12.5, mid, -23.4), Vector3(-15.2, mid, -27), Vector3(-12.5, mid, -31), Vector3(-12.5, low, -28.4), Vector3(-15.8, low, -29.5),
		Vector3(-7.5, low, -31.5), Vector3(-17.4, low, -22.2)])
	for step: Vector3 in level.CLIMB + level.GEAR_ROUTE + level.GEAR_ROUTE_2:
		foot.append(step)
	foot.append(level.GEAR_SPOT)
	for c: Vector2 in level.crate_path():
		foot.append(Vector3(c.x, UP + 0.6, c.y))
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.7
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 1
	query.exclude = [level.player.get_rid()]
	var space := level.get_world_3d().direct_space_state
	var blocked := []
	for at in foot:
		query.transform.origin = at + Vector3.UP * 0.95
		for hit in space.intersect_shape(query, 1):
			blocked.append("%s (%s)" % [at, hit.collider.name])
	check(blocked.is_empty(), "Alle %d Wegpunkte sind frei %s" % [foot.size(), blocked])
	var path: Array = level.crate_path()
	var widest := 0.0
	for i in path.size() - 1:
		widest = maxf(widest, path[i].distance_to(path[i + 1]) - 1.5)
	check(widest < 3.0, "Kisten im Sandbecken liegen in Sprungweite (größte Lücke %.1f m)" % widest)
	# Die krumme Mauer hält dicht: Strahlen nach außen treffen überall auf Stein.
	var gaps := []
	for side in [-1, 1]:
		for z in range(-60, -230, -3):
			var y := UP + 1.5
			var ray := PhysicsRayQueryParameters3D.create(Vector3(side * 40.5, y, z), Vector3(side * 75.0, y, z), 1)
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or absf(hit.position.x) > level.wall_at(side, z) + 0.6:
				if not (side < 0 and z < -209.5 and z > -214.0):
					gaps.append([side, z])
	check(gaps.is_empty(), "Hallenwand ohne Lücken %s" % [gaps])


## Kranlasten über dem Steg schwingen und kosten ein Leben.
func _pendulum_checks() -> void:
	var a0: float = level.pendulum_angle(0, 0.0)
	var a1: float = level.pendulum_angle(0, level.PENDULUM_PERIOD / 4.0)
	check(absf(a1 - a0) > 0.4, "Kranlast schwingt")
	state.lives = 3
	# Zeitpunkt suchen, an dem die erste Last durch die Mitte geht
	level.clock = 0.0
	while absf(level.pendulum_angle(0, level.clock)) > 0.05:
		level.clock += 0.02
	level.clock -= 0.25
	level._stamp_hit_lock = 0.0
	_teleport(Vector3(0, UP + 0.3, level.PENDULUMS[0][0]))
	await _frames(40)
	check(state.lives == 2, "Kranlast kostet ein Leben")
	await _frames(80)


func _belt_checks() -> void:
	_teleport(Vector3(0, UP + 0.3, -60.5))
	await _frames(30)
	var z0: float = level.player.global_position.z
	await _frames(60)
	var z1: float = level.player.global_position.z
	check(z1 - z0 > 1.5, "Förderband trägt den Spieler zurück (%.1f m in 1 s)" % (z1 - z0))


func _stamp_checks() -> void:
	state.lives = 3
	var z: float = level.STAMPS[0][0]
	# Kurz bevor der Stampfer fällt unter ihn stellen
	var t: float = level.clock + level.STAMPS[0][1]
	var c := fposmod(t, level.STAMP_PERIOD)
	var wait := fposmod(1.55 - c, level.STAMP_PERIOD)
	await _frames(int(wait * 60))
	_teleport(Vector3(0, UP + 0.2, z))
	await _frames(25)
	check(state.lives == 2, "Stampfer kostet ein Leben")
	state.lives = 3


func _sand_checks() -> void:
	_teleport(Vector3(4, 0.4, -85))
	await _frames(30)
	var sand: Area3D = level.get_node("TreibsandFoerderhalle")
	check(sand.sink > 0.2, "Treibsand unter dem Band zieht hinunter")
	_teleport(Vector3(-1.8, 0.3, -57.8))
	await _frames(20)
	check(sand.sink < 0.2, "Steinboden vor der Leiter ist fest")


func _werk_checks() -> void:
	check(level.gate.visible, "Haupttor ist zu")
	check(not level.lift_up, "Aufzug steht unten")
	# Zahnradwerk
	_teleport(level.GEAR_SPOT + Vector3(0, 0.3, 0))
	await _frames(20)
	check(level.interact_here(), "Zahnrad nehmen")
	check(state.has_flag("cf_gear_taken"), "Zahnrad genommen")
	_teleport(level.GEAR_MACHINE + Vector3(3.0, 0.3, 0))
	await _frames(10)
	check(level.interact_here() and state.has_flag("cf_fix_gears"), "Zahnradwerk läuft")
	# Kesselhaus: falsches Ventil öffnen kostet ein Leben
	state.lives = 3
	var valves: Array = level.VALVES
	_teleport(valves[0].pos + Vector3(-1.0, 0.3, 0))
	await _frames(10)
	level.interact_here()
	check(state.lives == 3 and level.valve_state[0], "Grünes Ventil auf, kein Dampf")
	_teleport(valves[2].pos + Vector3(-1.0, 0.3, 0))
	await _frames(10)
	level.interact_here()
	check(not state.has_flag("cf_fix_steam"), "Rot noch offen: Druck stimmt nicht")
	_teleport(valves[1].pos + Vector3(-1.0, 0.3, 0))
	await _frames(10)
	level.interact_here()
	check(state.has_flag("cf_fix_steam"), "Ventile richtig: Kesselhaus arbeitet")
	# Sandschleuse
	_teleport(level.CRANK_POS + Vector3(0, 0.3, 0.6))
	await _frames(10)
	check(level.interact_here() and state.has_flag("cf_bar_pulled"), "Eisenstange aus der Kurbel")
	check(level.interact_here() and state.has_flag("cf_fix_sand"), "Schleuse zu")
	_teleport(Vector3(20, UP + 0.4, -215))
	await _frames(60)
	check(level.sand_area.sink < 0.05, "Nach dem Schließen kein Treibsand mehr")
	await _frames(220)
	check(state.has_flag("cf_gate_open") and not level.gate.visible, "Haupttor offen")
	# Aufzug
	_teleport(level.lift.global_position + Vector3(1.4, 0.6, -1.4))
	await _frames(20)
	var y0: float = level.lift.global_position.y
	check(level.interact_here(), "Aufzug starten")
	await _frames(int(level.LIFT_TIME * 60) + 30)
	check(level.lift.global_position.y - y0 > level.LIFT_RISE - 0.2, "Aufzug ist oben")
	check(level.player.global_position.y > UP + level.LIFT_RISE - 0.5, "Spieler ist mitgefahren")


func _restore_checks() -> void:
	await _load()
	check(not level.gate.visible, "Tor bleibt nach Neuladen offen")
	check(level.gear_wheel.visible, "Zahnrad dreht sich nach Neuladen")
	check(not level.sand_area.monitoring, "Schleuse bleibt zu")


func _load() -> void:
	if level:
		level.queue_free()
		await process_frame
	level = (load(SCENE) as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
	await _frames(5)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _teleport(pos: Vector3) -> void:
	level.player.global_position = pos
	level.player.velocity = Vector3.ZERO
	level.player.reset_physics_interpolation()
