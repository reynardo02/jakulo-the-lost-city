extends SceneTree
## Bilder vom Levelrand: die Kamera steht nahe am Rand der Spielfläche und schaut
## nach außen, so wie der Spieler ins Leere schauen würde.
## Aufruf: xvfb-run godot --path . --script res://tools/preview_edge_fog.gd -- <szene.tscn> <ordner> [prefix] [maske.png "x,z,b,t"]
## Mit Maske stehen die Kameras im Level kurz vor dem Rand und schauen nach außen.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var scene_path: String = args[0]
	var out: String = args[1] if args.size() > 1 else "/tmp/shots"
	var prefix: String = args[2] if args.size() > 2 else ""
	root.size = Vector2i(960, 540)
	if root.has_node("GameState"):
		root.get_node("GameState").clear_checkpoint()
	var scene = load(scene_path).instantiate()
	for area in scene.find_children("*", "Area3D", true, false):
		area.collision_mask = 0
	if OS.get_environment("NO_EDGE_FOG") != "" and scene.has_node("EdgeFog"):
		scene.get_node("EdgeFog").free()
	root.add_child(scene)
	current_scene = scene
	for i in 4:
		await process_frame
	var player := get_first_node_in_group("player") as Node3D
	if player:
		player.set_physics_process(false)
		player.process_mode = Node.PROCESS_MODE_DISABLED
	for c in scene.find_children("*", "Camera3D", true, false):
		(c as Camera3D).current = false
	# Spielfläche = Kollisionsformen (StaticBody), ohne riesige Sammelboxen
	var box := AABB()
	var first := true
	for body in scene.find_children("*", "StaticBody3D", true, false):
		var b := body as Node3D
		if b.get_parent() is Node3D and String(b.get_path()).contains("EdgeFog"):
			continue
		var p := b.global_position
		if first:
			box = AABB(p, Vector3.ZERO)
			first = false
		else:
			box = box.expand(p)
	print("Spielfläche: ", box)
	var cam := Camera3D.new()
	cam.far = 1000
	cam.fov = 70
	scene.add_child(cam)
	cam.current = true
	var c: Vector3 = box.get_center()
	var shots := []
	if args.size() > 4:
		shots = _mask_shots(args[3], args[4])
		print("Kamerapunkte am Rand: ", shots.size())
	else:
		var long_x := box.size.x >= box.size.z
		for t in [0.2, 0.5, 0.8]:
			for side in [-1, 1]:
				if long_x:
					shots.append([Vector3(box.position.x + box.size.x * t, 0, c.z + side * box.size.z * 0.35), Vector3(0, 0, side)])
				else:
					shots.append([Vector3(c.x + side * box.size.x * 0.35, 0, box.position.z + box.size.z * t), Vector3(side, 0, 0)])
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var idx := 0
	for s in shots:
		var pos: Vector3 = s[0]
		# tiefster Treffer über -5 m = Boden (nicht Baumkronen, nicht Abgrund)
		var y: float = c.y
		var excl: Array[RID] = []
		for k in 12:
			var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 300, 0), pos + Vector3(0, -300, 0))
			q.exclude = excl
			var hit: Dictionary = space.intersect_ray(q)
			if hit.is_empty():
				break
			# Abgründe (tiefer als -5 m) überspringen
			if hit.position.y > -5.0 or k == 0:
				y = hit.position.y
			excl.append(hit.rid)
		cam.global_position = Vector3(pos.x, y + 3.5, pos.z)
		cam.look_at(cam.global_position + s[1] * 10.0 + Vector3(0, -1.2, 0))
		for i in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s%02d.png" % [out, prefix, idx])
		idx += 1
	# Schräg von oben
	cam.global_position = c + Vector3(box.size.x * 0.1, max(box.size.x, box.size.z) * 0.45, box.size.z * 0.55 + 20)
	cam.look_at(c)
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%soben.png" % [out, prefix])
	quit()

## Kamerapunkte am Innenrand der Maske, Blick nach außen (gegen den Gradienten)
func _mask_shots(mask_path: String, rect_s: String) -> Array:
	var img := Image.load_from_file(mask_path)
	var r := rect_s.split(",")
	var rect := Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
	var sx := rect.size.x / img.get_width()
	var sz := rect.size.y / img.get_height()
	var cands := []
	for y in range(2, img.get_height() - 2, 3):
		for x in range(2, img.get_width() - 2, 3):
			var v := img.get_pixel(x, y).r
			if v > 0.995:
				var gx := img.get_pixel(x + 2, y).r - img.get_pixel(x - 2, y).r
				var gy := img.get_pixel(x, y + 2).r - img.get_pixel(x, y - 2).r
				# 35 m weiter außen muss es draußen sein
				var g := Vector2(gx, gy)
				var out_dir := -g.normalized() if g.length() > 0.0001 else Vector2.ZERO
				if out_dir == Vector2.ZERO:
					continue
				var ox := int(x + out_dir.x * 35.0 / sx)
				var oy := int(y + out_dir.y * 35.0 / sz)
				if ox < 0 or oy < 0 or ox >= img.get_width() or oy >= img.get_height():
					continue
				if img.get_pixel(ox, oy).r < 0.5:
					cands.append([Vector3(rect.position.x + x * sx, 0, rect.position.y + y * sz), Vector3(out_dir.x, 0, out_dir.y)])
	# 8 möglichst weit auseinander liegende Punkte
	var picked := []
	if cands.is_empty():
		return picked
	picked.append(cands[0])
	while picked.size() < min(8, cands.size()):
		var best = null
		var best_d := -1.0
		for cnd in cands:
			var dmin := 1e9
			for pk in picked:
				dmin = min(dmin, (cnd[0] as Vector3).distance_to(pk[0]))
			if dmin > best_d:
				best_d = dmin
				best = cnd
		picked.append(best)
	return picked
