extends SceneTree
## Verlängert Level 4 (tools/act2/level4_extension.gd) und baut die Leiter in den Pflichtschacht.
## Aufruf: godot --headless --path . -s res://tools/act2/extend_level_4.gd
## Vorher tools/act2/build_cave_shells.gd laufen lassen (Felsoptik, Schwebestein-Mesh).
##
## Ändert scenes/level_4.tscn gezielt: Alles Neue hängt unter dem Knoten "Erweiterung" und an
## "Leiter"; ein zweiter Lauf ersetzt beides. Außerdem: Stirnwand am Stollenende bekommt eine
## Tür, das Portal wandert in die Portalkammer.

const EXT := preload("res://tools/act2/level4_extension.gd")
const LEVEL := "res://scenes/level_4.tscn"
const CHECKPOINT := "res://scenes/checkpoint.tscn"
const LANTERN := "res://scenes/props/wall_lantern.tscn"
const COIN := "res://scenes/coin.tscn"
const HINT := "res://scenes/village/hint_zone.tscn"
const LOG_PAGE := "res://scenes/props/field_letter.tscn"
const STONE_MESH := "res://assets/cave/meshes/l4_schwebestein.res"

var _root: Node3D
var _shell_tris: Array = []   ## [a, b, c] der sichtbaren Felswände (für die Laternen)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_root = (load(LEVEL) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	for old_name in ["Erweiterung", "Leiter", "LaterneLeiter"]:
		var old := _root.get_node_or_null(old_name)
		if old:
			_root.remove_child(old)
			old.free()
	_load_shell_tris()
	_open_stollen_end()
	var ext := Node3D.new()
	ext.name = "Erweiterung"
	_root.add_child(ext)
	ext.owner = _root
	_gang(ext)
	_hall(ext)
	_kluft(ext)
	_chamber(ext)
	_ladder()
	var portal := _root.get_node("MagicPortal") as Node3D
	portal.position = Vector3(0, 0, EXT.PORTAL_Z)
	_own(ext)
	var packed := PackedScene.new()
	var err := packed.pack(_root)
	if err != OK:
		push_error("pack: %s" % err)
		quit(1)
		return
	err = ResourceSaver.save(packed, LEVEL)
	print("level_4 erweitert: ", err)
	_root.free()
	quit()


# ---------- Stollenende ----------

## Die alte Rückwand bei z = -134,2 wird zur Wand mit Tür (Laibung wie die Felsoptik).
func _open_stollen_end() -> void:
	var walls := _root.get_node("Stirnwaende")
	for child in walls.get_children():
		var n := child as Node3D
		if n and absf(n.position.z - (EXT.STOLLEN_END - 0.2)) < 0.05:
			walls.remove_child(n)
			n.free()


# ---------- Bauteile ----------

func _body(parent: Node, node_name: String, surface := "stone") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.set_meta("footstep_surface", surface)
	parent.add_child(body)
	return body


## Kasten von (x0, y0, z0) bis (x1, y1, z1), Weltkoordinaten.
func _box(body: Node3D, x0: float, y0: float, z0: float, x1: float, y1: float, z1: float) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(absf(x1 - x0), absf(y1 - y0), absf(z1 - z0))
	shape.shape = box
	shape.position = Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5) - body.position
	body.add_child(shape)
	return shape


func _cylinder(body: Node3D, at: Vector2, y0: float, y1: float, radius: float) -> void:
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = y1 - y0
	shape.shape = cyl
	shape.position = Vector3(at.x, (y0 + y1) * 0.5, at.y) - body.position
	body.add_child(shape)


## Wand quer zum Gang bei z mit Tür (halbe Breite door_half, Höhe door_top).
func _door_wall(body: Node3D, z: float, half: float, door_half: float, door_top: float, top: float) -> void:
	_box(body, -half - 0.3, 0.0, z - 0.225, -door_half, top, z + 0.225)
	_box(body, door_half, 0.0, z - 0.225, half + 0.3, top, z + 0.225)
	_box(body, -door_half, door_top, z - 0.225, door_half, top, z + 0.225)


func _gang(ext: Node3D) -> void:
	var z0: float = EXT.STOLLEN_END
	var z1: float = EXT.GANG_END
	var g: float = EXT.GANG_HALF
	var body := _body(ext, "Lehmgang")
	_box(body, -6.3, 0.0, z0 - 0.225, -EXT.DOOR_HALF, 5.0, z0 + 0.225)
	_box(body, EXT.DOOR_HALF, 0.0, z0 - 0.225, 6.3, 5.0, z0 + 0.225)
	_box(body, -EXT.DOOR_HALF, EXT.DOOR_TOP, z0 - 0.225, EXT.DOOR_HALF, 5.0, z0 + 0.225)
	_box(body, -g, -1.0, z1, g, 0.0, z0)
	_box(body, -g - 0.45, 0.0, z1, -g, 3.4, z0)
	_box(body, g, 0.0, z1, g + 0.45, 3.4, z0)
	_box(body, -g, 3.2, z1, g, 3.6, z0)
	var cp := _instance(ext, CHECKPOINT, "l4_lehm", Vector3(0, 0, -137.5))
	cp.set("checkpoint_id", "l4_lehm")
	_lantern(ext, "LaterneLehmgang", Vector3(-1.4, 0, -137.0))


