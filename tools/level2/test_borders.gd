extends SceneTree
## godot --headless --path . -s res://tools/level2/test_borders.gd

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene := (load("res://scenes/level_2.tscn") as PackedScene).instantiate()
	root.get_node("GameState").clear_checkpoint()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	# Nur die Spielgrenze messen, damit Bäume keine Lücken verdecken.
	var wall := scene.get_node("Spielgrenze") as StaticBody3D
	wall.set_collision_layer_value(30, true)
	for i in 12:
		await physics_frame
	var space := wall.get_world_3d().direct_space_state
	var missing := PackedVector3Array()
	var holes := PackedVector3Array()
	for side in [-1, 1]:
		for i in range(-929, 24):
			var z := i * 0.25
			# Bei der Weggabelung außerhalb der Mittelinsel starten.
			var x := 10.0 if z < -86 and z > -162 else 0.0
			var start := Vector3(side * x, 1, z)
			var end := Vector3(side * 32, 1, z)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start, end, 1 << 29))
			if hit.is_empty():
				missing.append(start)
				continue
			# Die zwei Gruben und die beiden Wasserabschnitte bleiben absichtlich offen.
			if (-154 < z and z < -130) or (-74 < z and z < -62) or (-42 < z and z < -22) or (-118 < z and z < -94):
				continue
			var pt: Vector3 = hit.position - Vector3(side * 0.4, 0, 0)
			var floor_ray := PhysicsRayQueryParameters3D.create(pt, pt - Vector3.UP * 1.35, 1)
			if space.intersect_ray(floor_ray).is_empty():
				holes.append(pt)
	print("Fehlende Grenzen: ", missing, " Fehlender Randboden: ", holes)

	Input.action_press("move_forward")
	Input.action_press("sprint")
	for i in 58:
		await physics_frame
	var tree := player.get_node("AnimationTree") as AnimationTree
	var animator := tree.get_node(tree.anim_player) as AnimationPlayer
	var machine := tree.tree_root as AnimationNodeStateMachine
	var sprint := machine.get_node(&"Sprint") as AnimationNodeAnimation
	var clip := animator.get_animation(sprint.animation)
	var playback := tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
	var sprint_ok := playback.get_current_node() == &"Sprint" and is_equal_approx(player.velocity.length(), 7.75)
	sprint_ok = sprint_ok and clip != null and sprint.animation == &"Running" and clip.loop_mode == Animation.LOOP_LINEAR
	print("Sprint mit Meshy Running und 7,75 m/s: ", sprint_ok)
	Input.action_release("move_forward")
	Input.action_release("sprint")
	# Schritte ausklingen lassen, bevor die Szene abgebaut wird.
	await create_timer(0.8).timeout
	scene.queue_free()
	await process_frame
	quit(0 if sprint_ok and missing.is_empty() and holes.is_empty() else 1)
