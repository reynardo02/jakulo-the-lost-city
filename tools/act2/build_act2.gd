extends SceneTree
## Erzeugt die Platzhalter-Szenen und Level 4 bis 6 plus den Akt-Abschluss.
## Aufruf: godot --headless --path . -s res://tools/act2/build_act2.gd
## Level 4 bis 6 sind handbearbeitet (Licht in Level 4, Fels-Dressing).
## Ein normaler Lauf überschreibt sie nicht. Nur ACT2_REBUILD_LEVELS=1 schreibt sie neu
## und hängt das Dressing wieder ein. Das Felsmesh selbst kommt aus
## tools/act2/build_cave_shells.gd, nicht aus diesem Builder.
## Die Höhlen-Props in scenes/props/cave_*.tscn und stalagmites.tscn sind von Hand
## und dürfen hier nicht über _prop() laufen.

const STONE := Color(0.28, 0.26, 0.24)
const STONE_DARK := Color(0.16, 0.15, 0.14)
const DIRT := Color(0.24, 0.18, 0.12)
const SNOW := Color(0.82, 0.86, 0.9)
const ICE := Color(0.62, 0.78, 0.88, 0.85)
const WOOD := Color(0.35, 0.22, 0.12)
const WATER := Color(0.15, 0.35, 0.42, 0.72)


func _initialize() -> void:
	_build.call_deferred()


func _build() -> void:
	_prop("res://scenes/props/scorpion.tscn", "res://assets/animals/scorpion.glb", _capsule(0.16, 0.7, Color(0.28, 0.16, 0.08)), Vector3(90, 0, 0))
	_prop("res://scenes/props/cave_spider.tscn", "res://assets/animals/cave_spider.glb", _sphere(0.28, Color(0.08, 0.07, 0.07)), Vector3.ZERO)
	_prop("res://scenes/props/dynamite.tscn", "res://assets/props/dynamite.glb", _box_mesh(Vector3(0.12, 0.12, 0.22), Color(0.7, 0.12, 0.1)), Vector3.ZERO)
	_prop("res://scenes/props/ice_axe.tscn", "res://assets/props/ice_axe.glb", _box_mesh(Vector3(0.06, 0.7, 0.08), Color(0.55, 0.58, 0.62)), Vector3.ZERO)
	_prop("res://scenes/props/stalactites.tscn", "res://assets/props/stalactites.glb", _cone(0.35, 1.6, STONE), Vector3.ZERO)
	_prop("res://scenes/props/icicles.tscn", "res://assets/props/icicles.glb", _cone(0.22, 1.4, ICE), Vector3.ZERO)
	_prop("res://scenes/props/mine_cart.tscn", "res://assets/props/mine_cart.glb", _box_mesh(Vector3(0.7, 0.55, 1.2), WOOD), Vector3.ZERO)
	_save(_portal_gate(), "res://scenes/act2/portal_gate.tscn")
	if OS.get_environment("ACT2_REBUILD_LEVELS") == "1":
		_save(_level_4(), "res://scenes/level_4.tscn")
		_save(_level_5(), "res://scenes/level_5.tscn")
		_save(_level_6(), "res://scenes/level_6.tscn")
	else:
		print("act2: Level 4–6 nicht neu geschrieben (Licht und Fels-Dressing). ACT2_REBUILD_LEVELS=1 zum Neubau.")
	_save(_end(), "res://scenes/act2_end.tscn")
	print("act2: szenen geschrieben")
	quit()


# ---------- Hüllen ----------

func _level_root(node_name: String, script_path: String) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	root.set_script(load(script_path))
	return root


func _own_all(root: Node) -> void:
	for child in root.get_children():
		child.owner = root
		if child.scene_file_path == "":
			_own_all_from(child, root)


func _own_all_from(node: Node, root: Node) -> void:
	for child in node.get_children():
		# Kinder einer instanzierten Szene gehören ihr. Sonst packt Godot
		# Spieler, Krokodil und Brunnen komplett in die Leveldatei.
		if child.scene_file_path != "":
			child.owner = root
			continue
		child.owner = root
		_own_all_from(child, root)


func _save(root: Node, path: String) -> void:
	_own_all(root)
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err != OK:
		push_error("pack %s -> %s" % [path, err])
		return
	err = ResourceSaver.save(packed, path)
	print(path, " ", err)
	root.free()


func _mat(color: Color, rough: float = 0.9) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = rough
	if color.a < 0.99:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


func _add(parent: Node, node: Node) -> Node:
	parent.add_child(node)
	return node


func _static(parent: Node, node_name: String, pos: Vector3, surface: String = "stone") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	if surface != "":
		body.set_meta("footstep_surface", surface)
	parent.add_child(body)
	return body


func _shape_box(body: Node3D, size: Vector3, local_pos: Vector3, material: Material, local_rot := Vector3.ZERO) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = local_pos
	shape.rotation = local_rot
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	box_mesh.material = material
	mesh.mesh = box_mesh
	mesh.position = local_pos
	mesh.rotation = local_rot
	body.add_child(mesh)


func _corridor(parent: Node, node_name: String, z0: float, z1: float, x0: float, x1: float, floor_y: float, ceiling: float, surface: String, color: Color) -> void:
	var length := absf(z0 - z1)
	var width := x1 - x0
	var body := _static(parent, node_name, Vector3((x0 + x1) * 0.5, floor_y, (z0 + z1) * 0.5), surface)
	var floor_mat := _mat(color)
	var wall_mat := _mat(color.darkened(0.25))
	_shape_box(body, Vector3(width, 1.0, length), Vector3(0, -0.5, 0), floor_mat)
	_shape_box(body, Vector3(0.45, ceiling, length), Vector3(-width * 0.5, ceiling * 0.5, 0), wall_mat)
	_shape_box(body, Vector3(0.45, ceiling, length), Vector3(width * 0.5, ceiling * 0.5, 0), wall_mat)
	_shape_box(body, Vector3(width, 0.35, length), Vector3(0, ceiling, 0), wall_mat)


func _slab(parent: Node, node_name: String, center: Vector3, size: Vector3, surface: String, color: Color) -> StaticBody3D:
	var body := _static(parent, node_name, center, surface)
	_shape_box(body, size, Vector3.ZERO, _mat(color))
	return body


func _ramp(parent: Node, node_name: String, z_high: float, z_low: float, y_high: float, y_low: float, x0: float, x1: float, surface: String, color: Color) -> void:
	# z_high ist das höher gelegene, stärker negative Ende. Steigung unter 30 Grad halten.
	var run := absf(z_low - z_high)
	var rise := y_high - y_low
	var slope := sqrt(run * run + rise * rise)
	var body := _static(parent, node_name, Vector3((x0 + x1) * 0.5, (y_high + y_low) * 0.5, (z_high + z_low) * 0.5), surface)
	body.rotation.x = atan2(rise, run) if z_high < z_low else -atan2(rise, run)
	_shape_box(body, Vector3(x1 - x0, 0.45, slope), Vector3.ZERO, _mat(color))


