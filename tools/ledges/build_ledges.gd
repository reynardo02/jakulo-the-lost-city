extends SceneTree
## Erzeugt die hohen Vorsprünge für den Supersprung (Belohnung der Schwefelklamm) in Level 1–3:
##   scenes/ledges/level_1_ledges.tscn, level_2_ledges.tscn, level_3_ledges.tscn
## Jede Szene: zwei Stufen (A ≈ 3,3 m mit Münzen, B ≈ 6,5 m mit dem Juwel), ein Hinweis darunter,
## ein warmes Licht oben und unsichtbare Sperren, wo man mit dem Supersprung sonst über
## niedrige Mauern aus dem Level käme. Alles in Weltkoordinaten: In Level 1 hängt die Szene unter
## "Umgebung" (Node, keine Drehung), in Level 2 und 3 direkt an der Wurzel.
## Aufruf: godot --headless --path . -s res://tools/ledges/build_ledges.gd

const COIN := "res://scenes/coin.tscn"
const JEWEL := "res://scenes/pickups/jewel.tscn"

## Ein normaler Sprung schafft 1,3 m, der Supersprung 4,3 m (scripts/super_jump.gd).
const LEVELS := {
	"level_1": {
		"model": "res://assets/ruins/stone_wall_realistic.glb",
		"coin_scale": 2.0,
		"jewel_flag": "jewel_l1_3",
		# Nordwestecke des Ruinenhofs, gleich links vom Tor
		"tiers": [
			{"center": Vector2(94.9, -107.8), "size": Vector2(3.0, 3.0), "top": 3.3, "yaw": 0.0},
			{"center": Vector2(92.1, -107.55), "size": Vector2(2.6, 2.5), "top": 6.5, "yaw": PI * 0.5},
		],
		"hint": [Vector3(95.0, 0, -112.0), Vector3(8, 3, 5)],
		# Mauerkronen des Ruinenhofs (Mauern 3,06 m hoch): Sperre von 3 bis 12 m
		"blockers": [
			[Vector3(100.25, 7.5, -106.0), Vector3(20.6, 9.0, 0.8)],
			[Vector3(100.25, 7.5, -129.0), Vector3(20.6, 9.0, 1.0)],
			[Vector3(90.5, 7.5, -110.0), Vector3(0.8, 9.0, 8.0)],
			[Vector3(90.5, 7.5, -125.0), Vector3(0.8, 9.0, 8.0)],
			[Vector3(110.0, 7.5, -109.7), Vector3(0.8, 9.0, 8.0)],
			[Vector3(110.0, 7.5, -123.2), Vector3(0.8, 9.0, 11.0)],
		],
	},
	"level_2": {
		"model": "res://assets/props/gorge_cliff.glb",
		"coin_scale": 1.0,
		"jewel_flag": "jewel_l2_3",
		# Felsband an der linken Wand der Affenschlucht, beim Checkpoint (Wand innen bei x = -5)
		"tiers": [
			{"center": Vector2(-4.2, 42.0), "size": Vector2(1.6, 3.0), "top": 3.4, "yaw": PI * 0.5},
			{"center": Vector2(-4.3, 39.25), "size": Vector2(1.4, 2.5), "top": 6.6, "yaw": PI * 0.5},
		],
		"hint": [Vector3(-2.0, 0, 41.5), Vector3(3, 3, 5)],
		"blockers": [],
	},
	"level_3": {
		"model": "res://assets/level3/cliff_wall.glb",
		"coin_scale": 1.0,
		"jewel_flag": "jewel_l3_3",
		# Felsnadel links hinten auf der Lichtung (Wasser steht dort anfangs nur 1,5 m hoch)
		"tiers": [
			{"center": Vector2(-12.0, -143.0), "size": Vector2(3.0, 3.0), "top": 3.4, "yaw": 0.0},
			{"center": Vector2(-12.3, -145.7), "size": Vector2(2.4, 2.4), "top": 6.6, "yaw": PI * 0.5},
		],
		"hint": [Vector3(-9.0, 0, -140.0), Vector3(6, 3, 6)],
		# Über dem Schleusentor (3,3 m) bis unter den Sturz
		"blockers": [
			[Vector3(22.0, 7.3, -112.5), Vector3(1.0, 8.0, 4.4)],
		],
	},
}

var _boxes := {}
var _root: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for id: String in LEVELS:
		_build(id, LEVELS[id])
	quit()


