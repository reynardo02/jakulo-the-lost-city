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
	for id in ["cf_james", "cf_foreman", "cf_secret"]:
		check(state.NOTES.has(id), "Notiz %s" % id)
	state.reset()
	state.lives = 3
	await _load()
	var portal: Node3D = level.get_node("MagicPortal")
	check(portal.next_scene == "res://scenes/level_6.tscn", "Portal führt zu Level 6")
	check(level.get_tree().get_nodes_in_group("ladder").size() >= 2, "Zwei Leitern (Brunnenraum, Förderhalle)")
	await _walk_checks()
	await _route_checks()
	await _secret_checks()
	await _belt_checks()
	await _stamp_checks()
	await _chain_checks()
	await _pendulum_checks()
	await _sand_checks()
	await _lift_scene_checks()
	await _werk_checks()
	await _restore_checks()
	await _secret_blast_checks()
	print("CAVE FACTORY TEST FAILURES: ", failures)
	quit(1 if failures else 0)


## Spieler steht in der Halle auf festem Boden, die Galerie ist über die Gerüste erreichbar.
func _walk_checks() -> void:
	_teleport(Vector3(0, 0.3, -20))
	await _frames(40)
	check(level.player.is_on_floor() and absf(level.player.global_position.y) < 0.2, "Boden der Eingangshalle trägt")
	check(state.has_note("cf_james"), "Notiz zu James freigeschaltet")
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
	check(level.loads_free == [true, true], "James hat die Kranlasten gelöst")
	state.lives = 3
	# Zeitpunkt suchen, an dem die erste Last durch die Mitte geht
	while absf(level.pendulum_angle(0, level.clock)) > 0.05:
		await physics_frame
	level._stamp_hit_lock = 0.0
	_teleport(Vector3(0, UP + 0.05, level.PENDULUMS[0][0]))
	var side := 0.0
	for i in 330:
		await physics_frame
		side = maxf(side, absf(level.player.global_position.x))
		if state.lives < 3:
			break
	check(side > 2.0, "Kranlast schleudert den Spieler seitlich vom Steg (%.1f m)" % side)
	check(state.lives == 2, "Der Treffer samt Sturz kostet genau ein Leben")
	# Der Tod lädt das Level neu
	await _frames(90)
	level = current_scene
	state.lives = 3


func _belt_checks() -> void:
	check(level.belts[0].constant_linear_velocity.z < 0.0, "Band läuft anfangs in Spielrichtung")
	_teleport(Vector3(0, UP + 0.1, -54))
	await _frames(20)
	check(level.james.visible and state.has_flag("cf_james_belt"), "James steht am Hebel des Förderbands")
	await _frames(50)
	_teleport(Vector3(0, UP + 0.3, -60.5))
	await _frames(20)
	var z0: float = level.player.global_position.z
	await _frames(60)
	var z1: float = level.player.global_position.z
	check(z1 - z0 > 1.5, "Nach James' Eingriff trägt das Band zurück (%.1f m in 1 s)" % (z1 - z0))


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
	check(level.player.is_knocked_down(), "Stampfer wirft den Spieler um")
	state.lives = 3
	await _frames(200)
	check(not level.player.is_knocked_down() and state.lives == 3, "Er steht danach wieder auf")


func _sand_checks() -> void:
	var sand: Area3D = level.get_node("TreibsandFoerderhalle")
	for run in [false, true]:
		_teleport(Vector3(4, 0.4, -70))
		await _frames(3)
		while not level.player.is_on_floor():
			await physics_frame
		if run:
			_face_forward()
			Input.action_press("move_forward")
		var n := 0
		var early := 0.0
		while sand.sink < 1.0 and n < 300 and is_instance_valid(sand):
			await physics_frame
			n += 1
			if n == 15:
				early = sand._visual_home.y - sand._visuals.position.y
			if sand.sink > 0.9:
				break
		Input.action_release("move_forward")
		check(n < 110 and n > 30, "Treibsand zieht %s nach %.1f s hinunter" % ["im Lauf" if run else "im Stand", n / 60.0])
		check(early > 0.15, "Einsinken nach 0,25 s sichtbar (%.2f m)" % early)
		_teleport(Vector3(-1.8, 0.3, -57.8))
		await _frames(30)
		check(sand.sink < 0.2, "Steinboden vor der Leiter ist fest")


func _face_forward() -> void:
	(level.player.get_node("CameraPivot") as Node3D).global_rotation = Vector3(0, PI, 0)