func _env(parent: Node, bg: Color, ambient: float, fog: Color, sun_energy: float) -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = bg
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = bg
	environment.ambient_light_energy = ambient
	environment.fog_enabled = true
	environment.fog_light_color = fog
	environment.fog_density = 0.02
	environment.fog_aerial_perspective = 0.4
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.name = "Welt"
	world.environment = environment
	parent.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "Sonne"
	sun.light_energy = sun_energy
	sun.shadow_enabled = sun_energy > 0.2
	sun.rotation_degrees = Vector3(-42, 28, 0)
	parent.add_child(sun)


func _player(parent: Node, pos: Vector3) -> void:
	var player := (load("res://scenes/player.tscn") as PackedScene).instantiate()
	player.position = pos
	parent.add_child(player)


func _checkpoint(parent: Node, id: String, pos: Vector3) -> void:
	var node := (load("res://scenes/checkpoint.tscn") as PackedScene).instantiate()
	node.name = id
	node.position = pos
	node.set("checkpoint_id", id)
	node.set("show_marker", true)
	parent.add_child(node)


func _coin(parent: Node, pos: Vector3) -> void:
	var area := Area3D.new()
	area.name = "Muenze"
	area.position = pos
	area.set_script(load("res://scripts/simple_coin.gd"))
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.5
	shape.shape = sphere
	area.add_child(shape)
	var mesh := MeshInstance3D.new()
	var coin_mesh := CylinderMesh.new()
	coin_mesh.top_radius = 0.16
	coin_mesh.bottom_radius = 0.16
	coin_mesh.height = 0.04
	coin_mesh.material = _mat(Color(0.95, 0.75, 0.2), 0.35)
	mesh.mesh = coin_mesh
	mesh.rotation_degrees = Vector3(90, 0, 0)
	area.add_child(mesh)
	parent.add_child(area)


func _jewel(parent: Node, node_name: String, pos: Vector3, flag: String) -> void:
	var area := Area3D.new()
	area.name = node_name
	area.position = pos
	area.collision_layer = 0
	area.collision_mask = 2
	area.set_script(load("res://scripts/item_pickup.gd"))
	area.set("item_id", "jewel")
	area.set("amount", 1)
	area.set("message", "Juwel gefunden!")
	area.set("once", true)
	area.set("pickup_flag", flag)
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.7
	shape.shape = sphere
	area.add_child(shape)
	var mesh := MeshInstance3D.new()
	var gem := SphereMesh.new()
	gem.radius = 0.16
	gem.height = 0.32
	var material := _mat(Color(0.75, 0.05, 0.12), 0.2)
	material.emission_enabled = true
	material.emission = Color(0.8, 0.1, 0.15)
	gem.material = material
	mesh.mesh = gem
	area.add_child(mesh)
	parent.add_child(area)


func _pickup_prop(parent: Node, node_name: String, pos: Vector3, scene_path: String, item_id: String, message: String) -> void:
	var area := Area3D.new()
	area.name = node_name
	area.position = pos
	area.collision_layer = 0
	area.collision_mask = 2
	area.set_script(load("res://scripts/item_pickup.gd"))
	area.set("item_id", item_id)
	area.set("message", message)
	area.set("once", true)
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.8
	shape.shape = sphere
	area.add_child(shape)
	var visual := (load(scene_path) as PackedScene).instantiate()
	visual.position.y = 0.4
	area.add_child(visual)
	parent.add_child(area)


func _kill(parent: Node, node_name: String, pos: Vector3, size: Vector3) -> void:
	var area := Area3D.new()
	area.name = node_name
	area.position = pos
	area.collision_layer = 0
	area.collision_mask = 2
	area.set_script(load("res://scripts/kill_zone.gd"))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	area.add_child(shape)
	parent.add_child(area)


func _hint(parent: Node, pos: Vector3, text: String, action: String) -> void:
	var zone := (load("res://scenes/village/hint_zone.tscn") as PackedScene).instantiate()
	zone.position = pos
	zone.set("hint", text)
	zone.set("action", action)
	parent.add_child(zone)


func _area_box(parent: Node, node_name: String, pos: Vector3, size: Vector3, script_path: String) -> Area3D:
	var area := Area3D.new()
	area.name = node_name
	area.position = pos
	area.collision_layer = 0
	area.collision_mask = 2
	area.set_script(load(script_path))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	area.add_child(shape)
	parent.add_child(area)
	return area


func _character(parent: Node, node_name: String, pos: Vector3, glb: String, rot_deg: Vector3, height_m: float) -> Node3D:
	var holder := Node3D.new()
	holder.name = node_name
	holder.position = pos
	holder.rotation_degrees = rot_deg
	parent.add_child(holder)
	var packed := load(glb) as PackedScene
	if packed == null:
		var mesh := MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.28
		capsule.height = height_m
		capsule.material = _mat(Color(0.45, 0.32, 0.22))
		mesh.mesh = capsule
		mesh.position.y = height_m * 0.5
		holder.add_child(mesh)
		return holder
	var model := packed.instantiate()
	model.name = "Model"
	holder.add_child(model)
	var measured := 0.0
	for instance in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := (instance as MeshInstance3D).mesh
		if mesh:
			measured = maxf(measured, mesh.get_aabb().size.y * (instance as Node3D).scale.y)
	if measured > 0.05:
		var fit := height_m / measured
		model.scale = Vector3.ONE * fit
	return holder


# ---------- Platzhalter und Portal ----------

func _capsule(radius: float, height: float, color: Color) -> Mesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.material = _mat(color)
	return mesh


func _sphere(radius: float, color: Color) -> Mesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.material = _mat(color)
	return mesh


func _box_mesh(size: Vector3, color: Color) -> Mesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _mat(color)
	return mesh


func _cone(radius: float, height: float, color: Color) -> Mesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.02
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.material = _mat(color, 0.4)
	return mesh


func _prop(path: String, glb: String, mesh: Mesh, rot_deg: Vector3) -> void:
	var root := Node3D.new()
	root.name = path.get_file().get_basename()
	root.set_script(load("res://scripts/prop_mesh.gd"))
	root.set("glb_path", glb)
	var placeholder := Node3D.new()
	placeholder.name = "Placeholder"
	root.add_child(placeholder)
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.rotation_degrees = rot_deg
	placeholder.add_child(visual)
	_save(root, path)


