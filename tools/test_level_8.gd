extends SceneTree
## Spielt Level 8 mit einer Laufhilfe durch (echte Eingaben, echte Physik): Viertel, Rätsel, Wächter,
## Siegel, Ende und Neustart. Teile einzeln startbar: grund | priester | kanal | schleusen | spiegel | gruft |
## glyphen | haeuser | garten | aquaedukt | waechter | tor | seitengang | sichern. Ohne Angabe: alles.
## Aufruf: godot --headless --fixed-fps 60 --path . -s res://tools/test_level_8.gd -- kanal

const SCENE := "res://scenes/level_8.tscn"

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
	var all := {"grund": _basics, "priester": _priest, "kanal": _canal, "schleusen": _sluices, "spiegel": _mirrors, "gruft": _crypt, "glyphen": _glyphs, "fledermaus": _bats, "haeuser": _homes, "garten": _garden, "aquaedukt": _aqueduct, "waechter": _guards, "tor": _gate, "seitengang": _side_way, "sichern": _pins}
	for part: String in all:
		if parts.is_empty() or part in parts:
			await (all[part] as Callable).call()
	print("LEVEL 8 TEST FAILURES: ", failures)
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
		if rest < 0.4:
			there = true
			break
	Input.action_release("move_forward")
	if not there:
		print("   nicht angekommen: %s statt %s" % [_at(), to])
	return there


## Nacheinander zu mehreren Punkten.
func _route(points: Array, sprint := false) -> bool:
	for p: Vector3 in points:
		if not await _walk(p, sprint):
			return false
	return true


## Taste am Controller; R2 ist eine Achse.
func _pad(button: String, pressed: bool) -> void:
	if button == "R2":
		var axis := InputEventJoypadMotion.new()
		axis.axis = JOY_AXIS_TRIGGER_RIGHT
		axis.axis_value = 1.0 if pressed else 0.0
		Input.parse_input_event(axis)
		return
	var pad := InputEventJoypadButton.new()
	pad.button_index = {"R1": JOY_BUTTON_RIGHT_SHOULDER, "L1": JOY_BUTTON_LEFT_SHOULDER, "Unten": JOY_BUTTON_DPAD_DOWN}[button]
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
	print("--- grund")
	await _load()
	check(state.level_index("level_8") == state.level_index("level_7") + 1, "LEVELS: Level 8 nach Level 7")
	check(level.get_node("MagicPortal").next_scene == "res://scenes/level_8_end.tscn", "Portal führt zum Zwischenende")
	await _frames(30)
	check(level.player.is_on_floor(), "Leo steht auf der Tempeltreppe")
	check(await _route([Vector3(0, 5, 17), Vector3(0, 0, 0), Vector3(0, 0, -8)]), "Treppe hinunter auf den Platz")
	check(state.checkpoint_id == "l8_platz" and state.has_note("jakulo"), "Checkpoint Platz und Notiz Jakulo")
	check(state._seal_box.visible and state._seal_label.text.contains("0 von 3"), "Anzeige: 0 von 3 Siegeln")
	# Von der Mitte aus sind alle Eingänge erreichbar, geschlossene Tore halten
	check(await _route([Vector3(-20, 0, -12.5), Vector3(-39, -5, -12.5)]), "Westen: hinunter ins Wasserviertel")
	check(state.checkpoint_id == "l8_wasser", "Checkpoint Wasserviertel")
	_teleport(Vector3(12, 0, -8.5))
	check(await _route([Vector3(20, 0, -8.5), Vector3(37, 5, -8.5)]), "Osten: hinauf auf die Terrassen")
	check(state.checkpoint_id == "l8_terrasse", "Checkpoint Terrassen")
	_teleport(Vector3(19.5, 0, -36.5))
	check(await _route([Vector3(22, 0, -34), Vector3(40, -9, -34)]), "Osten: hinunter ins Grabviertel")
	check(state.checkpoint_id == "l8_grab", "Checkpoint Grabviertel")
	for from: Array in [[Vector3(-21, 0, -44), Vector3(-30, 0, -44)], [Vector3(21, 0, -42), Vector3(30, 0, -42)], [Vector3(0, 0, -44), Vector3(0, 0, -50)], [Vector3(10, 0, -44), Vector3(10, 0, -50)]]:
		_teleport(from[0])
		await _walk(from[1], false, [], 120)
		check(absf(_at().x - from[1].x) > 5.0 or absf(_at().z - from[1].z) > 3.0, "Tor bei %s ist zu" % from[0])


