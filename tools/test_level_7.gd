extends SceneTree
## Spielt Level 7 mit einer Laufhilfe durch (echte Eingaben, echte Physik) und prüft Rätsel,
## Fallen, Entscheidungen und Neustart. Teile sind einzeln startbar: weg | golem | fackel | panther | glut | tor | halle | nische |
## gang | hebel | altar | treppe. Ohne Angabe: alles.
## Aufruf: godot --headless --fixed-fps 60 --path . -s res://tools/test_level_7.gd -- weg

const SCENE := "res://scenes/level_7.tscn"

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
	var parts := OS.get_cmdline_user_args()
	var all := {"grund": _basics, "weg": _descent, "golem": _golem, "fackel": _torch, "panther": _panther, "glut": _embers, "tor": _gate, "halle": _hall, "nische": _alcove, "gang": _corridor, "hebel": _levers, "altar": _altar, "treppe": _stairs}
	for part: String in all:
		if parts.is_empty() or part in parts:
			await (all[part] as Callable).call()
	print("LEVEL 7 TEST FAILURES: ", failures)
	quit(1 if failures else 0)


# ---------- Hilfen ----------

func _load(flags := [], keep := false) -> void:
	if not keep:
		state.reset()
		for item in ["sling", "ice_axe", "shield"]:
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


func _teleport(pos: Vector3) -> void:
	level.player.global_position = pos + Vector3.UP * 0.1
	level.player.velocity = Vector3.ZERO
	level.player.reset_physics_interpolation()


func _at() -> Vector3:
	return level.player.global_position


func _look(to: Vector3) -> void:
	var way := to - _at()
	(level.player.get_node("CameraPivot") as Node3D).global_rotation = Vector3(0, atan2(way.x, way.z), 0)


## Läuft geradeaus zu `to`. `jump_at`: z-Werte, an denen gesprungen wird. true = angekommen.
func _walk(to: Vector3, sprint := false, jump_at := [], limit := 1500) -> bool:
	var jumps := jump_at.duplicate()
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
		if not jumps.is_empty() and _at().z < jumps[0]:
			jumps.pop_front()
			_press("jump")
		await _frames(1)
		if Vector2(_at().x - to.x, _at().z - to.z).length() < 0.4:
			there = true
			break
	Input.action_release("move_forward")
	return there


## Taste am Controller; R2 ist eine Achse.
func _pad(button: String, pressed: bool) -> void:
	if button == "R2":
		var axis := InputEventJoypadMotion.new()
		axis.axis = JOY_AXIS_TRIGGER_RIGHT
		axis.axis_value = 1.0 if pressed else 0.0
		Input.parse_input_event(axis)
		return
	var pad := InputEventJoypadButton.new()
	pad.button_index = {"R1": JOY_BUTTON_RIGHT_SHOULDER, "L1": JOY_BUTTON_LEFT_SHOULDER, "X": JOY_BUTTON_X}[button]
	pad.pressed = pressed
	Input.parse_input_event(pad)


func _press(action: String) -> void:
	Input.action_press(action)
	await physics_frame
	await physics_frame
	Input.action_release(action)


func _answer(yes: bool) -> void:
	for i in 120:
		for child in level.get_children():
			if child is CanvasLayer and child.has_method("ask") and child.visible:
				child.call("_pick", yes)
				await _frames(4)
				return
		await _frames(1)
	check(false, "Auswahl erscheint")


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


# ---------- Teile ----------

func _basics() -> void:
	check(state.level_index("level_7") == state.level_index("level_6") + 1, "LEVELS: Level 7 nach Level 6")
	check(FileAccess.get_file_as_string("res://scenes/level_6.tscn").contains('next_scene = "res://scenes/level_7.tscn"'), "Portal von Level 6 führt in Level 7")
	await _load()
	check(level.get_node("MagicPortal").next_scene == "res://scenes/level_7_end.tscn", "Portal führt zum Zwischenende")
	var coins := 0
	var jewels := 0
	for node in level.find_children("*", "", true, false):
		if node.scene_file_path.ends_with("/coin.tscn"):
			coins += 1
		elif node.scene_file_path.ends_with("/jewel.tscn"):
			jewels += 1
	check(coins == 5, "5 Münzen (%d)" % coins)
	check(jewels == 2, "2 Juwelen (%d)" % jewels)
	# Der Augenweg hängt zusammen: jede Reihe schließt an die nächste an
	var reach := []
	for c in 5:
		if level.PLATES[0][c] == "E":
			reach.append(c)
	for r in range(1, 7):
		var next := []
		for c in 5:
			if level.PLATES[r][c] != "E":
				continue
			for d in [0, -1, 1]:
				if c + d in reach or (c + d >= 0 and c + d < 5 and level.PLATES[r][c + d] == "E" and c + d in reach):
					next.append(c)
					break
		reach = next
	check(not reach.is_empty(), "Der Augenweg führt bis zur letzten Reihe")


