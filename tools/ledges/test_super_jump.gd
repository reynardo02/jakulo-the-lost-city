extends SceneTree
## Test für den Supersprung und die hohen Vorsprünge (echte Steuerung über Input.action_press):
##   1. Schwefelklamm: Die Steintafel schenkt den Supersprung (Item + Notiz).
##   2. Ohne Supersprung bleibt ein Sprung aus der Hocke ein normaler Sprung (< 1,6 m).
##   3. Level 1–3: Geduckt springen auf Stufe A, von dort auf Stufe B, Juwel einsammeln.
## Aufruf: godot --headless --path . -s res://tools/ledges/test_super_jump.gd

const CASES := [
	# Level, Start, Blickrichtung (Yaw der Kamera), Absprung auf A, Yaw zu B, Juwel-Flag
	["res://scenes/level_1.tscn", Vector3(94.9, 0.1, -110.6), 0.0, Vector3(94.4, 0, -108.0), -PI * 0.5, "jewel_l1_3"],
	["res://scenes/level_2.tscn", Vector3(-2.3, 0.1, 42.0), -PI * 0.5, Vector3(-4.0, 0, 41.3), PI, "jewel_l2_3"],
	["res://scenes/level_3.tscn", Vector3(-12.0, 0.1, -140.4), PI, Vector3(-12.2, 0, -143.0), PI, "jewel_l3_3"],
]

var _failed := 0
var gs: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	gs = root.get_node("GameState")
	await _test_tablet()
	await _test_without_item()
	for c: Array in CASES:
		if OS.has_environment("ONLY") and not String(c[0]).contains(OS.get_environment("ONLY")):
			continue
		await _test_level(c)
	print("ERGEBNIS: %s" % ("OK" if _failed == 0 else "%d FEHLER" % _failed))
	quit(1 if _failed else 0)


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FEHLER ") + text)
	if not ok:
		_failed += 1


func _load(path: String) -> Node3D:
	if current_scene:
		current_scene.queue_free()
		await process_frame
	var scene: Node3D = load(path).instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 5:
		await physics_frame
	return scene


func _player(scene: Node) -> CharacterBody3D:
	return scene.get_node("Player") as CharacterBody3D


func _place(p: CharacterBody3D, pos: Vector3, yaw: float) -> void:
	p.global_position = pos
	p.velocity = Vector3.ZERO
	(p.get_node("CameraPivot") as Node3D).global_rotation = Vector3(0, yaw, 0)


func _settle(p: CharacterBody3D) -> void:
	for i in 40:
		await physics_frame
		if p.is_on_floor() and i > 4:
			return


## Duckt sich, springt und hält dabei VOR gedrückt. Gibt die höchste Fußhöhe zurück.
func _crouch_jump(p: CharacterBody3D, forward_time: float, total := 1.8) -> float:
	await _settle(p)
	p.is_sneaking = true
	await physics_frame
	var start_y := p.global_position.y
	var top := start_y
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	var t := 0.0
	var pressing := false
	while t < total:
		if t > 0.15 and t < 0.15 + forward_time and not pressing:
			Input.action_press("move_forward")
			pressing = true
		elif t >= 0.15 + forward_time and pressing:
			Input.action_release("move_forward")
			pressing = false
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		top = maxf(top, p.global_position.y)
		if OS.has_environment("TRACE"): print("    t %.2f pos %s floor %s" % [t, p.global_position, p.is_on_floor()])
		if t > 0.4 and p.is_on_floor() and not pressing:
			break
	Input.action_release("move_forward")
	return top - start_y


func _test_tablet() -> void:
	print("Schwefelklamm: Steintafel")
	gs.reset()
	var scene := await _load("res://scenes/sulfur_gorge.tscn")
	var p := _player(scene)
	_check(not gs.has_item(gs.SUPER_JUMP_ITEM), "vorher kein Supersprung")
	_place(p, Vector3(0, 0.2, -269.5), PI)
	for i in 10:
		await physics_frame
	_check(gs.has_item(gs.SUPER_JUMP_ITEM), "Tafel schenkt den Supersprung")
	_check(gs.has_note("super_jump"), "Notiz „Der Supersprung“ im Buch")


func _test_without_item() -> void:
	print("Ohne Supersprung")
	gs.reset()
	var scene := await _load("res://scenes/level_1.tscn")
	var p := _player(scene)
	_place(p, Vector3(100, 0.1, -118), PI)
	var h := await _crouch_jump(p, 0.0)
	_check(h > 0.8 and h < 1.6, "geduckt springen = normaler Sprung (%.2f m)" % h)


func _test_level(c: Array) -> void:
	print(String(c[0]).get_file())
	gs.reset()
	gs.add_item(gs.SUPER_JUMP_ITEM)
	var scene := await _load(c[0])
	var p := _player(scene)
	var ledges := scene.find_child("HoheVorspruenge", true, false) as Node3D
	_check(ledges != null, "Vorsprünge sind im Level")
	var a_top: float = (ledges.get_node("StufeA/Shape").shape as BoxShape3D).size.y
	var b_top: float = (ledges.get_node("StufeB/Shape").shape as BoxShape3D).size.y
	# Normaler Sprung schafft Stufe A nicht
	_place(p, c[1], c[2])
	p.is_sneaking = false
	await _settle(p)
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	Input.action_press("move_forward")
	for i in 70:
		await physics_frame
	Input.action_release("move_forward")
	await _settle(p)
	_check(p.global_position.y < a_top - 1.0, "normaler Sprung erreicht Stufe A nicht (%s)" % p.global_position)
	# Supersprung auf A
	_place(p, c[1], c[2])
	var coins_before: int = gs.coins
	var h := await _crouch_jump(p, 0.55)
	await _settle(p)
	var y := p.global_position.y
	_check(h > 3.9, "Supersprung %.2f m hoch" % h)
	_check(absf(y - a_top) < 0.35, "steht auf Stufe A (y %.2f, Stufe %.2f)" % [y, a_top])
	# von A auf B
	_place(p, c[3] + Vector3(0, a_top + 0.1, 0), c[4])
	h = await _crouch_jump(p, 0.5, 2.4)
	await _settle(p)
	y = p.global_position.y
	_check(absf(y - b_top) < 0.35, "steht auf Stufe B (y %.2f, Stufe %.2f)" % [y, b_top])
	# Juwel oben einsammeln
	var gem := ledges.get_node_or_null("Juwel") as Node3D
	if gem and not gs.has_flag(c[5]):
		var to := gem.global_position - p.global_position
		(p.get_node("CameraPivot") as Node3D).global_rotation = Vector3(0, atan2(to.x, to.z), 0)
		Input.action_press("move_forward")
		for i in 30:
			await physics_frame
			if gs.has_flag(c[5]):
				break
		Input.action_release("move_forward")
	_check(gs.has_flag(c[5]), "Juwel oben eingesammelt (%s)" % c[5])
	_check(gs.coins >= coins_before, "Münzen %d -> %d" % [coins_before, gs.coins])