func _priest() -> void:
	print("--- priester")
	await _load(["villager_freed"])
	state.add_coin(60)
	_teleport(level.plaza.PRIEST_POS + Vector3(-1.8, 0, 0))
	await _frames(10)
	var priest: Node3D = level.plaza.priest
	check(priest._near, "Priester spricht Leo an")
	priest.open_shop()
	check(priest.is_shop_open() and state.has_note("city_priest"), "Laden offen, Notiz da")
	check(priest.greeting.contains("Amaru"), "Freundlich, weil Amaru frei ist")
	paused = false
	check(priest.buy("city_map") and state.has_item("city_map"), "Stadtkarte gekauft")
	check(priest.buy("life_potion") and state.max_lives == 4, "Lebenstrank gekauft")
	check(state.coins == 60 - 8 - 20, "Preise stimmen (%d)" % state.coins)
	check(not priest.buy("city_map"), "Karte nur einmal")


func _canal() -> void:
	print("--- kanal")
	await _load()
	_teleport(Vector3(-41, -5, -4))
	await _frames(20)
	var lives: int = state.lives
	check(await _hop([Vector3(-46.4, 0, -4), Vector3(-49.7, 0, -4.0), Vector3(-53.0, 0, -4), Vector3(-56.4, 0, -4.0), Vector3(-61.5, 0, -4)]), "Über Seerosen und Krokodile (%s)" % _at())
	check(state.lives == lives, "Ohne Biss (%d)" % state.lives)
	check(absf(_at().y + 5.0) < 0.3, "Drüben am Ufer")
	await _frames(5)
	check(state.checkpoint_id == "l8_wasser2", "Checkpoint am zweiten Ufer")
	# Sturz ins Wasser kostet ein Leben und setzt zurück
	_teleport(Vector3(-51.4, -5.0, 3))
	await _frames(80)
	check(state.lives == lives - 1 and _at().distance_to(Vector3(-63, -5, -4)) < 3.0, "Wasser: ein Leben, zurück ans Ufer (%s)" % _at())


## Springt von Punkt zu Punkt.
func _hop(points: Array) -> bool:
	for p: Vector3 in points:
		var flat := Vector2(_at().x - p.x, _at().z - p.z).length()
		await _walk(p, false, [flat - (1.0 if flat > 4.5 else 0.5)], 200)
		for i in 20:
			if level.player.is_on_floor():
				break
			await _frames(1)
		if _at().y < -6.4:
			print("   im Wasser vor ", p, " bei ", _at())
			return false
	return true