func _portal_gate() -> Node3D:
	var root := Node3D.new()
	root.name = "PortalGate"
	root.set_script(load("res://scripts/magic_portal.gd"))
	var frame := _mat(Color(0.42, 0.4, 0.36))
	var body := StaticBody3D.new()
	body.name = "Collision"
	root.add_child(body)
	_shape_box(body, Vector3(0.7, 3.4, 0.8), Vector3(-1.35, 1.7, 0), frame)
	_shape_box(body, Vector3(0.7, 3.4, 0.8), Vector3(1.35, 1.7, 0), frame)
	_shape_box(body, Vector3(3.4, 0.7, 0.8), Vector3(0, 3.6, 0), frame)
	var void_mesh := MeshInstance3D.new()
	void_mesh.name = "Void"
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 3.0)
	var glow_mat := _mat(Color(0.2, 0.85, 0.8, 0.45), 0.2)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(0.3, 0.9, 0.85)
	quad.material = glow_mat
	void_mesh.mesh = quad
	void_mesh.position = Vector3(0, 1.8, 0)
	root.add_child(void_mesh)
	var glow := OmniLight3D.new()
	glow.name = "Glow"
	glow.position = Vector3(0, 1.8, 0)
	glow.light_color = Color(0.3, 0.95, 0.9)
	glow.light_energy = 0.6
	glow.omni_range = 4.5
	glow.shadow_enabled = false
	root.add_child(glow)
	var area := Area3D.new()
	area.name = "PortalArea"
	area.collision_layer = 0
	area.collision_mask = 2
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 2.8, 0.6)
	shape.shape = box
	shape.position = Vector3(0, 1.6, 0)
	area.add_child(shape)
	root.add_child(area)
	return root


func _end() -> Node:
	var root := Node.new()
	root.name = "Akt2Ende"
	root.set_script(load("res://scripts/act2_end.gd"))
	return root


# ---------- Level 4 ----------

func _level_4() -> Node3D:
	var root := _level_root("Level4", "res://scripts/level_4_flow.gd")
	_env(root, Color(0.03, 0.035, 0.04), 0.08, Color(0.02, 0.025, 0.03), 0.05)
	var music := Node.new()
	music.name = "MusikFilter"
	music.set_script(load("res://scripts/music_filter.gd"))
	music.set("cutoff_hz", 700.0)
	root.add_child(music)
	var torch := Node3D.new()
	torch.name = "SpielerFackel"
	torch.set_script(load("res://scripts/player_torch.gd"))
	# 7 m, flacher Abfall: der nächste Skorpion bleibt bei etwa 5 bis 6 m lesbar
	# Hell: 16 m, flacher Abfall (Pauls Wunsch, 13.12.2026: "noch heller")
	torch.set("range_m", 16.0)
	torch.set("energy", 8.0)
	torch.set("attenuation", 0.5)
	root.add_child(torch)
	_player(root, Vector3(0, 0.2, 4))
	_character(root, "Dorfbewohner", Vector3(2, 0, 2), "res://assets/village/villager.glb", Vector3(0, 180, 0), 1.7)
	var line := Node.new()
	line.name = "Begruessung"
	line.set_script(load("res://scripts/line_moment.gd"))
	line.set("once_flag", "l4_mouth_seen")
	line.set("speaker", "Dorfbewohner")
	line.set("line", "Hier, nimm meine Fackel. Sie geht nicht aus. Ich warte hier, unter der Erde kenne ich mich nicht aus.")
	root.add_child(line)
	_corridor(root, "Mund", 8, -14, -3, 3, 0, 4.0, "stone", DIRT)
	_checkpoint(root, "l4_mund", Vector3(0, 0, -8))
	_coin(root, Vector3(-1, 0.6, -6))
	_coin(root, Vector3(1, 0.6, -12))
	_hint(root, Vector3(0, 0, -4), "Dahinter wird es dunkel. Fackel an / aus: %s", "torch")
	_wall_torch(root, "FackelMund", Vector3(-1.6, 0, -4), true)
	# Lehre mit Übungsschacht
	_slab(root, "LehreVorne", Vector3(0, -0.5, -23.55), Vector3(4, 1, 18.9), "stone", STONE)
	_slab(root, "LehreHinten", Vector3(0, -0.5, -33.45), Vector3(4, 1, 5.1), "stone", STONE)
	_slab(root, "LehreLinks", Vector3(-1.55, -0.5, -32), Vector3(0.9, 1, 2.2), "stone", STONE)
	_slab(root, "LehreRechts", Vector3(1.55, -0.5, -32), Vector3(0.9, 1, 2.2), "stone", STONE)
	_walls_along(root, "LehreWaende", -14, -36, -2, 2, 0, 3.4)
	_shaft(root, "SchachtUebung", Vector3(0, 0, -32), -6)
	_slab(root, "SchachtBoden", Vector3(0, -6.5, -32), Vector3(6, 1, 6), "stone", STONE_DARK)
	for i in 4:
		_slab(root, "Stufe%d" % i, Vector3(1.6, -6 + (i + 1) * 1.15, -30.6), Vector3(1.2, 0.3, 1.0), "stone", STONE)
	var vine := Node3D.new()
	vine.name = "LianeUebung"
	vine.position = Vector3(2.2, 3.2, -32)
	vine.set_script(load("res://scripts/vine.gd"))
	vine.set("length", 8.0)
	root.add_child(vine)
	_checkpoint(root, "l4_tropf", Vector3(0, 0, -36))
	_corridor(root, "Quelle", -36, -52, -8, 8, 0, 6.0, "stone", STONE)
	var well := (load("res://scenes/brunnen.tscn") as PackedScene).instantiate()
	well.name = "Brunnen"
	well.position = Vector3(6, 0, -46)
	root.add_child(well)
	_jewel(root, "Juwel1", Vector3(-7, 0.5, -48), "jewel_l4_1")
	var note := _area_box(root, "NotizHoehle", Vector3(0, 1, -44), Vector3(4, 2, 3), "res://scripts/note_trigger.gd")
	note.set("note_id", "cave")
	_coin(root, Vector3(2, 0.6, -42))
	_stalactite(root, Vector3(-3, 5.2, -48))
	_scorpion(root, "SkorpionQuelle", Vector3(-3, 0.2, -50))
	_hint(root, Vector3(0, 0, -37), "Große Skorpione kriechen auf dich zu. Schieß sie mit der Schlinge ab: %s", "sling")
	# Dunkelgang
	_corridor(root, "Dunkelgang", -52, -78, -1.75, 1.75, 0, 3.2, "stone", STONE_DARK)
	_wall_torch(root, "FackelDunkel1", Vector3(-1.4, 0, -60), true)
	_wall_torch(root, "FackelDunkel2", Vector3(1.4, 0, -72), true)
	# Höchstens drei große Skorpione: Quelle, Dunkelgang, Untere Sohle
	_scorpion(root, "SkorpionDunkel", Vector3(0, 0.2, -72))
	# Pflichtschacht
	_slab(root, "VorSchacht", Vector3(0, -0.5, -80.4), Vector3(4, 1, 4.8), "stone", STONE)
	_slab(root, "NachSchacht", Vector3(0, -0.5, -86.6), Vector3(4, 1, 2.8), "stone", STONE)
	_walls_along(root, "SchachtWaendeOben", -78, -90, -2, 2, 0, 3.4)
	# Ausgang nach -z: unten 3.2 m offen (Höhe der Unteren Sohle), sonst wäre der Schacht ein
	# geschlossener Kasten ohne Boden und der Spieler fiele bis in den Abgrund.
	_shaft(root, "SchachtPflicht", Vector3(0, 0, -84), -6, 3.2)
	# Fels-Material (triplanar, Weltkoordinaten): passt zu den Schalen aus build_cave_shells.gd
	var rock: Material = load("res://assets/cave/cave_rock.tres")
	var floor_body := _static(root, "SchachtPflichtBoden", Vector3(0, -6.5, -84.4))
	_shape_box(floor_body, Vector3(4, 1, 3.4), Vector3.ZERO, rock)
	var cheeks := _static(root, "SchachtPflichtWangen", Vector3(0, -6, -85.6), "")
	_shape_box(cheeks, Vector3(0.9, 3.2, 1.0), Vector3(-1.55, 1.6, 0), rock)
	_shape_box(cheeks, Vector3(0.9, 3.2, 1.0), Vector3(1.55, 1.6, 0), rock)
	_slab(root, "Geruell", Vector3(0, 1.4, -89), Vector3(4.2, 2.8, 1.4), "", STONE_DARK)
	_corridor(root, "UntereSohle", -86, -108, -2, 2, -6, 3.2, "water", Color(0.2, 0.18, 0.16))
	_wet_stone(root.get_node("UntereSohle"))
	_checkpoint(root, "l4_untere", Vector3(0, -6, -86))
	_scorpion(root, "SkorpionUnten", Vector3(0, -5.8, -104))
	_jewel(root, "Juwel2", Vector3(2.2, -4.6, -98), "jewel_l4_2")
	_kill(root, "Riss", Vector3(-4.2, -12, -100), Vector3(1.6, 6, 16))
	_ramp(root, "Rampe", -120, -108, 0, -6, -2, 2, "stone", STONE)
	_corridor(root, "Stollenmund", -120, -134, -6, 6, 0, 5.0, "stone", STONE)
	_checkpoint(root, "l4_stollen", Vector3(0, 0, -124))
	_jewel(root, "Juwel3", Vector3(5, 0.6, -126), "jewel_l4_3")
	var crate_note := _area_box(root, "NotizStollen", Vector3(-3, 1, -128), Vector3(2, 2, 2), "res://scripts/note_trigger.gd")
	crate_note.set("note_id", "mine")
	_coin(root, Vector3(0, 0.6, -122))
	_coin(root, Vector3(-2, 0.6, -20))
	_coin(root, Vector3(0, -5.4, -92))
	_coin(root, Vector3(1, -5.4, -108))
	# Dasselbe Portal wie in Level 1–3 (Stollen ist dafür 6,5 m hoch).
	_portal(root, Vector3(0, 0, -131), "res://scenes/level_5.tscn", "res://scenes/ruins/magic_portal.tscn", Vector3(1.15, 1.15, 1.15))
	# Brennende Wandfackeln entlang des Wegs (Pauls Wunsch: Level heller)
	for torch_spec in [["FackelLehre", Vector3(-1.5, 0, -27)], ["FackelQuelle1", Vector3(-7.5, 0, -40)],
			["FackelQuelle2", Vector3(7.5, 0, -50)], ["FackelVorSchacht", Vector3(1.6, 0, -79)],
			["FackelUnten1", Vector3(-1.6, -6, -92)], ["FackelUnten2", Vector3(1.6, -6, -102)],
			["FackelStollen1", Vector3(-5.5, 0, -122)], ["FackelStollen2", Vector3(5.5, 0, -130)]]:
		_wall_torch(root, torch_spec[0], torch_spec[1], true)
	# Stirnwände: wo ein breiter Raum an einen schmaleren Gang stößt, war der Rand offen
	# und man (oder ein Skorpion) fiel neben dem Gang in den Abgrund.
	var ends := _static(root, "Stirnwaende", Vector3.ZERO)
	var end_mat: Material = load("res://assets/cave/cave_rock.tres")
	_shape_box(ends, Vector3(6.45, 4, 0.4), Vector3(0, 2, 8.2), end_mat)
	_shape_box(ends, Vector3(1.2, 4, 0.4), Vector3(-2.6, 2, -14.2), end_mat)
	_shape_box(ends, Vector3(1.2, 4, 0.4), Vector3(2.6, 2, -14.2), end_mat)
	_shape_box(ends, Vector3(6.2, 6, 0.4), Vector3(-5.1, 3, -35.8), end_mat)
	_shape_box(ends, Vector3(6.2, 6, 0.4), Vector3(5.1, 3, -35.8), end_mat)
	_shape_box(ends, Vector3(6.45, 6, 0.4), Vector3(-4.975, 3, -52.2), end_mat)
	_shape_box(ends, Vector3(6.45, 6, 0.4), Vector3(4.975, 3, -52.2), end_mat)
	_shape_box(ends, Vector3(4.2, 5, 0.4), Vector3(-4.1, 2.5, -119.8), end_mat)
	_shape_box(ends, Vector3(4.2, 5, 0.4), Vector3(4.1, 2.5, -119.8), end_mat)
	_shape_box(ends, Vector3(12.4, 5, 0.4), Vector3(0, 2.5, -134.2), end_mat)
	_kill(root, "Abgrund", Vector3(0, -24, -60), Vector3(40, 2, 180))
	_cave_mood(root)
	_dressing(root, "res://scenes/level4/cave_dressing.tscn", "FelsDressing")
	return root


