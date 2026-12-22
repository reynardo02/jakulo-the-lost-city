extends SceneTree
## Bilder aller Juwel-Verstecke aus Spielerhöhe. env OUT=<ordner>, ONLY=<level-id>
## xvfb-run godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility -s res://tools/jewels/preview_spots.gd
const Spots := preload("res://scripts/jewel_spots.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var gs := root.get_node("GameState")
	gs.saving_enabled = false
	var out := OS.get_environment("OUT")
	var only := OS.get_environment("ONLY")
	root.size = Vector2i(960, 600)
	for id: String in Spots.SPOTS:
		if only != "" and only != id:
			continue
		gs.reset()
		gs.grant_bottle()
		change_scene_to_file(gs.LEVELS[gs.level_index(id)].scene)
		for i in 16:
			await physics_frame
			await process_frame
		for c in gs.get_children():
			if c is CanvasLayer: (c as CanvasLayer).visible = false
		for n in current_scene.find_children("*", "CanvasLayer", true, false):
			(n as CanvasLayer).visible = false
		var p := get_first_node_in_group("player") as Node3D
		if p: p.process_mode = Node.PROCESS_MODE_DISABLED
		var cam := Camera3D.new()
		cam.fov = 60
		current_scene.add_child(cam)
		cam.make_current()
		for spot: Dictionary in Spots.SPOTS[id]:
			var pos: Vector3 = spot.pos
			# Blick von der Levelmitte (x = 0) bzw. von vorn (+z) auf das Versteck
			var away := Vector3(-pos.x, 0, 0).normalized() if absf(pos.x) > 3.0 else Vector3.BACK
			away = (away + Vector3.BACK * 0.6).normalized()
			var eye := pos + away * 7.0 + Vector3.UP * 3.2
			if id == "inside_temple":
				eye = pos + away * 6.0 + Vector3.UP * 4.0
			cam.look_at_from_position(eye, pos + Vector3.UP * (3.0 if spot.get("gate", "") == "sling" else 0.6))
			for i in 6:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, spot.flag], 0.85)
			print("saved ", spot.flag)
	quit()