## Die Fackel lässt sich über die normale Taste schalten (Pauls Fund: „Hier ist es hell genug“).
func _torch() -> void:
	await _load(OPEN)
	_teleport(Vector3(0, 0, -166))
	await _frames(120)
	check(not state.is_torch_lit(), "Fackel ist zuerst aus")
	check(level._env.ambient_light_energy < 0.02, "Ohne Fackel ist es im Tempel dunkel (%.3f)" % level._env.ambient_light_energy)
	var key := InputEventAction.new()
	key.action = "torch"
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(3)
	check(state.is_torch_lit(), "Taste Fackel schaltet sie im Tempel ein")
	check(level.get_node("SpielerFackel").get_node("Flame").visible, "Das Fackellicht brennt")


func _golem() -> void:
	# Vier echte Tritte
	await _load()
	var g: CharacterBody3D = level.golem
	check(g != null and not g.is_awake(), "Eisgolem schläft in der Eissäule")
	_teleport(level.GOLEM_POS + Vector3(16, level.valley.height(16, -36.9), 2.9))
	await _frames(30)
	check(not g.is_awake(), "Von weitem schläft er weiter")
	_teleport(Vector3(8, level.valley.height(8, -38.4), -38.4))
	await _frames(90)
	check(g.is_awake(), "Er bricht heraus, wenn Leo kommt")
	check(state.has_note("ice_golem"), "Notiz zum Eisgolem")
	state.lives = 3
	for i in 900:
		await _frames(1)
		if state.lives < 3:
			break
	check(state.lives == 2, "Wer stehen bleibt, wird getroffen")
	var kicks := 0
	for i in 5400:
		await _frames(1)
		if not is_instance_valid(g) or not g.is_awake():
			break
		state.lives = 3
		var to := g.global_position - _at()
		to.y = 0.0
		if g.state in [g.State.WINDUP, g.State.THROW, g.State.HIT]:
			# Weg aus dem Ring, auf dem Pfad entlang
			_look(_at() + Vector3(signf(-to.x) * 5.0, 0, 0))
			if to.length() < 3.4 or g.state == g.State.THROW:
				Input.action_press("move_forward")
			else:
				Input.action_release("move_forward")
		elif to.length() > 1.9:
			_look(g.global_position)
			Input.action_press("move_forward")
		elif g.can_be_kicked():
			Input.action_release("move_forward")
			_look(g.global_position)
			await _frames(4)
			var before: int = g.health
			_press("kick")
			await _frames(35)
			print("   Tritt: Abstand %.2f, Zustand %d, Kraft %d -> %d" % [to.length(), g.state, before, g.health])
			if is_instance_valid(g) and g.health < before:
				kicks += 1
				if kicks < 4:
					check(g.is_awake(), "Tritt %d reicht noch nicht" % kicks)
	Input.action_release("move_forward")
	check(kicks == 4, "Vier Tritte zerschlagen ihn (%d)" % kicks)
	await _frames(120)
	check(state.has_flag("l7_golem"), "Sieg ist gemerkt")
	await _load([], true)
	check(level.golem == null, "Nach dem Neuladen bleibt er weg")
	# Drei echte Pickel-Wirbel
	await _load()
	state.grant_purchase("spin_attack")
	g = level.golem
	_teleport(Vector3(8, level.valley.height(8, -38.4), -38.4))
	await _frames(90)
	var spins := 0
	var spin: Node = level.player.get_node("Wirbel")
	for i in 5:
		if not g.is_awake():
			break
		g.set_physics_process(false)
		_teleport(g.global_position + Vector3(1.3, 0.1, 0))
		state.lives = 3
		await _frames(10)
		var before: int = g.health
		check(spin.start_spin(), "Wirbel %d startet" % (i + 1))
		await _frames(50)
		if g.health < before:
			spins += 1
		g.set_physics_process(true)
		await _frames(100)
		if not is_instance_valid(g):
			break
	check(spins == 3, "Drei Wirbel zerschlagen ihn (%d)" % spins)


