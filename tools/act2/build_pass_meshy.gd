extends SceneTree
## Baut scenes/level6/pass_meshy.tscn: Meshy-Modelle für den Pass in Level 6 (Eisfassaden vor den
## Eiswänden, verschneite Felsplatten an den Passwänden, Schneebrocken, vereiste Bäume).
## Ohne echte GLB (LFS nicht geladen) bleibt jedes Teil leer, das Level spielt sich gleich.
## Aufruf: godot --headless --path . -s res://tools/act2/build_pass_meshy.gd

const OUT := "res://scenes/level6/pass_meshy.tscn"
const EISWAND := "res://assets/level6/eiswand.glb"
const SCHNEEFELS := "res://assets/level6/schneefels.glb"
const BROCKEN := "res://assets/level6/schneebrocken.glb"
const BAUM := "res://assets/level6/eisbaum.glb"
## Halbe Ausmaße der Modelle (Meshy, um den Ursprung zentriert), Vorderseite zeigt nach +z.
const EISWAND_HALF := Vector3(0.951, 0.555, 0.196)
const FELS_HALF := Vector3(0.951, 0.883, 0.352)
const BROCKEN_HALF := Vector3(0.934, 0.680, 0.944)
const BAUM_HALF := Vector3(0.576, 0.952, 0.308)


func _initialize() -> void:
	var root := Node3D.new()
	root.name = "MeshyDeko"
	# Eisfassaden: [Position der Eiswand, Breite, Höhe]. Die Vorderseite steht 7 cm vor der
	# Eisfläche (z = 0,225), die Zapfen oben hängen über die Kante.
	for wall in [["Wand1", Vector3(0, 2, -28), 6.4, 5.0], ["Wand2", Vector3(0, 10, -70), 4.8, 6.0], ["Wand3", Vector3(0, 16, -148), 9.4, 4.5], ["Wand4", Vector3(0, 20.5, -150.3), 9.4, 4.5]]:
		var size := Vector3(float(wall[2]) / (EISWAND_HALF.x * 2.0), float(wall[3]) / (EISWAND_HALF.y * 2.0), 0.6)
		var pos: Vector3 = wall[1] + Vector3(0, float(wall[3]) * 0.5, 0.225 + 0.07 - EISWAND_HALF.z * size.z)
		_prop(root, "Fassade" + String(wall[0]), EISWAND, pos, size, 0.0, Vector3.ZERO)
	# Verschneite Felsplatten an den Passwänden: [x, Boden, z, Seite (-1 links), Skalierung, Drehung].
	var rocks := [
		[3.9, 0.0, -7.0, 1, 2.4, 0.0],
		[-3.9, 1.0, -12.5, -1, 2.2, 10.0],
		[-3.9, 2.0, -21.0, -1, 2.6, -8.0],
		[4.9, 7.0, -35.0, 1, 2.6, 6.0],
		[-4.9, 7.0, -38.5, -1, 2.4, 0.0],
		[-4.9, 16.0, -79.0, -1, 2.8, 5.0],
		[4.9, 16.0, -83.0, 1, 2.6, -6.0],
		[-8.9, 16.0, -97.0, -1, 3.0, 0.0],
		[9.0, 16.0, -101.0, 1, 3.0, 8.0],
		[-8.9, 16.0, -131.0, -1, 3.0, -4.0],
		[9.0, 16.0, -138.0, 1, 2.8, 4.0],
		[-8.0, 25.0, -160.0, -1, 3.0, 0.0],
		[8.0, 25.0, -166.0, 1, 2.8, 6.0],
	]
	var n := 1
	for r in rocks:
		var s := float(r[4])
		var side := float(r[3])
		# Vorderseite an der Felswand und 30 Grad dem Spieler zugedreht (sonst sieht man nur die Kante)
		var x := float(r[0]) + side * (FELS_HALF.z * s + 0.3)
		var pos := Vector3(x, float(r[1]) + FELS_HALF.y * s - 0.4, float(r[2]))
		_prop(root, "Schneefels%d" % n, SCHNEEFELS, pos, Vector3.ONE * s, -60.0 * side + float(r[5]), Vector3.ZERO)
		n += 1
	# Schneebrocken am Rand des Wegs, mit Kollision: [Position, Skalierung, Drehung]
	var boulders := [
		[Vector3(-2.2, 0.0, 7.5), 0.9, 30.0],
		[Vector3(3.2, 7.0, -40.6), 0.8, -20.0],
		[Vector3(-6.6, 16.0, -103.0), 1.1, 70.0],
		[Vector3(6.4, 16.0, -96.5), 0.9, 15.0],
		[Vector3(-3.1, 16.0, -86.0), 0.7, -40.0],
		[Vector3(5.6, 25.0, -158.0), 0.9, 10.0],
	]
	n = 1
	for b in boulders:
		var s := float(b[1])
		var node := _prop(root, "Schneebrocken%d" % n, BROCKEN, b[0], Vector3.ONE * s, float(b[2]), Vector3(0, BROCKEN_HALF.y * s - 0.12, 0))
		_collider(node, Vector3(BROCKEN_HALF.x * 1.6, BROCKEN_HALF.y * 1.7, BROCKEN_HALF.z * 1.6) * s, Vector3(0, BROCKEN_HALF.y * s * 0.85, 0))
		n += 1
	# Vereiste Bäume, Stamm mit Kollision
	var trees := [
		[Vector3(2.5, 0.0, 8.5), 2.2, 20.0],
		[Vector3(-3.4, 7.0, -41.0), 2.0, -50.0],
		[Vector3(-7.0, 16.0, -91.0), 2.6, 100.0],
		[Vector3(7.2, 16.0, -114.0), 2.4, -30.0],
	]
	n = 1
	for t in trees:
		var s := float(t[1])
		var node := _prop(root, "Eisbaum%d" % n, BAUM, t[0], Vector3.ONE * s, float(t[2]), Vector3(0, BAUM_HALF.y * s - 0.05, 0))
		_collider(node, Vector3(0.35, BAUM_HALF.y * s * 1.6, 0.35), Vector3(0, BAUM_HALF.y * s * 0.8, 0))
		n += 1
	for child in root.get_children():
		_own(child, root)
	var packed := PackedScene.new()
	packed.pack(root)
	print(OUT, " ", ResourceSaver.save(packed, OUT))
	quit()


func _prop(parent: Node, node_name: String, glb: String, pos: Vector3, model_scale: Vector3, yaw: float, offset: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = pos
	node.rotation_degrees = Vector3(0, yaw, 0)
	node.set_script(load("res://scripts/prop_mesh.gd"))
	node.set("glb_path", glb)
	node.set("model_scale", model_scale)
	node.set("model_offset", offset)
	parent.add_child(node)
	return node


func _collider(parent: Node3D, size: Vector3, center: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "Kollision"
	body.set_meta("footstep_surface", "stone")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = center
	body.add_child(shape)
	parent.add_child(body)


func _own(node: Node, owner_node: Node) -> void:
	node.owner = owner_node
	for child in node.get_children():
		_own(child, owner_node)
