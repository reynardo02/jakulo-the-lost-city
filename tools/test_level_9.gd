extends SceneTree
## Spielt Level 9 mit einer Laufhilfe durch (echte Eingaben, echte Physik): Abstieg, Augenszene,
## Steinjaguar in drei Phasen, James befreien und bekämpfen, Entscheidung, Flucht und die drei Enden.
## Teile einzeln startbar: abstieg | fallen | kampf1 | kampf2 | befreien | kampf3 | james | knueppel | wahl | flucht |
## eis | sichern | enden. Ohne Angabe: alles.
## Aufruf: godot --headless --fixed-fps 60 --path . -s res://tools/test_level_9.gd -- kampf1

const SCENE := "res://scenes/level_9.tscn"

var failures := 0
var _lives := 0
var _last := Vector3.ZERO
var state: Node
var level: Node3D
var Descent: GDScript
var Hall: GDScript


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures += 1


func _run() -> void:
	state = root.get_node("GameState")
	Descent = load("res://scripts/act3/pyramid_descent.gd")
	Hall = load("res://scripts/act3/guardian_hall.gd")
	var parts := OS.get_cmdline_user_args()
	var all := {"abstieg": _descent, "fallen": _traps, "abkuerzung": _shortcuts, "kampf1": _fight_1, "kampf2": _fight_2, "befreien": _free, "kampf3": _fight_3, "verrat": _betrayal, "james": _james, "knueppel": _james_angry, "wahl": _choice, "flucht": _flight, "eis": _flight_ice, "sichern": _pins, "enden": _endings}
	for part: String in all:
		if parts.is_empty() or part in parts:
			print("--- " + part)
			await (all[part] as Callable).call()
	print("LEVEL 9 TEST FAILURES: ", failures)
	quit(1 if failures else 0)


# ---------- Hilfen ----------