func _sluices() -> void:
	print("--- schleusen")
	await _load(["l8_james_water"])
	var water: Node3D = level.water
	_teleport(Vector3(-63, -5, -5))
	await _frames(10)
	var lives: int = state.lives
	await _walk(Vector3(-63, 0, -22), false, [], 200)
	check(state.lives == lives - 1 and _at().z > -14, "Voller Graben: kein Durchkommen (%s)" % _at())
	var gem_y: float = -4.9
	check(water.niche_water.position.y < gem_y - 0.2, "Juwel liegt schon vor der Schleuse über dem Wasser")
	for plane: MeshInstance3D in water.lake.get_children():
		var half: Vector2 = plane.mesh.size / 2
		var dry: bool = absf(plane.position.x + 68.3) > half.x or absf(plane.position.z + 16.0) > half.y
		check(dry, "Kein Seewasser über dem Juwel")
	check(water.sluices[0].can_be_hit(), "Erster Riegel ist Ziel der Schlinge")
	water.sluices[0].sling_hit()
	await _frames(240)
	check(await _walk(Vector3(-63, 0, -16)), "Graben ist trocken")
	check(await _walk(Vector3(-68.2, 0, -16)), "Nische erreichbar (%s)" % _at())
	await _frames(5)
	check(state.has_flag("jewel_l8_1"), "Juwel im Graben")
	check(await _route([Vector3(-63, 0, -16), Vector3(-63, 0, -21.5)]), "Drüben wieder hinauf")
	await _frames(100)
	check(water.archers[0].active, "Bogenschützen schießen")
	# Hinter dem Steinblock kommt kein Pfeil durch, er bleibt davor stecken
	_teleport(Vector3(-61.4, -5, -33.9))
	lives = state.lives
	var stuck := 0
	var farthest := -99.0
	for i in 420:
		await _frames(1)
		for dart: Dictionary in water.archers[1]._darts:
			stuck += 1 if dart.has("stuck") else 0
			farthest = maxf(farthest, dart.node.global_position.z)
	check(state.lives == lives, "Hinter dem Block trifft kein Pfeil")
	check(stuck > 0 and farthest < -35.2, "Pfeile stecken im Block (bis z %.1f)" % farthest)
	_teleport(Vector3(-61.6, -5, -39))
	lives = state.lives
	for i in 240:
		await _frames(1)
		if state.lives < lives:
			break
	check(state.lives == lives - 1, "Ihr Pfeil trifft ohne Schild")
	state.lives = 3
	_teleport(Vector3(-63, -5, -21.5))
	for archer in water.archers:
		archer.set_physics_process(false)   # der Weg selbst wird geprüft, nicht das Blocken
	check(await _route([Vector3(-61.4, 0, -28), Vector3(-63.6, 0, -34), Vector3(-63, 0, -40.8)]), "Galerie bis zum Ende")
	check(state.checkpoint_id == "l8_wasser3", "Checkpoint am See")
	water.sluices[1].sling_hit()
	await _frames(280)
	lives = state.lives
	check(await _walk(Vector3(-69.6, 0, -41.1)), "Steg aufgetaucht (%s)" % _at())
	check(await _stones([0, 1, 2]), "Über die tanzenden Steine (%s)" % _at())
	check(await _walk(Vector3(-80.0, 0, -44.2), false, [2.6]), "Auf der Insel (%s)" % _at())
	check(state.lives == lives, "Ohne Verlust")
	check(await _use("Sonnensiegel"), "Siegel nehmen")
	check(state.has_flag("l8_seal_water") and state._seal_label.text.contains("1 von 3"), "Wassersiegel zählt")
	check(await _stones([2, 1, 0]), "Über die Steine zurück (%s)" % _at())
	check(await _walk(Vector3(-68.6, 0, -41.1), false, [3.0]), "Wieder auf dem Steg (%s)" % _at())
	_teleport(Vector3(-57, -5, -44))
	check(await _walk(Vector3(-26.4, 0, -44)), "Rückweg hinauf")
	check(await _use("Tor entriegeln"), "Tor von innen")
	await _frames(160)
	check(await _walk(Vector3(-20, 0, -44)), "Zurück auf dem Platz")


## Von Stein zu Stein. Springt, wenn der nächste etwa auf gleicher Höhe ist.
func _stones(order: Array) -> bool:
	for i: int in order:
		var stone: Node3D = level.water.stones[i]
		for k in 400:
			if absf(stone.global_position.y - _at().y) < 0.75:
				break
			await _frames(1)
		_look(stone.global_position)
		var flat := Vector2(_at().x - stone.global_position.x, _at().z - stone.global_position.z).length()
		if not await _walk(stone.global_position, false, [flat - 0.35], 120):
			return false
		for k in 40:
			if level.player.is_on_floor():
				break
			await _frames(1)
		if _at().y < -7.6:
			print("   im See vor Stein ", i)
			return false
	return true


func _turn_to(i: int, step: int) -> void:
	var mirror: Node3D = level.tombs.mirrors[i]
	for side: Vector3 in [Vector3(0, 0, 1.1)]:
		_teleport(mirror.global_position + side)
	await _frames(4)
	for k in 9:
		if mirror.step == step:
			return
		await _use("Spiegel drehen")
	check(mirror.step == step, "Spiegel %d steht auf %d" % [i + 1, step])