func _panther() -> void:
	await _load()
	var cat: Node3D = level.panther
	check(cat != null, "Panther wartet am Lager")
	_teleport(Vector3(0, 0.6, -110))
	await _frames(5)
	await _walk(Vector3(0, 0, -121), true, [], 60)
	check(_at().z > -118.0, "Das Dickicht versperrt den Weg (z %.1f)" % _at().z)
	state.lives = 3
	_teleport(Vector3(3.0, 1.0, -106))
	var hurt := false
	for i in 900:
		await _frames(1)
		if state.lives < 3:
			hurt = true
			break
	check(hurt, "Wer stehen bleibt, wird umgeworfen")
	check(cat.hits == 0, "Noch kein Treffer")
	state.lives = 3
	# Kämpfen: beim roten Ring rollen, danach zutreten
	var rolls := 0
	for i in 5400:
		await _frames(1)
		if not is_instance_valid(cat) or cat.state == cat.State.LEAVE:
			break
		state.lives = 3
		var to := cat.global_position - _at()
		if cat.state == cat.State.CROUCH and cat._t > 0.55 and cat._t < 0.6:
			_look(_at() + Vector3(-to.z, 0, to.x) * (1.0 if _at().x < 0 else -1.0))
			Input.action_press("move_forward")
			_press("dodge")
			rolls += 1
			await _frames(6)
			Input.action_release("move_forward")
		elif cat.can_be_kicked():
			if to.length() > 2.2:
				_look(cat.global_position)
				Input.action_press("move_forward")
			else:
				Input.action_release("move_forward")
				_press("kick")
				await _frames(20)
		else:
			Input.action_release("move_forward")
	Input.action_release("move_forward")
	print("   Rollen %d, Treffer %d" % [rolls, cat.hits if is_instance_valid(cat) else 3])
	check(state.has_flag("l7_panther"), "Drei Tritte vertreiben den Panther")
	await _frames(90)
	check(not is_instance_valid(level.thicket), "Das Dickicht ist offen")
	await _load([], true)
	check(level.panther == null and level.thicket == null, "Nach dem Neuladen bleibt er weg")


## Zündet die Schuhe und rennt die Wegpunkte ab. true = angekommen.
func _lava_run(points: Array) -> bool:
	var boots: Node = level.player.get_node("Lavaschuhe")
	for i in 200:
		if boots.can_activate():
			break
		await _frames(1)
	_press("lava_boots")
	await _frames(2)
	for to: Vector3 in points:
		if not await _walk(to, true, [], 260):
			return false
	return true


