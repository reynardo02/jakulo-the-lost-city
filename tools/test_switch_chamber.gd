extends SceneTree
## Spielt die Schaltkammer auf beiden Wegen durch (Folgen und Allein gehen) und prüft Flags,
## Ausrüstung, Käfig, Truhe, Kiste, Tür und Portal. Cutscenes werden übersprungen.
## Aufruf: godot --headless --fixed-fps 60 --path . -s res://tools/test_switch_chamber.gd

const SCENE := "res://scenes/switch_chamber.tscn"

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
	check(state.level_index("switch_chamber") == state.level_index("level_5") + 1, "LEVELS: Schaltkammer nach Level 5")
	check(state.level_index("cave_factory") == state.level_index("switch_chamber") + 1, "LEVELS: Höhlenfabrik nach der Schaltkammer")
	var l5 := FileAccess.get_file_as_string("res://scenes/level_5.tscn")
	check(l5.contains('next_scene = "res://scenes/switch_chamber.tscn"'), "Portal von Level 5 führt in die Schaltkammer")
	for id in ["captain_log_2", "james_confession", "james_trail"]:
		check(state.NOTES.has(id), "Notiz %s" % id)
	# Einzelne Teile (parallel startbar): -- fallen | punkt | folgen | allein. Ohne Angabe: alles.
	var parts := OS.get_cmdline_user_args()
	if parts.is_empty() or "fallen" in parts:
		await _trap_checks()
	if parts.is_empty() or "punkt" in parts:
		await _pinned_checks()
	if parts.is_empty() or "folgen" in parts:
		await _follow_path()
	if parts.is_empty() or "allein" in parts:
		await _refuse_path()
	print("SWITCH CHAMBER TEST FAILURES: ", failures)
	quit(1 if failures else 0)


## Druckplatte und Falltür lösen auf beiden Wegen aus und kosten je ein Leben.
func _trap_checks() -> void:
	for alone in [false, true]:
		state.reset()
		state.add_item("shield")
		state.set_flag("james_refused" if alone else "james_followed")
		await _load()
		var path := "allein" if alone else "mit James"
		# Die Steinköpfe (allein scharf) hier aus: Sie träfen sonst mit und lüden das Level neu.
		level._set_traps(false)
		var lives: int = state.lives
		var plate: Node3D = level.plate_traps[0]
		_teleport(plate.global_position)
		await _frames(60)
		check(plate.fired == 1, "Druckplatte löst aus (%s)" % path)
		check(state.lives == lives - 1, "Pfeil aus der Wand kostet ein Leben (%s)" % path)
		lives = state.lives
		var pit: Node3D = level.pits[0]
		_teleport(pit.global_position + Vector3(0.5, 0, 0))
		await _frames(150)
		check(pit.falls == 1, "Falltür öffnet, Spieler stürzt (%s)" % path)
		check(state.lives == lives - 1, "Sturz kostet ein Leben (%s)" % path)
		check(level.player.global_position.distance_to(pit.safe_spot) < 1.0, "Nach dem Sturz wieder vor der Grube (%s)" % path)
		state.lives = 3
		# Gleich noch einmal hinein, solange die Klappen offen sind: früher blieb man unten gefangen.
		_teleport(pit.global_position + Vector3(0.5, -0.5, 0))
		await _frames(90)
		check(pit.falls == 2 and level.player.global_position.y > -0.5, "Zweiter Sturz in die offene Grube holt ihn wieder heraus (%s)" % path)
		state.lives = 3
		await _frames(300)
		check(not pit._open, "Klappen haben sich wieder geschlossen (%s)" % path)
		# Im Sprint geradeaus über die Klappen: Man kommt nicht hinüber.
		_teleport(pit.global_position + Vector3(0, 0, 3.0))
		await _frames(10)
		(level.player.get_node("CameraPivot") as Node3D).global_rotation = Vector3(0, PI, 0)
		level.player.is_sprinting = true
		Input.action_press("move_forward")
		for n in 90:
			await _frames(1)
			if pit.falls == 3:
				break
		Input.action_release("move_forward")
		check(pit.falls == 3, "Im Sprint kommt man nicht über die Falltür (%s)" % path)
		state.lives = 3