## Level 4: dunkle Höhle. Kühles, schwaches Ambient und dunkler Nebel, damit hinter dem
## Fackelschein nur Silhouetten bleiben. Glow für die Flammen, Volumen-Nebel und
## Bildschirmspiegelung nur als Zugabe auf "Hoch" (GameSettings schaltet beide auf "Niedrig" ab).
## Auf "Niedrig" tragen Ambient und Nebelfarbe allein, deshalb nicht dunkler ziehen.
func _cave_mood(root: Node3D) -> void:
	var environment: Environment = (root.get_node("Welt") as WorldEnvironment).environment
	environment.background_color = Color(0.012, 0.014, 0.018)
	environment.ambient_light_color = Color(0.12, 0.11, 0.1)
	environment.ambient_light_energy = 0.45
	environment.fog_light_color = Color(0.05, 0.05, 0.055)
	environment.fog_density = 0.025
	environment.fog_aerial_perspective = 0.0
	environment.glow_enabled = true
	environment.glow_intensity = 0.6
	environment.glow_bloom = 0.04
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	environment.glow_hdr_threshold = 0.9
	environment.volumetric_fog_enabled = true
	environment.volumetric_fog_density = 0.008
	environment.volumetric_fog_albedo = Color(0.4, 0.38, 0.36)
	environment.volumetric_fog_length = 24.0
	environment.ssr_enabled = true
	environment.ssr_max_steps = 48
	environment.ssr_fade_in = 0.3
	environment.ssr_fade_out = 1.5
	# Wandfackel-Flammen über die Glow-Schwelle heben. Die Omnis bleiben ohne Schatten.
	for node in root.get_children():
		if node.get_script() == load("res://scripts/wall_torch.gd"):
			var flame := node.get_node("Flame") as MeshInstance3D
			(flame.mesh.material as StandardMaterial3D).emission_energy_multiplier = 4.0