func _mirrors() -> void:
	print("--- spiegel")
	await _load(["l8_james_tomb", "l8_guard_tomb1", "l8_guard_tomb2"])
	var tombs: Node3D = level.tombs
	_teleport(Vector3(40, -9, -34))
	await _frames(10)
	check(tombs.beams.segments.size() >= 2, "Sonnenstrahl trifft den ersten Spiegel (%d)" % tombs.beams.segments.size())
	check(not state.has_flag("l8_eye_1"), "Erste Tür anfangs zu")
	await _turn_to(0, 2)
	check(tombs.mirrors[1].is_lit(), "Zweiter Spiegel im Licht")
	await _turn_to(1, 7)
	check(tombs.mirrors[2].is_lit(), "Dritter Spiegel im Licht")
	await _turn_to(2, 2)
	await _frames(5)
	check(state.has_flag("l8_eye_1"), "Auge 1 leuchtet, Tür offen")
	# Verschüttete Gasgruft
	_teleport(Vector3(50, -9, -25))
	await _walk(Vector3(50, 0, -15), false, [], 150)
	check(_at().z < -20.0, "Schutt versperrt die Gruft (%s)" % _at())
	tombs.get_node("Sprengwand_l8_tomb_blasted").blast()
	await _frames(40)
	state.lives = 3
	await _tap("gas_mask")
	await _frames(60)
	check(await _route([Vector3(50, 0, -14), Vector3(48.2, 0, -12.5), Vector3(48.0, 0, -8.2)]), "Durch die Gasgruft (%s)" % _at())
	check(state.lives == 3, "Maske schützt (%d)" % state.lives)
	check(await _use("Bronzespiegel"), "Bronzespiegel nehmen")
	check(await _route([Vector3(52.5, 0, -7.4), Vector3(56.6, 0, -5.4)]), "Weg zum Juwel (%s)" % _at())
	await _frames(5)
	check(state.has_flag("jewel_l8_2"), "Smaragd in der Gasgruft")
	# Halle 2
	_teleport(Vector3(60, -9, -34))
	await _frames(100)
	check(await _walk(Vector3(68.5, 0, -34)), "Durch die erste Tür (%s)" % _at())
	check(state.checkpoint_id == "l8_grab2", "Checkpoint zwischen den Hallen")
	_teleport(level.tombs.FIRE + Vector3(0, 0, -1.5))
	await _frames(4)
	state.torch_on = false
	state._emit_torch()
	await _use("Kohlebecken")
	check(not state.has_flag("l8_fire"), "Ohne Fackel brennt nichts")
	state.torch_on = true
	state._emit_torch()
	await _use("Kohlebecken")
	check(state.has_flag("l8_fire"), "Kohlebecken brennt")
	await _frames(4)
	check(tombs.mirrors[3].is_lit(), "Feuerstrahl trifft den vierten Spiegel")
	await _turn_to(3, 4)
	check(not tombs.mirrors[5].is_lit(), "Kurzer Weg ist versperrt")
	await _turn_to(3, 5)
	check(not tombs.mirrors[4].is_lit(), "Leerer Fuß leitet nichts weiter")
	_teleport(tombs.mirrors[4].global_position + Vector3(0, 0, 1.2))
	await _frames(4)
	check(await _use("Spiegel einsetzen"), "Spiegel eingesetzt")
	await _turn_to(4, 3)
	await _turn_to(5, 4)
	await _frames(5)
	check(state.has_flag("l8_eye_2"), "Auge 2 leuchtet, Tür offen")


func _crypt() -> void:
	print("--- gruft")
	await _load(["l8_eye_1", "l8_eye_2", "l8_mirror_taken", "l8_mirror_set", "l8_fire", "l8_james_tomb", "l8_guard_tomb1", "l8_guard_tomb2"])
	_teleport(Vector3(85, -9, -41.5))
	await _frames(5)
	check(await _route([Vector3(85, 0, -45), Vector3(85, 0, -53)]), "Treppe in die tiefste Gruft (%s)" % _at())
	check(state.checkpoint_id == "l8_grab3", "Checkpoint Gruft")
	check(await _walk(Vector3(87.4, 0, -58)), "Zum Schrein")
	check(await _use("Schreinwasser"), "Schale nehmen")
	check(state.has_flag("baro_helped") and state.has_item("shrine_water") and state.has_note("jakulo_shrine"), "Baro geholfen, Schale, Notiz")
	check(await _walk(Vector3(84, 0, -61)), "Zum Siegel")
	check(await _use("Sonnensiegel"), "Siegel nehmen")
	check(await _route([Vector3(80, 0, -55), Vector3(63, 0, -55)]), "Gang zurück bis zum Glyphenboden (%s)" % _at())
	check(await _route(_glyph_way()), "Über die richtigen Glyphen (%s)" % _at())
	await _frames(5)
	check(state.has_flag("l8_glyphs") and state.has_note("glyph_floor"), "Glyphenboden geschafft")
	check(await _route([Vector3(40, 0, -55), Vector3(27, 0, -55.4), Vector3(27, 0, -44), Vector3(26.4, 0, -42)]), "Langer Gang zurück (%s)" % _at())
	check(await _use("Tor entriegeln"), "Tor von innen")
	await _frames(160)
	check(await _walk(Vector3(20, 0, -42)), "Zurück auf dem Platz (%s)" % _at())