## Die Entscheidung gilt auch nach einem Game Over, James geht nicht über Platten.
func _pinned_checks() -> void:
	if level == null:
		await _load()
	for spot: Vector3 in level.PLATE_TRAPS:
		var near := INF
		for i in level.ROUTE.size() - 1:
			var a: Vector3 = level.ROUTE[i]
			var b: Vector3 = level.ROUTE[i + 1]
			for k in 21:
				var p := a.lerp(b, k / 20.0)
				near = minf(near, maxf(absf(p.x - spot.x), absf(p.z - spot.z)))
		check(near > 1.0, "James geht an der Platte bei z %.1f vorbei (%.2f m)" % [spot.z, near])
	state.reset()
	await _load()
	state._capture_level_start("switch_chamber", false)
	state.set_flag("james_followed")
	state.pin_checkpoint("sk_gang", Vector3(0, 0.1, -10), ["james_followed", "james_refused"])
	check(state.restore_level_start(), "Game Over setzt auf den Levelanfang zurück")
	check(state.has_flag("james_followed") and state.checkpoint_id == "sk_gang", "Entscheidung und Checkpoint überstehen das Game Over")
	state.reset()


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
		if level and level.in_scene:
			level.skipping = true
		await physics_frame


func _teleport(pos: Vector3) -> void:
	var player: CharacterBody3D = level.player
	player.global_position = pos + Vector3.UP * 0.1
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()


func _answer(yes: bool) -> void:
	for i in 120:
		for child in level.get_children():
			if child is CanvasLayer and child.has_method("ask") and child.has_signal("chosen") and child.visible:
				child.call("_pick", yes)
				await _frames(3)
				return
		await _frames(1)
	check(false, "Auswahl erscheint")


func _wait_stage(name: String, max_frames := 900) -> bool:
	for i in max_frames:
		if level.stage == name:
			return true
		await _frames(1)
	return false


func _gear_items() -> void:
	state.reset()
	state.add_item("sling")
	state.add_item("dynamite")
	state.add_item("shield")
	state.grant_torch(false)
	state.grant_bottle()
	state.coins = 41


func _follow_path() -> void:
	_gear_items()
	await _load()
	check(level.stage == "meet", "Start: James wartet")
	_teleport(Vector3(0, 0, -11))
	await _frames(10)
	await _answer(true)
	check(state.has_flag("james_followed"), "Folgen gesetzt")
	check(level.stage == "lead", "James führt")
	check(not level.traps.any(func(t: Node) -> bool: return t.active), "Fallen still, wenn man folgt")
	# Hinter James herlaufen (Teleport an seine Fersen), bis er auf der Platte steht. Die
	# Gangfallen sind dabei aus (geprüft in _trap_checks), sonst landet der Teleport darauf.
	for trap: Node in level.plate_traps + level.pits:
		trap.set("active", false)
	var over_pit := 0
	var on_foot := 0
	for i in 3000:
		if level.route_index >= level.ROUTE.size():
			break
		for pit: Vector3 in level.PITS:
			var off: Vector3 = level.james.global_position - pit
			if absf(off.x) < 2.0 and absf(off.z) < level.PIT_LENGTH / 2:
				over_pit += 1
				if level.hop_phase != 1 or not str(level.james.anim.current_animation).ends_with("Hop"):
					on_foot += 1
		var back: Vector3 = level.james.global_position - level.james.global_basis.z * 2.0
		_teleport(back)
		await _frames(1)
	check(level.route_index >= level.ROUTE.size(), "James erreicht die Druckplatte")
	check(level.hopped.size() == 2 and over_pit > 20 and on_foot == 0, "James springt über beide Falltüren (%d Bilder darüber, %d davon nicht in der Luft)" % [over_pit, on_foot])
	_teleport(level.LEVER_POS + Vector3(1, 0, 1))
	await _frames(3)
	var spot = level._nearest_spot()
	check(spot != null and spot.label.call() == "Hebel umlegen", "Hebel bietet sich an")
	level._trap_scene()
	check(await _wait_stage("cage", 1200), "Knüppel, dann Käfig")
	check(state.has_flag("sk_captured"), "Flag sk_captured")
	check(not state.has_item("dynamite") and not state.has_torch and not state.has_bottle, "Ausrüstung weg")
	check(state.get_item_count("james_coin_bag") == 41 and state.coins == 0 and state._hud_label.text.contains("Münzen: 0"), "Folgen: James nimmt alle Münzen, der Stand ist 0")
	check(state.has_note("james_confession"), "Geständnis im Buch")
	check(_inside_cage(), "Spieler steht im Käfig")
	await _escape()