func _hall(ext: Node3D) -> void:
	var h: float = EXT.HALL_HALF
	var z0: float = EXT.GANG_END
	var z1: float = EXT.HALL_END
	var body := _body(ext, "Lehmhalle", "earth")
	_door_wall(body, z0, h, EXT.DOOR_HALF, EXT.DOOR_TOP, EXT.HALL_CEIL)
	# fester Lehmboden vor und hinter dem Sand
	_box(body, -h, -1.0, EXT.SAND_Z0, h, 0.0, z0)
	_box(body, -h, -1.0, z1, h, 0.0, EXT.SAND_Z1)
	# Wände über die ganze Halle und Kluft, Decke
	_box(body, -h - 0.45, EXT.KLUFT_FLOOR, EXT.KLUFT_END, -h, EXT.HALL_CEIL, z0)
	_box(body, h, EXT.KLUFT_FLOOR, EXT.KLUFT_END, h + 0.45, EXT.HALL_CEIL, z0)
	_box(body, -h, EXT.HALL_CEIL, EXT.KLUFT_END, h, EXT.HALL_CEIL + 0.4, z0)
	# Sand: begehbar, aber im Bereich "Treibsand" zieht er nach unten
	var sand := _body(ext, "Sandboden", "earth")
	sand.add_to_group("quicksand_floor", true)
	_box(sand, -h, EXT.SAND_Y - 1.0, EXT.SAND_Z1, h, EXT.SAND_Y, EXT.SAND_Z0)
	var islands := _body(ext, "Steininseln")
	for isl in EXT.ISLANDS:
		_cylinder(islands, Vector2(isl[0], isl[1]), EXT.SAND_Y - 0.5, EXT.ISLAND_TOP, isl[2] - 0.06)
	var area := Area3D.new()
	area.name = "Treibsand"
	area.set_script(load("res://scripts/quicksand.gd"))
	ext.add_child(area)
	_box(area, -h, EXT.SAND_Y - 0.4, EXT.SAND_Z1, h, 1.6, EXT.SAND_Z0)
	var hint := _instance(ext, HINT, "HinweisTreibsand", Vector3(0, 0, -141.5))
	hint.set("hint", "Treibsand! Nicht stehen bleiben. Von Stein zu Stein laufen oder springen: %s")
	hint.set("action", "jump")
	_coin(ext, Vector3(1.8, EXT.ISLAND_TOP, -150.8))
	_lantern(ext, "LaterneHalle1", Vector3(-6.4, 0, -144.0))
	_lantern(ext, "LaterneHalle2", Vector3(6.4, 0, -157.0))
	var cp := _instance(ext, CHECKPOINT, "l4_kluft", Vector3(0, 0, -160.6))
	cp.set("checkpoint_id", "l4_kluft")


func _kluft(ext: Node3D) -> void:
	var pillars := _body(ext, "Felspfeiler")
	for pil in EXT.PILLARS:
		_cylinder(pillars, Vector2(pil[0], pil[1]), EXT.KLUFT_FLOOR - 0.2, pil[2], pil[3] - 0.08)
	# schwebender Stein: gleitet hin und her
	var stone := AnimatableBody3D.new()
	stone.name = "Schwebestein"
	stone.set_script(load("res://scripts/floating_platform.gd"))
	stone.position = EXT.FLOAT_POS
	stone.set("bob_height", 0.12)
	stone.set("bob_period", 3.0)
	stone.set("travel", EXT.FLOAT_TRAVEL)
	stone.set("travel_period", EXT.FLOAT_PERIOD)
	stone.set_meta("footstep_surface", "stone")
	ext.add_child(stone)
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = (EXT.FLOAT_SIZE as Vector3).x * 0.5
	cyl.height = 0.5
	shape.shape = cyl
	shape.position = Vector3(0, -0.25, 0)
	stone.add_child(shape)
	var mesh := MeshInstance3D.new()
	mesh.name = "Fels"
	mesh.mesh = load(STONE_MESH)
	mesh.material_override = load("res://assets/cave/cave_rock.tres")
	stone.add_child(mesh)
	# Wer in die Kluft fällt, ist weg (wie der Seitenriss in der unteren Sohle).
	var kill := Area3D.new()
	kill.name = "KluftTiefe"
	kill.collision_layer = 0
	kill.collision_mask = 2
	kill.set_script(load("res://scripts/kill_zone.gd"))
	ext.add_child(kill)
	_box(kill, -EXT.HALL_HALF, EXT.KLUFT_FLOOR + 1.0, EXT.KLUFT_END, EXT.HALL_HALF, EXT.KLUFT_FLOOR + 3.5, EXT.HALL_END)
	var hint := _instance(ext, HINT, "HinweisKluft", Vector3(0, 0, -161.2))
	hint.set("hint", "Von Pfeiler zu Pfeiler springen. Der schwebende Stein wartet nicht: %s")
	hint.set("action", "jump")
	_coin(ext, Vector3(-0.4, 0.9, -169.6))
	_coin(ext, Vector3(0.6, 0.3, -178.0))
	_lantern(ext, "LaterneKluft1", Vector3(-6.4, 0, -166.0))
	_lantern(ext, "LaterneKluft2", Vector3(6.4, 0, -176.0))


