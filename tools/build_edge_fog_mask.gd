extends SceneTree
## Baut die Maske für den Randnebel (scenes/props/edge_fog.tscn) eines Levels.
## Weiß = hier steht Level-Inhalt (Boden-Kacheln, Bäume, Felsen ...), schwarz = draußen.
## Große Flächen (Bodenplatte, Meer) zählen nicht als Inhalt, sonst wäre alles weiß.
## Aufruf:
##   godot --headless --path . -s res://tools/build_edge_fog_mask.gd -- <szene.tscn> <maske.png> [max_flaeche_m2] [wachsen_m] [weich_m] [immer_drin]
## immer_drin: Komma-Liste von Knotenpfad-Teilen, die trotz Größe zählen (z. B. "Wasser/Surface" in Level 3).
## Am Ende steht das Rechteck (mask_rect) in der Ausgabe; es gehört in den EdgeFog-Knoten.

const CELL := 1.0 # Meter pro Pixel
const MARGIN := 120.0 # so weit reicht die Maske über den Inhalt hinaus

var max_area := 1600.0
var grow := 5.0
var soft := 8.0
var always: PackedStringArray = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var scene_path: String = args[0]
	var out_png: String = args[1]
	if args.size() > 2:
		max_area = float(args[2])
	if args.size() > 3:
		grow = float(args[3])
	if args.size() > 4:
		soft = float(args[4])
	if args.size() > 5:
		always = args[5].split(",", false)
	if root.has_node("GameState"):
		root.get_node("GameState").clear_checkpoint()
	var scene: Node = load(scene_path).instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 3:
		await process_frame
	var rects: Array[Rect2] = []
	for gi in scene.find_children("*", "GeometryInstance3D", true, false):
		var g := gi as GeometryInstance3D
		if not g.is_visible_in_tree() or String(g.get_path()).contains("EdgeFog"):
			continue
		if _under_player(g):
			continue
		if g is MultiMeshInstance3D:
			var mm := (g as MultiMeshInstance3D).multimesh
			if mm == null or mm.mesh == null:
				continue
			var a := mm.mesh.get_aabb()
			for i in mm.instance_count:
				var t: Transform3D = g.global_transform * mm.get_instance_transform(i)
				_add(rects, t * a)
		elif g is VisualInstance3D:
			var b: AABB = g.global_transform * (g as VisualInstance3D).get_aabb()
			var forced := false
			for a in always:
				if String(scene.get_path_to(g)).contains(a):
					forced = true
			if forced:
				rects.append(Rect2(b.position.x, b.position.z, b.size.x, b.size.z))
			else:
				_add(rects, b)
	if rects.is_empty():
		push_error("Kein Inhalt gefunden")
		quit(1)
		return
	var bounds := rects[0]
	for r in rects:
		bounds = bounds.merge(r)
	bounds = bounds.grow(MARGIN)
	var w := int(ceil(bounds.size.x / CELL))
	var h := int(ceil(bounds.size.y / CELL))
	var grid := PackedFloat32Array()
	grid.resize(w * h)
	for r in rects:
		var x0 := int(floor((r.position.x - bounds.position.x) / CELL))
		var y0 := int(floor((r.position.y - bounds.position.y) / CELL))
		var x1 := int(ceil((r.end.x - bounds.position.x) / CELL))
		var y1 := int(ceil((r.end.y - bounds.position.y) / CELL))
		for y in range(max(y0, 0), min(y1, h)):
			for x in range(max(x0, 0), min(x1, w)):
				grid[y * w + x] = 1.0
	grid = _dilate(grid, w, h, int(round(grow / CELL)))
	grid = _blur(grid, w, h, int(round(soft / CELL)))
	var img := Image.create(w, h, false, Image.FORMAT_L8)
	for y in h:
		for x in w:
			img.set_pixel(x, y, Color(grid[y * w + x], grid[y * w + x], grid[y * w + x]))
	img.save_png(out_png)
	print("Maske %dx%d gespeichert: %s" % [w, h, out_png])
	print("mask_rect = Rect2(%.1f, %.1f, %.1f, %.1f)" % [bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y])
	quit()

func _under_player(n: Node) -> bool:
	var p := n
	while p:
		if p.is_in_group("player"):
			return true
		p = p.get_parent()
	return false

func _add(rects: Array[Rect2], b: AABB) -> void:
	var r := Rect2(b.position.x, b.position.z, b.size.x, b.size.z)
	if r.size.x * r.size.y > max_area or r.size.x > 120.0 or r.size.y > 120.0:
		return
	rects.append(r)

func _dilate(g: PackedFloat32Array, w: int, h: int, rad: int) -> PackedFloat32Array:
	if rad <= 0:
		return g
	# getrennt in x und y (quadratischer Pinsel), reicht für eine weiche Maske
	var t := PackedFloat32Array()
	t.resize(w * h)
	for y in h:
		var run := -100000
		for x in w:
			if g[y * w + x] > 0.5:
				run = x
			if x - run <= rad:
				t[y * w + x] = 1.0
		run = 100000
		for x in range(w - 1, -1, -1):
			if g[y * w + x] > 0.5:
				run = x
			if run - x <= rad:
				t[y * w + x] = 1.0
	var o := PackedFloat32Array()
	o.resize(w * h)
	for x in w:
		var run := -100000
		for y in h:
			if t[y * w + x] > 0.5:
				run = y
			if y - run <= rad:
				o[y * w + x] = 1.0
		run = 100000
		for y in range(h - 1, -1, -1):
			if t[y * w + x] > 0.5:
				run = y
			if run - y <= rad:
				o[y * w + x] = 1.0
	return o

func _blur(g: PackedFloat32Array, w: int, h: int, rad: int) -> PackedFloat32Array:
	if rad <= 0:
		return g
	# Box-Blur zweimal hintereinander ~ Gauß
	for pass_i in 2:
		var t := PackedFloat32Array()
		t.resize(w * h)
		for y in h:
			var s := 0.0
			for x in range(-rad, w + rad):
				if x + rad < w and x + rad >= 0:
					s += g[y * w + x + rad]
				if x - rad - 1 >= 0 and x - rad - 1 < w:
					s -= g[y * w + x - rad - 1]
				if x >= 0 and x < w:
					t[y * w + x] = s / float(2 * rad + 1)
		var o := PackedFloat32Array()
		o.resize(w * h)
		for x in w:
			var s := 0.0
			for y in range(-rad, h + rad):
				if y + rad < h and y + rad >= 0:
					s += t[(y + rad) * w + x]
				if y - rad - 1 >= 0 and y - rad - 1 < h:
					s -= t[(y - rad - 1) * w + x]
				if y >= 0 and y < h:
					o[y * w + x] = s / float(2 * rad + 1)
		g = o
	return g
