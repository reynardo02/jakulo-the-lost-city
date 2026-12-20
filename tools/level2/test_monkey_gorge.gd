extends SceneTree
## Prüft den neuen Anfang von Level 2 (Dschungelpfad + Affenschlucht) mit echter Spielersteuerung.
##   godot --headless --path . -s res://tools/level2/test_monkey_gorge.gd

var failures := 0
var state: Node
var level: Node3D
var player: CharacterBody3D


func check(ok: bool, text: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + text)
	if not ok:
		failures += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	_run()


func _monkeys(path: String) -> Array:
	return level.get_node(path).find_children("Affe*", "Node3D", true, false).filter(
		func(n): return n.has_method("wake"))


func _awake(list: Array) -> Array:
	return list.filter(func(m): return m._state != m.State.ASLEEP).map(func(m): return str(m.name))


func _release_all() -> void:
	for a in ["move_left", "move_right", "move_forward", "move_backward", "jump"]:
		Input.action_release(a)


## Steuert den Spieler wie mit dem Stick zu einem Punkt (nur x/z).
func _steer(target: Vector3) -> float:
	var d := target - player.global_position
	d.y = 0.0
	var dist := d.length()
	_release_all()
	if dist < 0.25:
		return dist
	d = d.normalized()
	var b := (player.get_node("CameraPivot") as Node3D).global_transform.basis
	var bx := Vector3(b.x.x, 0, b.x.z).normalized()
	var bz := Vector3(b.z.x, 0, b.z.z).normalized()
	var ix := -d.dot(bx)
	var iy := -d.dot(bz)
	if ix > 0.0:
		Input.action_press("move_right", ix)
	else:
		Input.action_press("move_left", -ix)
	if iy > 0.0:
		Input.action_press("move_backward", iy)
	else:
		Input.action_press("move_forward", -iy)
	return dist


func _walk(points: Array, sneak: bool) -> void:
	for p: Vector3 in points:
		for i in 900:
			player.set("is_sneaking", sneak and player.is_on_floor())
			if _steer(p) < 0.3:
				break
			await physics_frame
	_release_all()


## Anlauf bis `from`, dann in Laufrichtung springen und nach der Landung wieder ducken.
func _jump(from: Vector3, to: Vector3) -> void:
	await _walk([from], true)
	player.set("is_sneaking", false)
	_steer(to)
	await physics_frame
	await physics_frame
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	for i in 120:
		_steer(to)
		await physics_frame
		if i > 5 and player.is_on_floor():
			break
	_release_all()
	player.set("is_sneaking", true)


func _place(pos: Vector3) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	var pivot := player.get_node("CameraPivot") as Node3D
	player.global_rotation = Vector3(0, PI, 0)
	pivot.global_rotation = Vector3(0, PI, 0)
	await frames(10)


func _reset_monkeys() -> void:
	# Die Schonfrist aus dem vorherigen Durchlauf läuft in Echtzeit, auch bei --fixed-fps.
	load("res://scripts/sleeping_monkey.gd")._grace_until = 0
	for m in _monkeys("Affenschlucht"):
		if m._state != m.State.ASLEEP:
			m._state = m.State.ASLEEP
			m._anim(&"sleep", 0.0)
			m._zzz.visible = true
			m._mark.text = "?"
		m.noise = 0.0
		m._calm_until = 0


