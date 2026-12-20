extends SceneTree
## Schwefelklamm: Platz in der Levelkette (Dorf → Klamm → Level 4), Gasmaske in der Hand
## (hebt sich im Gas, senkt sich draußen, ohne Maske kostet Gas Leben), Geysire, Säure,
## Steinschlag, Schwefelwellen (Nischen schützen), Trittsteine erreichbar, Notizen, Portal.
##   godot --headless --path . -s res://tools/schwefelklamm/test_sulfur_gorge.gd

const BUILDER := preload("res://tools/schwefelklamm/build_sulfur_gorge.gd")
## Gemessen (Tempel, 19.12.): kurzer Sprung 4,6 m, weiter Sprung 6,9 m.
const MAX_GAP := 4.6

var _failed := false
var _state: Node
var _scene: Node3D
var _player: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FAIL ") + text)
	if not ok:
		_failed = true


func _frames(n: int) -> void:
	for k in n:
		await physics_frame


## Level neu laden. `mask_on`: Gasmaske geben und aufsetzen (für die Hindernis-Tests).
func _load(mask_on := false) -> void:
	# Nach einem Tod lädt GameState die Szene selbst neu: abwarten, dann alles Alte entfernen
	await _frames(90)
	for child in root.get_children():
		if child is Node3D:
			child.queue_free()
	await process_frame
	_state.reset()
	_state.clear_checkpoint()
	_scene = (load("res://scenes/sulfur_gorge.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	current_scene = _scene
	_player = _scene.get_node("Player") as CharacterBody3D
	await _frames(5)
	if mask_on:
		_state.add_item(_state.GAS_MASK_ITEM)
		_player.get_node("Gasmaske").toggle()
		await _frames(40)


func _put(p: Vector3) -> void:
	_player.global_position = p
	_player.velocity = Vector3.ZERO


func _run() -> void:
	_state = root.get_node("GameState")

	# Levelkette
	var gi: int = _state.level_index("sulfur_gorge")
	_check(gi == _state.level_index("peaceful_village") + 1 and gi + 1 == _state.level_index("tree_return"),
		"Schwefelklamm liegt zwischen dem Dorf und der Rückkehr zum großen Baum")
	_check(FileAccess.get_file_as_string("res://scenes/peaceful_village.tscn").contains('next_scene = "res://scenes/sulfur_gorge.tscn"'),
		"Geheimweg im Dorf führt in die Schwefelklamm")
	_check(_state.NOTES.has("sulfur_gorge") and _state.NOTES.has("stone_jaguar"), "Notizen Klamm und Steinjaguar vorhanden")

	# Trittsteine: Lücken springbar (gleitende Steine in beiden Endstellungen)
	var worst := 0.0
	var prev := [Vector2(0, BUILDER.ACID_START - 0.5), 0.0, 0.0]
	var list: Array = []
	for s in BUILDER.STONES:
		list.append([Vector2(s[0], s[1]), (s[2] as float) * 0.5, s[3]])
	list.append([Vector2(0, BUILDER.ACID_END - 0.5), 0.0, 0.0])
	for s in list:
		var best := INF
		for ta in [0.0, 1.0]:
			for tb in [0.0, 1.0]:
				var pa: Vector2 = prev[0] + Vector2(prev[2] * ta, 0)
				var pb: Vector2 = s[0] + Vector2(s[2] * tb, 0)
				best = minf(best, pa.distance_to(pb) - prev[1] - s[1])
		# Die Stellung, in der gesprungen wird, kann man abwarten: beste Stellung zählt
		worst = maxf(worst, best)
		prev = s
	_check(worst <= MAX_GAP, "Säuresee: größte Lücke %.1f m (kurzer Sprung %.1f m)" % [worst, MAX_GAP])

	# Gasmaske: ein Item, das man mit der Taste aufsetzt; nur aufgesetzt schützt sie
	await _load()
	_state.add_item(_state.GAS_MASK_ITEM)
	var mask := _player.get_node("Gasmaske")
	_check(mask != null, "Spieler hat den Gasmasken-Halter")
	_check(InputMap.has_action("gas_mask"), "Taste zum Aufsetzen (Aktion gas_mask) vorhanden")
	_put(Vector3(0, 0.1, 5.0))
	await _frames(30)
	_check(mask.raised == 0.0 and not mask._mask.visible, "Am Start: Maske unten und unsichtbar")
	_put(Vector3(0, 0.1, -9.0))
	await _frames(40)
	_check(mask.raised == 0.0, "Im Nebel hebt sie sich nicht von selbst")
	var ev := InputEventAction.new()
	ev.action = "gas_mask"
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(40)
	_check(mask.worn and mask.is_masked() and mask._mask.visible, "Taste gedrückt: Maske vor dem Gesicht (raised %.2f)" % mask.raised)
	var head: Node3D = mask._head_slot
	var d: Vector3 = mask._mask.global_position - head.global_position
	_check(d.length() < 0.25, "Maske sitzt am Kopf (%.2f m vom Kopfknochen)" % d.length())
	var lives: int = _state.lives
	await _frames(240)
	_check(_state.lives == lives, "Mit aufgesetzter Maske kostet der Nebel kein Leben")
	mask.toggle()
	await _frames(40)
	_check(mask.raised == 0.0 and not mask.worn, "Noch einmal gedrückt: Maske ab")
	await _frames(200)
	_check(_state.lives < lives, "Abgesetzt im Nebel kostet es Leben")

	# Ohne Maske kostet das Gas Leben
	await _load()
	_put(Vector3(0, 0.1, -9.0))
	await _frames(1)
	lives = _state.lives
	await _frames(200)
	_check(_state.lives < lives, "Ohne Maske kostet das Gas ein Leben")

	# Geysir: im Ausbruch getroffen, Rolle schützt nicht dauerhaft, ruhig = sicher
	await _load(true)
	var vent: Node3D = _scene.get_node("Geysirfeld/Riegel2/Geysir1")
	_put(vent.global_position + Vector3(0, 0.1, 0))
	lives = _state.lives
	var waited := 0
	while vent.call("state") != 2 and waited < 400:
		await physics_frame
		_player.global_position = vent.global_position + Vector3(0, 0.1, 0)
		waited += 1
	await _frames(10)
	_check(_state.lives == lives - 1, "Geysir im Ausbruch kostet ein Leben")
	# Ruhige Phase: nichts passiert
	await _load(true)
	vent = _scene.get_node("Geysirfeld/Riegel2/Geysir1")
	waited = 0
	while vent.call("state") != 0 and waited < 400:
		await physics_frame
		waited += 1
	lives = _state.lives
	_put(vent.global_position + Vector3(0, 0.1, 0))
	await _frames(20)
	_check(_state.lives == lives, "Ruhiger Geysir ist sicher")
	# Riegel zu hoch zum Überspringen
	var ridge := _scene.get_node("Geysirfeld/Riegel1").get_child(0) as StaticBody3D
	var shape := (ridge.get_node("Shape") as CollisionShape3D).shape as BoxShape3D
	_check(shape.size.y >= 2.0, "Felsriegel %.1f m hoch (Sprungscheitel 1,3 m)" % shape.size.y)

	# Säure tötet
	await _load(true)
	lives = _state.lives
	_put(Vector3(6.0, 0.5, -100.0))
	await _frames(60)
	_check(_state.lives == lives - 1, "In die Säure fallen kostet ein Leben")

	# Steinschlag trifft auch beim Sprint ohne Richtungswechsel.
	await _load(true)
	_put(Vector3(0, 0.1, -158.0))
	lives = _state.lives
	Input.action_press("move_forward")
	_player.set("is_sprinting", true)
	await _frames(110)
	Input.action_release("move_forward")
	_check(absf(_player.global_position.z + 158.0) > 10.0 and _state.lives < lives,
		"Geradeaus sprinten reicht im Steinschlag nicht")

	# Stehenbleiben und seitliches Ausweichen getrennt prüfen.
	await _load(true)
	var fall: Node3D = _scene.get_node("Steinschlag/Bereich")
	_put(Vector3(0, 0.1, -160.0))
	lives = _state.lives
	await _frames(int((fall.get("warn_time") + 1.0) * 60.0) + 60)
	_check(_state.lives < lives, "Stehenbleiben im Steinschlag kostet ein Leben")
	await _load(true)
	fall = _scene.get_node("Steinschlag/Bereich")
	_put(Vector3(0, 0.1, -160.0))
	lives = _state.lives
	var dodged := 0
	for k in 300:
		await physics_frame
		for drop in fall.get("_drops"):
			if drop.t > 0.4 and drop.t <= 0.4 + 1.0 / Engine.physics_ticks_per_second and not drop.hit:
				# 2,5 m zur Seite treten, sobald der Ring zu sehen ist
				var at: Vector3 = drop.at
				_player.global_position = at + Vector3(2.5 if at.x < 0 else -2.5, 0.1, 0)
				dodged += 1
	_check(_state.lives == lives and dodged > 0, "Wer dem Ring ausweicht, bleibt heil (%d Brocken)" % dodged)

	# Schwefelwelle: im Gang getroffen, in der Nische sicher
	await _load(true)
	for entry in BUILDER.NICHES:
		_put(Vector3(0, 0.1, entry[0]))
		var inside := Vector3(entry[1] * (BUILDER.HALF_WAVE + 1.4), 0, 0)
		var clear := _player.move_and_collide(inside) == null
		var enclosed := _player.test_move(_player.global_transform, Vector3(entry[1] * 2.0, 0, 0))
		var exit_clear := _player.move_and_collide(-inside) == null
		_check(clear and enclosed and exit_clear, "Nische %d begehbar und hinten geschlossen" % -entry[0])
	var niche: Array = BUILDER.NICHES[1]
	var safe := Vector3(niche[1] * (BUILDER.HALF_WAVE + 1.4), 0.1, niche[0])
	_put(safe)
	lives = _state.lives
	for k in 60 * 14:
		await physics_frame
	_check(_state.lives == lives, "In der Nische zieht die Welle vorbei")
	var corridor := Vector3(0, 0.1, niche[0])
	_put(corridor)
	for k in 60 * 14:
		await physics_frame
		if not _player.call("is_knocked_down"):
			_player.global_position = corridor
	_check(_state.lives < lives, "Im Gang trifft die Welle")

	# Ende: kein Gas, Notiz an der Tafel, Portal nach Level 4
	await _load(true)
	mask = _player.get_node("Gasmaske")
	_put(BUILDER.TABLET_POS + Vector3(0, 0.1, 2.5))
	await _frames(40)
	_check(_state.has_note("stone_jaguar"), "Notiz Steinjaguar an der Tafel")
	_check(mask.in_gas(), "Giftnebel bis ans Ende")
	_put(Vector3(0, 0.1, BUILDER.START_Z - 3.0))
	await _frames(20)
	_check(mask.in_gas(), "Giftnebel schon am Startpunkt")
	_check(BUILDER.NICHES.size() >= 9, "%d Nischen im Wellengang" % BUILDER.NICHES.size())
	var portal := _scene.get_node("MagicPortal")
	_check(portal.get("next_scene") == BUILDER.NEXT, "Portal führt zur Rückkehr zum großen Baum")

	print("FERTIG mit Fehlern" if _failed else "FERTIG: alles OK")
	root.get_node("Menu").quit_game(1 if _failed else 0)
