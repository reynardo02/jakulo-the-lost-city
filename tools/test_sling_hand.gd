extends SceneTree
## Test: Schleuder in der rechten Hand (scripts/sling_hand.gd). Level 4 mit brennender Fackel:
## Beim Zielen ist die Fackel weg, die Schleuder in der Rechten, der Arm zeigt zum Ziel, das Band
## ist gespannt. Nach dem Schuss sind die Hände wieder frei und die Fackel ist zurück.
## Aufruf: godot --headless --path . -s res://tools/test_sling_hand.gd

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FAIL ") + text)
	if not ok:
		_fails += 1


func _wait(seconds: float) -> void:
	for i in int(seconds * Engine.physics_ticks_per_second):
		await physics_frame


func _run() -> void:
	var state := root.get_node("GameState")
	var sling := root.get_node("Sling")
	state.clear_checkpoint()
	state.grant_torch()
	state.add_item("sling")
	var scene: Node3D = load("res://scenes/level_4.tscn").instantiate()
	for area in scene.find_children("*", "Area3D", true, false):
		area.collision_mask = 0
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.global_position = Vector3(0, 0.1, -10)
	await _wait(1.0)
	var torch := player.find_child("FackelHand", true, false) as Node3D
	_check(torch != null and torch.prop.visible, "vorher: Fackel in der Hand")

	var camera := root.get_camera_3d()
	var arm := camera.get_parent() as SpringArm3D
	var origin := arm.position
	var distance := arm.spring_length
	var fov := camera.fov
	Input.action_press("sling")
	await _wait(0.7)
	var hand := player.find_child("Schleuder", true, false)
	var holder := player.find_child("SchleuderHand", true, false) as Node3D
	_check(hand != null and holder != null, "Schleuder am Skelett")
	_check(holder != null and holder.get_child(0).visible, "Schleuder sichtbar beim Zielen")
	_check(holder != null and holder.get_parent_node_3d() != null and holder.bone_name == "mixamorig_RightHand", "in der rechten Hand")
	_check(torch == null or not torch.prop.visible, "Fackel weggelegt")
	_check(sling.hands_busy, "Hände bei der Schleuder")
	_check(hand != null and hand.drawn > 0.99, "Band ganz gezogen (%.2f)" % (hand.drawn if hand else 0.0))
	if holder:
		var fork: Vector3 = holder.get_child(0).to_global(Vector3(0, 0.274, 0))
		var screen_x := camera.unproject_position(fork).x / root.get_visible_rect().size.x
		_check(camera.is_position_in_frustum(fork) and screen_x < 0.45, "Gabel links vom Fadenkreuz im Bild")
		var aim := -root.get_camera_3d().global_basis.z
		var d := holder.global_position - (player.global_position + Vector3.UP * 1.4)
		var angle := rad_to_deg(absf(Vector2(d.x, d.z).angle_to(Vector2(aim.x, aim.z))))
		_check(angle < 12.0, "Arm zeigt zum Ziel (%.0f°)" % angle)
		var reach := Vector2(d.x, d.z).length()
		_check(reach > 0.45, "Arm gestreckt (%.2f m vor der Schulter)" % reach)

	Input.action_release("sling")
	await _wait(0.05)
	_check(hand != null and hand.drawn == 0.0, "Loslassen: Band frei")
	await _wait(0.8)
	_check(arm.position.is_equal_approx(origin) and is_equal_approx(arm.spring_length, distance) and is_equal_approx(camera.fov, fov), "Kamera wieder in Ausgangsposition")
	_check(not sling.hands_busy, "danach: Hände frei")
	_check(holder == null or not holder.get_child(0).visible, "danach: Schleuder weg")
	_check(torch == null or torch.prop.visible, "danach: Fackel wieder in der Hand")
	scene.queue_free()
	await _wait(0.1)
	print("SLING HAND FAILURES: %d" % _fails)
	root.get_node("Menu").quit_game(1 if _fails > 0 else 0)
