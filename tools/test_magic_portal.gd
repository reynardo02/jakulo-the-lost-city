extends SceneTree
## Magisches Portal: verschlossen ist die Fläche schwarz und eine Barriere hält den Spieler auf
## (der Hinweis "verschlossen" kommt trotzdem). Nach dem Öffnen schimmert die Fläche blau,
## die Barriere ist weg und der Spieler kommt durch. Portale ohne Flag (Level 4–6) sind
## von Anfang an offen.
## Aufruf: godot --headless --path . -s res://tools/test_magic_portal.gd

var _failed := false
var _state: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FAIL ") + text)
	if not ok:
		_failed = true


## Schiebt den Spieler von 3 m vor dem Portal 6 m geradeaus hindurch und gibt zurück,
## wie weit er hinter der Portalebene angekommen ist (negativ = davor stecken geblieben).
func _walk_through(player: CharacterBody3D, portal: Node3D) -> float:
	var normal := portal.global_basis.z.normalized()
	var start := portal.global_position - normal * 3.0 + Vector3(0, 0.8, 0)
	player.global_position = start
	await physics_frame
	for k in 60:
		player.move_and_collide(normal * 0.1)
		await physics_frame
	return (player.global_position - portal.global_position).dot(normal)


func _run() -> void:
	_state = root.get_node("GameState")
	_state.clear_checkpoint()
	var scene: Node3D = load("res://scenes/level_1.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	var portal := scene.get_node("MagicPortal") as Node3D
	var env := (scene.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	_check(env.fog_enabled and env.fog_mode == Environment.FOG_MODE_DEPTH
			and env.fog_depth_begin >= 15.0 and env.fog_density > 0.0 and env.fog_density <= 0.25
			and is_zero_approx(env.fog_sky_affect) and not env.volumetric_fog_enabled and not scene.has_node("EdgeFog"),
		"Level 1 mit leichtem Fernnebel und klarem Nahbereich")
	var area := portal.get_node("PortalArea") as Area3D
	var mat := (portal.get_node("Void") as MeshInstance3D).material_override as ShaderMaterial
	for i in 3:
		await physics_frame

	_check(not portal.is_active(), "Portal in Level 1 ist am Anfang verschlossen")
	_check(mat != null and float(mat.get_shader_parameter("activation")) == 0.0, "Fläche verschlossen schwarz (activation 0)")
	_check(portal.get_node("Void").visible, "Fläche ist sichtbar (nicht mehr durchsichtig)")
	_check(not (portal.get_node("Barrier/Shape") as CollisionShape3D).disabled, "Barriere aktiv")

	# PortalArea nicht auslösen lassen (sonst Levelwechsel), Hinweis aber zählen
	area.collision_mask = 2
	var depth: float = await _walk_through(player, portal)
	_check(depth < 0.0, "Spieler bleibt vor dem verschlossenen Portal stehen (%.2f m)" % depth)
	_check(area.get_overlapping_bodies().has(player), "Spieler berührt die PortalArea -> Hinweis 'verschlossen' erscheint")

	# Öffnen
	_state.set_flag("book_read")
	await physics_frame
	await physics_frame
	_check((portal.get_node("Barrier/Shape") as CollisionShape3D).disabled, "Barriere nach dem Öffnen aus")
	await create_timer(1.8).timeout
	_check(is_equal_approx(float(mat.get_shader_parameter("activation")), 1.0), "Fläche schimmert blau (activation 1)")
	_check(portal.get_node("Glow").visible, "Blaues Licht an")

	area.collision_mask = 0   # Durchlaufen ohne Levelwechsel prüfen
	depth = await _walk_through(player, portal)
	_check(depth > 1.0, "Spieler kommt durch das offene Portal (%.2f m dahinter)" % depth)

	scene.queue_free()
	await process_frame

	# Level 4: kein Flag -> sofort offen
	var l4: Node3D = load("res://scenes/level_4.tscn").instantiate()
	root.add_child(l4)
	current_scene = l4
	await physics_frame
	var p4 := l4.get_node("MagicPortal")
	var m4 := (p4.get_node("Void") as MeshInstance3D).material_override as ShaderMaterial
	await physics_frame
	_check(p4.is_active() and float(m4.get_shader_parameter("activation")) == 1.0, "Portal in Level 4 ohne Flag ist gleich offen und blau")
	_check((p4.get_node("Barrier/Shape") as CollisionShape3D).disabled, "Level 4: keine Barriere")
	for side in [-1, 1]:
		var closed := true
		for i in range(12, 60):
			var point: Vector3 = p4.global_position + Vector3(side * i * 0.1, 1, 0)
			var ray := PhysicsRayQueryParameters3D.create(point + Vector3.BACK * 2, point + Vector3.FORWARD * 2, 1)
			if l4.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") != p4.get_node("Collision"):
				closed = false
				break
		_check(closed, "Fels reicht auf Seite %d vom Pfeiler bis zur Stollenwand" % side)

	print("FERTIG: " + ("FEHLER" if _failed else "alles ok"))
	root.get_node("Menu").quit_game(1 if _failed else 0)