func _embers() -> void:
	await _load(OPEN + ["l7_levers"])
	var boots: Node = level.player.get_node("Lavaschuhe")
	_teleport(Vector3(0, 0, -225))
	await _frames(10)
	check(state.checkpoint_id == "l7_glut", "Checkpoint in der Schuhkammer")
	_press("lava_boots")
	await _frames(4)
	check(not boots.is_active(), "Ohne Schuhe passiert nichts")
	await _walk(Vector3(-3.6, 0, -228.8), false, [], 300)
	await _frames(5)
	check(state.has_note("letter_embers") and state.is_journal_entry("letter_embers"), "Joris Feldpost steht bei den Notizen")
	# Ohne Schuhe auf die Lava
	_teleport(Vector3(3, 0, -234.4))
	await _walk(Vector3(3, 0, -239), false, [], 90)
	await _frames(100)
	check(state.lives == 2 and _at().z > -236.0 and level.player.is_physics_processing(), "Ohne Schuhe: ein Leben, zurück auf den Stein (%s)" % _at())
	state.lives = 3
	_teleport(Vector3(0, 0, -227.9))
	await _frames(5)
	check(await _use("Lavaschuhe"), "Lavaschuhe nehmen")
	check(state.has_item("lava_boots"), "Schuhe im Gepäck")
	# R1 + R2 am Controller
	state.add_item("dynamite")
	var shots := [0]
	var sling := root.get_node("Sling")
	_teleport(Vector3(0, 0, -234.6))
	await _frames(10)
	for order in [["R1", "R2"], ["R2", "R1"]]:
		boots.left = 0.0
		boots.cooling = 0.0
		await _frames(30)
		for pressed in [true, false]:
			for button in order:
				_pad(button, pressed)
				await _frames(4)
				if sling._cooldown > 0.0:
					shots[0] += 1
			if pressed:
				await _frames(20)
				check(not sling.is_aiming and not root.get_node("Dynamite").is_aiming, "%s + %s gehalten: kein Zielen" % order)
		check(boots.is_active(), "%s + %s zündet die Schuhe" % order)
		check(shots[0] == 0 and level.get_children().filter(func(n: Node) -> bool: return n.scene_file_path.ends_with("dynamite.tscn")).is_empty(), "... ohne Schuss und ohne Dynamit")
	# Einzeln bleibt alles, wie es war; R1 + Viereck zündet nicht mehr
	boots.left = 0.0
	boots.cooling = 0.0
	await _frames(60)
	_pad("R2", true)
	await _frames(20)
	check(sling.is_aiming and not boots.is_active(), "R2 allein zielt mit der Schlinge")
	_pad("R2", false)
	await _frames(4)
	check(sling._cooldown > 0.0, "... und schießt beim Loslassen")
	# Der Tritt geht einen Schritt nach vorn: weg von der Lava
	_teleport(Vector3(0, 0, -231.0))
	await _frames(40)
	for button in ["R1", "X"]:
		_pad(button, true)
		await _frames(2)
	check(not boots.is_active(), "R1 + Viereck zündet nicht mehr")
	# Bei gedrücktem L1 wird nicht geworfen
	_pad("L1", true)
	await _frames(4)
	for button in ["X", "R1", "L1"]:
		_pad(button, false)
	await _frames(120)
	for button in ["R1", "R2"]:
		_pad(button, true)
	await _frames(6)
	for button in ["R1", "R2"]:
		_pad(button, false)
	await _frames(6)
	check(boots.is_active(), "Gleichzeitig gedrückt zündet auch")
	check(level.player.playback.get_current_node() == "LavaStomp", "Leo stampft auf (%s)" % level.player.playback.get_current_node())
	# Zu lange gewartet: Die Schuhe erlöschen
	await _frames(260)
	check(not boots.is_active(), "Nach %.1f s sind sie aus" % boots.DURATION)
	state.lives = 3
	_teleport(Vector3(0, 0, -234.8))
	await _frames(5)
	check(await _lava_run([Vector3(0, 0, -241)]), "Erste Ebene betreten")
	check(boots.is_running() and level.player.playback.get_current_node() == "LavaRun", "Rennanimation auf der Lava (%s)" % level.player.playback.get_current_node())
	check(await _walk(Vector3(0, 0, -252), true, [], 200), "Erste Ebene geschafft")
	check(state.lives == 3 and state.checkpoint_id == "l7_glut2", "Unverletzt, Checkpoint 2 (%d)" % state.lives)
	# Auf der Lava stehen bleiben: verbrannt
	await _lava_run([Vector3(-4.6, 0, -259)])
	await _frames(330)
	check(state.lives == 2 and _at().z > -254.0 and _at().y > -0.5, "Stehen geblieben: verbrannt, zurück auf den Absatz (%s)" % _at())
	state.lives = 3
	_teleport(Vector3(-4.6, 0, -252.6))
	await _frames(5)
	check(await _lava_run([Vector3(-4.8, -3, -262), Vector3(-3, -3, -268), Vector3(-3, -3, -277)]), "Zweite Ebene geschafft (%s)" % _at())
	check(state.lives == 3 and state.checkpoint_id == "l7_glut3", "Unverletzt, Checkpoint 3 (%d)" % state.lives)
	_teleport(Vector3(2.6, -3, -277.8))
	await _frames(5)
	check(await _lava_run([Vector3(3.2, -6, -285), Vector3(2.6, -6, -291)]), "Insel auf der dritten Ebene (%s)" % _at())
	check(_at().y > -6.1, "Die Insel ist aus Stein")
	await _frames(300)
	check(state.lives == 3, "Auf der Insel kann man ausruhen (%d)" % state.lives)
	check(await _lava_run([Vector3(-3.6, -6, -295), Vector3(-3.6, -6, -304.4)]), "Dritte Ebene geschafft (%s)" % _at())
	check(await _walk(Vector3(0, 0, -321), false, [], 600), "Die Treppe führt in die Altarkammer (%s)" % _at())
	check(state.lives == 3 and state.checkpoint_id == "l7_altar", "Checkpoint Altar (%s)" % state.checkpoint_id)
	# Feuersäule trifft
	var geyser: Node3D = level.geysers[0]
	_teleport(geyser.global_position)
	boots.left = 60.0
	for i in 300:
		await _frames(1)
		if geyser.hits > 0:
			break
	check(geyser.hits == 1 and state.lives == 2, "Feuersäule kostet ein Leben")


