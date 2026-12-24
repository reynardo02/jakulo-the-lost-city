extends SceneTree
## Sucht Lücken im Boden von Level 6: Alles aus StadtFerne (Tal, Hang, Stadt) ist magenta, der
## Himmel cyan, das Bild unbeleuchtet. Eine freie Kamera schaut entlang des ganzen Wegs nach
## unten und zur Seite. Vor der Aussicht darf man die Stadt nirgends sehen, und beim Blick nach
## unten nirgends den Himmel. Die Stelle jeder Lücke wird auf den Boden zurückgerechnet.
## Aufruf (mit Fenster): godot --path . --script res://tools/check_level_6_gaps.gd -- <ordner> [z_von z_bis]
## Mit z_von und z_bis lassen sich Abschnitte gleichzeitig prüfen.

const Shells := preload("res://tools/act2/build_cave_shells.gd")
const YAWS := [0.0, 60.0, 120.0, 180.0, 240.0, 300.0]
const PITCHES := [-75.0, -35.0]
const SIZE := Vector2i(240, 150)
const STEP := 2.0
## Vor der Kante der Aussicht ist der Blick ins Tal gewollt.
const VISTA_Z := -168.0


func _initialize() -> void:
	_run.call_deferred()


func _flat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_fog = true
	return mat


## Boden des Wegs an dieser Stelle: links, rechts, höchste Fläche.
func _row(z: float) -> Array:
	var rows: Array = Shells.PASS_PROFILE
	for i in range(1, rows.size()):
		if z >= rows[i][0]:
			var t := inverse_lerp(rows[i - 1][0], rows[i][0], minf(z, rows[i - 1][0]))
			return [lerpf(rows[i - 1][1], rows[i][1], t), lerpf(rows[i - 1][2], rows[i][2], t), maxf(rows[i - 1][4], rows[i][4])]
	return [rows[-1][1], rows[-1][2], rows[-1][4]]


func _run() -> void:
	root.size = SIZE
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0]
	var z := float(args[1]) if args.size() > 1 else 8.0
	var z_end := float(args[2]) if args.size() > 2 else -177.0
	root.get_node("GameState").clear_checkpoint()
	var scene: Node3D = load("res://scenes/level_6.tscn").instantiate()
	for area in scene.find_children("*", "Area3D", true, false):
		area.monitoring = false
	root.add_child(scene)
	current_scene = scene
	for layer in scene.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	scene.get_node("PassWetter").hide()
	for body in scene.find_children("*", "CharacterBody3D", true, false):
		body.process_mode = Node.PROCESS_MODE_DISABLED
		body.hide()
	for g: GeometryInstance3D in scene.find_children("*", "GeometryInstance3D", true, false):
		g.visibility_range_end = 0.0
	# Vom Tal bleiben nur die großen Flächen, Häuser und Bäume kosten nur Zeit
	var pink := _flat(Color(1, 0, 1))
	for g: GeometryInstance3D in scene.get_node("StadtFerne").find_children("*", "GeometryInstance3D", true, false):
		g.visible = g.name in ["Tal", "Berghang"]
		g.material_override = pink
	var env := (scene.find_children("*", "WorldEnvironment", false, false)[0] as WorldEnvironment).environment
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 1, 1)
	env.fog_enabled = false
	env.volumetric_fog_enabled = false
	env.glow_enabled = false
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.adjustment_enabled = false
	root.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	var cam := Camera3D.new()
	cam.fov = 80.0
	cam.near = 0.05
	cam.far = 1200.0
	scene.add_child(cam)
	for i in 5:
		await process_frame
	cam.make_current()
	var space := scene.get_world_3d().direct_space_state
	var bad: Array = []
	var views := 0
	var spots := {}
	while z >= z_end:
		var row := _row(z)
		var xs: Array = [-row[0] + 0.4, 0.0, row[1] - 0.4]
		if row[0] > 6.0:
			xs = [-row[0] + 0.4, -row[0] / 2, 0.0, row[1] / 2, row[1] - 0.4]
		for x: float in xs:
			var ray := PhysicsRayQueryParameters3D.create(Vector3(x, row[2] + 1.5, z), Vector3(x, row[2] - 12.0, z), 1)
			var hit := space.intersect_ray(ray)
			if hit.is_empty():
				continue
			for yaw: float in YAWS:
				for pitch: float in PITCHES:
					cam.global_position = hit.position + Vector3(0, 1.8, 0)
					cam.global_rotation = Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0)
					await RenderingServer.frame_post_draw
					views += 1
					var img := root.get_texture().get_image()
					var found := _holes(img, cam, z > VISTA_Z, hit.position.y, spots)
					if found > 2:
						bad.append([found, cam.global_position, yaw, pitch, img])
		z -= STEP
	bad.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("LUECKEN blicke=%d mit_luecke=%d" % [views, bad.size()])
	for i in mini(bad.size(), 14):
		var b: Array = bad[i]
		print("BLICK %5d px bei %s gier %d neigung %d" % [b[0], b[1], b[2], b[3]])
		(b[4] as Image).save_png("%s/luecke_%d_%02d.png" % [folder, roundi(absf(z_end)), i])
	var keys := spots.keys()
	keys.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return spots[a] > spots[b])
	for key: Vector3i in keys.slice(0, 40):
		print("STELLE x %d z %d boden %d  %d px" % [key.x, key.z, key.y, spots[key]])
	quit()


## Zählt Lückenpixel und merkt sich, wo ihr Sehstrahl die Bodenhöhe kreuzt.
func _holes(img: Image, cam: Camera3D, city_too: bool, floor_y: float, spots: Dictionary) -> int:
	var n := 0
	for y in range(0, SIZE.y, 2):
		for x in range(0, SIZE.x, 2):
			var c := img.get_pixel(x, y)
			var pink := c.r > 0.9 and c.b > 0.9 and c.g < 0.1
			var sky := c.r < 0.1 and c.b > 0.9 and c.g > 0.9
			if not (pink and city_too or sky):
				continue
			var dir := cam.project_ray_normal(Vector2(x, y))
			if dir.y > -0.12:
				continue   # über den Wänden ist Himmel
			n += 1
			var at := cam.global_position + dir * ((floor_y - cam.global_position.y) / dir.y)
			var key := Vector3i(roundi(at.x), roundi(floor_y), roundi(at.z))
			spots[key] = spots.get(key, 0) + 1
	return n