func _chamber(ext: Node3D) -> void:
	var c: float = EXT.CHAMBER_HALF
	var z0: float = EXT.KLUFT_END
	var z1: float = EXT.CHAMBER_END
	var body := _body(ext, "Portalkammer")
	_box(body, -c, -1.0, z1, c, 0.0, z0)
	_box(body, -c - 0.45, 0.0, z1, -c, 5.0, z0)
	_box(body, c, 0.0, z1, c + 0.45, 5.0, z0)
	_box(body, -EXT.HALL_HALF - 0.3, 0.0, z0 - 0.45, -c, 5.0, z0)
	_box(body, c, 0.0, z0 - 0.45, EXT.HALL_HALF + 0.3, 5.0, z0)
	_box(body, -c, 5.0, z1, c, 5.4, z0)
	_box(body, -c - 0.3, 0.0, z1 - 0.45, c + 0.3, 5.0, z1)
	var cp := _instance(ext, CHECKPOINT, "l4_portal", Vector3(0, 0, -188.5))
	cp.set("checkpoint_id", "l4_portal")
	_lantern(ext, "LaternePortal1", Vector3(-5.4, 0, -190.0))
	_lantern(ext, "LaternePortal2", Vector3(5.4, 0, -190.0))


# ---------- Leiter im Pflichtschacht ----------

func _ladder() -> void:
	var ladder := Node3D.new()
	ladder.name = "Leiter"
	ladder.set_script(load("res://scripts/ladder.gd"))
	# Fuß am Schachtboden, an der Wand auf der Seite, von der man kommt (+z)
	ladder.position = Vector3(0, -6.0, -83.1)
	_root.add_child(ladder)
	ladder.owner = _root
	var lamp := _lantern(_root, "LaterneLeiter", Vector3(1.4, 0, -82.0))
	lamp.owner = _root


# ---------- Hilfen ----------

func _instance(parent: Node, path: String, node_name: String, pos: Vector3) -> Node3D:
	var node := (load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	node.name = node_name
	node.position = pos
	parent.add_child(node)
	return node


var _coins := 0


func _coin(parent: Node, foot: Vector3) -> void:
	_coins += 1
	var coin := _instance(parent, COIN, "MuenzeNeu%d" % _coins, foot + Vector3(0, 0.95, 0))
	coin.scale = Vector3.ONE * 2.0


## Laterne an der nächsten sichtbaren Felswand zur Startstelle (wie find_level4_lantern_walls.gd).
func _lantern(parent: Node, node_name: String, spot: Vector3) -> Node3D:
	var side := -1.0 if spot.x < 0.0 else 1.0
	var origin := Vector3(0.0 if absf(spot.x) > 1.0 else spot.x - side * 0.6, spot.y + 1.95, spot.z)
	if absf(spot.x) > 1.0:
		origin.x = spot.x - side * 1.5
	var dir := Vector3(side, 0, 0)
	var hit := _ray_shell(origin, dir, 6.0)
	var wall := hit if hit != Vector3.INF else origin + dir * 1.5
	var lamp := _instance(parent, LANTERN, node_name, Vector3(wall.x - side * 0.06, spot.y, wall.z))
	# Laterne zeigt mit +z vom Fels weg (Gier 90° an der linken, -90° an der rechten Wand)
	lamp.rotation.y = deg_to_rad(90.0 if side < 0.0 else -90.0)
	return lamp


func _load_shell_tris() -> void:
	_shell_tris.clear()
	var dressing := (load("res://scenes/level4/cave_dressing.tscn") as PackedScene).instantiate()
	for mi in dressing.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		if m == null or not (mi as Node).get_parent().name == "Schalen":
			continue
		var faces := m.get_faces()
		var xf := (mi as MeshInstance3D).transform
		for i in range(0, faces.size(), 3):
			_shell_tris.append([xf * faces[i], xf * faces[i + 1], xf * faces[i + 2]])
	dressing.free()


func _ray_shell(origin: Vector3, dir: Vector3, length: float) -> Vector3:
	var best := Vector3.INF
	var best_d := length
	for tri in _shell_tris:
		var a: Vector3 = tri[0]
		if absf(a.z - origin.z) > 3.0 or absf(a.y - origin.y) > 3.0:
			continue
		var p = Geometry3D.ray_intersects_triangle(origin, dir, tri[0], tri[1], tri[2])
		if p != null:
			var d := origin.distance_to(p)
			if d < best_d:
				best_d = d
				best = p
	return best


func _own(node: Node) -> void:
	for child in node.get_children():
		child.owner = _root
		if child.scene_file_path == "":
			_own(child)
