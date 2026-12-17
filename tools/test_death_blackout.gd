extends SceneTree
## Nach einem Tod lädt das Level hinter einem Schwarzbild neu. Solange die Kamera
## noch nicht hinter dem Spieler steht, muss das Bild schwarz sein.
## Run: godot --headless --path . --script res://tools/test_death_blackout.gd
var failures := 0

const LEVEL_1 := "res://scenes/level_1.tscn"


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures += 1


func _camera_offset() -> float:
	var player := get_first_node_in_group("player") as Node3D
	var cam := root.get_camera_3d()
	if player == null or cam == null:
		return -1.0
	var pivot := player.get_node("CameraPivot/SpringArm3D") as Node3D
	return cam.global_position.distance_to(pivot.global_position)


func _run() -> void:
	var state := root.get_node("GameState")
	state.reset()
	change_scene_to_file(LEVEL_1)
	for i in 6:
		await physics_frame
		await process_frame
	check(state._blackout != null and not state._blackout.visible, "kein Schwarzbild im normalen Spiel")

	# Kamera steht schon im ersten Frame der Szene nicht im Kopf
	var cam := root.get_camera_3d()
	check(cam != null and cam.position.z > 1.0, "Kamera startet am Ende des Federarms")

	var lives: int = state.lives
	var player := get_first_node_in_group("player") as Node3D
	state.player_died(player, 0.1)
	check(state.lives == lives - 1, "Tod kostet ein Leben")

	# Bis zum Neuladen und in den ersten Frames danach: schwarz, wenn die Kamera nah am Kopf ist
	var bad := 0
	var saw_black := false
	var old_scene := current_scene
	for i in 40:
		await process_frame
		var black: bool = state._blackout.visible and state._blackout.color.a > 0.99
		saw_black = saw_black or black
		if current_scene != old_scene and not black and _camera_offset() < 1.0:
			bad += 1
	check(saw_black, "Schwarzbild beim Neustart")
	check(current_scene != old_scene, "Level neu geladen")
	check(bad == 0, "kein sichtbarer Frame mit Kamera im Kopf (%d)" % bad)

	await create_timer(0.6).timeout
	check(not state._blackout.visible, "Schwarzbild ausgeblendet")
	check(_camera_offset() > 1.0, "Kamera wieder hinter dem Spieler")

	print("FAILURES: %d" % failures)
	quit(1 if failures else 0)