func _build(id: String, spec: Dictionary) -> void:
	_root = Node3D.new()
	_root.name = "HoheVorspruenge"
	var tiers: Array = spec.tiers
	for i in tiers.size():
		var t: Dictionary = tiers[i]
		var label := "Stufe%s" % ["A", "B", "C"][i]
		var c: Vector2 = t.center
		var size: Vector2 = t.size
		var top: float = t.top
		var body := _node("StaticBody3D", label, _root, Vector3(c.x, 0, c.y)) as StaticBody3D
		var shape := CollisionShape3D.new()
		shape.name = "Shape"
		var box := BoxShape3D.new()
		box.size = Vector3(size.x, top, size.y)
		shape.shape = box
		shape.position = Vector3(0, top * 0.5, 0)
		_own(shape, body)
		var yaw: float = t.yaw
		var model_size := Vector3(size.x, top + 0.05, size.y)
		if absf(sin(yaw)) > 0.5:
			model_size = Vector3(size.y, top + 0.05, size.x)
		_model(spec.model, body, "Fels", Vector3.ZERO, model_size, yaw)
		var on_top := Vector3(c.x, top, c.y)
		if i == tiers.size() - 1:
			var gem := _scene(JEWEL, "Juwel", _root, on_top)
			gem.set("pickup_flag", spec.jewel_flag)
			var light := _node("OmniLight3D", "Schimmer", _root, on_top + Vector3(0, 1.4, 0)) as OmniLight3D
			light.light_color = Color(1.0, 0.82, 0.45)
			light.light_energy = 1.2
			light.omni_range = 4.5
		else:
			for k in 3:
				var off := (k - 1) * 0.8
				var along := Vector3(off, 0, 0) if size.x >= size.y else Vector3(0, 0, off)
				var coin := _scene(COIN, "Muenze%d" % (k + 1), _root, on_top + Vector3(0, 1.0, 0) + along)
				coin.scale = Vector3.ONE * float(spec.coin_scale)
	var hint: Array = spec.hint
	var area := _node("Area3D", "Hinweis", _root, hint[0]) as Area3D
	area.collision_layer = 0
	area.collision_mask = 2
	area.set_script(load("res://scripts/ledge_hint.gd"))
	var hs := CollisionShape3D.new()
	hs.name = "Shape"
	var hb := BoxShape3D.new()
	hb.size = hint[1]
	hs.shape = hb
	hs.position = Vector3(0, (hint[1] as Vector3).y * 0.5, 0)
	_own(hs, area)
	var blockers: Array = spec.blockers
	if not blockers.is_empty():
		var group := _node("Node3D", "Sperren", _root, Vector3.ZERO)
		for j in blockers.size():
			var b: Array = blockers[j]
			var sb := _node("StaticBody3D", "Sperre%d" % (j + 1), group, b[0]) as StaticBody3D
			var ss := CollisionShape3D.new()
			ss.name = "Shape"
			var bx := BoxShape3D.new()
			bx.size = b[1]
			ss.shape = bx
			_own(ss, sb)
	var packed := PackedScene.new()
	packed.pack(_root)
	DirAccess.make_dir_recursive_absolute("res://scenes/ledges")
	var path := "res://scenes/ledges/%s_ledges.tscn" % id
	var err := ResourceSaver.save(packed, path)
	print("%s: %s" % [path, error_string(err)])
	_root.free()


func _node(type: String, node_name: String, parent: Node, pos: Vector3) -> Node:
	var n: Node = ClassDB.instantiate(type)
	n.name = node_name
	_own(n, parent)
	if n is Node3D:
		(n as Node3D).position = pos
	return n


func _scene(path: String, node_name: String, parent: Node, pos: Vector3) -> Node3D:
	var n := (load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	n.name = node_name
	parent.add_child(n)
	n.owner = _root
	n.position = pos
	return n


func _own(n: Node, parent: Node) -> void:
	parent.add_child(n)
	n.owner = _root


## Modell auf `size` (Breite, Höhe, Tiefe) einpassen, Unterkante auf y = 0.
func _model(path: String, parent: Node, node_name: String, pos: Vector3, size: Vector3, yaw: float) -> Node3D:
	var holder := _node("Node3D", node_name, parent, pos) as Node3D
	holder.rotation.y = yaw
	holder.set_script(load("res://scripts/strip_collision.gd"))
	var box := _box(path)
	var k := Vector3(size.x / box.size.x, size.y / box.size.y, size.z / box.size.z)
	var model := _scene(path, "Model", holder, Vector3.ZERO)
	model.scale = k
	var c := box.get_center()
	model.position = Vector3(-c.x * k.x, -box.position.y * k.y, -c.z * k.z)
	return holder


func _box(path: String) -> AABB:
	if _boxes.has(path):
		return _boxes[path]
	var probe := (load(path) as PackedScene).instantiate() as Node3D
	root.add_child(probe)
	var box := AABB()
	var first := true
	for m in probe.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
		box = b if first else box.merge(b)
		first = false
	probe.free()
	_boxes[path] = box
	return box