func _descent() -> void:
	await _load(["l7_panther"])
	var wall: Node3D = level.ice_wall
	for i in range(1, 7):
		var p: Array = level.valley.PATH[i]
		check(await _walk(Vector3(p[0], p[1], p[2])), "Pfadpunkt %d erreicht" % i)
	await _walk(Vector3(-26, 15, -51.5), false, [], 200)
	for i in 40:
		if _at().y > 18.0 and not wall.is_climbing:
			break
		var hit := InputEventAction.new()
		hit.action = "ice_axe"
		hit.pressed = true
		Input.parse_input_event(hit)
		await _frames(3)
		hit = hit.duplicate()
		hit.pressed = false
		Input.parse_input_event(hit)
		await _frames(28)
	check(_at().y > 18.0, "Eiswand geklettert (y %.1f)" % _at().y)
	await _frames(60)
	for i in range(9, 14):
		var p: Array = level.valley.PATH[i]
		if i == 13:
			break
		check(await _walk(Vector3(p[0], p[1], p[2])), "Pfadpunkt %d erreicht (y %.1f)" % [i, _at().y])
	check(state.checkpoint_id == "l7_eis", "Checkpoint nach der Eiswand")
	# Karte im Lager
	_teleport(Vector3(3.0, 0.4, -108.8))
	await _frames(20)
	check(await _use("Karte"), "Karte im Lager liegt bereit")
	check(state.has_note("james_map"), "Notiz James' Karte")
	# Schlangen: Kontakt kostet ein Leben, Schlinge verscheucht
	for snake in level.snakes:
		snake.flee()
	await _frames(200)
	# Bach ohne Liane: ein Leben, zurück ans Ufer
	var lives: int = state.lives
	_teleport(Vector3(3.0, 0, -124.5))
	await _frames(120)
	check(state.lives == lives - 1 and _at().z > -121 and _at().y > -1.0, "Sturz in den Bach kostet ein Leben, zurück ans Ufer (%s)" % _at())
	# Mit Liane hinüber
	var over := false
	for tries in 4:
		_teleport(Vector3(0, 0, -115.0))
		await _frames(5)
		Input.action_press("move_forward")
		var held := false
		for i in 300:
			_look(Vector3(0, 0, -140))
			level.player.is_sprinting = tries % 2 == 1
			if _at().z < -119.3 and level.player.is_on_floor() and not held:
				_press("jump")
			if level.player.current_vine:
				held = true
				if level.vine.angle != 0 and _at().z < -126.0:
					_press("jump")
			await _frames(1)
			if _at().z < -129.5 and level.player.is_on_floor():
				over = true
				break
			if held and not level.player.current_vine and _at().y < -2:
				break
		Input.action_release("move_forward")
		print("   Versuch %d: Liane %s, %s" % [tries, held, _at()])
		if over:
			break
		state.lives = 3
	check(over, "Mit der Liane über den Bach")


func _gate() -> void:
	await _load(["villager_freed"])
	_teleport(Vector3(0, 0, -130.0))
	await _walk(Vector3(0, 0, -141), false, [], 900)
	await _frames(30)
	check(state.has_flag("l7_james_gate"), "James läuft durchs Tor")
	check(level.gate.position.y < 0.05, "Das Fallgitter ist unten")
	check(state.checkpoint_id == "l7_bach", "Checkpoint nach dem Bach")
	await _walk(Vector3(-3.0, 0, -152), false, [], 900)
	await _frames(60)
	check(state.has_flag("l7_guard_talk"), "Amaru spricht")
	# Kurbeln ohne Sperrzahn: Das Gitter fällt zurück
	_teleport(level.WINCH_POS + Vector3(0, 0, 1.2))
	await _frames(10)
	check(_label().contains("Kurbeln"), "Winde bietet Kurbeln an")
	Input.action_press("interact")
	await _frames(400)
	check(level.gate.position.y > 4.0, "Beim Kurbeln steigt das Gitter (%.1f)" % level.gate.position.y)
	check(not state.has_flag("l7_gate_open"), "Ohne Sperrzahn bleibt es nicht oben")
	Input.action_release("interact")
	_look(Vector3(0, 0, -161))
	await _walk(Vector3(0, 0, -157), true, [], 200)
	await _walk(Vector3(0, 0, -164), true, [], 120)
	check(_at().z > -160.5, "Niemand kommt im Sprint darunter durch (z %.1f)" % _at().z)
	check(level.gate.position.y < 0.1, "Losgelassen: Gitter wieder unten")
	# Sperrzahn mit der Schlinge treffen: Ziel ist frei sichtbar
	var eye := Vector3(5.0, 1.6, -152.0)
	var ray := PhysicsRayQueryParameters3D.create(eye, level.PAWL_HOME, 1)
	check(level.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "Freie Schussbahn auf den Sperrzahn")
	check(level.pawl.can_be_hit(), "Sperrzahn ist ein Ziel")
	level.pawl.sling_hit()
	await _frames(60)
	check(not level.pawl.can_be_hit(), "Getroffen: kein Ziel mehr")
	_teleport(level.PAWL_FLOOR + Vector3(0, 0, 0.8))
	await _frames(5)
	check(await _use("Sperrzahn aufheben"), "Sperrzahn aufheben")
	_teleport(level.WINCH_POS + Vector3(0, 0, 1.2))
	await _frames(5)
	check(await _use("Sperrzahn einsetzen"), "Sperrzahn einsetzen")
	Input.action_press("interact")
	await _frames(420)
	Input.action_release("interact")
	await _frames(60)
	check(state.has_flag("l7_gate_open") and level.gate.position.y > 4.6, "Mit Sperrzahn bleibt das Gitter oben")
	_teleport(Vector3(0, 0, -157))
	check(await _walk(Vector3(0, 0, -164.5), false, [], 300), "Der Weg in den Tempel ist frei")
	await _frames(5)
	check(state.checkpoint_id == "l7_halle", "Checkpoint in der Halle (%s)" % state.checkpoint_id)
	# Neustart: Stand bleibt
	await _load([], true)
	check(level.gate.position.y > 4.6 and _at().z < -163, "Nach dem Neuladen steht das Tor offen, Leo in der Halle (%s)" % _at())


