extends SceneTree
## Hilfe für die Wandlaternen in Level 4: sucht zu jeder Laterne die nächste Felswand der
## Felsschalen (Optik, nicht die Kastenkollision) und gibt Position und Blickrichtung aus.
## Aufruf: godot --headless --path . -s res://tools/act2/find_level4_lantern_walls.gd
## Ausgabe je Zeile: Name, Wandpunkt (Fuß der Laterne an der Wand), Gierwinkel (Grad, Laterne zeigt nach +z lokal)

const HEIGHT := 1.95   ## Höhe des Halters über dem Boden
const INSET := 0.06    ## Platte etwas in den Fels, damit keine Lücke bleibt

## Startpunkte: die alten Fackelplätze (Boden), siehe build_act2.gd
const SPOTS := [
	["LaterneMund", Vector3(-1.6, 0, -4)],
	["LaterneLehre", Vector3(-1.5, 0, -27)],
	["LaterneQuelle1", Vector3(-7.5, 0, -40)],
	["LaterneQuelle2", Vector3(7.5, 0, -50)],
	["LaterneDunkel1", Vector3(-1.4, 0, -60)],
	["LaterneDunkel2", Vector3(1.4, 0, -72)],
	["LaterneVorSchacht", Vector3(1.6, 0, -79)],
	["LaterneUnten1", Vector3(-1.6, -6, -92)],
	["LaterneUnten2", Vector3(1.6, -6, -102)],
	["LaterneStollen1", Vector3(-5.5, 0, -122)],
	["LaterneStollen2", Vector3(5.5, 0, -130)],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var dressing: Node3D = (load("res://scenes/level4/cave_dressing.tscn") as PackedScene).instantiate()
	root.add_child(dressing)
	var faces := PackedVector3Array()
	for mi in dressing.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		var xf := (mi as MeshInstance3D).global_transform
		for v in mesh.get_faces():
			faces.append(xf * v)
	print("Dreiecke: ", faces.size() / 3)
	for spot in SPOTS:
		var base: Vector3 = spot[1]
		# Von der Gangmitte (x = 0) seitlich nach außen zur Wand der Fackelseite, leicht gefächert
		var side := signf(base.x)
		var from := Vector3(base.x * 0.3, base.y + HEIGHT, base.z)
		var best := INF
		var best_hit := Vector3.ZERO
		var best_n := Vector3.ZERO
		for i in 7:
			var a := deg_to_rad(float(i - 3) * 4.0)
			var dir := Vector3(side * cos(a), 0, sin(a))
			var hit := _ray(faces, from, dir, 12.0)
			if hit.is_empty():
				continue
			var d: float = (hit[0] as Vector3).distance_to(from)
			if i == 3:
				best = d
				best_hit = hit[0]
				best_n = hit[1]
		best_n = Vector3(-side, 0, 0) if best_n == Vector3.ZERO else best_n
		if best == INF:
			print("%s: keine Wand" % spot[0])
			continue
		var n := Vector3(best_n.x, 0, best_n.z).normalized()
		if n.dot(from - best_hit) < 0:
			n = -n
		var raw := rad_to_deg(atan2(n.x, n.z))
		# Laterne hängt quer zum Gang: Normale höchstens 25° von der Seitenrichtung abweichen lassen
		var ideal := Vector3(-side, 0, 0)
		if n.angle_to(ideal) > deg_to_rad(25.0):
			n = ideal
		var foot := best_hit - n * INSET
		foot.y = base.y
		print("%s\t%.2f\t%.2f\t%.2f\t%.1f\tdist=%.2f roh=%.1f" % [spot[0], foot.x, foot.y, foot.z, rad_to_deg(atan2(n.x, n.z)), best, raw])
	quit()


func _ray(faces: PackedVector3Array, from: Vector3, dir: Vector3, max_d: float) -> Array:
	var best := max_d
	var result := []
	for t in range(0, faces.size(), 3):
		var a := faces[t]
		var b := faces[t + 1]
		var c := faces[t + 2]
		# grob vorsortieren
		if (a - from).length() > max_d + 6.0:
			continue
		var p = Geometry3D.ray_intersects_triangle(from, dir, a, b, c)
		if p == null:
			p = Geometry3D.ray_intersects_triangle(from, dir, a, c, b)
		if p == null:
			continue
		var d := (p as Vector3).distance_to(from)
		if d < best:
			best = d
			result = [p, (b - a).cross(c - a).normalized()]
	return result
