extends SceneTree
## Dorf: Geheimgang mit Giftnebel (nur mit aufgesetzter Maske), Portal am Ende, Gespräche als
## Untertitel-Szenen statt Dialogfenster.
##   godot --headless --path . -s res://tools/schwefelklamm/test_village_path.gd

var PATH_SCRIPT: GDScript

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


func _load() -> Node3D:
	for child in root.get_children():
		if child is Node3D:
			child.queue_free()
	await process_frame
	_state.reset()
	_state.clear_checkpoint()
	var scene := (load("res://scenes/peaceful_village.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	current_scene = scene
	await _frames(5)
	return scene


## Läuft den Gang entlang (Position von Punkt zu Punkt setzen, 4 m/s), bis `limit` Meter.
func _walk(player: CharacterBody3D, limit: float) -> float:
	var pts: Array[Vector2] = PATH_SCRIPT.POINTS
	var walked := 0.0
	player.global_position = Vector3(pts[0].x, 0.1, pts[0].y)
	await physics_frame
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var len := a.distance_to(b)
		var t := 0.0
		while t < len:
			var p := a.lerp(b, t / len)
			if not is_instance_valid(player):
				print("  Spieler weg bei ", walked, " Leben ", _state.lives, " Szene ", current_scene)
				return walked
			if player.global_position.distance_to(Vector3(p.x, player.global_position.y, p.y)) > 1.5:
				print("  zurückgestoßen bei %.1f m" % walked)
				return walked   # zurückgestoßen
			player.global_position = Vector3(p.x, 0.1, p.y)
			player.velocity = Vector3.ZERO
			await physics_frame
			t += 4.0 / 60.0
			walked += 4.0 / 60.0
			if walked >= limit:
				return walked
	return walked


func _run() -> void:
	_state = root.get_node("GameState")
	PATH_SCRIPT = load("res://scripts/village_secret_path.gd")
	var length: float = PATH_SCRIPT.length()
	_check(length >= 45.0, "Geheimgang ist %.0f m lang" % length)

	var scene := await _load()
	var player := scene.get_node("Player") as CharacterBody3D
	var portal := scene.get_node("Geheimweg") as Node3D
	var last: Vector2 = PATH_SCRIPT.POINTS[PATH_SCRIPT.POINTS.size() - 1]
	_check(Vector2(portal.global_position.x, portal.global_position.z).distance_to(last) < 1.5, "Portal steht am Ende des Gangs")
	_check(portal.get("next_scene") == "res://scenes/sulfur_gorge.tscn", "Portal führt in die Schwefelklamm")
	_check((scene.get_node("Boden/Rand3") as CollisionShape3D).disabled, "Westwand hat eine Lücke für den Gang")

	# Gang frei: an keiner Stelle der Mittellinie steckt eine Wand (Kapsel wie der Spieler)
	var space := (scene as Node3D).get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.45
	capsule.height = 1.7
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = capsule
	q.collision_mask = 1
	q.exclude = [player.get_rid()]
	var blocked := 0
	var pts: Array[Vector2] = PATH_SCRIPT.POINTS
	for i in pts.size() - 1:
		for k in 20:
			var p := pts[i].lerp(pts[i + 1], k / 20.0)
			if p.distance_to(pts[pts.size() - 1]) < 2.0:
				continue   # dort steht das Portal selbst
			q.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, 1.0, p.y))
			var hits := space.intersect_shape(q, 1)
			if not hits.is_empty():
				blocked += 1
				print("  blockiert bei ", p, " von ", (hits[0].collider as Node).get_path(), " Form ", hits[0].shape)
	_check(blocked == 0, "Gang ist auf der ganzen Länge frei (%d blockierte Stellen)" % blocked)
	# Und seitlich zu: 3,5 m neben der Mittellinie ist Wand
	var open := 0
	for i in pts.size() - 1:
		var d := (pts[i + 1] - pts[i]).normalized()
		var n := Vector2(d.y, -d.x)
		for k in range(2, 18):
			var p := pts[i].lerp(pts[i + 1], k / 20.0)
			for side in [-1.0, 1.0]:
				var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, 1.0, p.y), Vector3(p.x, 1.0, p.y) + Vector3(n.x, 0, n.y) * side * 3.5, 1)
				if space.intersect_ray(ray).is_empty():
					open += 1
	_check(open == 0, "Gangwände geschlossen (%d Lücken)" % open)

	# Ohne Maske (und mit Maske im Gepäck, aber nicht aufgesetzt): am Eingang zurückgestoßen
	for with_item in [false, true]:
		scene = await _load()
		player = scene.get_node("Player") as CharacterBody3D
		if with_item:
			_state.add_item(_state.GAS_MASK_ITEM)
		var entry := scene.get_node("Geheimgang/GasEingang") as Node3D
		player.global_position = entry.global_position + Vector3(0, -1.4, 0)
		player.velocity = Vector3.ZERO
		await _frames(45)
		_check(player.global_position.x > entry.global_position.x + 1.0,
			"%s: am Eingang zurückgestoßen (x %.1f -> %.1f)" % ["Maske nur im Gepäck" if with_item else "Ohne Maske", entry.global_position.x, player.global_position.x])

	# Aufgesetzt: durch bis zum Ende, ohne Leben zu verlieren
	scene = await _load()
	player = scene.get_node("Player") as CharacterBody3D
	_state.add_item(_state.GAS_MASK_ITEM)
	player.get_node("Gasmaske").toggle()
	await _frames(40)
	var lives: int = _state.lives
	var walked: float = await _walk(player, length - 3.0)
	_check(walked >= length - 3.5 and _state.lives == lives, "Mit aufgesetzter Maske durch den ganzen Gang (%.1f m)" % walked)
	_check(player.get_node("Gasmaske").in_gas(), "Im Gang ist Giftnebel")

	# Gespräch mit dem Häuptling: Untertitel-Szene, danach hat man die Maske
	scene = await _load()
	player = scene.get_node("Player") as CharacterBody3D
	var chief := scene.get_node("Chief") as Node3D
	player.global_position = chief.global_position + Vector3(0, 0.1, 2.0)
	await _frames(5)
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(10)
	var talk := scene.get_node_or_null("Gespraech")
	_check(talk != null and talk.get("is_playing"), "Häuptling spricht in einer Untertitel-Szene")
	_check(get_nodes_in_group("choice_dialog").is_empty(), "Kein Dialogfenster mehr")
	_check(not player.is_physics_processing(), "Spieler steht während des Gesprächs still")
	var waited := 0
	while is_instance_valid(talk) and talk.get("is_playing") and waited < 60 * 60:
		await physics_frame
		waited += 1
	await _frames(5)
	_check(_state.has_item(_state.GAS_MASK_ITEM) and _state.has_flag("village_mask"), "Nach dem Gespräch: Gasmaske bekommen (%.0f s)" % (waited / 60.0))
	_check(player.is_physics_processing(), "Danach wieder Steuerung")

	print("FERTIG mit Fehlern" if _failed else "FERTIG: alles OK")
	root.get_node("Menu").quit_game(1 if _failed else 0)
