extends SceneTree
## Hilfsskript: Draufsichten (orthografisch) von Levelabschnitten.
## env: LEVEL=<id> TILES="cx,cz;cx,cz" SIZE=80 OUT=/tmp/td
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var gs := root.get_node("GameState")
	gs.saving_enabled = false
	var id := OS.get_environment("LEVEL")
	var size := float(OS.get_environment("SIZE")) if OS.get_environment("SIZE") != "" else 80.0
	var out := OS.get_environment("OUT")
	gs.grant_bottle(); gs.add_item("shield"); gs.add_item("gas_mask"); gs.add_item("sling")
	change_scene_to_file(gs.LEVELS[gs.level_index(id)].scene)
	for i in 20:
		await physics_frame
		await process_frame
	root.size = Vector2i(1024, 1024)
	var hud := root.get_node_or_null("GameState")
	for c in gs.get_children():
		if c is CanvasLayer: (c as CanvasLayer).visible = false
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size
	cam.far = 400
	current_scene.add_child(cam)
	cam.make_current()
	var world_env: Environment = cam.get_world_3d().environment
	for env in current_scene.find_children("*", "WorldEnvironment", true, false):
		if (env as WorldEnvironment).environment:
			world_env = (env as WorldEnvironment).environment
	if world_env:
		var e := world_env.duplicate() as Environment
		e.fog_enabled = false
		e.volumetric_fog_enabled = false
		cam.environment = e
	for fv in current_scene.find_children("*", "FogVolume", true, false):
		(fv as Node3D).visible = false
	for n in current_scene.find_children("*", "", true, false):
		var low := str(n.name).to_lower()
		if n is CanvasLayer:
			(n as CanvasLayer).visible = false
		elif n is Node3D and (low.contains("fog") or low.contains("nebel") or low.contains("regen") or low.contains("rain") or low.contains("dach") or low.contains("decke") or low.contains("roof") or low.contains("ceiling")):
			(n as Node3D).visible = false
	var p := get_first_node_in_group("player") as Node3D
	if p: p.process_mode = Node.PROCESS_MODE_DISABLED
	for t in OS.get_environment("TILES").split(";"):
		var xz := t.split(",")
		var cx := float(xz[0]); var cz := float(xz[1])
		cam.global_transform = Transform3D(Basis.from_euler(Vector3(-PI / 2, 0, 0)), Vector3(cx, 90, cz))
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.save_jpg("%s/%s_%d_%d.jpg" % [out, id, int(cx), int(cz)], 0.85)
		print("saved ", cx, " ", cz)
	quit()