## Der Geheimgang: von außen zu, ein Tritt gegen die Kerben öffnet ihn.
func _secret_checks() -> void:
	check(str(state.NOTES["mine_map"].text).contains("Drei Kerben"), "Grubenkarte nennt die Stelle")
	var z: float = (level.SECRET_Z.x + level.SECRET_Z.y) / 2
	var space := level.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(Vector3(level.SECRET_X - 1, 1, z), Vector3(level.SECRET_X + 5.5, 1, z), 1)
	check(not space.intersect_ray(ray).is_empty(), "Geheimgang ist zu")
	_teleport(Vector3(level.SECRET_X - 1.1, 0.1, z))
	await _frames(20)
	level.player.get_node("Tritt").start_kick()
	await _frames(90)
	check(state.has_flag("cf_secret_open"), "Tritt schlägt die hohle Wand ein")
	check(space.intersect_ray(ray).is_empty(), "Geheimgang ist offen")
	# Wirklich hineinlaufen: hinter der Werkbank in den Gang
	_teleport(Vector3(level.SECRET_X - 1.1, 0.1, z))
	(level.player.get_node("CameraPivot") as Node3D).global_rotation = Vector3(0, PI / 2, 0)
	Input.action_press("move_forward")
	await _frames(100)
	Input.action_release("move_forward")
	check(level.player.global_position.x > level.SECRET_X + 3.0, "Spieler läuft in den Geheimgang (x %.1f)" % level.player.global_position.x)
	# Zugang zur Wand aus der Halle, zwischen Werkbank und Pfeiler hindurch
	_teleport(Vector3(11.5, 0.1, -16.8))
	(level.player.get_node("CameraPivot") as Node3D).global_rotation = Vector3(0, PI / 2, 0)
	Input.action_press("move_forward")
	await _frames(70)
	Input.action_release("move_forward")
	check(level.player.global_position.x > level.SECRET_X - 1.5, "Die Wandstelle ist aus der Halle erreichbar (x %.1f)" % level.player.global_position.x)
	var room: AABB = level.SECRET_ROOM
	_teleport(Vector3(room.get_center().x - 0.6, 0.2, room.get_center().z))
	await _frames(20)
	check(level.player.is_on_floor() and state.has_note("cf_secret"), "Kammer mit Notiz erreichbar")


## Alle drei Ketten: anlaufen, springen, greifen, einmal ausschwingen, abspringen, drüben landen.
func _chain_checks() -> void:
	var goals := [Vector2(-116.5, -120.5), Vector2(-128.5, -132.5), Vector2(-140.5, -145.0)]
	var starts := [-105.5, -117.6, -129.6]
	var chains := level.get_children().filter(func(n: Node) -> bool: return n.get_script() == level.Vine)
	for i in 3:
		for degrees in [8.0, 18.0, 26.0]:
			state.lives = 3
			_teleport(Vector3(0, UP + 0.1, starts[i]))
			chains[i].angle = 0.0
			chains[i].angular_velocity = 0.0
			await _frames(12)
			_face_forward()
			var edge: float = [-108.0, -120.5, -132.5][i]
			Input.action_press("move_forward")
			var grabbed := false
			var most := 0.0
			for n in 420:
				await physics_frame
				var p: CharacterBody3D = level.player
				if not grabbed and p.is_on_floor() and p.global_position.z < edge + 0.35:
					Input.action_press("jump")
				elif p.current_vine and not grabbed:
					grabbed = true
					Input.action_release("jump")
				elif p.current_vine:
					most = maxf(most, absf(p.current_vine.angle))
					var ahead: bool = p.current_vine.get_hold_velocity().z < -0.3
					if ahead and rad_to_deg(absf(p.current_vine.angle)) > degrees and p.global_position.z < chains[i].global_position.z:
						Input.action_press("jump")
				elif grabbed:
					Input.action_release("jump")
					if p.is_on_floor() or p.global_position.y < UP - 3.0:
						break
			Input.action_release("jump")
			Input.action_release("move_forward")
			var z: float = level.player.global_position.z
			var ok: bool = grabbed and level.player.global_position.y > UP - 0.3 and z < goals[i].x + 0.3 and z > goals[i].y - 0.3
			check(ok, "Kette %d, Absprung ab %d°: drüben gelandet (z %.1f, Ausschlag %.0f°)" % [i + 1, degrees, z, rad_to_deg(most)])