## Nasser Stein: dunkler und glatt, damit Fackellicht Glanzlichter wirft.
## Erstes Mesh ist der Boden, die übrigen teilen sich das Wandmaterial.
func _wet_stone(body: Node3D) -> void:
	var meshes := body.find_children("*", "MeshInstance3D", false, false)
	var floor_mat := (meshes[0] as MeshInstance3D).mesh.material as StandardMaterial3D
	floor_mat.albedo_color = Color(0.11, 0.1, 0.09)
	floor_mat.metallic_specular = 0.9
	floor_mat.roughness = 0.08
	var wall_mat := (meshes[1] as MeshInstance3D).mesh.material as StandardMaterial3D
	wall_mat.albedo_color = Color(0.1, 0.095, 0.09)
	wall_mat.metallic_specular = 0.6
	wall_mat.roughness = 0.45


func _walls_along(parent: Node, node_name: String, z0: float, z1: float, x0: float, x1: float, floor_y: float, ceiling: float) -> void:
	var length := absf(z0 - z1)
	var body := _static(parent, node_name, Vector3(0, floor_y, (z0 + z1) * 0.5), "")
	var wall := _mat(STONE.darkened(0.2))
	_shape_box(body, Vector3(0.4, ceiling, length), Vector3(x0, ceiling * 0.5, 0), wall)
	_shape_box(body, Vector3(0.4, ceiling, length), Vector3(x1, ceiling * 0.5, 0), wall)
	_shape_box(body, Vector3(x1 - x0, 0.3, length), Vector3(0, ceiling, 0), wall)


## exit_height > 0 lässt die Wand nach -z unten so hoch offen (Durchgang zur unteren Ebene).
func _shaft(parent: Node, node_name: String, hole: Vector3, landing_y: float, exit_height := 0.0) -> void:
	var body := _static(parent, node_name, hole, "")
	var wall := _mat(STONE_DARK)
	var depth := hole.y - landing_y
	_shape_box(body, Vector3(0.3, depth, 2.6), Vector3(-1.25, -depth * 0.5, 0), wall)
	_shape_box(body, Vector3(0.3, depth, 2.6), Vector3(1.25, -depth * 0.5, 0), wall)
	var back := depth - exit_height
	_shape_box(body, Vector3(2.6, back, 0.3), Vector3(0, -back * 0.5, -1.25), wall)
	_shape_box(body, Vector3(2.6, depth, 0.3), Vector3(0, -depth * 0.5, 1.25), wall)
	var area := Area3D.new()
	area.name = "Landung"
	area.position = Vector3(0, landing_y - hole.y + 0.4, 0)
	area.collision_layer = 0
	area.collision_mask = 2
	area.set_script(load("res://scripts/drop_shaft.gd"))
	area.set("damage", 0)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 0.8, 2.0)
	shape.shape = box
	area.add_child(shape)
	body.add_child(area)


func _wall_torch(parent: Node, node_name: String, pos: Vector3, starts_lit: bool) -> void:
	var node := Node3D.new()
	node.name = node_name
	node.position = pos
	node.set_script(load("res://scripts/wall_torch.gd"))
	node.set("starts_lit", starts_lit)
	var area := Area3D.new()
	area.name = "Area"
	area.collision_layer = 0
	area.collision_mask = 2
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.4
	shape.shape = sphere
	shape.position = Vector3(0, 1.2, 0)
	area.add_child(shape)
	node.add_child(area)
	var flame := MeshInstance3D.new()
	flame.name = "Flame"
	var mesh := SphereMesh.new()
	mesh.radius = 0.12
	mesh.height = 0.24
	var material := _mat(Color(1, 0.55, 0.15), 0.3)
	material.emission_enabled = true
	material.emission = Color(1, 0.45, 0.1)
	mesh.material = material
	flame.mesh = mesh
	flame.position = Vector3(0, 1.45, 0)
	node.add_child(flame)
	var stick := (load("res://assets/props/torch.glb") as PackedScene)
	if stick:
		var model := stick.instantiate()
		model.name = "Modell"
		model.position = Vector3(0, 1.0, 0)
		model.scale = Vector3(0.35, 0.35, 0.35)
		node.add_child(model)
	parent.add_child(node)


func _spider(parent: Node, node_name: String, pos: Vector3) -> void:
	var node := Node3D.new()
	node.name = node_name
	node.position = pos
	node.set_script(load("res://scripts/ceiling_drop.gd"))
	var model := (load("res://scenes/props/cave_spider.tscn") as PackedScene).instantiate()
	model.name = "Model"
	node.add_child(model)
	var area := Area3D.new()
	area.name = "Area"
	area.collision_layer = 0
	area.collision_mask = 2
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.2
	cyl.height = 3.0
	shape.shape = cyl
	shape.position = Vector3(0, -1.2, 0)
	area.add_child(shape)
	node.add_child(area)
	parent.add_child(node)


## Großer Skorpion (giant_scorpion.gd, 4-fach): kriecht auf den Spieler zu, ein Schlingentreffer erledigt ihn.
func _scorpion(parent: Node, node_name: String, pos: Vector3) -> void:
	var body := CharacterBody3D.new()
	body.name = node_name
	body.position = pos
	body.set_script(load("res://scripts/giant_scorpion.gd"))
	var shape := CollisionShape3D.new()
	shape.name = "Form"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.8
	capsule.height = 2.8
	shape.shape = capsule
	shape.rotation_degrees = Vector3(90, 0, 0)
	shape.position.y = 0.8
	body.add_child(shape)
	var model := (load("res://scenes/props/scorpion.tscn") as PackedScene).instantiate()
	model.name = "Model"
	model.position.y = 0.45
	model.scale = Vector3.ONE * 4.0
	body.add_child(model)
	parent.add_child(body)


func _stalactite(parent: Node, pos: Vector3) -> void:
	var node := (load("res://scenes/props/stalactites.tscn") as PackedScene).instantiate()
	node.position = pos
	parent.add_child(node)


func _dressing(parent: Node, path: String, node_name: String) -> void:
	if not ResourceLoader.exists(path):
		push_warning("Dressing fehlt, Lauf von build_cave_shells.gd: " + path)
		return
	var node := (load(path) as PackedScene).instantiate()
	node.name = node_name
	parent.add_child(node)


func _portal(parent: Node, pos: Vector3, next_scene: String, scene_path := "res://scenes/act2/portal_gate.tscn", scale := Vector3.ONE) -> void:
	var gate := (load(scene_path) as PackedScene).instantiate()
	gate.name = "MagicPortal"
	gate.position = pos
	gate.scale = scale
	gate.set("next_scene", next_scene)
	parent.add_child(gate)


# ---------- Level 5 ----------