## Mitten der sicheren Platten von Osten nach Westen.
## Fackellicht weckt den Schwarm, er löscht die Fackel. Taste T zündet sie wieder an.
func _bats() -> void:
	await _load(["l8_torch_hint"])
	var swarm: Node3D = level.tombs.get_node("Fledermaeuse")
	_teleport(Vector3(swarm.position.x - 1.0, -9, swarm.position.z))
	await _frames(100)
	check(swarm.attacks == 0, "Ohne Licht schlafen sie")
	await _tap("torch")
	check(state.is_torch_lit(), "Fackel brennt")
	for i in 200:
		await _frames(1)
		if swarm.attacks > 0:
			break
	check(swarm.attacks == 1 and not state.is_torch_lit(), "Angriff löscht die Fackel")
	await _frames(240)
	check(swarm.attacks == 1 and not state.is_torch_lit(), "Sie bleibt aus, im Dunkeln kommt kein zweiter Angriff")
	check(state.lives == 3, "Das kostet kein Leben")
	await _tap("torch")
	check(state.is_torch_lit(), "Taste zündet sie wieder an")


func _glyph_way() -> Array:
	var way := []
	for plate: Dictionary in level.tombs.glyphs.plates:
		if plate.good:
			way.append(plate.body.global_position)
	way.append(Vector3(48.6, 0, -55))
	return way


func _glyphs() -> void:
	print("--- glyphen")
	await _load(["l8_james_tomb", "l8_seal_tomb"])
	_teleport(Vector3(63.6, -12, -55))
	await _frames(10)
	var lives: int = state.lives
	await _walk(Vector3(61.2, 0, -56.9), false, [], 150)
	await _frames(90)
	check(state.lives == lives - 1, "Falsche Platte kostet ein Leben (%d)" % state.lives)
	check(_at().distance_to(Vector3(63.6, -12, -55)) < 2.0, "Zurück an den Rand (%s)" % _at())
	var gone := 0
	for plate: Dictionary in level.tombs.glyphs.plates:
		gone += 1 if plate.shape.disabled else 0
	check(gone == 1, "Genau eine Platte ist weg (%d)" % gone)
	check(await _route(_glyph_way()), "Richtige Reihenfolge trägt (%s)" % _at())
	check(state.lives == lives - 1, "Ohne weiteren Verlust")
	await _frames(5)
	check(state.has_flag("l8_glyphs"), "Überquerung gemerkt")
	await _load(["l8_glyphs"])
	gone = 0
	for plate: Dictionary in level.tombs.glyphs.plates:
		gone += 1 if plate.shape.disabled else 0
	check(gone == 12, "Danach liegt nur noch der sichere Weg (%d)" % gone)
	_teleport(Vector3(48.4, -12, -55))
	var back := _glyph_way()
	back.reverse()
	check(await _route(back.slice(1) + [Vector3(63.6, 0, -55)]), "Auch von Westen (%s)" % _at())


func _homes() -> void:
	print("--- haeuser")
	await _load(["letter_embers"])
	var plaza: Node3D = level.plaza
	_teleport(Vector3(-12.6, 0, -34))
	check(await _route([Vector3(-15.2, 0, -31.9), plaza.home_point(Vector3(1.7, 0, 1.2))]), "Durch die Tür zu Jori und Mara (%s)" % _at())
	check(await _walk(plaza.home_point(Vector3(0.6, 0, -0.3))), "Zu den beiden (%s)" % _at())
	check(await _use("Mit Jori und Mara"), "Ansprechen")
	for i in 900:
		await _frames(1)
		if not level._busy:
			break
	check(state.has_flag("l8_siblings") and state.has_note("letter_home"), "Kennengelernt, letzter Brief im Buch")
	check(level.player.is_physics_processing() and not level.in_scene, "Leo kann weiterlaufen")
	var seen := {}
	for i in 3:
		seen[level._tip()[1]] = true
	check(seen.size() == 3, "Drei verschiedene Tipps (%d)" % seen.size())
	state.lives = 1
	_teleport(plaza.home_point(plaza.SOUP + Vector3(1.2, 0, 0)))
	await _frames(4)
	check(await _use("Suppe"), "Suppe essen")
	check(state.lives == state.max_lives and _label() != "Suppe essen", "Leben voll, Suppe nur einmal je Siegel")
	check(await _route([plaza.home_point(Vector3(1.7, 0, 1.2)), Vector3(-14.8, 0, -31.9)]), "Wieder hinaus (%s)" % _at())
	var coins: int = state.coins
	_teleport(Vector3(-39.6, -5, -2))
	check(await _route([Vector3(-37.6, 0, 0.6), Vector3(-37.4, 0, 4.8), Vector3(-38.6, 0, 6.2)]), "Ins Haus des Fischers (%s)" % _at())
	check(await _use("Truhe"), "Truhe des Fischers")
	check(state.coins == coins + 5 and state.has_note("jakulo_fisher"), "Münzen und Notiz")
	check(await _route([Vector3(-37.6, 0, 3.4), Vector3(-37.6, 0, -1.0)]), "Wieder hinaus (%s)" % _at())
	await _load(["l8_james_terrace", "l8_jaguar", "l8_guard_terrace"])
	_teleport(Vector3(74.6, 8.7, -18.6))
	check(await _route([Vector3(78.6, 0, -18.6), Vector3(81.0, 0, -17.8)]), "Ins Haus der Weberin (%s)" % _at())
	check(await _use("Truhe") and state.has_note("jakulo_weavers"), "Truhe und Notiz der Weberin")