func _load(flags := [], keep := false) -> void:
	if not keep:
		state.reset()
		for item in ["sling", "ice_axe", "shield", "dynamite", "gas_mask", "super_jump"]:
			state.add_item(item)
		state.grant_torch(false)
	for flag: String in flags:
		state.set_flag(flag)
	if is_instance_valid(level):
		level.queue_free()
		await process_frame
	level = (load(SCENE) as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
	await _frames(5)


func _frames(n: int) -> void:
	for i in n:
		if is_instance_valid(level) and level.in_scene:
			level.skipping = true
		await physics_frame
		if state.lives < _lives:
			print("   Leben %d bei %s, vorher %s, eingeholt %d" % [state.lives, _at() if level.is_inside_tree() else Vector3.ZERO, _last, level.escape.caught if is_instance_valid(level) else 0])
		_lives = state.lives
		if is_instance_valid(level) and level.is_inside_tree():
			_last = _at()


func _teleport(pos: Vector3) -> void:
	level.player.global_position = pos + Vector3.UP * 0.1
	level.player.velocity = Vector3.ZERO
	level.player.reset_physics_interpolation()


func _at() -> Vector3:
	return level.player.global_position


func _look(to: Vector3) -> void:
	var way := to - _at()
	(level.player.get_node("CameraPivot") as Node3D).global_rotation = Vector3(0, atan2(way.x, way.z), 0)


## Läuft geradeaus zu `to`. `jumps`: Restentfernungen (m), bei denen gesprungen wird. true = angekommen.
func _walk(to: Vector3, sprint := false, jumps := [], limit := 1500) -> bool:
	var left := jumps.duplicate()
	Input.action_press("move_forward")
	var there := false
	for i in limit:
		if not is_instance_valid(level) or not level.is_inside_tree():
			break
		if level.in_scene:
			await _frames(1)
			continue
		_look(to)
		level.player.is_sprinting = sprint
		var rest := Vector2(_at().x - to.x, _at().z - to.z).length()
		if not left.is_empty() and rest < left[0]:
			left.pop_front()
			_press("jump")
		await _frames(1)
		if not level.is_inside_tree():
			break
		if rest < 0.4:
			there = true
			break
	Input.action_release("move_forward")
	if not there and is_instance_valid(level) and level.is_inside_tree():
		print("   nicht angekommen: %s statt %s" % [_at(), to])
	return there


func _press(action: String) -> void:
	Input.action_press(action)
	await physics_frame
	await physics_frame
	Input.action_release(action)


func _label() -> String:
	var spot = level._nearest_spot()
	return spot.label.call() if spot else ""


## Löst die nächste Benutzen-Stelle aus, wenn sie so heißt.
func _use(label: String) -> bool:
	var found := _label()
	if not found.contains(label):
		print("   gefunden: '%s' statt '%s' bei %s" % [found, label, _at()])
		return false
	level.interact_here()
	await _frames(3)
	return true


## Ein kurzer Sprung aus dem Stand oder Lauf, in der Luft so gelenkt, dass er auf `to` endet.
func _jump_to(to: Vector3) -> bool:
	_look(to)
	Input.action_press("move_forward")
	await _frames(3)
	_press("jump")
	await _frames(4)
	for i in 90:
		var fall: float = level.player.velocity.y
		var left := (fall + sqrt(maxf(0.0, fall * fall + 19.6 * (_at().y - to.y)))) / 9.8
		var rest := Vector2(to.x - _at().x, to.z - _at().z)
		var pace: Vector3 = level.player.air_momentum
		var ahead := rest.dot(Vector2(pace.x, pace.z).normalized()) - Vector2(pace.x, pace.z).length() * left
		for action: String in ["move_forward", "move_backward"]:
			Input.action_release(action)
		if level.player.is_on_floor():
			break
		if absf(ahead) > 0.1:
			Input.action_press("move_forward" if ahead > 0.0 else "move_backward")
		await _frames(1)
	await _frames(6)
	if absf(_at().y - to.y) > 0.35:
		print("   daneben: ", _at(), " statt ", to)
		return false
	return true


## Supersprung aus dem Stand bei `from` in Richtung `to`.
func _super(from: Vector3, to: Vector3) -> bool:
	_teleport(from)
	await _frames(20)
	if not level.player.is_sneaking:
		await _press("crouch")
	await _frames(5)
	_press("jump")
	await _frames(8)
	return await _walk(to, false, [], 160)


## Tastendruck als Aktion, unabhängig von der Belegung.
func _tap(action: String) -> void:
	for down in [true, false]:
		var hit := InputEventAction.new()
		hit.action = action
		hit.pressed = down
		Input.parse_input_event(hit)
		await _frames(3)


## Lädt das Level an einem Checkpoint (wie nach einem Tod).
func _load_at(id: String, at: Vector3, flags := []) -> void:
	state.reset()
	for item in ["sling", "ice_axe", "shield", "dynamite", "gas_mask", "super_jump"]:
		state.add_item(item)
	state.grant_torch(false)
	state.set_checkpoint_silently(id, at)
	await _load(["l9_eye_seen"] + flags, true)
	level.player.global_position = at + Vector3.UP * 0.1
	await _frames(90)


## Wartet, bis `done` wahr ist (höchstens `limit` Bilder).
func _until(done: Callable, limit := 900) -> bool:
	for i in limit:
		if done.call():
			return true
		await _frames(1)
	return done.call()


## Richtet das Fadenkreuz auf einen Punkt.
func _aim_at(point: Vector3) -> void:
	var cam: Camera3D = root.get_camera_3d()
	var dir: Vector3 = -cam.global_basis.z
	var want: Vector3 = (point - cam.global_position).normalized()
	var pivot := level.player.get_node("CameraPivot") as Node3D
	var arm := pivot.get_node("SpringArm3D") as Node3D
	pivot.rotate_y(wrapf(atan2(want.x, want.z) - atan2(dir.x, dir.z), -PI, PI) * 0.7)
	arm.rotation.x += (asin(want.y) - asin(dir.y)) * 0.7


## Zielt mit Schlinge oder Dynamit auf `point` und lässt los.
func _shoot(action: String, point: Callable, frames := 45) -> void:
	Input.action_press(action)
	for i in frames:
		_aim_at(point.call())
		await _frames(1)
	Input.action_release(action)
	await _frames(2)


## Rolle seitlich weg von `from`.
func _roll_from(from: Vector3) -> void:
	var away := (_at() - from) * Vector3(1, 0, 1)
	if away.length() < 0.2:
		away = Vector3(1, 0, 0)
	var goal: Vector3 = _at() + away.normalized() * 5.0
	if Hall.radius_of(goal) > 10.5:
		goal = _at() + (away.normalized().cross(Vector3.UP) * 5.0)
		if Hall.radius_of(goal) > 10.5:
			goal = Hall.CENTER
	_look(goal)
	Input.action_press("move_forward")
	await _frames(2)
	_press("dodge")
	await _frames(34)
	Input.action_release("move_forward")


# ---------- Teile ----------

## Läuft die Treppe von Winkel `a` bis `b`.
func _stairs(a: float, b: float, radius := 9.5, sprint := false) -> bool:
	var angle := a
	while angle < b:
		angle = minf(angle + 12.0, b)
		if not await _walk(Descent.at(angle, radius), sprint, [], 400):
			return false
	return true


func _descent() -> void:
	await _load()
	state.lives = 20
	check(level.stage == 0 and not level.hall.visible, "Start oben, die Halle wird noch nicht gezeichnet")
	check(await _walk(Descent.at(6.0)) and await _stairs(6.0, 22.0, 10.8), "Vom Eingang auf die Treppe")
	check(level.descent.has_node("Brunnen"), "Brunnen vor der Halle")
	check(await _use("Relief"), "Erstes Relief ansehen")
	await _frames(20)
	check(state.has_flag("l9_relief_0") and not level.in_scene, "Relief gemerkt")
	check(await _stairs(22.0, 112.0), "Erste Viertelwindung")
	# Zwischen den scharfen Platten hindurch: gegenüber der Platte vorbei
	check(await _stairs(112.0, 128.0, 9.55) and await _walk(Descent.at(129.0, 10.6)), "An den ersten Platten vorbei")
	check(await _use("Relief"), "Zweites Relief ansehen")
	await _frames(20)
	check(await _walk(Descent.at(132.0, 9.55)) and await _stairs(132.0, 160.0, 9.55) and state.lives == 20, "An den anderen Platten vorbei, ohne Treffer")
	check(await _stairs(160.0, 240.0), "Bis zur Winde")
	check(await _walk(Descent.at(262.0), false, [], 150) and not await _walk(Descent.at(276.0), false, [], 150), "Das Fallgitter versperrt den Weg")
	await _walk(Descent.at(246.0, 10.2))
	check(_label().contains("Kurbeln"), "Winde wird angeboten")
	Input.action_press("interact")
	await _frames(230)
	Input.action_release("interact")
	check(level.descent.gate.position.y > 3.0, "Die Winde hebt das Gitter (%.1f m)" % level.descent.gate.position.y)
	check(await _stairs(246.0, 284.0, 9.5, true), "Unter dem Gitter hindurch")
	check(state.checkpoint_id == "l9_treppe", "Checkpoint nach dem Gitter")
	await _walk(Descent.at(292.0))
	check(await _jump_gap(), "Sprung über die Lücke")
	await _walk(Descent.at(330.0, 10.8))
	check(await _use("Relief"), "Drittes Relief ansehen")
	await _frames(20)
	check(await _spikes(), "Durch die Stacheln im Takt")
	check(await _stairs(386.0, 494.0), "Bis zur Sprengwand")
	check(state.checkpoint_id == "l9_tiefe", "Checkpoint in der Tiefe")
	await _walk(Descent.at(489.0, 10.8))
	check(await _use("Relief"), "Viertes Relief ansehen")
	await _frames(20)
	check("pyramid_reliefs" in state.notes, "Alle vier Reliefs: Notiz im Buch")
	check(not await _walk(Descent.at(518.0), false, [], 200), "Das Geröll versperrt den Weg")
	await _walk(Descent.at(486.0))
	var wall: Node3D = level.descent.blast_wall
	await _shoot("dynamite", func() -> Vector3: return wall.get_blast_point())
	check(await _until(func() -> bool: return state.has_flag("l9_rubble"), 400), "Dynamit sprengt das Geröll weg")
	await _frames(60)
	check(await _stairs(486.0, 536.0), "Hinunter bis zum Ausgang")
	await _walk(Vector3(0, -18, -30.0))
	_walk(Vector3(0, -18, -37.0))
	check(await _until(func() -> bool: return state.has_flag("l9_eye_seen"), 900), "Die Szene in der Augenkammer spielt")
	check(await _until(func() -> bool: return level.stage == 1 and level.scene_free(), 900), "Danach beginnt Phase 1")
	check(state.checkpoint_id == "l9_kampf1" and level.hall.holds(_at()), "Checkpoint in der Halle, Leo steht auf festem Boden")
	Input.action_release("move_forward")


func _jump_gap() -> bool:
	var to: Vector3 = Descent.at(322.0)
	_look(to)
	Input.action_press("move_forward")
	for i in 200:
		_look(to)
		level.player.is_sprinting = true
		await _frames(1)
		if Descent.angle_of(_at()) > 298.0:
			break
	_press("jump")
	for i in 90:
		_look(to)
		await _frames(1)
		if i > 10 and level.player.is_on_floor():
			break
	Input.action_release("move_forward")
	print("   gelandet bei Winkel %.0f, Höhe %.1f statt %.1f" % [Descent.angle_of(_at()), _at().y, Descent.height(322.0)])
	return absf(_at().y - Descent.height(322.0)) < 0.6


## Geht durch jede Stachelreihe, sobald sie eingefahren ist.
func _spikes() -> bool:
	var lives: int = state.lives
	await _walk(Descent.at(338.0))
	for i in 3:
		var row: Node3D = level.descent.spikes[i]
		await _until(func() -> bool: return row.up > 0.3, 400)
		await _until(func() -> bool: return row.up <= 0.0, 400)
		if not await _stairs(338.0 + i * 15.0, 352.5 + i * 15.0, 9.5, true):
			return false
	return state.lives == lives


## Die Fallen treffen auch: Platte, Lücke, Schacht.
func _traps() -> void:
	await _load()
	state.lives = 20
	_teleport(Descent.at(122.0, 8.2))
	await _frames(20)
	await _walk(Descent.at(128.0, 8.2), false, [], 100)
	await _frames(60)
	check(state.lives == 19, "Eine scharfe Platte kostet ein Leben (%d)" % state.lives)
	_teleport(Descent.at(120.0, 10.9))
	await _frames(80)
	check(state.lives == 19, "James' verklemmte Platte schießt nicht")
	_teleport(Descent.at(284.0))
	await _frames(20)
	_teleport(Descent.at(309.0))
	await _frames(200)
	check(state.lives == 18 and _at().distance_to(Descent.at(284.0)) < 1.5, "Sturz in die Lücke: ein Leben, zurück vor die Lücke (%s)" % _at())
	check(await _super(Descent.at(203.0, 10.0), Descent.at(203.0, 11.7)) or state.has_flag("jewel_l9_1"), "Supersprung zum Juwel")
	await _frames(30)
	check(state.has_flag("jewel_l9_1"), "Juwel auf dem Sims")


## Von `from` in der Luft los, Landung bei `to` (Winkel): stirbt Leo daran?
func _drop(from: float, to: Vector3, label: String, dies := true) -> void:
	await _load()
	state.lives = 20
	_teleport(Descent.at(from))
	await _frames(30)
	check(level.player.is_on_floor() and state.lives == 20, "Steht bei %d Grad" % from)
	# In kleinen Schritten durch die Luft, wie ein weiter Sprung
	var start: Vector3 = _at() + Vector3.UP * 1.2
	for i in 45:
		var k := (i + 1) / 45.0
		level.player.global_position = start.lerp(to + Vector3.UP * 1.2, k)
		level.player.velocity = Vector3.ZERO
		await _frames(1)
	await _frames(60)
	if not dies:
		check(state.lives == 20, "%s: kostet nichts" % label)
		return
	check(state.lives == 19, "%s: tödlich (%d)" % [label, state.lives])
	check(state.checkpoint_id == "", "%s: kein Checkpoint unten" % label)
	await _frames(150)
	level = current_scene
	check(level != null and _at().y > -1.0 and not level.descent.crashed and level.player.is_physics_processing(), "%s: Neustart oben (%s)" % [label, _at()])
	await _frames(60)
	check(state.lives == 19, "%s: nur ein Leben" % label)


func _shortcuts() -> void:
	# Die Stelle auf Pauls Bild: vom Absatz am Eingang eine Windung tiefer
	await _load()
	state.lives = 20
	_teleport(Descent.at(-6.0))
	await _frames(20)
	await _walk(Descent.at(-24.0), true, [1.6], 120)
	check(_at().y > -1.0 and state.lives == 20, "Mauer am oberen Absatz hält (%s)" % _at())
	await _drop(20.0, Descent.at(200.0), "Quer durch den Schacht")
	await _drop(30.0, Descent.at(404.0), "Eine Windung tiefer auf den Checkpoint")
	await _drop(230.0, Descent.at(330.0, 8.0), "Außen am Gitter und an der Lücke vorbei")
	# Ohne Gitter ein Stück weiter auf der Treppe: erlaubt
	await _drop(410.0, Descent.at(455.0), "Weiter Sprung auf der Treppe", false)
	# Echte Sprünge über die Brüstung, mit Anlauf
	for from in [40.0, 200.0]:
		await _load()
		state.lives = 20
		_teleport(Descent.at(from, 11.6))
		await _frames(20)
		await _walk(Descent.at(from + 180.0, 9.5), true, [18.9, 18.0], 200)
		await _frames(30)
		check(state.lives == 19, "Sprung über die Brüstung bei %d Grad kostet ein Leben (%d)" % [from, state.lives])
		await _frames(150)
		level = current_scene


## Ausweichen und mit der Schlinge treffen, bis Phase 1 vorbei ist.
func _fight_1() -> void:
	await _load_at("l9_kampf1", level_spot(0, 13))
	state.lives = 30
	var cat: Node3D = level.jaguar
	check(level.stage == 1 and cat.phase == 1 and cat.hp == 5, "Phase 1 beginnt mit fünf Treffern")
	cat.kick_hit(_at())
	check(cat.hp == 5, "Tritt prallt am Stein ab")
	var hits := 0
	for round in 9:
		if not await _until(func() -> bool: return cat.state == cat.State.LEAP, 900):
			break
		await _roll_from(cat._to)
		if not await _until(func() -> bool: return cat.state == cat.State.STUN, 200):
			continue
		await _shoot("sling", cat.get_sling_point, 40)
		await _frames(45)
		hits += 1
		if level.stage != 1 or cat.phase != 1 or cat.hp <= 0:
			break
	check(state.has_flag("l9_p1"), "Fünf Treffer mit der Schlinge beenden Phase 1 (%d Runden)" % hits)
	check(state.lives >= 28, "Mit der Rolle weicht man dem Sprung aus (noch %d von 30 Leben)" % state.lives)
	check(await _until(func() -> bool: return level.dialog.visible, 900), "Zwischenszene: Die Auswahl zu James erscheint")
	check(level.dialog.buttons.keys() == ["free", "leave"] and paused, "Zwei Antworten: befreien oder liegen lassen, das Spiel wartet")
	level.dialog.pick("leave")
	check(await _until(func() -> bool: return level.stage == 2 and level.scene_free(), 1500), "Zwischenszene, dann Phase 2")
	check(state.has_flag("james_left") and not state.has_flag("james_freed") and level.james.pinned(), "Liegen gelassen: James bleibt unter der Säule")
	check(state.checkpoint_id == "l9_kampf2" and state.has_flag("l9_p1"), "Checkpoint vor Phase 2")
	# Wer stehen bleibt, wird getroffen
	await _load_at("l9_kampf1", level_spot(0, 13))
	state.lives = 30
	check(await _until(func() -> bool: return state.lives < 30, 1500), "Ohne Ausweichen trifft der Ansprung")
	# Mit allen Juwelen
	await _load_at("l9_kampf1", level_spot(0, 13), ["jewel_eye"])
	check(level.jaguar.hp == 3, "Mit dem Juwelenauge reichen drei Treffer")


func level_spot(angle: float, radius: float) -> Vector3:
	return Hall.ground(angle, radius)


## Dynamit an die Säule, auf der er sitzt.
func _fight_2() -> void:
	await _load_at("l9_kampf2", level_spot(0, 13), ["l9_p1", "james_left"])
	state.lives = 60
	var cat: Node3D = level.jaguar
	check(level.stage == 2 and cat.phase == 2 and cat.hp == 4, "Phase 2 beginnt mit vier Treffern")
	var pillar: Node3D = level.hall.pillars.values()[0]
	check(not pillar.can_be_blasted(), "Eine leere Säule lässt sich nicht sprengen")
	for round in 8:
		if not await _until(func() -> bool: return cat.state == cat.State.PERCH, 1500):
			break
		pillar = cat._pillar
		var spot: Vector3 = Hall.CENTER.lerp(pillar.global_position, 0.35)
		spot.y = Hall.FLOOR
		if not level.hall.holds(spot):
			spot = Hall.CENTER
		await _walk(spot, true, [], 200)
		await _shoot("dynamite", pillar.get_blast_point, 30)
		await _until(func() -> bool: return cat.state != cat.State.PERCH, 260)
		await _frames(20)
		if cat.state == cat.State.LEAP or cat.state == cat.State.CROUCH:
			await _until(func() -> bool: return cat.state == cat.State.LEAP, 90)
			await _roll_from(cat._to)
		if cat.hp <= 0 or level.stage != 2:
			break
	check(cat.hp <= 0 or level.stage == 3, "Vier gesprengte Säulen beenden Phase 2")
	check(state.lives >= 50, "Dabei bleiben genug Leben (noch %d von 60)" % state.lives)
	check(await _until(func() -> bool: return level.stage == 3 and level.scene_free(), 1200), "Danach Phase 3")
	await _frames(120)
	var gone := 0
	for id: String in level.DROPS_2:
		gone += 1 if level.hall.fields[id].gone else 0
	check(gone == level.DROPS_2.size() and level.hall.holds(_at()), "Sechs Felder sind weggebrochen, Leo steht fest")
	_teleport(level.hall.fields["b4"].mid + Vector3.UP * 0.2)
	var lives: int = state.lives
	await _frames(160)
	check(state.lives == lives - 1 and _at().y > Hall.FLOOR - 0.5, "Sturz durch ein Loch: ein Leben, zurück auf festen Boden")


## Die Wahl zu James: Stand direkt nach Phase 1, noch nicht entschieden.
func _free() -> void:
	await _load_at("l9_kampf2", level_spot(0, 13), ["l9_p1"])
	state.lives = 60
	check(await _until(func() -> bool: return level.dialog.visible, 900), "Ohne Entscheidung geladen: Die Auswahl kommt zuerst")
	check(level.james.pinned() and level.jaguar.phase == 0, "James liegt unter der Säule, der Kampf wartet")
	level.dialog.pick("")
	check(await _until(func() -> bool: return level.dialog.visible, 60) and not state.has_flag("james_left"), "Abbrechen entscheidet nichts, die Frage bleibt")
	level.dialog.pick("free")
	var pushed := false
	for i in 1500:
		pushed = pushed or (level.in_scene and level.hall.column.position.distance_to(Hall.ground(Hall.JAMES_PILLAR * 22.5, Hall.PILLAR_R - 1.2)) > 0.5 and level.player.global_position.distance_to(Hall.push_spot()) < 1.2)
		if level.stage == 2 and level.scene_free():
			break
		await physics_frame   # ohne Überspringen, damit die ganze Szene läuft
	check(pushed, "Leo drückt die Säule weg")
	check(state.has_flag("james_freed") and not state.has_flag("james_left"), "James ist frei")
	check(state.checkpoint_id == "l9_kampf2" and level.james.global_position.distance_to(Hall.CENTER) > 18.0 and not level.james.pinned(), "James steht mit dem Bogen am Rand, Checkpoint gesetzt")
	check(level.jaguar.phase == 2 and state.lives == 60, "Danach beginnt Phase 2")
	check(not state.has_flag("james_left") and not Decisions.choose_james_rescue(false), "Die Entscheidung steht fest")
	await _load_at("l9_kampf3", level_spot(0, 5), ["l9_p1", "l9_p2", "james_freed"])
	state.lives = 60
	var cat: Node3D = level.jaguar
	check(level.stage == 3 and cat.hp == 11, "Phase 3 mit elf Treffern")
	var struck := await _until(func() -> bool:
		if cat.state == cat.State.LEAP:
			state.lives = 60
		return cat.hp < 11, 2400)
	check(struck and cat.vulnerable(), "James' Pfeil trifft den Jaguar und macht ihn verwundbar")


## Nahkampf: ausweichen, treten, wirbeln.
func _fight_3() -> void:
	await _load_at("l9_kampf3", level_spot(0, 7), ["l9_p1", "l9_p2", "james_left"])
	state.lives = 90
	state.grant_purchase("spin_attack")
	var cat: Node3D = level.jaguar
	var spin: Node = level.player.get_node("Wirbel")
	var kick: Node = level.player.get_node("Tritt")
	var kicks := 0
	var spins := 0
	for i in 9000:
		if cat.hp <= 0 or level.stage != 3:
			break
		if i % 200 == 0 and "spur" in OS.get_cmdline_user_args():
			print("   %d Zustand %d Rest %d Abstand %.1f Tritte %d Wirbel %d wirbelt %s" % [i, cat.state, cat.hp, cat.global_position.distance_to(_at()), kicks, spins, spin.spinning])
		var way: Vector3 = (cat.global_position - _at()) * Vector3(1, 0, 1)
		if cat.vulnerable():
			_look(cat.global_position)
			if way.length() > 2.4:
				Input.action_press("move_forward")
			else:
				Input.action_release("move_forward")
				if not kick.kicking and not spin.spinning:
					if kicks > 3 and spin._cool <= 0.0:
						_press("spin")
						spins += 1
					else:
						_press("kick")
						kicks += 1
					await _frames(6)
		elif cat.state == cat.State.STRIKE and cat._time > cat._attack.hit - 0.25 and not cat._landed:
			await _roll_from(cat.global_position)
		elif cat.state == cat.State.LEAP and cat._time > 0.2:
			await _roll_from(cat._to)
		elif way.length() > 3.4 and Hall.radius_of(_at()) < 9.0 and cat.state == cat.State.CLOSE_IN and Hall.radius_of(cat.global_position) < 10.0:
			_look(cat.global_position)
			Input.action_press("move_forward")
		else:
			Input.action_release("move_forward")
			if Hall.radius_of(_at()) > 9.0 and cat.state == cat.State.CLOSE_IN:
				await _walk(Hall.CENTER.lerp(_at(), 0.5), true, [], 60)
		await _frames(1)
	Input.action_release("move_forward")
	print("   Treffer übrig: %d, Zustand %d, Jaguar %s, Leo %s" % [cat.hp, cat.state, cat.global_position, _at()])
	check(cat.hp <= 0, "Tritte und Wirbel besiegen den Jaguar (%d Tritte, %d Wirbel, %d Leben verloren)" % [kicks, spins, 90 - state.lives])
	check(90 - state.lives <= 8, "Der Nahkampf ist fair")
	check(await _until(func() -> bool: return level.stage == 4 and level.scene_free(), 1500), "Szene: James greift nach dem Auge, der Kampf beginnt")
	check(state.checkpoint_id == "l9_james_kampf" and not cat.visible and level.james.angry, "James ist wütend, weil Leo ihn liegen ließ")
	check(level.hall.holds(_at()), "Leo steht fest")


## Schild gegen die Pfeile, Tritt in der Atempause.
func _beat_james() -> int:
	var james: Node3D = level.james
	var lives: int = state.lives
	for i in 9000:
		if james.hp <= 0 or level.stage != 4:
			break
		var way: Vector3 = (james.global_position - _at()) * Vector3(1, 0, 1)
		if james.mode == james.Mode.RELOAD:
			Input.action_release("block")
			_look(james.global_position)
			if way.length() > 1.3:
				# Durch die Mitte, außen fehlen Felder
				if absf(wrapf(Hall.angle_of(_at()) - Hall.angle_of(james.global_position), -180, 180)) > 50.0 and Hall.radius_of(_at()) > 5.0:
					_look(Hall.CENTER)
				level.player.is_sprinting = true
				Input.action_press("move_forward")
			else:
				Input.action_release("move_forward")
				if not level.player.get_node("Tritt").kicking:
					_press("kick")
					await _frames(4)
		else:
			_look(james.global_position)
			Input.action_release("move_forward")
			Input.action_press("block")
			if Hall.radius_of(_at()) > 6.0 or way.length() > 6.5:
				_look(Hall.CENTER if Hall.radius_of(_at()) > 5.0 else james.global_position)
				if way.length() > 6.5 or Hall.radius_of(_at()) > 6.0:
					Input.action_press("move_forward")
			elif level.player.get_visual_forward().dot(way.normalized()) < 0.7:
				# Der Schild zeigt dahin, wohin Leo läuft: ein Schritt auf James zu
				Input.action_press("move_forward")
		await _frames(1)
	for action in ["block", "move_forward"]:
		Input.action_release(action)
	return lives - state.lives


## Der Verrat nach dem Jaguar, einmal ganz und ohne Überspringen: Jubel, Schuss, Leo auf dem Knie.
func _betrayal() -> void:
	await _load_at("l9_kampf3", level_spot(0, 5), ["l9_p1", "l9_p2", "james_freed"])
	state.lives = 30
	level.jaguar.hold()
	level._phase_done(3)
	var said: Array[String] = []
	var clips: Array[String] = []
	var stuck := false
	for i in 9000:
		await physics_frame
		if level.stage == 4 and level.scene_free():
			break
		if is_instance_valid(level.caption) and level.caption.text != "" and level.caption.text not in said:
			said.append(level.caption.text)
		var clip: String = level.james._current.get_file()
		if clip not in clips:
			clips.append(clip)
		stuck = stuck or is_instance_valid(level._stuck)
	var order := ["Leo! Wir haben", "Glückwunsch", "Ohne deine", "Jetzt, da der", "Wieso hast du", "Weil ich klüger", "Du hast mich raus"]
	var at := -1
	var right := true
	for start: String in order:
		var found := said.find_custom(func(t: String) -> bool: return t.begins_with(start))
		right = right and found > at
		at = found
	check(right, "Jubel, Glückwunsch, Schuss, Frage und Antwort kommen in dieser Reihenfolge (%d Zeilen)" % said.size())
	check("Cheer" in clips and "Praise" in clips and "Draw" in clips and "Taunt" in clips and stuck, "James jubelt, gratuliert und schießt, der Pfeil steckt in Leos Schulter")
	check(level.stage == 4 and not is_instance_valid(level._stuck) and state.lives == 30, "Danach beginnt der Kampf, der Schuss kostet kein Leben")
	check(level.james.hp == 4 and level.james.anim.speed_scale > 0.0 and level.player.playback.get_current_node() != &"KneelHurt", "Leo steht wieder, James hat vier Leben")


func _james() -> void:
	await _load_at("l9_james_kampf", level_spot(0, 8.5), ["l9_p1", "l9_p2", "l9_jaguar", "james_freed", "james_followed"])
	state.lives = 90
	state.add_item("james_coin_bag", 12)
	var james: Node3D = level.james
	check(level.stage == 4 and james.hp == 4 and not james.angry, "Kampf gegen James beginnt, befreit ist er nicht so wütend")
	james.kick_hit(_at())
	check(james.hp == 4, "Beim Spannen weicht er dem Tritt aus")
	check(james.breath_time() < 2.0, "Er ringt nur kurz nach Luft (%.2f s)" % james.breath_time())
	var lost := await _beat_james()
	check(james.hp <= 0, "Vier Tritte besiegen James (%d Leben verloren)" % lost)
	check(lost <= 6, "Schild und Rolle halten die Pfeile auf")
	var coins: int = state.coins
	check(await _until(func() -> bool: return level.stage == 5 and level.scene_free(), 1500), "James stirbt, danach die Entscheidung")
	check(state.has_flag("james_secret") and "james_farewell" in state.notes, "Befreit verrät er das Geheimnis")
	check(state.coins == coins + 12 and state.get_item_count("james_coin_bag") == 0, "Leo bekommt seine Münzen zurück (%d)" % (state.coins - coins))
	check(level.hall.holds(_at()) and state.checkpoint_id == "l9_wahl", "Leo steht neben dem Auge, Checkpoint gesetzt")


func _james_angry() -> void:
	await _load_at("l9_james_kampf", level_spot(0, 8.5), ["l9_p1", "l9_p2", "l9_jaguar", "james_wounded"])
	state.lives = 90
	var james: Node3D = level.james
	check(james.angry and james.limping, "Nicht befreit: wütend. In der Schaltkammer verletzt: humpelt")
	check(james.breath_time() < 2.0, "Er ringt nur kurz nach Luft (%.2f s)" % james.breath_time())
	_teleport(james.global_position + Vector3(0, 0, 1.6))
	check(await _until(func() -> bool: return james.mode == james.Mode.SWING, 300), "In der Nähe schlägt er mit dem Knüppel")
	check(await _until(func() -> bool: return state.lives < 90, 200), "Der Knüppel kostet ein Leben")
	var lost := await _beat_james()
	check(james.hp <= 0, "Auch so ist er zu besiegen (%d Leben verloren)" % lost)
	check(await _until(func() -> bool: return level.stage == 5 and level.scene_free(), 1500), "Danach die Entscheidung")
	check(not state.has_flag("james_secret") and "james_end" in state.notes, "Ohne Befreiung kein Geheimnis")


const FOUGHT := ["l9_p1", "l9_p2", "l9_jaguar", "l9_james"]


func _choice() -> void:
	await _load_at("l9_wahl", level_spot(0, 3.4), FOUGHT)
	check(level.stage == 5 and level.hall.eye.visible, "Das Auge liegt bereit")
	await _walk(Hall.CENTER + Vector3(0, 0, 2.0))
	check(_label().contains("Auge"), "Das Auge wird angeboten")
	level.interact_here()
	await _frames(5)
	check(level.dialog.visible and level.dialog.buttons.size() == 3, "Drei Wege stehen zur Wahl")
	check(level.dialog.buttons["given"].disabled, "Der dritte ist ohne Vorgeschichte gesperrt")
	level.dialog.pick("")
	await _frames(5)
	check(level.stage == 5 and not level.dialog.visible, "Abbrechen lässt die Wahl offen")
	level.interact_here()
	await _frames(5)
	level.dialog.pick("returned")
	check(await _until(func() -> bool: return level.escape.running and level.scene_free(), 1200), "Zurücklegen: Szene, dann Flucht")
	check(state.has_flag("eye_choice_returned") and level.hall.eye.visible and level.hall.eye.position.distance_to(Hall.eye_home()) < 0.1, "Das Auge liegt wieder in der Fassung")
	await _load_at("l9_wahl", level_spot(0, 3.4), FOUGHT + ["villager_freed", "baro_helped", "james_freed", "james_secret"])
	await _walk(Hall.CENTER + Vector3(0, 0, 2.0))
	level.interact_here()
	await _frames(5)
	check(not level.dialog.buttons["given"].disabled, "Mit Amaru, Baro und James' Geheimnis ist der dritte Weg offen")
	level.dialog.pick("given")
	check(await _until(func() -> bool: return level.escape.running, 1200) and state.has_flag("eye_choice_given") and not level.hall.eye.visible, "Übergeben: Leo nimmt das Auge mit")


## Die ganze Flucht: Treppen, Spalten, Supersprung, Säulen.
func _run_up(choice: String) -> void:
	await _load_at("l9_flucht", Hall.ALTAR + Vector3(1.9, 0, 1.6), FOUGHT + ["eye_choice_" + choice])
	state.lives = 40
	check(level.escape.running and level.escape.frozen == (choice == "taken"), "Die Flucht beginnt")
	check(await _walk(Vector3(1.9, 0, -76.0), true) and await _walk(Vector3(0, 0, -84), true) and await _weave([-96.0, -107.0], -109.0), "Durch die Tür und die erste Treppe hinauf")
	for gap: Vector2 in level.escape.GAPS:
		await _dash_over(gap)
	check(_at().z < -122.0 and _at().y > -10.5, "Über beide Spalten (%s)" % _at())
	await _walk(Vector3(0, 0, -126.6), true, [], 200)
	if not level.player.is_sneaking:
		await _press("crouch")
	await _frames(5)
	_press("jump")
	await _frames(8)
	await _walk(Vector3(0, 0, -131.0), false, [], 200)
	check(_at().y > -7.0, "Supersprung auf die Kante (%s)" % _at())
	await _frames(10)
	check(state.checkpoint_id == "l9_flucht2", "Checkpoint auf halbem Weg")
	if level.player.is_sneaking:
		await _tap("crouch")
	if choice == "taken":
		var ice := 0
		for part: Dictionary in level.escape._ice:
			ice += 1 if part.node.visible else 0
		check(ice > 3, "Hinter Leo ist der Gang vereist (%d Stücke)" % ice)
	for z: float in level.escape.FALLERS:
		var column: Dictionary = {}
		for c: Dictionary in level.escape._columns:
			if c.z == z:
				column = c
		await _walk(Vector3(0, 0, z + 2.2), true, [], 300)
		await _until(func() -> bool: return column.time > 0.75, 80)
		await _roll_through(z - 2.0)
	check(await _weave([-158.0, -164.0, -170.0], -178.0), "Die letzte Treppe hinauf")
	_walk(Vector3(0, 0, -186.0), true)
	check(await _until(func() -> bool: return level.stage == 7, 400), "Oben angekommen")
	Input.action_release("move_forward")
	check(state.lives >= 34, "Die Flucht ist zu schaffen (%d Leben verloren)" % (40 - state.lives))


## Läuft weiter und weicht den Felsbrocken zur Seite aus, sobald ihr Ring erscheint.
func _weave(rocks: Array, goal: float) -> bool:
	var side := 1.5
	for z: float in rocks:
		if not await _walk(Vector3(side, 0, z + 5.2), true, [], 400) or not await _walk(Vector3(-side, 0, z + 1.0), true, [], 400):
			return false
		side = -side
	return await _walk(Vector3(0, 0, goal), true, [], 600)


func _dash_over(gap: Vector2) -> void:
	var to := Vector3(0, 0, gap.y - 2.0)
	Input.action_press("move_forward")
	for i in 300:
		_look(to)
		level.player.is_sprinting = true
		await _frames(1)
		if _at().z < gap.x + 0.7:
			break
	_press("jump")
	for i in 80:
		_look(to)
		await _frames(1)
		if i > 10 and level.player.is_on_floor():
			break
	Input.action_release("move_forward")


func _roll_through(z: float) -> void:
	_look(Vector3(0, 0, z))
	Input.action_press("move_forward")
	await _frames(1)
	_press("dodge")
	await _frames(40)
	Input.action_release("move_forward")


func _flight() -> void:
	await _run_up("returned")
	check(await _until(func() -> bool: return current_scene != null and current_scene.name == "Level9Ende", 400), "Danach läuft das Ende")
	if is_instance_valid(current_scene):
		current_scene.queue_free()
	await process_frame


func _flight_ice() -> void:
	await _run_up("taken")
	await _until(func() -> bool: return current_scene != null and current_scene.name == "Level9Ende", 400)
	if is_instance_valid(current_scene):
		current_scene.queue_free()
	await process_frame
	# Wer stehen bleibt, wird eingeholt, aber nicht festgehalten
	await _load_at("l9_flucht", Hall.ALTAR + Vector3(1.9, 0, 1.6), FOUGHT + ["eye_choice_taken"])
	state.lives = 40
	_teleport(Vector3(0, -10, -109))
	check(await _until(func() -> bool: return level.escape.caught > 0, 1200) and state.lives < 40, "Wer stehen bleibt, den holt das Eis")
	var lives: int = state.lives
	_teleport(Vector3(0, -10, -109))
	await _frames(30)
	_teleport(Vector3(0, -10.4, -113))
	await _frames(200)
	check(state.lives < lives and _at().y > -10.5, "Sturz in die Spalte: zurück auf festen Boden (%s)" % _at())


func _pins() -> void:
	await _load(["l9_p1", "l9_eye_seen", "eye_choice_taken", "james_freed"])
	check(level.stage == 0 and not state.has_flag("eye_choice_taken") and not state.has_flag("james_freed") and not state.has_flag("l9_p1"), "Neu betreten: alles beginnt von vorn")
	state._capture_level_start("level_9", false)
	level.pin("l9_kampf2", level_spot(0, 13))
	state.set_flag("l9_p1")
	state.set_flag("l9_eye_seen")
	state.set_flag("james_freed")
	level.pin("l9_kampf2b", level_spot(0, 13))
	check(state.restore_level_start(), "Game Over")
	check(state.has_flag("l9_p1") and state.has_flag("james_freed") and state.checkpoint_id == "l9_kampf2b", "Fortschritt und Entscheidung überstehen das Game Over")
	await _load([], true)
	await _frames(90)
	check(level.stage == 2 and state.has_flag("james_freed"), "Weiter mit Phase 2, James bleibt frei")
	await _load_at("l9_wahl", level_spot(0, 3.4), FOUGHT)
	var gone := 0
	for id: String in level.DROPS_2 + level.DROPS_JAMES:
		gone += 1 if level.hall.fields[id].gone else 0
	check(gone == 10 and level.hall.holds(_at()), "Laden vor der Wahl: Boden ist schon weggebrochen")


func _endings() -> void:
	if is_instance_valid(level):
		level.queue_free()
		await process_frame
	for choice in ["taken", "returned", "given"]:
		state.reset()
		for flag: String in ["villager_freed", "baro_helped", "james_freed", "eye_choice_" + choice]:
			state.set_flag(flag)
		var end := (load("res://scenes/level_9_end.tscn") as PackedScene).instantiate()
		root.add_child(end)
		await process_frame
		var seen: Array[String] = []
		for i in 6000:
			await process_frame
			if end.part != "" and end.part not in seen:
				seen.append(end.part)
			if end.finished:
				break
		check(end.ending == choice and end.finished, "Ende %s läuft bis zum Abspann" % choice)
		var want := ["truemmer", "pass", "baro", "amaru", "abspann"]
		if choice == "given":
			want.insert(2, "ufer")
		check(seen == want, "Bilder: %s" % [seen])
		end.queue_free()
		await process_frame