func _level_5() -> Node3D:
	var root := _level_root("Level5", "res://scripts/level_5_flow.gd")
	root.set("captain", NodePath("Kapitaen"))
	root.set("freed_spot", NodePath("KapitaenFrei"))
	root.set("rival_site", NodePath("StelleRivale"))
	_env(root, Color(0.08, 0.07, 0.06), 0.12, Color(0.1, 0.08, 0.06), 0.15)
	var music := Node.new()
	music.name = "MusikFilter"
	music.set_script(load("res://scripts/music_filter.gd"))
	music.set("cutoff_hz", 1600.0)
	root.add_child(music)
	var torch := Node3D.new()
	torch.name = "SpielerFackel"
	torch.set_script(load("res://scripts/player_torch.gd"))
	root.add_child(torch)
	var dialog := CanvasLayer.new()
	dialog.name = "Entscheidung"
	dialog.set_script(load("res://scripts/choice_dialog.gd"))
	dialog.add_to_group("choice_dialog")
	root.add_child(dialog)
	_player(root, Vector3(0, 0.2, 4))
	_corridor(root, "Einfahrt", 8, -16, -2.5, 2.5, 0, 2.6, "wood", WOOD)
	_checkpoint(root, "l5_einfahrt", Vector3(0, 0, -6))
	var mine_note := _area_box(root, "NotizMine", Vector3(0, 1, -8), Vector3(3, 2, 2), "res://scripts/note_trigger.gd")
	mine_note.set("note_id", "mine")
	var cart := (load("res://scenes/props/mine_cart.tscn") as PackedScene).instantiate()
	cart.name = "Hunt"
	cart.position = Vector3(1.6, 0, -10)
	root.add_child(cart)
	_coin(root, Vector3(-1, 0.5, -4))
	_coin(root, Vector3(0, 0.5, -14))
	# Kreuzung
	_corridor(root, "Kreuzung", -16, -30, -12, 6, 0, 3.0, "stone", STONE)
	_checkpoint(root, "l5_wahl", Vector3(0, 0, -18))
	_pickup_prop(root, "Dynamit", Vector3(0, 0.9, -22), "res://scenes/props/dynamite.tscn", "dynamite", "Dynamit. Eine Ladung.")
	_character(root, "Kapitaen", Vector3(-8, 0.3, -24), "res://assets/prolog/captain.glb", Vector3(80, 20, 0), 1.8)
	var spot := Marker3D.new()
	spot.name = "KapitaenFrei"
	spot.position = Vector3(-6, 0, -22)
	root.add_child(spot)
	_blast(root, "StelleRivale", Vector3(-13, 1, -25), "rival", "rival_rescued", Vector3(-13, 1.3, -26.2), "Die Ladung befreit den Kapitän. Der kurze Durchbruch bleibt zu.", Vector3(6.6, 2.6, 1.2), Vector3(12, 0, 0))
	_blast(root, "StelleAbkuerzung", Vector3(0, 1, -27), "shortcut", "rival_abandoned", Vector3(0, 1.3, -28.6), "Die Ladung öffnet den kurzen Gang. Der Kapitän bleibt unter den Balken.", Vector3(4.2, 2.6, 1.2), Vector3(6, 0, 0))
	# Abkürzung
	_corridor(root, "Abkuerzung", -30, -62, -2, 2, 0, 2.6, "stone", STONE)
	_loose_rock(root, Vector3(1.3, 2.4, -44))
	var cold := _area_box(root, "KalteZeile", Vector3(0, 1, -48), Vector3(2, 2, 2), "res://scripts/note_trigger.gd")
	cold.set("note_id", "rival_left_note")
	_coin(root, Vector3(0, 0.5, -40))
	_coin(root, Vector3(0, 0.5, -56))
	# Querschlag
	_ramp(root, "RampeRunter", -26, -34, 0, -4, -16, -10, "stone", STONE)
	_slab(root, "QuerschlagVorne", Vector3(-14, -4.5, -38.5), Vector3(8, 1, 9), "stone", STONE)
	_slab(root, "QuerschlagHinten", Vector3(-14, -4.5, -53.5), Vector3(8, 1, 5), "stone", STONE)
	var well := (load("res://scenes/brunnen.tscn") as PackedScene).instantiate()
	well.name = "Brunnen"
	well.position = Vector3(-12, -4, -36)
	root.add_child(well)
	_checkpoint(root, "l5_sumpf", Vector3(-14, -4, -38))
	_lever(root, Vector3(-16, -4, -40))
	_plank(root, Vector3(-14, -4.09, -43))
	_slab(root, "RinneBoden", Vector3(-14, -5.6, -47), Vector3(4.2, 0.4, 8), "water", STONE_DARK)
	var water := MeshInstance3D.new()
	water.name = "Wasser"
	var plane := BoxMesh.new()
	plane.size = Vector3(3.6, 0.08, 7.5)
	var water_mat := _mat(WATER, 0.15)
	plane.material = water_mat
	water.mesh = plane
	water.position = Vector3(-14, -4.7, -47)
	root.add_child(water)
	_kill(root, "Rinne", Vector3(-14, -5.3, -47), Vector3(3.2, 0.5, 7))
	var croc := (load("res://scenes/animals/crocodile.tscn") as PackedScene).instantiate()
	croc.name = "Krokodil"
	croc.position = Vector3(-14, -4.55, -47)
	croc.set("warning_time", 0.9)
	croc.set("open_time", 0.7)
	croc.set("snap_interval", 0.0)
	root.add_child(croc)
	_jewel(root, "Juwel1", Vector3(-16.2, -4.4, -49), "jewel_l5_1")
	_ramp(root, "RampeRauf", -62, -56, 0, -4, -10, -4, "stone", STONE)
	_jewel(root, "Juwel2", Vector3(-8, -2, -59), "jewel_l5_2")
	_corridor(root, "Ausgang", -62, -78, -4, 4, 0, 3.0, "stone", STONE)
	_checkpoint(root, "l5_ausgang", Vector3(0, 0, -66))
	_wall_torch(root, "FackelAusgang", Vector3(-1.5, 0, -70), true)
	_portal(root, Vector3(0, 0, -74), "res://scenes/level_6.tscn")
	_coin(root, Vector3(-14, -3.5, -42))
	_coin(root, Vector3(-12, -3.5, -54))
	_kill(root, "Abgrund", Vector3(0, -20, -40), Vector3(50, 2, 120))
	_dressing(root, "res://scenes/level5/mine_dressing.tscn", "FelsDressing")
	# Holzrahmen und Lampen (Issue #10): tools/act2/build_mine_timber.gd
	_dressing(root, "res://scenes/level5/mine_timber.tscn", "Stollenausbau")
	return root


func _blast(parent: Node, node_name: String, pos: Vector3, site_id: String, flag: String, rubble_pos: Vector3, prompt: String, rubble_size: Vector3, slide: Vector3) -> void:
	var rubble := AnimatableBody3D.new()
	rubble.name = node_name + "Geruell"
	rubble.position = rubble_pos
	rubble.set_script(load("res://scripts/moving_part.gd"))
	rubble.set("end_offset", slide)
	rubble.set("duration", 0.7)
	rubble.set("bounce", false)
	_shape_box(rubble, rubble_size, Vector3.ZERO, _mat(STONE_DARK))
	parent.add_child(rubble)
	var site := Node3D.new()
	site.name = node_name
	site.position = pos
	site.set_script(load("res://scripts/blast_site.gd"))
	site.set("site_id", site_id)
	site.set("flag_name", flag)
	site.set("prompt", prompt)
	site.set("rubble", NodePath("../" + rubble.name))
	var area := Area3D.new()
	area.name = "Area"
	area.collision_layer = 0
	area.collision_mask = 2
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.8
	shape.shape = sphere
	area.add_child(shape)
	site.add_child(area)
	parent.add_child(site)