func _garden() -> void:
	print("--- garten")
	await _load(["l8_james_terrace"])
	var terraces: Node3D = level.terraces
	_teleport(Vector3(37, 5, -8.5))
	await _frames(5)
	check(terraces.jaguar != null and terraces.jaguar.is_physics_processing(), "Jaguar im Garten")
	terraces.jaguar._give_up()
	await _frames(200)
	check(state.has_flag("l8_jaguar") and not terraces.hedge.visible, "Jaguar gibt auf, Hecke weg")
	check(await _route([Vector3(45, 0, -8.5), Vector3(46, 0, 3), Vector3(56.5, 0, 3)]), "Zum Aufgang (%s)" % _at())
	await _walk(Vector3(63, 0, 3), false, [4.0], 120)
	check(_at().y < 6.5, "Normaler Sprung reicht nicht (%s)" % _at())
	check(await _super(Vector3(58.4, 5, 3), Vector3(62.5, 0, 3)), "Supersprung auf die zweite Terrasse (%s)" % _at())
	check(_at().y > 8.5, "Oben (%s)" % _at())
	await _frames(5)
	check(state.checkpoint_id == "l8_terrasse2", "Checkpoint zweite Terrasse")
	check(await _super(Vector3(78.4, 8.7, -2.9), Vector3(80.9, 0, -2.9)), "Supersprung auf den Pfeiler (%s)" % _at())
	await _frames(10)
	check(state.has_flag("jewel_l8_3"), "Juwel auf dem Pfeiler (%s)" % _at())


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