## James fährt vor den Augen des Spielers mit dem Aufzug hinauf, das Tor fällt, der Aufzug kommt zurück.
func _lift_scene_checks() -> void:
	var home: float = level.lift.global_position.y
	check(level.gate.position.y > level._gate_home + 5.0, "Haupttor steht zuerst offen")
	_teleport(Vector3(0, UP + 0.1, -168))
	await _frames(300)
	check(absf(level.gate.position.y - level._gate_home) < 0.05, "Tor ist hinter James heruntergekracht")
	check(level.lift.global_position.y > home + 1.0 and absf(level.james.global_position.y - level.lift.global_position.y - 0.2) < 0.1, "James fährt mit dem Aufzug hinauf")
	await _frames(840)
	check(not level.james.visible and not level.lift_moving, "James ist weg")
	check(absf(level.lift.global_position.y - home) < 0.05, "Aufzug steht wieder unten")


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
	# Sandschleuse: steht still, bis sie repariert ist, danach dreht sich das Rad und der Sand strömt.
	var wheel_before: Basis = level.sluice_wheel.basis
	await _frames(10)
	check(not level.sand_stream.emitting and level.sluice_wheel.basis.is_equal_approx(wheel_before), "Vor der Reparatur: kein Sandstrom, Rad steht")
	_teleport(level.CRANK_POS + Vector3(0, 0.3, 0.6))
	await _frames(10)
	check(level.interact_here() and state.has_flag("cf_bar_pulled"), "Eisenstange aus der Kurbel")
	check(level.interact_here() and state.has_flag("cf_fix_sand"), "Schleuse aufgedreht")
	await _frames(10)
	check(level.sand_stream.emitting and not level.sluice_wheel.basis.is_equal_approx(wheel_before), "Nach der Reparatur: Sand strömt, Rad dreht sich")
	_teleport(Vector3(20, UP + 0.4, -215))
	await _frames(45)
	check(level.sand_area.sink > 0.3, "Auch nach der Reparatur sinkt man im Becken ein (%.2f)" % level.sand_area.sink)
	var last_crate: Vector2 = level.crate_path()[-1]
	_teleport(Vector3(last_crate.x, UP + 0.8, last_crate.y))
	await _frames(60)
	check(level.sand_area.sink < 0.05, "Auf den Kisten ist man sicher")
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
	check(level.sand_stream.emitting and level.sluice_running and not level.jam_bar.visible, "Schleuse läuft auch nach Neuladen")
	check(level.sand_area.monitoring and level.sand_body.is_in_group("quicksand_floor"), "Das Becken bleibt auch nach Neuladen Treibsand")


## Der Geheimgang lässt sich auch mit einem echten Dynamitwurf aufsprengen.
func _secret_blast_checks() -> void:
	state.flags.erase("cf_secret_open")
	state.add_item("dynamite")
	await _load()
	var dynamite: Node = root.get_node("Dynamite")
	var z: float = (level.SECRET_Z.x + level.SECRET_Z.y) / 2
	var space := level.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(Vector3(level.SECRET_X - 1, 1, z), Vector3(level.SECRET_X + 5.5, 1, z), 1)
	check(not space.intersect_ray(ray).is_empty(), "Geheimgang ist vor der Sprengung zu")
	_teleport(Vector3(12.4, 0.1, -17.0))
	await _frames(20)
	var wall: Node3D = level.secret_door.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n.has_method("blast"))[0]
	check(not dynamite._markers.has(wall), "Kein Leuchtring verrät das Versteck")
	var pivot := level.player.get_node("CameraPivot") as Node3D
	Input.action_press("dynamite")
	await _frames(20)
	for i in 6:
		var cam := root.get_camera_3d()
		var to: Vector3 = (wall.get_blast_point() - cam.global_position).normalized()
		var now := -cam.global_basis.z
		pivot.rotation.y += wrapf(atan2(-to.x, -to.z) - atan2(-now.x, -now.z), -PI, PI)
		(pivot.get_node("SpringArm3D") as Node3D).rotation.x += asin(to.y) - asin(now.y)
		await _frames(4)
	check(dynamite._aim_target == wall, "Fadenkreuz erfasst die hohle Wand")
	var lives: int = state.lives
	Input.action_release("dynamite")
	await _frames(60)
	check(not state.has_flag("cf_secret_open"), "Vor der Explosion bleibt die Wand stehen")
	await _frames(120)
	check(state.has_flag("cf_secret_open") and space.intersect_ray(ray).is_empty(), "Dynamit sprengt den Geheimgang auf")
	check(state.lives == lives, "Der Wurf aus der Halle verletzt den Spieler nicht")
	await _frames(240)   # Staub und Knall ausklingen lassen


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