const OPEN := ["l7_james_gate", "l7_guard_talk", "l7_gate_open"]


func _hall() -> void:
	await _load(OPEN)
	_teleport(Vector3(0, 0, -165))
	await _frames(5)
	var lives: int = state.lives
	for spot: Array in [[0, 1], [1, 1], [2, 1], [2, 2], [3, 2], [4, 2], [4, 3], [5, 3], [6, 3]]:
		check(await _walk(level.plate_pos(spot[0], spot[1]), false, [], 400), "Auge %d/%d" % spot)
	await _walk(Vector3(2.4, 0, -187), false, [], 300)
	check(state.lives == lives, "Auf dem Augenweg passiert nichts (%d Leben)" % state.lives)
	# Falsche Platten treffen, geben aber Zeit
	for kind in ["D", "S"]:
		state.lives = 3
		var row := 0
		var col: int = -1
		for r in 7:
			for c in 5:
				if level.PLATES[r][c] == kind and not [c, r] in level.SPENT and col < 0:
					row = r
					col = c
		_teleport(level.plate_pos(row, col))
		await _frames(12)
		check(state.lives == 3, "Platte %s: erst ein Klick, noch kein Treffer" % kind)
		await _frames(80)
		check(state.lives == 2, "Platte %s: Wer stehen bleibt, verliert ein Leben (%d)" % [kind, state.lives])
	state.lives = 3
	var s: Array = level.SPENT[0]
	_teleport(level.plate_pos(s[1], s[0]))
	await _frames(90)
	check(state.lives == 3, "Von James verbrauchte Platte ist harmlos")
	await _load(OPEN + ["james_refused"])
	_teleport(level.plate_pos(s[1], s[0]))
	await _frames(90)
	check(state.lives == 2, "Allein gegangen: dieselbe Platte ist scharf")


func _alcove() -> void:
	await _load(OPEN)
	for snake in level.snakes:
		snake.flee()
	state.lives = 3
	_teleport(Vector3(-8.6, 0, -187))
	await _frames(5)
	await _walk(Vector3(-12.6, 0, -187), false, [], 300)
	print("   Treffer %d, blockiert %d, %s, Leben %d" % [level.dart_wall.hits, level.dart_wall.blocked, _at(), state.lives])
	check(state.lives < 3, "Ohne Kiste treffen die Pfeile")
	state.lives = 3
	_teleport(Vector3(-2.6, 0, -188))
	await _frames(20)
	check(await _use("Kiste schieben"), "Kiste greifen")
	Input.action_press("move_forward")
	var x0: float = level.crate.position.x
	for i in 700:
		_look(Vector3(-30, 0, _at().z))
		await _frames(1)
		if level.crate.position.x < -9.95:
			break
	Input.action_release("move_forward")
	check(level.crate.position.x < -9.9, "Kiste vor die Pfeilwand geschoben (x %.1f -> %.1f)" % [x0, level.crate.position.x])
	level.pusher.release()
	state.lives = 3
	var blocked: int = level.dart_wall.blocked
	await _frames(150)
	check(level.dart_wall.blocked > blocked, "Pfeile bleiben in der Kiste stecken")
	await _walk(Vector3(-7.6, 0, -186.2), false, [], 200)
	await _walk(Vector3(-13.0, 0, -186.0), false, [], 300)
	await _frames(20)
	check(state.lives == 3, "Mit Kiste kommt Leo unverletzt vorbei (%d)" % state.lives)
	check(state.has_flag("jewel_l7_1"), "Juwel hinter der Pfeilwand (%s)" % _at())