func _aqueduct() -> void:
	print("--- aquaedukt")
	await _load(["l8_james_terrace", "l8_jaguar", "l8_guard_terrace"])
	var terraces: Node3D = level.terraces
	check(terraces.find_children("Eis*", "", true, false).is_empty(), "Kein Eis mehr in der Stadt")
	_teleport(Vector3(76.4, 8.7, -21.9))
	await _frames(90)
	check(terraces.wheel.speed == 0.0, "Rad steht ohne Wasser")
	check(await _use("Wasser auf das Rad"), "Hebel ziehen")
	check(await _ride_wheel(), "Mit dem Rad auf den Aquädukt (%s)" % _at())
	check(await _walk(Vector3(73.6, 0, -27.6), false, [], 200), "In der Rinne (%s)" % _at())
	await _frames(5)
	check(state.checkpoint_id == "l8_aquaedukt", "Checkpoint Aquädukt")
	# Welle trifft, wer in der Rinne steht
	state.lives = 3
	_teleport(Vector3(71.4, 15.0, -28))
	for i in 700:
		await _frames(1)
		if state.lives < 3:
			break
	check(state.lives == 2, "Flutwelle reißt Leo mit")
	await _frames(100)
	_teleport(Vector3(68.4, 15.95, -27.1))
	var waves: int = terraces.surge.waves
	for i in 1500:
		await _frames(1)
		if terraces.surge.waves >= waves + 2 and not terraces.surge._running:
			break
	check(state.lives == 2 and _at().y > 15.7, "Auf dem Stein bleibt er trocken (%s)" % _at())
	state.lives = 3
	check(await _walk(Vector3(58.8, 0, -27.6), true, [4.4]), "Erste Lücke (%s)" % _at())
	check(_at().y > 14.8, "Oben geblieben (%s)" % _at())
	# Ohne Gong ist die zweite Lücke zu weit
	_teleport(Vector3(53.0, 15.9, -27.0))
	state.lives = 3
	await _walk(Vector3(43.0, 0, -27.6), true, [7.9], 95)
	await _frames(40)
	check(state.lives == 2 and _at().x > 50.0, "Ohne Gong zu weit: ein Leben, zurück (%s)" % _at())
	_teleport(Vector3(52.3, 15.9, -27.9))
	await _frames(4)
	check(await _use("Gong schlagen"), "Erster Gong")
	await _walk(Vector3(51.4, 0, -27.4))
	check(await _leap(terraces.gongs[0].slabs) and await _jump_to(Vector3(41.4, 15.0, -27.6)), "Über die goldenen Steine (%s)" % _at())
	check(_at().y > 14.8 and _at().y < 15.4, "Drüben in der Rinne (%s)" % _at())
	_teleport(Vector3(41.2, 15.0, -27.9))
	await _frames(4)
	check(await _use("Gong schlagen"), "Zweiter Gong")
	await _walk(Vector3(40.8, 0, -26.6))
	check(await _leap(terraces.gongs[1].slabs) and await _jump_to(Vector3(35.4, 20.0, -29.6)), "Goldene Treppe am Turm (%s)" % _at())
	check(_at().y > 19.8, "Auf dem Turm (%s)" % _at())
	await _frames(600)
	check(terraces.gongs[1]._shapes[0].disabled and not terraces.gongs[1].is_ringing(), "Steine verschwinden wieder")
	terraces.gongs[0].sling_hit()
	await _frames(3)
	check(terraces.gongs[0].is_ringing(), "Auch die Schlinge schlägt den Gong")
	check(await _walk(Vector3(35.0, 0, -27.5)), "Zum Siegel")
	check(await _use("Sonnensiegel"), "Siegel nehmen")
	check(await _route([Vector3(33.4, 0, -29.7), Vector3(28.0, 0, -28)]), "Auf den Aufzug (%s)" % _at())
	check(await _use("Aufzug"), "Aufzug nach unten")
	await _frames(400)
	check(_at().y < 0.5 and level.player.is_on_floor(), "Unten angekommen (%s)" % _at())
	check(await _walk(Vector3(20, 0, -28)), "Zurück auf dem Platz (%s)" % _at())
	# Von unten wieder hinauf
	await _walk(Vector3(28, 0, -28))
	await _frames(5)
	check(await _use("nach oben"), "Aufzug fährt auch hinauf")
	await _frames(400)
	check(_at().y > 19.8, "Wieder oben (%s)" % _at())


## Tastendruck als Aktion, unabhängig von der Belegung.
func _tap(action: String) -> void:
	for down in [true, false]:
		var hit := InputEventAction.new()
		hit.action = action
		hit.pressed = down
		Input.parse_input_event(hit)
		await _frames(3)


## Wartet unten am Rad auf einen Tritt, fährt hinauf und geht oben hinüber in die Rinne.
func _ride_wheel() -> bool:
	var wheel: Node3D = level.terraces.wheel
	_teleport(Vector3(72.0, 8.7, -22.6))
	await _frames(200)
	var step: Node3D = null
	for i in 900:
		for body: Node3D in wheel.steps:
			var at: Vector3 = body.global_position
			# Der Tritt, der gleich ganz unten ist und danach steigt
			if absf(at.x - 72.0) < 0.35 and at.y < 9.4:
				step = body
		if step:
			break
		await _frames(1)
	if step == null:
		print("   kein Tritt kam unten vorbei")
		return false
	await _walk(step.global_position + Vector3(0.3, 0, 0), false, [1.3], 60)
	for i in 1200:
		await _frames(1)
		if _at().y > 15.0 and _at().x < 73.0:
			break
	if _at().y < 14.9:
		print("   vom Rad gefallen: ", _at())
		return false
	return await _walk(Vector3(72.0, 0, -27.4), false, [], 150)


## Springt über eine Reihe von Trittsteinen.
func _leap(slabs: Array) -> bool:
	for slab: Node3D in slabs:
		if not await _jump_to(slab.global_position):
			return false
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