func _loose_rock(parent: Node, pos: Vector3) -> void:
	var node := Node3D.new()
	node.name = "Lose"
	node.position = pos
	node.set_script(load("res://scripts/ceiling_drop.gd"))
	node.set("stays_down", true)
	node.set("note_id", "")
	node.set("drop_distance", 2.0)
	node.set("side_offset", Vector3(1.6, 0, 0))
	var model := MeshInstance3D.new()
	model.name = "Model"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.7, 0.5, 0.6)
	mesh.material = _mat(STONE)
	model.mesh = mesh
	node.add_child(model)
	var area := Area3D.new()
	area.name = "Area"
	area.collision_layer = 0
	area.collision_mask = 2
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.9
	cyl.height = 2.4
	shape.shape = cyl
	shape.position.y = -1.0
	area.add_child(shape)
	node.add_child(area)
	parent.add_child(node)


func _lever(parent: Node, pos: Vector3) -> void:
	var node := Node3D.new()
	node.name = "Hebel"
	node.position = pos
	node.set_script(load("res://scripts/lever.gd"))
	var area := Area3D.new()
	area.name = "Area"
	area.collision_layer = 0
	area.collision_mask = 2
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.5
	shape.shape = sphere
	area.add_child(shape)
	node.add_child(area)
	var packed := load("res://assets/props/lever.glb") as PackedScene
	var model: Node3D
	if packed:
		model = packed.instantiate()
	else:
		model = MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.12, 0.8, 0.12)
		(model as MeshInstance3D).mesh = mesh
	model.name = "Model"
	model.position.y = 0.6
	node.add_child(model)
	parent.add_child(node)
	# Der Hebel klappt den Steg. Verbindung über ein kleines Skript am Hebel-Signal
	# macht der Builder, indem der Steg moving_part ist und ein Koppler dazwischen sitzt.
	var link := Node.new()
	link.name = "StegKoppler"
	link.set_script(load("res://scripts/lever_link.gd"))
	link.set("source", NodePath("../Hebel"))
	link.set("target", NodePath("../Steg"))
	parent.add_child(link)


func _plank(parent: Node, pos: Vector3) -> void:
	var body := AnimatableBody3D.new()
	body.name = "Steg"
	body.position = pos
	body.rotation_degrees = Vector3(70, 0, 0)
	body.set_script(load("res://scripts/moving_part.gd"))
	body.set("end_rotation_deg", Vector3(-70, 0, 0))
	body.set("duration", 0.8)
	body.set("bounce", false)
	body.set_meta("footstep_surface", "wood")
	# Mesh sitzt zur Lücke hin (−Z), der Drehpunkt bleibt am diesseitigen Ufer.
	_shape_box(body, Vector3(1.5, 0.18, 8.2), Vector3(0, 0, -4.1), _mat(WOOD))
	parent.add_child(body)


# ---------- Level 6 ----------

func _level_6() -> Node3D:
	var root := _level_root("Level6", "res://scripts/level_6_flow.gd")
	root.set("villager", NodePath("Dorfbewohner"))
	root.set("captain", NodePath("Kapitaen"))
	_env(root, Color(0.62, 0.72, 0.82), 0.45, Color(0.75, 0.82, 0.9), 0.85)
	var music := Node.new()
	music.name = "MusikFilter"
	music.set_script(load("res://scripts/music_filter.gd"))
	music.set("enabled_on_ready", false)
	root.add_child(music)
	_player(root, Vector3(0, 0.2, 4))
	_open_band(root, "SchneeUnten", 8, 2, -3, 3, 0.0, SNOW)
	_open_band(root, "SchneeMitte", -6, -16, -3, 3, 1.0, SNOW)
	_open_band(root, "SchneeOben", -16, -26, -3, 3, 2.0, SNOW)
	_ramp(root, "Anstieg1", -6, 2, 1.0, 0.0, -3, 3, "stone", SNOW)
	_ramp(root, "Anstieg2", -16, -8, 2.0, 1.0, -3, 3, "stone", SNOW)
	_pickup_prop(root, "Eispickel", Vector3(0, 0.5, -3), "res://scenes/props/ice_axe.tscn", "ice_axe", "Eispickel aufgenommen.")
	_checkpoint(root, "l6_axt", Vector3(0, 1, -12))
	var wind1 := _area_box(root, "Wind1", Vector3(0, 2.5, -17), Vector3(5, 3, 4), "res://scripts/wind_gust.gd")
	wind1.set("push", Vector3(5, 0, 0))
	_slab(root, "Windfels1", Vector3(3.2, 2.2, -17), Vector3(0.8, 2.2, 5), "", STONE)
	_coin(root, Vector3(-1, 1.4, -10))
	_coin(root, Vector3(1, 2.4, -20))
	_open_band(root, "VorWand1", -26, -34, -3, 3, 2.0, SNOW)
	_ice_wall(root, "Wand1", Vector3(0, 2, -28), 3.0, 3, Vector3(0, 5.05, -31))
	_open_band(root, "Plateau1", -30, -42, -4, 4, 5.0, SNOW)
	_jewel(root, "Juwel1", Vector3(3, 5.4, -32), "jewel_l6_1")
	_checkpoint(root, "l6_wand1", Vector3(0, 5, -33))
	_ramp(root, "ZumGrat", -46, -40, 6.5, 5.0, -2, 2, "stone", SNOW)
	var wind2 := _area_box(root, "Wind2", Vector3(0, 7, -43), Vector3(4, 3, 6), "res://scripts/wind_gust.gd")
	wind2.set("push", Vector3(7, 0, 0))
	_slab(root, "Windfels2", Vector3(2.6, 6.4, -43), Vector3(0.7, 2.4, 6), "", STONE)
	_ice_bridge(root)
	_slab(root, "Schneebrett", Vector3(0, 1.8, -52), Vector3(6, 0.4, 10), "stone", SNOW)
	_ramp(root, "ZurueckVomEis", -46, -52, 6.5, 2.0, 2.2, 3.4, "stone", SNOW)
	_jewel(root, "Juwel2", Vector3(0, 2.3, -52), "jewel_l6_2")
	var vine := Node3D.new()
	vine.name = "LianeBrett"
	vine.position = Vector3(2, 6.2, -52)
	vine.set_script(load("res://scripts/vine.gd"))
	vine.set("length", 4.5)
	root.add_child(vine)
	_open_band(root, "NachBruecke", -56, -68, -2.2, 2.2, 6.5, SNOW)
	_ramp(root, "ZumPass", -68, -58, 8.0, 6.5, -2, 2, "stone", SNOW)
	_checkpoint(root, "l6_grat", Vector3(0, 7, -64))
	var well := (load("res://scenes/brunnen.tscn") as PackedScene).instantiate()
	well.name = "Brunnen"
	well.position = Vector3(-5, 7, -66)
	root.add_child(well)
	_slab(root, "Nische", Vector3(-5, 8.2, -66), Vector3(3.5, 2.6, 0.4), "", STONE)
	_ice_wall(root, "Wand2", Vector3(0, 8, -70), 4.2, 4, Vector3(0, 12.25, -74))
	_open_band(root, "NachWand2", -74, -88, -4, 4, 12.2, SNOW)
	_checkpoint(root, "l6_wand2", Vector3(0, 12.2, -84))
	_open_band(root, "Aussicht", -88, -110, -8, 8, 12.2, SNOW)
	_character(root, "Dorfbewohner", Vector3(2, 12.2, -96), "res://assets/village/villager.glb", Vector3(0, 160, 0), 1.7)
	_character(root, "Kapitaen", Vector3(-2, 12.2, -96), "res://assets/prolog/captain.glb", Vector3(0, 200, 0), 1.8)
	var vista := _area_box(root, "AussichtTrigger", Vector3(0, 13.2, -94), Vector3(8, 3, 3), "res://scripts/line_moment.gd")
	vista.set("once_flag", "l6_vista_seen")
	vista.set("note_id", "lost_city_glimpse")
	vista.set("line", "Im Tal stehen die Tore. Das ist die verlorene Stadt.")
	_city_silhouette(root)
	_ice_wall(root, "WandJuwel", Vector3(8, 12.2, -92), 2.5, 3, Vector3(8, 14.75, -94))
	_jewel(root, "Juwel3", Vector3(8, 15.0, -95), "jewel_l6_3")
	_coin(root, Vector3(0, 5.4, -36))
	_coin(root, Vector3(0, 6.9, -60))
	_coin(root, Vector3(0, 12.6, -100))
	_portal(root, Vector3(0, 12.2, -104), "res://scenes/act2_end.tscn")
	var icicle := (load("res://scenes/props/icicles.tscn") as PackedScene).instantiate()
	icicle.position = Vector3(-2, 16, -90)
	root.add_child(icicle)
	_kill(root, "Abgrund", Vector3(0, -8, -50), Vector3(40, 2, 140))
	_dressing(root, "res://scenes/level6/pass_dressing.tscn", "FelsDressing")
	return root