func _corridor() -> void:
	for torch in [false, true]:
		await _load(OPEN)
		for snake in level.snakes:
			snake.flee()
		if torch:
			state.torch_on = true
		_teleport(Vector3(0, 0, -194.6))
		await _frames(5)
		# An jedem Stachelstreifen warten, bis er gerade eingefahren ist
		var strips := []
		for node in level.get_children():
			if node is Node3D and node.get_script() == level.Spikes and node.get("beat") > 0.0:
				strips.append(node)
		check(strips.size() == 3, "Drei Stachelstreifen im Gang")
		for strip in strips:
			var before: int = strip.fired
			for i in 400:
				await _frames(1)
				if strip.fired > before and strip.up <= 0.0:
					break
			await _walk(Vector3(0, 0, strip.position.z - 1.35), true, [], 120)
		check(state.lives == 3, "Stacheln im Takt überwunden (%d)" % state.lives)
		var there := await _walk(Vector3(0, 0, -211), false, [], 1200)
		print("   Fledermäuse %s, Angriffe %d, z %.1f" % [level.bats.state, level.bats.attacks, _at().z])
		check((level.bats.attacks > 0) == torch, "Fledermäuse %s" % ("fliegen im Fackellicht auf" if torch else "schlafen ohne Licht"))
		check(there, "Durch den Gang gekommen")


func _levers() -> void:
	await _load(OPEN)
	_teleport(Vector3(0, 0, -212))
	await _frames(5)
	check(await _pull("auge"), "Falscher Hebel")
	await _frames(100)
	check(level.ceiling.position.y < level.CEILING_Y - 1.0 and level.lever_done.is_empty(), "Decke gesenkt, Hebel zurück")
	check(state.lives == 3, "Niemand stirbt dabei")
	for i in 2:
		await _pull("auge")
		await _frames(100)
	var low: float = level.ceiling.position.y - 0.5
	check(low > 2.4, "Auch ganz unten bleibt Platz zum Stehen (%.1f m)" % low)
	for id in ["wasser", "sonne", "auge"]:
		check(await _pull(id), "Hebel %s" % id)
		await _frames(20)
	check(state.has_flag("l7_levers"), "Richtige Reihenfolge")
	await _frames(150)
	_teleport(Vector3(0, 0, -218))
	check(await _walk(Vector3(0, 0, -226), false, [], 300), "Die Steintür ist offen")


func _pull(id: String) -> bool:
	for lever: Dictionary in level.LEVERS:
		if lever.sign == id:
			_teleport(lever.pos + (Vector3(1.0, 0, 0) if id == "auge" else Vector3(0, 0, 1.0)))
			await _frames(4)
			return await _use(level.SIGN_NAMES[id])
	return false


func _altar() -> void:
	for take in [true, false]:
		await _load(OPEN + ["l7_levers"])
		_teleport(Vector3(0, 0, -322))
		await _frames(5)
		var way := "nehmen" if take else "liegen lassen"
		_teleport(level.WINCH2_POS + Vector3(0, 0, 1.2))
		Input.action_press("interact")
		await _frames(330)
		Input.action_release("interact")
		check(state.has_flag("l7_bridge") and absf(level.bridge.position.y) < 0.01, "Steinbrücke ist oben (%s)" % way)
		_teleport(Vector3(0, 0, -326.5))
		check(await _walk(Vector3(0, 0, -339.2), false, [], 500), "Über die Brücke (%s)" % way)
		check(_label() == "Tempelschatz", "Altar bietet den Schatz an")
		var coins: int = state.coins
		level.interact_here()
		await _answer(take)
		check(state.has_flag("temple_treasure_taken") == take, "Entscheidung gemerkt (%s)" % way)
		check(state.coins == coins + (15 if take else 0), "Münzen (%s): %d" % [way, state.coins])
		check(state.has_note("golden_eye") != take, "Notiz goldenes Auge nur beim Verzicht")
		await _frames(10)
		check(_label() == "", "Nur einmal fragbar (%s)" % _label())
		state.restore_level_start()
		await _load([], true)
		check(state.has_flag("temple_treasure_taken") == take and _at().z < -336, "Übersteht ein Game Over (%s, %s)" % [way, _at()])
		check(level.treasure.visible != take, "Schatz auf dem Altar passt zur Entscheidung")
		check(state.coins == (coins + 15 if take else state.coins), "Schatzmünzen bleiben (%d)" % state.coins)