func _guards() -> void:
	print("--- waechter")
	await _load()
	var guard: Node3D = level.plaza.guard
	check(not guard.is_awake(), "Ohne Schatz schlafen die Wächter")
	_teleport(guard.global_position + Vector3(4.5, 0, 0.3))
	await _frames(12)
	await _tap("crouch")
	guard.detection = 0.0
	await _frames(45)
	var slow: float = guard.detection
	check(not guard.is_awake() and slow > 0.1 and slow < 0.5, "Geduckt sieht er Leo nur langsam (%.2f)" % slow)
	await _tap("crouch")
	await _frames(60)
	check(guard.is_awake(), "Aufrecht im Blick weckt ihn")
	guard.kick_hit(_at())
	guard.spin_hit(_at())
	check(guard.is_awake() and guard.collision_layer == 1, "Tritt und Wirbel prallen ab")
	var before: float = guard.global_position.distance_to(_at())
	await _frames(70)
	check(guard.global_position.distance_to(_at()) < before - 0.3, "Er geht auf Leo zu")
	state.lives = 3
	for i in 400:
		await _frames(1)
		if state.lives < 3:
			break
	check(state.lives == 2, "Sein Schlag kostet ein Leben")
	guard.blast_hit()
	await _frames(3)
	check(state.has_flag("l8_guard_plaza") and not guard.is_awake(), "Dynamit zerbricht ihn")
	await _load(["temple_treasure_taken"])
	var awake := 0
	for node in get_nodes_in_group("stone_guard"):
		awake += 1 if node.is_awake() else 0
	check(awake == 4, "Mit Tempelschatz sind alle vier wach (%d)" % awake)


const ALL_SEALS := ["l8_seal_water", "l8_seal_tomb", "l8_seal_terrace"]


func _open_all() -> void:
	for i in 3:
		_teleport(level.plaza.PEDESTALS[i] + Vector3(0, 0, 1.3))
		await _frames(4)
		check(await _use("Siegel einsetzen"), "Siegel %d eingesetzt" % (i + 1))
	for i in 900:
		await _frames(1)
		if state.has_flag("l8_slab_down") and not level.in_scene and not level._busy:
			break


func _gate() -> void:
	print("--- tor")
	await _load(ALL_SEALS + ["james_followed"])
	await _open_all()
	check(state.has_flag("l8_gate_open") and state.has_flag("l8_slab_down"), "Tor offen, Platte gefallen")
	check(state.checkpoint_id == "l8_tor", "Checkpoint am Tor")
	check(await _walk(Vector3(0, 0, -50)), "In die Vorhalle (%s)" % _at())
	await _walk(Vector3(0, 0, -56), false, [], 100)
	check(_at().z > -53, "Platte hält (%s)" % _at())
	level.plaza.slab.blast()
	await _frames(40)
	check(await _walk(Vector3(0, 0, -56.6)), "Durch die gesprengte Platte (%s)" % _at())
	check(state.checkpoint_id == "l8_pyramide", "Checkpoint vor dem Portal")
	check(state.has_flag("l8_inside"), "In der Pyramide")


func _side_way() -> void:
	print("--- seitengang")
	await _load(ALL_SEALS + ["james_refused", "james_wounded"])
	await _open_all()
	state.lives = 3
	for node in level.plaza.find_children("*", "Node3D", true, false):
		if "beat" in node:
			node.active = false
	check(await _route([Vector3(0, 0, -45), Vector3(0, 0, -43.4), Vector3(9.9, 0, -43.4), Vector3(9.9, 0, -57.5), Vector3(4, 0, -57.5)]), "Seitengang führt um die Platte (%s)" % _at())
	check(state.has_flag("l8_inside") and not state.has_flag("l8_slab_blasted"), "Drinnen ohne Sprengung")


func _pins() -> void:
	print("--- sichern")
	await _load(["l8_james_water"])
	state._capture_level_start("level_8", false)
	_teleport(Vector3(-80, -5, -44))
	await _frames(5)
	check(await _use("Sonnensiegel"), "Siegel nehmen")
	check(state.restore_level_start(), "Game Over: Levelanfang wiederhergestellt")
	check(state.has_flag("l8_seal_water"), "Siegel bleibt nach Game Over")
	await _load([], true)
	check(not level.water.seal.visible, "Siegel liegt nicht wieder da")
	await _load(["l8_gate_open"] + ALL_SEALS)
	check(state.has_flag("l8_slab_down") and level.plaza.slab.visible, "Abbruch in der Torszene: Platte liegt")