## Strahlen in Hüfthöhe und Kopfhöhe von der Kammer durch die Türöffnung in den Gang dahinter.
func _door_clear() -> bool:
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	for x in [-1.2, 0.0, 1.2]:
		for y in [0.6, 1.7]:
			var query := PhysicsRayQueryParameters3D.create(Vector3(x, y, -level.CHAMBER_END + 3.0), Vector3(x, y, -level.CHAMBER_END - 5.0))
			query.exclude = [level.player.get_rid()]
			query.collision_mask = 1
			if not space.intersect_ray(query).is_empty():
				return false
	return true


func _inside_cage() -> bool:
	var p: Vector3 = level.player.global_position
	return absf(p.x - level.CAGE_POS.x) < 1.5 and absf(p.z - level.CAGE_POS.z) < 1.5


func _escape() -> void:
	# Ohne Knochen bleibt das Gitter zu.
	level._pry_bars()
	check(not state.has_flag("sk_bars_open"), "Gitter ohne Knochen zu")
	_teleport(level.CAGE_POS + Vector3(1.2, 0, 0))
	for i in 90:
		level.player.velocity = Vector3(4, 0, 0)
		await _frames(1)
	check(_inside_cage(), "Gitter hält den Spieler")
	# Zahlen an der Wand: lesen trägt sie ins Buch ein.
	check(not state.has_note("sk_numbers"), "Zahlen stehen noch nicht im Buch")
	_teleport(Vector3(level.SCRATCH_POS.x + 1.05, 0, level.SCRATCH_POS.z - 0.4))
	await _frames(2)
	var marks = level._nearest_spot()
	check(marks != null and marks.action == level._read_scratches, "Kratzer ansehen angeboten")
	level._read_scratches()
	var digits := " – ".join(level.CODE.map(func(n: int) -> String: return str(n)))
	check(state.has_note("sk_numbers") and digits in str(state.NOTES["sk_numbers"].text), "Zahlen %s stehen im Buch" % digits)
	check(digits in root.get_node("Book")._notes_bbcode(true), "Eintrag steht im Kapitel Notizen")
	# Falsche Spur 1: Die Rippe aus dem Knochenhaufen bricht am Gitter.
	_teleport(level.STRAW_POS)
	await _frames(2)
	level._nearest_spot().action.call()
	check(state.has_item("brittle_rib"), "Rippe gefunden")
	# Die Kette ist vorher nur fest verankert.
	level._pull_chain()
	check(level.chain_pulls == 0 and not state.has_item("iron_bolt"), "Kette erst nach der Rippe")
	_teleport(level.CAGE_POS + Vector3(0.9, 0, 0))
	await _frames(2)
	level._nearest_spot().action.call()
	check(not state.has_flag("sk_bars_open") and not state.has_item("brittle_rib") and state.has_flag("sk_rib_broken"), "Rippe bricht, Gitter bleibt zu")
	# Die Kette dreimal reißen: Eisenbolzen.
	_teleport(level.CHAIN_POS + Vector3(0.3, 0, 0.3))
	await _frames(2)
	for i in level.CHAIN_PULLS:
		check(level._nearest_spot() != null and level._nearest_spot().action == level._pull_chain, "Kette erreichbar (%d)" % i)
		level._nearest_spot().action.call()
	check(state.has_item("iron_bolt"), "Eisenbolzen aus dem Boden gerissen")
	_teleport(level.CAGE_POS + Vector3(0.9, 0, 0))
	await _frames(2)
	level._nearest_spot().action.call()
	check(state.has_flag("sk_bars_open") and level.stage == "free", "Stangen aufgehebelt")
	_teleport(level.CAGE_POS + Vector3(2.6, 0, 0))
	await _frames(5)
	check(not _inside_cage(), "Raus aus dem Käfig")
	# Hebel ohne Ausrüstung: nichts.
	_teleport(level.LEVER_POS + Vector3(1, 0, 1))
	await _frames(2)
	level._pull_lever()
	check(level.lever_until < 0.0, "Hebel erst nach der Truhe")
	# Truhe: falscher Code, dann der von der Wand.
	_teleport(level.CHEST_POS + Vector3(-1.2, 0, 0))
	await _frames(2)
	level._open_chest()
	await _frames(2)
	var lock: CanvasLayer
	for child in level.get_children():
		if child.has_method("set_digit"):
			lock = child
	check(lock != null, "Zahlenschloss geht auf")
	lock.call("_try")
	check(lock.visible, "Falscher Code öffnet nicht")
	for i in 3:
		lock.call("set_digit", i, level.CODE[i])
	lock.call("_try")
	await _frames(3)
	check(state.has_flag("sk_gear_back") and state.has_item("dynamite") and state.has_torch and state.has_bottle, "Ausrüstung zurück")
	# Kiste schieben (nicht tragen): erst nach -x bis über die Platte, dann nach -z darauf.
	var crate: Node3D = level.crate
	_teleport(crate.global_position + Vector3(1.3, 0, 0))
	await _frames(2)
	check(level._nearest_spot() != null and level._nearest_spot().action == level._grab_crate, "Kiste schieben angeboten")
	level._grab_crate()
	check(level.pusher.active, "Kiste gepackt")
	var start_x: float = crate.global_position.x
	for i in 400:
		level.pusher.push(0.02)
		if crate.global_position.x <= level.PLATE_POS.x + 0.01:
			break
		await physics_frame
	check(absf(crate.global_position.x - level.PLATE_POS.x) < 0.05 and crate.global_position.x < start_x, "Kiste nach links geschoben (x = %.2f)" % crate.global_position.x)
	var anim_state: String = level.player.playback.get_current_node()
	check(anim_state in ["Schieben", "Schieben_Halten"], "Schiebeanimation läuft (%s)" % anim_state)
	# Loslassen mit der Benutzen-Taste (Dreieck), obwohl die Spielerphysik beim Schieben steht.
	var press := InputEventAction.new()
	press.action = "interact"
	press.pressed = true
	level._unhandled_input(press)
	check(not level.pusher.active, "Kiste mit Benutzen losgelassen")
	# Von der anderen Seite packen und zurückschieben.
	await _frames(20)
	_teleport(crate.global_position + Vector3(-1.3, 0, 0))
	await _frames(2)
	level._grab_crate()
	var back_x: float = crate.global_position.x
	for i in 30:
		level.pusher.push(0.02)
	check(crate.global_position.x > back_x + 0.3, "Kiste von der anderen Seite zurückgeschoben")
	for i in 30:
		level.pusher.push(-0.02)
	level._release_crate()
	_teleport(crate.global_position + Vector3(0, 0, 1.3))
	await _frames(2)
	level._grab_crate()
	for i in 600:
		if not level.pusher.active:
			break
		level.pusher.push(0.02)
		await physics_frame
	check(level._plate_weighted(), "Kiste auf die Platte geschoben")
	# Kiste gegen die Wand: bleibt stehen.
	var probe_from: Vector3 = crate.global_position
	level._set_crate(Vector3(level.CHAMBER_HALF - 1.0, 0, -90))
	_teleport(Vector3(level.CHAMBER_HALF - 2.3, 0, -90))
	await _frames(2)
	level._grab_crate()
	for i in 60:
		level.pusher.push(0.03)
	check(crate.global_position.x < level.CHAMBER_HALF - 0.4, "Wand hält die Kiste auf (x = %.2f)" % crate.global_position.x)
	level._release_crate()
	level._set_crate(probe_from)
	level._press_plate(true)
	_teleport(level.LEVER_POS + Vector3(1, 0, 1))
	await _frames(2)
	level._pull_lever()
	await _frames(100)
	check(level.door_open and level.gate.position.y > 8.0, "Tür offen")
	check(_door_clear(), "Durch die offene Tür ist der Weg frei (kein Strahl trifft eine Wand)")
	# Wirklich hindurchlaufen: Spieler vor der Tür, Vorwärts gedrückt, Kamera nach -z.
	_teleport(Vector3(0, 0, -level.CHAMBER_END + 2.5))
	level.player.get_node("CameraPivot").global_rotation = Vector3(0, PI, 0)
	Input.action_press("move_forward")
	for i in 150:
		await physics_frame
		if level.player.global_position.z < -level.CHAMBER_END - 3.0:
			break
	Input.action_release("move_forward")
	check(level.player.global_position.z < -level.CHAMBER_END - 3.0, "Spieler läuft durch die Tür (z = %.1f)" % level.player.global_position.z)
	_teleport(Vector3(0, 0, -level.CHAMBER_END - 7.5))
	await _frames(5)
	check(state.has_note("james_trail"), "Rote Feder gefunden")
	await _frames(400)
	check(not level.door_open and level.gate.position.y < 3.1, "Tür schließt nach dem Hebel")
	check(not _door_clear(), "Geschlossene Tür versperrt den Weg")
	# Steht man unter dem Tor, bleibt es offen, bis man durch ist.
	level.door_open = true
	level.gate.position.y = 9.0
	_teleport(Vector3(0, 0, -level.CHAMBER_END))
	level.lever_until = level.clock
	await _frames(5)
	check(level.door_open, "Tor schließt nicht auf dem Spieler")
	_teleport(Vector3(0, 0, -level.CHAMBER_END - 4.0))
	await _frames(120)
	check(not level.door_open, "Tor schließt, sobald der Spieler durch ist")
	var portal: Node = level.get_node("MagicPortal")
	check(portal.next_scene == "res://scenes/cave_factory.tscn", "Portal führt in die Höhlenfabrik")


