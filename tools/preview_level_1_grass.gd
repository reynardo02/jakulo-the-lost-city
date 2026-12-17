extends SceneTree
## Bilder von Level 1 für den Gras-Ausbau: Draufsicht + Ansichten aus Spielerhöhe.
## Aufruf: xvfb-run godot --path . --script res://tools/preview_level_1_grass.gd -- <ordner> [prefix]
const SHOTS := [
	["strand", Vector3(2, 3.2, 6), Vector3(0, 0.5, -10)],
	["pfad_nord", Vector3(1, 3.0, -30), Vector3(0, 0.5, -48)],
	["pfad_mitte", Vector3(0, 3.0, -80), Vector3(0, 0.5, -100)],
	["knick_ost", Vector3(-2, 3.5, -114), Vector3(18, 0.5, -118)],
	["pfad_ost", Vector3(12, 3.0, -117), Vector3(34, 0.5, -117)],
	["lichtung", Vector3(42, 4.0, -114), Vector3(64, 0.5, -122)],
	["lichtung2", Vector3(84, 4.5, -98), Vector3(64, 0.5, -122)],
	["ruine", Vector3(84, 4.0, -117), Vector3(104, 1.0, -117)],
]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp/shots"
	var prefix: String = args[1] if args.size() > 1 else ""
	root.size = Vector2i(1280, 720)
	root.get_node("GameState").clear_checkpoint()
	var scene = load("res://scenes/level_1.tscn").instantiate()
	for area in scene.find_children("*", "Area3D", true, false):
		area.collision_mask = 0
	root.add_child(scene)
	current_scene = scene
	var player := get_first_node_in_group("player") as Node3D
	player.set_physics_process(false)
	player.process_mode = Node.PROCESS_MODE_DISABLED
	var blades := 0
	for mmi in scene.find_children("Grass_*", "MultiMeshInstance3D", true, false):
		blades += (mmi as MultiMeshInstance3D).multimesh.instance_count
	print("Grashalme: ", blades)
	var cam := Camera3D.new()
	cam.far = 600
	scene.add_child(cam)
	cam.current = true
	for s in SHOTS:
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.global_position = s[1]
		cam.look_at(s[2])
		for i in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s%s.png" % [out, prefix, s[0]])
	# Draufsicht
	root.size = Vector2i(1600, 1200)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 160
	cam.global_position = Vector3(45, 200, -60)
	cam.look_at(Vector3(45, 0, -60.01), Vector3(0, 0, -1))
	for mmi in scene.find_children("Grass_*", "MultiMeshInstance3D", true, false):
		(mmi as GeometryInstance3D).visibility_range_end = 0.0
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%sdraufsicht.png" % [out, prefix])
	quit()
