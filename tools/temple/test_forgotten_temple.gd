extends SceneTree
## Vergessener Tempel: Platz in der Levelkette, Gorillababy (springt an, Rolle weicht aus) und
## Gorillamutter (stößt um, wenn das Kind trifft), schwebende Plattformen (erreichbar, tragen den Spieler),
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

	# Levelkette: Level 3 → Tempel → friedliches Dorf
	var ti: int = _state.level_index("forgotten_temple")
	_check(ti == _state.level_index("level_3") + 1 and ti + 1 == _state.level_index("inside_temple") and ti + 2 == _state.level_index("peaceful_village"), "Tempel liegt zwischen Level 3 und dem Dorf")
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
	_check(portal.get("next_scene") == "res://scenes/inside_temple.tscn" and portal.is_active(), "Portal führt ins Tempelinnere")

	var baby := scene.get_node("Gorillas/Kind") as CharacterBody3D
	_check(baby.get("state") == 0, "Gorillababy sitzt am Anfang im Nest")
	var bap := baby.find_children("*", "AnimationPlayer", true, false)
	var banims: PackedStringArray = (bap[0] as AnimationPlayer).get_animation_list() if bap.size() > 0 else PackedStringArray()
	_check(banims.has("Run") and banims.has("Leap") and banims.has("Cling"), "Gorillababy ist geriggt (Run, Leap, Cling …)")

	# Stehen bleiben: das Kind springt, klammert sich fest, die Mutter stürmt los und stößt um
	var lives: int = _state.lives
	player.global_position = Vector3(-4.0, 0.2, -30.0)
	player.velocity = Vector3.ZERO
	var crouched := false
	var clung := false
	var mother_warned := false
	var hit := false
	var lift := 0.0
	for k in 600:
		await physics_frame
		if baby.get("state") == 5 and not player.call("is_knocked_down"):
			lift = maxf(lift, player.global_position.y)
		if baby.get("state") == 2:
			crouched = true
		if baby.get("state") == 5:
			clung = true
			var back: Vector3 = player.call("get_visual_forward")
			var rel := baby.global_position - player.global_position
			if rel.dot(back) > -0.1 or rel.y < 0.5 or rel.y > 1.2:
				clung = false
		if mother.get("state") == 1:
			mother_warned = true
		if player.call("is_knocked_down"):
			hit = true
			break
	_check(crouched, "Gorillababy duckt sich vor dem Sprung (Warnung mit Ring)")
	_check(clung, "Gorillababy springt den stehenden Spieler an und klammert sich an seinen Rücken")
	_check(lift < 0.3, "Spieler bleibt am Boden, solange das Kind an ihm hängt (max. Höhe %.2f m)" % lift)
	_check(not mother_warned, "Mutter warnt nicht fälschlich, solange das Kind fern vom Nest ist")
	_check(hit and _state.lives == lives - 1, "Mutter stürmt heran und stößt ihn um, ein Leben weg")
	await _frames(30)
	_check(baby.get("state") == 6 or baby.get("state") == 0, "Kind lässt los und hüpft zurück zum Nest")
	for k in 600:
		if mother.get("state") == 0 and not player.call("is_knocked_down"):
			break
		await physics_frame
	var home: Vector3 = BUILDER.MOTHER_POS
	for k in 400:
		if mother.get("state") == 0:
			break
		await physics_frame
	_check(mother.get("state") == 0 and Vector2(mother.global_position.x - home.x, mother.global_position.z - home.z).length() < 1.0,
		"danach geht die Mutter zurück ans Nest")

	# Ausweichen: Rolle während der Warnung, das Kind springt ins Leere
	_state.lives = lives
	player.global_position = Vector3(-6.0, 0.2, -24.0)
	player.velocity = Vector3.ZERO
	await _frames(10)
	var dodged_before: int = baby.get("dodges")
	var hits_before: int = baby.get("hits")
	for attempt in 3:
		for k in 400:
			await physics_frame
			if baby.get("state") == 2 and baby.get("_t") > 0.15:
				break
		Input.action_press("move_left")
		Input.action_press("dodge")
		await _frames(2)
		Input.action_release("dodge")
		await _frames(30)
		Input.action_release("move_left")
		print("Versuch %d: Zustand %d, Fehlsprünge %d, Treffer %d, Spieler %s, Kind %s" % [attempt, baby.get("state"), baby.get("dodges"), baby.get("hits"), player.global_position, baby.global_position])
	await _frames(40)
	_check(int(baby.get("dodges")) - dodged_before >= 3 and int(baby.get("hits")) == hits_before,
		"Rolle im richtigen Moment: das Kind springt ins Leere (%d Fehlsprünge)" % (int(baby.get("dodges")) - dodged_before))

	# Nicht zu einfach: einfach durchsprinten ohne Rolle reicht nicht
	await _frames(60)
	for k in 200:
		if not player.call("is_knocked_down"):
			break
		await physics_frame
	hits_before = baby.get("hits")
	player.global_position = Vector3(5.0, 0.2, -14.0)
	player.velocity = Vector3.ZERO
	await _frames(5)
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _frames(2)
	Input.action_release("sprint")
	for k in 700:
		await physics_frame
		if int(baby.get("hits")) > hits_before or player.global_position.z < -70.0:
			break
	Input.action_release("move_forward")
	_check(int(baby.get("hits")) > hits_before, "wer nur durchsprintet, wird erwischt")

	# Außerhalb des Hofs gibt es auf und hüpft heim
	for k in 400:
		if not player.call("is_knocked_down") and mother.get("state") == 0:
			break
		await physics_frame
	player.global_position = Vector3(0.0, 0.2, -74.0)
	player.velocity = Vector3.ZERO
	for k in 900:
		await physics_frame
		if baby.get("state") == 0:
			break
	_check(baby.get("state") == 0, "Spieler hat den Hof verlassen: Kind sitzt wieder im Nest")

	# Gleitende Plattform trägt den Spieler mit
	var p3 := scene.get_node("Abgrund/Plattformen/P3") as Node3D
	await _frames(2)
	player.global_position = p3.global_position + Vector3(0, 0.3, 0)
	player.velocity = Vector3.ZERO
	await _frames(30)
	var on_start := player.global_position
	var plat_start := p3.global_position
	var max_moved := 0.0
	var max_diff := 0.0
	for k in 240:
		await physics_frame
		var moved := p3.global_position - plat_start
		var carried := player.global_position - on_start
		max_moved = maxf(max_moved, Vector2(moved.x, moved.z).length())
		max_diff = maxf(max_diff, Vector2(carried.x - moved.x, carried.z - moved.z).length())
	print("P3 gleitet bis %.2f m, Spieler weicht höchstens %.2f m ab" % [max_moved, max_diff])
	_check(max_moved > 1.0 and player.global_position.y > 0.0 and max_diff < 0.3,
		"gleitende Plattform trägt den Spieler")

	# Landung auf dem Rand: Spieler fällt knapp innerhalb der sichtbaren Steinkante auf die
	# Plattform (alle vier Seiten) und muss oben bleiben.
	var edge_fails := []
	for pname in ["P1", "P4", "P5", "P8"]:
		var plat := scene.get_node("Abgrund/Plattformen/" + pname) as Node3D
		var model := plat.get_node("Modell") as Node3D
		var vis := AABB()
		var first := true
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			var bb: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			vis = bb if first else vis.merge(bb)
			first = false
		for dir: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			for off: float in [0.05, 0.12]:
				var half := absf(dir.x) * vis.size.x * 0.5 + absf(dir.z) * vis.size.z * 0.5
				var c := vis.get_center()
				# Mitte der Füße genau über dem Rand bzw. 12 cm darüber hinaus (Fuß steht noch auf dem Stein)
				player.global_position = Vector3(c.x, plat.global_position.y + 1.2, c.z) + dir * (half + off - 0.05)
				player.velocity = Vector3(0, -2.0, 0)
				await _frames(45)
				if player.global_position.y < plat.global_position.y - 0.4:
					edge_fails.append("%s %s %.2f" % [pname, dir, off])
	# Sprung auf den Rand: knapp unter Kantenhöhe ankommen (früher fiel man hier durch)
	var p4 := scene.get_node("Abgrund/Plattformen/P4") as Node3D
	p4.set("bob_height", 0.0)
	await _frames(2)
	for dir: Vector3 in [Vector3.BACK, Vector3.RIGHT]:
		for d: float in [2.95, 3.05, 3.1]:
			player.global_position = p4.global_position + dir * (d + 1.0) + Vector3(0, 0.85, 0)
			player.velocity = Vector3.ZERO
			player.set("air_momentum", -dir * 5.0)
			await _frames(60)
			if not player.is_on_floor() or player.global_position.y < p4.global_position.y - 0.3:
				edge_fails.append("Sprung P4 %s %.2f" % [dir, d])
	_check(edge_fails.is_empty(), "Landung am Plattformrand hält (sichtbare Kante, 4 Seiten, 4 Plattformen) %s" % [edge_fails])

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
	# Ohne Sprung, Sprint oder Teleport vom Fuß der Treppe bis in den Auslöser.
	var walker := again.get_node("Player") as CharacterBody3D
	var gate := again.get_node("MagicPortal") as Node3D
	var trigger := gate.get_node("PortalArea") as Area3D
	trigger.body_entered.disconnect(gate._on_body_entered)
	walker.global_position = Vector3(0, 0.12, BUILDER.STAIR_Z + 3.0)
	walker.velocity = Vector3.ZERO
	walker.get_node("CameraPivot").global_rotation.y = PI
	Input.action_press("move_forward")
	for i in 600:
		await physics_frame
		if trigger.overlaps_body(walker):
			break
	Input.action_release("move_forward")
	_check(trigger.overlaps_body(walker) and walker.global_position.y > 16.5,
		"Normales Laufen erreicht das Gipfelportal auf der Pyramide")
	again.queue_free()
	await _frames(2)

	print("FERTIG: ", "FEHLER" if _failed else "alles ok")
	root.get_node("Menu").quit_game(1 if _failed else 0)

