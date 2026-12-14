extends SceneTree
## Level 4: Die Kamera bleibt im Gang. Seitlich gedreht stößt der Federarm an die Wand,
## steil von oben an die (sichtbare) Felsdecke, statt dahinter zu landen.
## Aufruf: godot --headless --path . -s res://tools/test_level_4_camera.gd

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FAIL ") + text)
	if not ok:
		_failed = true


func _run() -> void:
	root.get_node("GameState").clear_checkpoint()
	# Mit Fackel (brennt) starten: dann läuft die Begrüßungs-Cutscene nicht.
	root.get_node("GameState").grant_torch()
	var scene: Node3D = load("res://scenes/level_4.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	var pivot := player.get_node("CameraPivot") as Node3D
	var arm := player.get_node("CameraPivot/SpringArm3D") as SpringArm3D
	var cam := arm.get_node("Camera3D") as Camera3D
	player.global_position = Vector3(0, 0.05, -58)
	for yaw in [90.0, -90.0]:
		pivot.global_rotation = Vector3(0, deg_to_rad(yaw), 0)
		arm.rotation.x = deg_to_rad(-10.0)
		for i in 10:
			await physics_frame
		var x := cam.global_position.x
		_check(absf(x) < 1.5, "Dunkelgang, seitlich %d°: Kamera im Gang (x %.2f)" % [yaw, x])
	pivot.global_rotation = Vector3(0, PI, 0)
	arm.rotation.x = deg_to_rad(-60.0)
	for i in 10:
		await physics_frame
	var shells := scene.find_children("KameraFels", "StaticBody3D", true, false)
	_check(shells.size() >= 10, "Kamera-Kollision an den Felsschalen (%d)" % shells.size())
	var ceiling_low := 3.2
	if not shells.is_empty():
		# tiefster Punkt der sichtbaren Decke direkt über der Kamera
		var space := player.get_world_3d().direct_space_state
		var from := Vector3(cam.global_position.x, 0.5, cam.global_position.z)
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 5.0, 1 << 9)
		var hit := space.intersect_ray(q)
		_check(not hit.is_empty(), "Felsdecke hat Kamera-Kollision")
		if not hit.is_empty():
			ceiling_low = (hit.position as Vector3).y
	_check(cam.global_position.y < ceiling_low, "von oben: Kamera unter der Felsdecke (y %.2f < %.2f)" % [cam.global_position.y, ceiling_low])
	quit(1 if _failed else 0)