func _run() -> void:
	await process_frame
	state = root.get_node("GameState")
	state.clear_checkpoint()
	level = (load("res://scenes/level_2.tscn") as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
	player = level.get_node("Player")
	await frames(30)

	var gorge := _monkeys("Affenschlucht")
	check(gorge.size() >= 12, "Affenschlucht hat viele schlafende Affen (%d)" % gorge.size())
	check(not level.has_node("Sumpf"), "Kein Sumpf in Level 2")
	check(gorge.all(func(m): return m.tempo >= 1.5), "Affen in der Schlucht werfen schneller (tempo %.1f)" % gorge[0].tempo)
	check(player.global_position.z > 100.0 and player.is_on_floor(), "Spieler startet auf dem Dschungelpfad (z %.1f)" % player.global_position.z)

	var space := level.get_world_3d().direct_space_state
	var holes := 0
	var z := 6.5
	while z < 110.0:
		# Schlucht ±3 m, der Dschungelpfad dahinter ist schmaler (±1,5 m)
		for x in ([-3.0, 0.0, 3.0] if z < 80.5 else [-1.5, 0.0, 1.5]):
			var boulder: bool = x == 0.0 and z > 62.0 and z < 65.0
			var ray := PhysicsRayQueryParameters3D.create(Vector3(x, 3, z), Vector3(x, -3, z), 1)
			ray.exclude = [player.get_rid()]
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or (absf(hit.position.y) > 0.1 and not boulder):
				holes += 1
		z += 1.0
	check(holes == 0, "Boden von Pfad und Schlucht ist durchgehend begehbar (Lücken: %d)" % holes)
	var walls_ok := true
	for zz in [10.0, 30.0, 50.0, 70.0]:
		for side in [-1.0, 1.0]:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0, 1, zz), Vector3(side * 12, 1, zz), 1))
			if hit.is_empty() or absf(hit.position.x) > 5.3:
				walls_ok = false
	check(walls_ok, "Felswände begrenzen die Schlucht")

	# 1) Geduckt durch die ganze Schlucht: kein Affe wacht auf
	state.lives = 3
	await _place(player.global_position)
	await _walk([Vector3(0, 0, 83), Vector3(0, 0, 76), Vector3(0, 0, 67), Vector3(-2.3, 0, 63.5), Vector3(0, 0, 59)], true)
	await _jump(Vector3(0, 0, 56.4), Vector3(0, 0, 50))
	check(_awake(gorge).is_empty(), "Sprung über den langen Ast in der Mitte weckt niemanden %s" % [_awake(gorge)])
	await _walk([Vector3(0, 0, 41), Vector3(0, 0, 34.0)], true)
	await _jump(Vector3(0, 0, 33.6), Vector3(0, 0, 27))
	check(_awake(gorge).is_empty(), "Sprung über die Pfütze weckt niemanden %s" % [_awake(gorge)])
	await _walk([Vector3(0, 0, 22), Vector3(0, 0, 17), Vector3(2.2, 0, 15.2), Vector3(2.2, 0, 13.8), Vector3(0, 0, 12), Vector3(0, 0, 4)], true)
	check(_awake(gorge).is_empty(), "Geduckt kommt man ohne Aufwecken durch die Schlucht %s" % [_awake(gorge)])
	check(player.global_position.z < 5.0, "Ausgang der Schlucht erreicht (z %.1f)" % player.global_position.z)
	check(state.lives == 3, "Kein Leben verloren")

	# 2) Aufrecht hineinlaufen: die ersten Affen wachen auf und werfen
	_reset_monkeys()
	await _place(Vector3(0, 0.2, 80))
	await _walk([Vector3(0, 0, 68)], false)
	var woke := _awake(gorge)
	check(woke.has("Affe01") or woke.has("Affe02"), "Wer aufrecht läuft, weckt die Affen %s" % [woke])
	var threw := false
	for i in 400:
		await physics_frame
		for m in gorge:
			if not m._stones.is_empty():
				threw = true
	check(threw, "Wache Affen werfen Steine nach dem Spieler")

	# 3) Schrei: Nachbarn schrecken auf, aber wachen nicht von allein auf
	_reset_monkeys()
	await _place(Vector3(0, 0.2, 100))   # weit weg auf dem Pfad
	var a05 = level.get_node("Affenschlucht/Affen/Affe05")
	var a06 = level.get_node("Affenschlucht/Affen/Affe06")
	var a07 = level.get_node("Affenschlucht/Affen/Affe07")
	a05.wake()
	await physics_frame
	check(a06.noise >= 0.5 and a06._state == a06.State.ASLEEP, "Der Schrei schreckt den Nachbarn auf (Anzeige %.2f), weckt ihn aber nicht" % a06.noise)
	check(a07.noise == 0.0, "Weiter entfernte Affen hören den Schrei nicht")
	var screamed := false
	for n in level.find_children("*", "AudioStreamPlayer3D", true, false):
		if n.stream is AudioStreamWAV and n.playing:
			screamed = true
	check(screamed, "Der Affe schreit (Schrei wird abgespielt)")

	# 4) Auf den trockenen Ast treten weckt die Affen daneben
	_reset_monkeys()
	await _place(Vector3(0, 0.2, 57))
	await _walk([Vector3(0, 0, 52.5)], true)
	check(_awake(gorge).has("Affe05"), "Knackender Ast weckt den Affen daneben %s" % [_awake(gorge)])

	# 5) Durchrennen: Sprint geht in der Schlucht nicht, und wer aufrecht durchläuft, wird getroffen
	_reset_monkeys()
	state.lives = 20   # kein Game Over mitten im Test
	await _place(Vector3(0, 0.2, 86))
	player.set("is_sneaking", false)
	Input.action_press("sprint")
	await _walk([Vector3(0, 0, 84)], false)
	Input.action_release("sprint")
	check(player.get("is_sprinting") == true, "Auf dem Pfad vor der Schlucht kann man sprinten")
	var sprinted := 0   # Physik-Frames mit Sprint in der Schlucht
	var route := [Vector3(0, 0, 76), Vector3(-2.5, 0, 63.5), Vector3(0, 0, 58), Vector3(0, 0, 36), Vector3(0, 0, 22),
		Vector3(2.2, 0, 15.2), Vector3(2.2, 0, 13.8), Vector3(0, 0, 4)]
	for p: Vector3 in route:
		for i in 900:
			player.set("is_sneaking", false)
			if i % 20 == 0:
				Input.action_press("sprint")   # immer wieder versuchen zu sprinten
			elif i % 20 == 1:
				Input.action_release("sprint")
			if _steer(p) < 0.3:
				break
			await physics_frame
			if player.global_position.z < 80.0 and player.global_position.z > 7.0:
				if player.get("is_sprinting") == true:
					sprinted += 1
	_release_all()
	Input.action_release("sprint")
	check(sprinted == 0, "In der Schlucht kein Sprint (Frames mit Sprint: %d)" % sprinted)
	check(state.lives < 20, "Wer aufrecht durchrennt, wird von Steinen getroffen (%d Treffer)" % (20 - state.lives))
	state.lives = 3

	print("GORGE TEST FAILURES: %d" % failures)
	root.get_node("Menu").quit_game(failures)