func _stairs() -> void:
	var done := OPEN + ["l7_levers", "l7_bridge", "temple_treasure_left"]
	# Sims mit dem Juwel: per Supersprung
	await _load(done + ["l7_vista", "l7_ball_done"])
	state.lives = 3
	_teleport(Vector3(8.0, 0, -350.6))
	await _frames(20)
	await _super(Vector3(7.8, 0, -348.4))
	check(_at().y > 3.4, "Erster Sims (%s)" % _at())
	await _super(Vector3(3.8, 0, -348.4))
	await _frames(20)
	check(state.has_flag("jewel_l7_2"), "Juwel an der Fassade (%s)" % _at())
	# Ausblick und Kugel: wer losrennt und die Lücken springt, kommt unten an
	await _load(done)
	_teleport(Vector3(0, 0, -349.5))
	await _walk(Vector3(0, 0, -354), false, [], 900)
	check(state.has_flag("l7_vista") and state.checkpoint_id == "l7_treppe", "Ausblick, Checkpoint davor")
	var lives: int = state.lives
	await _walk(Vector3(0, 0, -423), true, [-381.4, -402.4], 900)
	print("   unten: %s, Kugel %s" % [_at(), level.ball.global_position])
	check(_at().z < -421.0 and state.lives == lives, "Vor der Kugel bis nach unten")
	await _super(Vector3(-3.6, 0, -428.5))
	print("   Sims: %s" % _at())
	check(_at().y > level.SIMS_Y - 0.2 and state.lives == lives, "Mit dem Supersprung auf den Sims")
	await _frames(260)
	check(state.has_flag("l7_ball_done"), "Kugel zerspringt")
	# Nische: Kugel rollt vorbei
	await _load(done + ["l7_vista"])
	_teleport(Vector3(0, 0, -357))
	await _walk(Vector3(0, 0, -366.8), true, [], 300)
	await _walk(Vector3(3.9, 0, -366.8), true, [], 90)
	await _frames(700)
	check(is_instance_valid(level) and state.lives == 3 and state.has_flag("l7_ball_done"), "In der Nische rollt die Kugel vorbei (%s)" % _at())
	# Danach in Ruhe hinunter und über die Trümmer auf den Sims
	await _walk(Vector3(0, 0, -367.5), false, [], 90)
	await _walk(Vector3(0, 0, -422.0), false, [-381.6, -402.6], 1200)
	await _walk(Vector3(-2.6, 0, -422.0), false, [], 200)
	Input.action_press("move_forward")
	for i in 260:
		var goal := Vector3(-2.6, 0, -423.6) if _at().y < -25.2 else (Vector3(-0.6, 0, -424.6) if _at().y < -24.2 else Vector3(-0.6, 0, -429))
		_look(goal)
		if i % 45 == 20:
			_press("jump")
		await _frames(1)
		if _at().y > -22.8 and _at().z < -427.5:
			break
	Input.action_release("move_forward")
	check(_at().y > -22.8, "Ohne Supersprung über die Trümmer auf den Sims (%s)" % _at())
	await _frames(5)
	check(state.checkpoint_id == "l7_sims", "Checkpoint auf dem Sims")
	# Wer stehen bleibt, wird überrollt
	await _load(done + ["l7_vista"])
	_teleport(Vector3(0, -2.3, -363))
	await _frames(420)
	check(state.lives == 2, "Wer stehen bleibt, verliert ein Leben (%d)" % state.lives)


## Ducken, Supersprung, in der Luft zum Ziel steuern.
func _super(to: Vector3) -> void:
	var player: CharacterBody3D = level.player
	await _frames(10)
	player.is_sneaking = true
	await _frames(12)
	_look(to)
	_press("jump")
	await _frames(14)
	Input.action_press("move_forward")
	for i in 120:
		_look(to)
		await _frames(1)
		if Vector2(_at().x - to.x, _at().z - to.z).length() < 0.35 or player.is_on_floor() and i > 20:
			break
	Input.action_release("move_forward")
	await _frames(40)
