extends SceneTree
## Sucht Löcher in der Felsoptik von Level 4: Der Hintergrund wird magenta, das Bild unbeleuchtet.
## Eine freie Kamera schaut von vielen Punkten des Wegs in alle Richtungen; jeder Blick mit
## magenta Pixeln (= man sieht ins Leere) wird gemeldet, die schlimmsten als Bild gespeichert.
## Aufruf (mit Fenster): godot --path . --script res://tools/check_level_4_gaps.gd -- <ordner>

const YAWS := [0.0, 45.0, 90.0, 135.0, 180.0, 225.0, 270.0, 315.0]
const PITCHES := [-25.0, 10.0, 45.0]
const SIZE := Vector2i(320, 180)


func _initialize() -> void:
	_run.call_deferred()


func _points() -> Array:
	# Nicht direkt an Übergängen oder Wänden: dort steckt die Kamera im Fels.
	var pts: Array = []
	var z := 6.0
	while z > -84.0:
		var half := 0.9
		if z < -36.5 and z > -51.5:
			half = 6.0
		elif z > -13.5:
			half = 1.8
		elif z < -52.0 and z > -78.0:
			half = 0.6
		for x in [-half, 0.0, half]:
			pts.append(Vector3(x, 0.0, z))
		z -= 3.0
	z = -84.5
	while z > -108.0:
		for x in [-0.9, 0.9]:
			pts.append(Vector3(x, -6.0, z))
		z -= 3.0
	for i in 5:
		var t := (float(i) + 0.5) / 5.0
		pts.append(Vector3(0.0, lerpf(-6.0, 0.0, t), lerpf(-108.0, -120.0, t)))
	z = -121.0
	while z > -134.0:
		for x in [-4.5, 0.0, 4.5]:
			pts.append(Vector3(x, 0.0, z))
		z -= 3.0
	# Erweiterung: Lehmgang, Lehmhalle (Treibsand), Kluft (über den Pfeilern), Portalkammer
	z = -136.0
	while z > -199.0:
		var xs: Array = [0.0]
		if z < -141.0 and z > -185.0:
			xs = [-5.0, 0.0, 5.0]
		elif z < -187.0:
			xs = [-4.0, 0.0, 4.0]
		for x in xs:
			pts.append(Vector3(x, 0.0, z))
		z -= 3.0
	return pts


func _run() -> void:
	root.size = SIZE
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if not args.is_empty() else "res://screenshots/_test"
	var only_score := args.size() > 1 and args[1] == "score"
	# Mit Fackel (brennt) starten: dann läuft die Begrüßungs-Cutscene nicht.
	root.get_node("GameState").grant_torch()
	var scene: Node3D = load("res://scenes/level_4.tscn").instantiate()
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
	for p in scene.find_children("*", "CPUParticles3D", true, false):
		p.visible = false
	# Ferne Teile blendet das Spiel aus (im Nebel unsichtbar); hier zählen nur echte Löcher.
	for g in scene.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).visibility_range_end = 0.0
	var env: Environment = (scene.get_node("Welt") as WorldEnvironment).environment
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
	cam.make_current()
	for i in 5:
		await process_frame
	var results: Array = []
	var total := 0
	for p in _points():
		for eye_h in [1.6]:
			for yaw in YAWS:
				for pitch in PITCHES:
					cam.global_position = p + Vector3(0, eye_h, 0)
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
	var sum := 0
	for r in results:
		sum += r[0]
	print("GAPS pixels=%d" % sum)
	var per_point := {}
	for r in results:
		per_point[r[1]] = per_point.get(r[1], 0) + r[0]
	var keys := per_point.keys()
	keys.sort_custom(func(a, b): return per_point[a] > per_point[b])
	for k in keys:
		print("POINT %7d px at %s" % [per_point[k], str(k)])
	for i in mini(results.size(), 40):
		var r: Array = results[i]
		print("GAP %5d px at %s yaw %d pitch %d" % [r[0], str(r[1]), int(r[2]), int(r[3])])
		if not only_score and i < 24:
			(r[4] as Image).save_png("%s/gap_%02d.png" % [folder, i])
	quit()


func _magenta(img: Image) -> int:
	var n := 0
	for y in range(0, img.get_height(), 2):
		for x in range(0, img.get_width(), 2):
			var c := img.get_pixel(x, y)
			if c.r > 0.7 and c.b > 0.7 and c.g < 0.25:
				n += 1
	return n
