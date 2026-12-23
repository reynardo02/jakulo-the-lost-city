extends SceneTree
## Sucht Löcher in Level 5 oder der Schaltkammer (wie check_level_4_gaps.gd): Hintergrund magenta,
## Bild unbeleuchtet, eine freie Kamera schaut von vielen Punkten des Wegs in alle Richtungen.
## Jeder Blick mit magenta Pixeln (= man sieht ins Leere) wird gemeldet, die schlimmsten als Bild.
## Aufruf (mit Fenster): godot --path . --script res://tools/check_act2_gaps.gd -- <ordner> <l5|sk>

const YAWS := [0.0, 45.0, 90.0, 135.0, 180.0, 225.0, 270.0, 315.0]
const PITCHES := [-25.0, 10.0, 45.0]
const SIZE := Vector2i(320, 180)


func _initialize() -> void:
	_run.call_deferred()


func _points_sk() -> Array:
	var pts: Array = []
	# Höhle hinter der Mine
	for z in [0.0, -6.0, -12.0, -18.0]:
		for x in [-4.0, 0.0, 4.0]:
			pts.append(Vector3(x, 0, z))
	# Gang der Pfeile: Zellmitten (siehe CORRIDOR in switch_chamber.gd)
	var cells := [
		Vector2i(0, 5), Vector2i(0, 7), Vector2i(0, 9), Vector2i(0, 10), Vector2i(1, 10), Vector2i(1, 12),
		Vector2i(1, 14), Vector2i(1, 15), Vector2i(0, 15), Vector2i(0, 16), Vector2i(0, 17),
	]
	for c: Vector2i in cells:
		pts.append(Vector3(c.x * 4, 0, -c.y * 4 - 2))
	# Kammer
	var z := -74.5
	while z > -102.0:
		for x in [-9.5, -5.0, 0.0, 5.0, 9.5]:
			pts.append(Vector3(x, 0, z))
		z -= 3.5
	# Im Käfig
	pts.append(Vector3(-10.0, 0, -84.0))
	# Hinter der Tür
	for d in [-106.0, -110.0, -114.0, -117.5]:
		pts.append(Vector3(0, 0, d))
	return pts


func _points_l5() -> Array:
	var pts: Array = []
	for z in [6.0, 0.0, -6.0, -12.0]:
		pts.append(Vector3(0, 0, z))
	for z in [-18.0, -22.0, -26.0]:
		for x in [-9.0, -3.0, 3.0]:
			pts.append(Vector3(x, 0, z))
	var maze = load("res://tools/act2/level5_maze.gd")
	for r in maze.ROWS:
		for c in maze.COLS:
			pts.append(maze.cell(c, r))
	for z in [-70.0, -74.0, -78.0]:
		for x in [-4.0, 0.0, 4.0]:
			pts.append(Vector3(x, 0, z))
	return pts


func _run() -> void:
	root.size = SIZE
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if not args.is_empty() else "res://screenshots/_test"
	var which: String = args[1] if args.size() > 1 else "sk"
	var state := root.get_node("GameState")
	state.grant_torch()
	var path := "res://scenes/switch_chamber.tscn" if which == "sk" else "res://scenes/level_5.tscn"
	var scene: Node3D = load(path).instantiate()
	for area in scene.find_children("*", "Area3D", true, false):
		area.monitoring = false
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as Node3D
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.visible = false
	player.global_position = Vector3(0, 200, 0)
	for body in scene.find_children("Skorpion*", "CharacterBody3D", false, false):
		body.process_mode = Node.PROCESS_MODE_DISABLED
		body.visible = false
	for p in scene.find_children("*", "GPUParticles3D", true, false):
		p.visible = false
	for g in scene.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).visibility_range_end = 0.0
	var world := scene.find_children("*", "WorldEnvironment", false, false)
	var env: Environment = (world[0] as WorldEnvironment).environment
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(1, 0, 1)
	env.fog_enabled = false
	env.volumetric_fog_enabled = false
	env.glow_enabled = false
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	root.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	var cam := Camera3D.new()
	cam.fov = 75.0
	cam.near = 0.05
	scene.add_child(cam)
	for i in 5:
		await process_frame
	cam.make_current()
	var results: Array = []
	var total := 0
	var points := _points_sk() if which == "sk" else _points_l5()
	for p in points:
		for yaw in YAWS:
			for pitch in PITCHES:
				cam.global_position = p + Vector3(0, 1.6, 0)
				cam.global_rotation = Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0)
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				var img := root.get_texture().get_image()
				var bad := _magenta(img)
				total += 1
				if bad > 0:
					results.append([bad, p, yaw, pitch, img])
	results.sort_custom(func(a, b): return a[0] > b[0])
	print("GAPS views=%d bad=%d" % [total, results.size()])
	for i in mini(results.size(), 30):
		var r: Array = results[i]
		print("GAP %5d px at %s yaw %d pitch %d" % [r[0], str(r[1]), int(r[2]), int(r[3])])
		if i < 16:
			(r[4] as Image).save_png("%s/gap_%s_%02d.png" % [folder, which, i])
	quit()


func _magenta(img: Image) -> int:
	var n := 0
	for y in range(0, img.get_height(), 2):
		for x in range(0, img.get_width(), 2):
			var c := img.get_pixel(x, y)
			if c.r > 0.7 and c.b > 0.7 and c.g < 0.25:
				n += 1
	return n