func _open_band(parent: Node, node_name: String, z0: float, z1: float, x0: float, x1: float, floor_y: float, color: Color) -> void:
	var length := absf(z0 - z1)
	var width := x1 - x0
	var body := _static(parent, node_name, Vector3((x0 + x1) * 0.5, floor_y - 0.25, (z0 + z1) * 0.5), "stone")
	_shape_box(body, Vector3(width, 0.5, length), Vector3.ZERO, _mat(color))
	# Niedrige Kante, damit der Wind gegen Fels drückt und ein normaler Schritt nicht fällt.
	var curb := _mat(color.darkened(0.15))
	_shape_box(body, Vector3(0.35, 0.4, length), Vector3(-width * 0.5, 0.4, 0), curb)
	_shape_box(body, Vector3(0.35, 0.4, length), Vector3(width * 0.5, 0.4, 0), curb)


func _ice_wall(parent: Node, node_name: String, pos: Vector3, height: float, grips: int, top: Vector3) -> void:
	var node := Node3D.new()
	node.name = node_name
	node.position = pos
	node.set_script(load("res://scripts/ice_wall.gd"))
	var area := Area3D.new()
	area.name = "Area"
	area.collision_layer = 0
	area.collision_mask = 2
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.2, 2.2, 2.2)
	shape.shape = box
	shape.position = Vector3(0, 1.0, 1.2)
	area.add_child(shape)
	node.add_child(area)
	var wall := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(3.0, height, 0.45)
	mesh.material = _mat(ICE, 0.15)
	wall.mesh = mesh
	wall.position = Vector3(0, height * 0.5, 0)
	node.add_child(wall)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var col_box := BoxShape3D.new()
	col_box.size = mesh.size
	col.shape = col_box
	col.position = wall.position
	body.add_child(col)
	node.add_child(body)
	var paths: Array[NodePath] = []
	for i in grips:
		var mark := Marker3D.new()
		mark.name = "Griff%d" % (i + 1)
		var t := float(i + 1) / float(grips)
		if i == grips - 1:
			mark.position = top - pos
		else:
			mark.position = Vector3(0, height * t, 0.35)
		node.add_child(mark)
		paths.append(NodePath(String(mark.name)))
	node.set("holds", paths)
	parent.add_child(node)


func _ice_bridge(parent: Node) -> void:
	var body := AnimatableBody3D.new()
	body.name = "Eisbruecke"
	body.position = Vector3(0, 6.5, -52)
	body.set_script(load("res://scripts/ice_bridge.gd"))
	body.set("fall_offset", Vector3(0, -4.5, 0))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 0.28, 8.0)
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = box.size
	box_mesh.material = _mat(ICE, 0.12)
	mesh.mesh = box_mesh
	body.add_child(mesh)
	var cracks := MeshInstance3D.new()
	cracks.name = "Cracks"
	var crack_mesh := BoxMesh.new()
	crack_mesh.size = Vector3(1.6, 0.02, 7.4)
	crack_mesh.material = _mat(Color(0.85, 0.92, 0.95), 0.4)
	cracks.mesh = crack_mesh
	cracks.position.y = 0.16
	body.add_child(cracks)
	var area := Area3D.new()
	area.name = "Area"
	area.collision_layer = 0
	area.collision_mask = 2
	var area_shape := CollisionShape3D.new()
	var area_box := BoxShape3D.new()
	area_box.size = Vector3(2.0, 1.2, 8.0)
	area_shape.shape = area_box
	area_shape.position.y = 0.6
	area.add_child(area_shape)
	body.add_child(area)
	parent.add_child(body)


func _city_silhouette(parent: Node) -> void:
	var holder := Node3D.new()
	holder.name = "StadtFerne"
	holder.position = Vector3(0, 0, -185)
	parent.add_child(holder)
	var mat := _mat(Color(0.45, 0.42, 0.38))
	for i in 3:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(2.2, 8.0 + i * 1.5, 2.2)
		box.material = mat
		mesh.mesh = box
		mesh.position = Vector3(-8.0 + i * 8.0, 4.0, 0)
		holder.add_child(mesh)
	var lintel := MeshInstance3D.new()
	var bar := BoxMesh.new()
	bar.size = Vector3(18, 1.4, 2)
	bar.material = mat
	lintel.mesh = bar
	lintel.position = Vector3(0, 9.2, 0)
	holder.add_child(lintel)


# Hebel -> Steg, ohne das Hebel-Skript anzufassen.
# Liegt als eigene Datei, der Builder setzt nur die Pfade.