func _refuse_path() -> void:
	_gear_items()
	await _load()
	_teleport(Vector3(0, 0, -11))
	await _frames(10)
	await _answer(false)
	check(state.has_flag("james_refused"), "Allein gehen gesetzt")
	check(level.traps.all(func(t: Node) -> bool: return t.active), "Fallen scharf, wenn man allein geht")
	check(level.log_page.visible, "Logbuchseite liegt in der Nische")
	_teleport(level.log_page.global_position * Vector3(1, 0, 1) + Vector3(-0.8, 0, 0))
	await _frames(3)
	check(state.has_note("captain_log_2"), "Zweite Logbuchhälfte im Buch")
	var lives: int = state.lives
	_teleport(Vector3(0, 0, -78))
	check(await _wait_stage("fight", 600), "Hinterhalt: Kampf beginnt")
	check(level.james.is_in_group("kick_target"), "James lässt sich treten")
	# James schlägt ein paar Mal zu, das kostet kein Leben.
	await _frames(240)
	check(state.lives == lives, "Kampf kostet kein Leben")
	for i in 2:
		level.james.kick_hit(level.player.global_position)
		await _frames(50)
	check(not level.fight_final and level.fight_hits == 2, "Nach zwei Treffern geht der Kampf weiter")
	# Dritter Treffer aus der Ferne: Leo erstarrt, James kommt heran und schlägt zu.
	while level.james_state == "windup" or level.james_state == "strike":
		await _frames(1)
	level.james.global_position = Vector3(0, 0, -92)
	level.player.global_position = Vector3(0, 0.05, -80)
	level.james.kick_hit(level.player.global_position)
	check(level.fight_final and level.fight_hits == 3, "Der dritte Treffer sitzt")
	await _frames(30)
	var held: Vector3 = level.player.global_position
	Input.action_press("move_forward")
	Input.action_press("dodge")
	await _frames(60)
	Input.action_release("dodge")
	Input.action_release("move_forward")
	check(level.player.global_position.distance_to(held) < 0.05 and not level.player.is_physics_processing(), "Leo ist eingefroren")
	var struck_at := 99.0
	for i in 600:
		if level.stage != "fight":
			break
		struck_at = level.james.global_position.distance_to(level.player.global_position)
		await _frames(1)
	check(level.stage == "fight_end" and struck_at < 2.2, "James kommt heran und schlägt aus der Nähe zu (%.1f m)" % struck_at)
	await _frames(20)
	check(level.player.is_knocked_down(), "Leo geht zu Boden")
	check(state.has_flag("james_wounded"), "Treffer an James gemerkt")
	check(await _wait_stage("cage", 1200), "Letzter Schlag, dann Käfig")
	check(state.get_item_count("james_coin_bag") == 41 and state.coins == 0, "Allein: James nimmt auch hier alle Münzen")
	check(not state.has_item("shield"), "Schild in der Truhe")
	check(_inside_cage(), "Spieler im Käfig")
	# Ohne Treffer endet der Kampf nach der Zeit (eigener Durchlauf).
	_gear_items()
	state.set_flag("james_refused")
	await _load()
	_teleport(Vector3(0, 0, -78))
	check(await _wait_stage("fight", 600), "Zweiter Kampf beginnt")
	check(await _wait_stage("cage", int(level.FIGHT_TIME * 60) + 1200), "Nach 40 s ohne Treffer: Käfig")
	check(not state.has_flag("james_wounded"), "Ohne Treffer kein Verband")
