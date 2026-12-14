extends SceneTree
## Erzeugt die Platzhalter-Szenen und Level 4 bis 6 plus den Akt-Abschluss.
## Aufruf: godot --headless --path . -s res://tools/act2/build_act2.gd
## Level 4 bis 6 sind handbearbeitet (Licht in Level 4, Fels-Dressing).
## Ein normaler Lauf überschreibt sie nicht. Nur ACT2_REBUILD_LEVELS=1 (alle) oder =5 (eins) schreibt sie neu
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
	var rebuild := OS.get_environment("ACT2_REBUILD_LEVELS")
	if rebuild == "1":
		_save(_level_4(), "res://scenes/level_4.tscn")
		_save(_level_5(), "res://scenes/level_5.tscn")
		_save(_level_6(), "res://scenes/level_6.tscn")
	elif rebuild in ["4", "5", "6"]:
		# Nur ein Level neu, z. B. ACT2_REBUILD_LEVELS=5 nach Änderungen am Labyrinth.
		_save(call("_level_" + rebuild), "res://scenes/level_%s.tscn" % rebuild)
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


## Schnee und Eis in Level 6 als prozedurale Shader (assets/level6), alles andere wie _mat.
func _surface(color: Color, rough: float = 0.9) -> Material:
	if color == SNOW or color == SNOW.darkened(0.15):
		var snow := ShaderMaterial.new()
		snow.shader = load("res://assets/level6/snow.gdshader")
		if color != SNOW:
			snow.set_shader_parameter("darken", 0.14)
		return snow
	if color == ICE:
		var ice := ShaderMaterial.new()
		ice.shader = load("res://assets/level6/ice.gdshader")
		return ice
	return _mat(color, rough)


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
	_shape_box(body, size, Vector3.ZERO, _surface(color))
	return body


func _ramp(parent: Node, node_name: String, z_high: float, z_low: float, y_high: float, y_low: float, x0: float, x1: float, surface: String, color: Color) -> void:
	# z_high ist das höher gelegene, stärker negative Ende. Steigung unter 30 Grad halten.
	var run := absf(z_low - z_high)
	var rise := y_high - y_low
	var slope := sqrt(run * run + rise * rise)
	var body := _static(parent, node_name, Vector3((x0 + x1) * 0.5, (y_high + y_low) * 0.5, (z_high + z_low) * 0.5), surface)
	body.rotation.x = atan2(rise, run) if z_high < z_low else -atan2(rise, run)
	_shape_box(body, Vector3(x1 - x0, 0.45, slope), Vector3.ZERO, _surface(color))
	# Die Endhöhen der Schneerampen bezeichnen die Oberseite der 45 cm dicken Box.
	if color == SNOW:
		body.position -= body.basis.y * 0.225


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


## Münze: das Meshy-Modell aus Level 1–3 (scenes/coin.tscn, mit Klang).
const COIN_SCENE := "res://scenes/coin.tscn"
const JEWEL_GLB := "res://assets/level3/jewel_t2.glb"
const COIN_LIFT := Vector3(0, 0.35, 0)

func _coin(parent: Node, pos: Vector3) -> void:
	# GEN_EDIT_STATE_INSTANCE: Die Signalverbindung aus coin.tscn bleibt dort und wird nicht
	# ein zweites Mal in die Levelszene geschrieben (sonst "already connected").
	var coin := (load(COIN_SCENE) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	coin.name = "Muenze"
	# Wie in Level 3 doppelt so groß und etwas höher (der Ursprung liegt in der Münzmitte)
	coin.position = pos + COIN_LIFT
	coin.scale = Vector3.ONE * 2.0
	parent.add_child(coin)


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
	# Rubin aus Level 3 (Meshy), wie dort leicht leuchtend
	var model := Node3D.new()
	model.name = "Model"
	model.position = Vector3(0, -0.3, 0)
	var gem := (load(JEWEL_GLB) as PackedScene).instantiate() as Node3D
	gem.name = "Rubin"
	gem.scale = Vector3.ONE * 0.73
	gem.position = Vector3(0, 0.25, 0)
	model.add_child(gem)
	area.add_child(model)
	var glow := OmniLight3D.new()
	glow.name = "Glow"
	glow.light_color = Color(1, 0.2, 0.25)
	glow.light_energy = 1.2
	glow.omni_range = 2.5
	glow.position = Vector3(0, 0.3, 0)
	area.add_child(glow)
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



## Überspringbare Cutscene (scripts/cutscene.gd) mit eigener Kamera und Zeitleiste.
## camera_keys: [zeit, position, blickziel]. calls: [pfad relativ zur Cutscene, zeit, methode, args].
func _cutscene(parent: Node, node_name: String, length: float, camera_keys: Array, calls: Array) -> Node3D:
	var holder := Node3D.new()
	holder.name = node_name
	holder.set_script(load("res://scripts/cutscene.gd"))
	parent.add_child(holder)
	var camera := Camera3D.new()
	camera.name = "Camera"
	camera.fov = 55.0
	camera.position = camera_keys[0][1]
	holder.add_child(camera)
	var anim := Animation.new()
	anim.length = length
	var pos_track := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(pos_track, "Camera:position")
	var rot_track := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(rot_track, "Camera:quaternion")
	for key in camera_keys:
		var basis := Basis.looking_at((key[2] as Vector3) - (key[1] as Vector3))
		anim.track_insert_key(pos_track, key[0], key[1])
		anim.track_insert_key(rot_track, key[0], basis.get_rotation_quaternion())
	var method_tracks := {}
	for entry in calls:
		if not method_tracks.has(entry[0]):
			var track := anim.add_track(Animation.TYPE_METHOD)
			anim.track_set_path(track, NodePath(entry[0]))
			method_tracks[entry[0]] = track
		anim.track_insert_key(method_tracks[entry[0]], entry[1], {"method": StringName(entry[2]), "args": entry[3]})
	var library := AnimationLibrary.new()
	library.add_animation(&"cutscene", anim)
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	player.add_animation_library(&"", library)
	holder.add_child(player)
	return holder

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
	# Begrüßung als Cutscene (Issue 12): Zeilen und Fackelübergabe in level_4_flow.gd
	_cutscene(root, "Begruessung", 11.0, [
		[0.0, Vector3(1, 1.7, 5.6), Vector3(1.9, 1.4, 2)],
		[11.0, Vector3(1.2, 1.65, 4.9), Vector3(2, 1.45, 2)]],
		[[".", 10.8, "clear_text", []],
		["..", 0.2, "villager_say", [0]], ["..", 3.6, "villager_say", [1]],
		["..", 5.0, "hand_over_torch", []], ["..", 7.2, "villager_say", [2]]])
	_corridor(root, "Mund", 8, -14, -3, 3, 0, 4.0, "stone", DIRT)
	_checkpoint(root, "l4_mund", Vector3(0, 0, -8))
	_coin(root, Vector3(-1, 0.6, -6))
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
	var crate_note := _area_box(root, "NotizStollen", Vector3(-3, 1, -128), Vector3(2, 2, 2), "res://scripts/note_trigger.gd")
	crate_note.set("note_id", "mine")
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
# Einfahrt und Kapitänshöhle wie bisher, dahinter das Labyrinth (tools/act2/level5_maze.gd)
# mit Sprengwänden und am Ende die Portalhalle.

const CAPTAIN_POS := Vector3(-10.6, 0.45, -22.6)
const HALL_Z0 := -66.7
const HALL_Z1 := -80.0
const HALL_HALF := 6.0
const HALL_CEILING := 6.5


func _level_5() -> Node3D:
	var root := _level_root("Level5", "res://scripts/level_5_flow.gd")
	root.set("cutscene", NodePath("KapitaenSzene"))
	root.set("trigger", NodePath("KapitaenTreffen"))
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
	_player(root, Vector3(0, 0.2, 4))
	_corridor(root, "Einfahrt", 8, -16, -2.5, 2.5, 0, 2.6, "wood", WOOD)
	_checkpoint(root, "l5_einfahrt", Vector3(0, 0, -6))
	var mine_note := _area_box(root, "NotizMine", Vector3(0, 1, -8), Vector3(3, 2, 2), "res://scripts/note_trigger.gd")
	mine_note.set("note_id", "mine")
	var cart := (load("res://scenes/props/mine_cart.tscn") as PackedScene).instantiate()
	cart.name = "Hunt"
	cart.position = Vector3(1.6, 0, -10)
	root.add_child(cart)
	_coin(root, Vector3(0, 0.5, -14))
	# Kapitänshöhle
	_corridor(root, "Kreuzung", -16, -30, -12, 6, 0, 3.0, "stone", STONE)
	# Stirnwand zur Einfahrt (links und rechts der Öffnung); die Rückwand bei z -30 ist der
	# Nordrand des Labyrinths.
	var front := _static(root, "KreuzungStirn", Vector3(0, 0, -16), "stone")
	_shape_box(front, Vector3(9.5, 3.0, 0.6), Vector3(-7.25, 1.5, -0.1), _mat(STONE_DARK))
	_shape_box(front, Vector3(3.5, 3.0, 0.6), Vector3(4.25, 1.5, -0.1), _mat(STONE_DARK))
	# Vor dem Auslöser der Cutscene, damit „Checkpoint erreicht“ nicht in die Szene fällt.
	_checkpoint(root, "l5_hoehle", Vector3(0, 0, -14.5))
	_character(root, "Kapitaen", CAPTAIN_POS, "res://assets/prolog/captain.glb", Vector3(-60, 90, 0), 1.8)   # halb sitzend, Rücken zur Wand
	_lantern(root, "KapitaenLaterne", Vector3(-9.5, 0, -21.1), 1.8)
	var meet := Area3D.new()
	meet.name = "KapitaenTreffen"
	meet.position = Vector3(-2, 1.2, -19)
	meet.collision_layer = 0
	meet.collision_mask = 2
	var meet_shape := CollisionShape3D.new()
	var meet_box := BoxShape3D.new()
	meet_box.size = Vector3(12, 2.5, 3)
	meet_shape.shape = meet_box
	meet.add_child(meet_shape)
	root.add_child(meet)
	_captain_cutscene(root)
	# Labyrinth
	_maze(root)
	# Portalhalle
	_corridor(root, "Portalhalle", HALL_Z0, HALL_Z1, -HALL_HALF, HALL_HALF, 0, HALL_CEILING, "stone", STONE)
	var back := _static(root, "PortalhalleEnde", Vector3(0, 0, HALL_Z1), "stone")
	_shape_box(back, Vector3(HALL_HALF * 2.0, HALL_CEILING, 0.6), Vector3(0, HALL_CEILING * 0.5, -0.3), _mat(STONE_DARK))
	var well := (load("res://scenes/brunnen.tscn") as PackedScene).instantiate()
	well.name = "Brunnen"
	well.position = Vector3(-4.0, 0, -74.5)
	root.add_child(well)
	_lantern(root, "HallenLaterneL", Vector3(-4.6, 0, -70.0), 2.2)
	_lantern(root, "HallenLaterneR", Vector3(4.6, 0, -70.0), 2.2)
	_portal(root, Vector3(0, 0, -76), "res://scenes/level_6.tscn", "res://scenes/ruins/magic_portal.tscn", Vector3(1.15, 1.15, 1.15))
	_kill(root, "Abgrund", Vector3(0, -20, -40), Vector3(60, 2, 130))
	_dressing(root, "res://scenes/level5/mine_dressing.tscn", "FelsDressing")
	_dressing(root, "res://scenes/level5/mine_timber.tscn", "Stollenausbau")
	return root


func _maze(root: Node3D) -> void:
	var maze = load("res://tools/act2/level5_maze.gd")
	var p: float = maze.PITCH
	var t: float = maze.WALL_THICK
	var ceiling: float = maze.CEILING
	var west: float = maze.X_WEST
	var east: float = maze.x_east()
	var north: float = maze.Z_NORTH
	var south: float = maze.z_south()
	var body := _static(root, "Labyrinth", Vector3.ZERO, "stone")
	var center := Vector3((west + east) * 0.5, 0, (north + south) * 0.5)
	var size := Vector3(east - west + t, 1.0, north - south + t)
	_shape_box(body, size, center + Vector3(0, -0.5, 0), _mat(STONE))
	_shape_box(body, Vector3(size.x, 0.35, size.z), center + Vector3(0, ceiling, 0), _mat(STONE_DARK))
	var wall_mat := _mat(STONE_DARK)
	for run in maze.rock_runs():
		var a: Vector3 = run["from"]
		var b: Vector3 = run["to"]
		var length := a.distance_to(b) + t
		var wall_size := Vector3(length, ceiling, t) if run["along_x"] else Vector3(t, ceiling, length)
		_shape_box(body, wall_size, (a + b) * 0.5 + Vector3(0, ceiling * 0.5, 0), wall_mat)
	# Sprengwände
	var blasts: Dictionary = maze.blast_edges()
	for key in blasts:
		_blast_wall(root, "Sprengwand" + key, blasts[key], "l5_spreng_" + key, p - t + 0.1, ceiling)
	# Laternen an den Sprengwänden, damit man die Markierung sieht
	_lantern(root, "LaterneSprengwand1", Vector3(2.6, 0, -28.6), 1.5)
	_lantern(root, "LaterneSprengwand2", maze.cell(4, 3) + Vector3(1.4, 0, -1.4), 1.5)
	_lantern(root, "LaterneSprengwand3", maze.cell(0, 6) + Vector3(1.4, 0, -1.4), 1.5)
	_lantern(root, "LaterneKammer", maze.cell(1, 3) + Vector3(-1.2, 0, 1.2), 1.0)
	# Skorpione: einer je Bereich, sie gehen nur los, wenn sie den Spieler sehen.
	for spot in [["SkorpionA", maze.cell(4, 3), 90.0], ["SkorpionB", maze.cell(0, 5), 90.0], ["SkorpionC", maze.cell(3, 6), -90.0]]:
		_scorpion(root, spot[0], spot[1] + Vector3(0, 0.05, 0))
		var scorpion := root.get_node(NodePath(spot[0]))
		scorpion.set("needs_sight", true)
		scorpion.set("notice_radius", 11.0)
		scorpion.get_node("Model").rotation_degrees.y = spot[2]
	_hint(root, maze.cell(3, 0) + Vector3(0, 0, 1.0), "Große Skorpione lauern im Labyrinth. Schlinge (%s) oder Dynamit!", "sling")
	_checkpoint(root, "l5_labyrinth", maze.cell(4, 4))
	_checkpoint(root, "l5_tief", maze.cell(0, 7))
	for cell in [Vector2i(4, 0), Vector2i(0, 4), Vector2i(2, 7)]:
		_coin(root, maze.cell(cell.x, cell.y) + Vector3(0, 0.5, 0))
	_jewel(root, "Juwel1", maze.cell(4, 5) + Vector3(0, 0.8, 0), "jewel_l5_1")
	_jewel(root, "Juwel2", maze.cell(5, 7) + Vector3(0, 0.8, 0), "jewel_l5_2")


## Geröll mit rotem Kreuz in einer Kante des Labyrinths (blast_wall.gd).
func _blast_wall(parent: Node, node_name: String, edge: Dictionary, flag: String, length: float, height: float) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = edge["center"]
	if not edge["along_x"]:
		body.rotation_degrees.y = 90.0
	body.set_script(load("res://scripts/blast_wall.gd"))
	body.set("flag_name", flag)
	body.set("half_depth", 0.75)
	body.set_meta("footstep_surface", "stone")
	var shape := CollisionShape3D.new()
	shape.name = "Form"
	var box := BoxShape3D.new()
	box.size = Vector3(length, height, 1.1)
	shape.shape = box
	shape.position.y = height * 0.5
	body.add_child(shape)
	var rubble := Node3D.new()
	rubble.name = "Geroell"
	body.add_child(rubble)
	var plug_path := "res://assets/cave/meshes/l5_sprengpfropfen.res"
	if ResourceLoader.exists(plug_path):
		var plug := MeshInstance3D.new()
		plug.name = "Pfropfen"
		plug.mesh = load(plug_path)
		plug.material_override = load("res://assets/cave/blast_rubble.tres")   # dunkler, kleinkörnig: Geröll statt Fels
		rubble.add_child(plug)
	else:
		var plug := MeshInstance3D.new()
		plug.name = "Pfropfen"
		var mesh := BoxMesh.new()
		mesh.size = Vector3(length, height, 0.9)
		mesh.material = _mat(STONE_DARK)
		plug.mesh = mesh
		plug.position.y = height * 0.5
		rubble.add_child(plug)
	var stones := [
		[Vector3(-1.1, 0, 0.6), 30.0, 0.75], [Vector3(0.95, 0, 0.65), -50.0, 0.7], [Vector3(0.0, 0.85, 0.5), 80.0, 0.55],
		[Vector3(0.7, 0, -0.6), 120.0, 0.7], [Vector3(-0.95, 0, -0.65), 200.0, 0.65], [Vector3(-0.1, 0.9, -0.5), 260.0, 0.5],
	]
	for i in stones.size():
		var stone := (load("res://scenes/props/cave_boulders.tscn") as PackedScene).instantiate() as Node3D
		stone.name = "Brocken%d" % (i + 1)
		stone.position = stones[i][0]
		stone.rotation_degrees.y = stones[i][1]
		stone.scale = Vector3.ONE * float(stones[i][2])
		rubble.add_child(stone)
	# Rotes Kreuz auf beiden Seiten
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.78, 0.08, 0.05)
	paint.roughness = 0.9
	paint.emission_enabled = true
	paint.emission = Color(0.55, 0.04, 0.02)
	paint.emission_energy_multiplier = 0.6
	for side in [1.0, -1.0]:
		for tilt in [38.0, -38.0]:
			var bar := MeshInstance3D.new()
			bar.name = "Kreuz%s%s" % ["V" if side > 0.0 else "H", "L" if tilt > 0.0 else "R"]
			var mesh := BoxMesh.new()
			mesh.size = Vector3(0.2, 1.7, 0.05)
			mesh.material = paint
			bar.mesh = mesh
			bar.position = Vector3(0, 1.85, side * 0.78)
			bar.rotation_degrees.z = tilt
			bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rubble.add_child(bar)
	var rest := (load("res://scenes/props/cave_floor_rubble.tscn") as PackedScene).instantiate() as Node3D
	rest.name = "Reste"
	rest.visible = false
	body.add_child(rest)
	parent.add_child(body)


## Grubenlaterne auf dem Boden, mit flackerndem Licht ohne Schatten.
func _lantern(parent: Node, node_name: String, pos: Vector3, energy: float) -> void:
	var lamp := Node3D.new()
	lamp.name = node_name
	lamp.position = pos
	parent.add_child(lamp)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.13, 0.11, 0.09)
	metal.metallic = 0.6
	metal.roughness = 0.55
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(1.0, 0.78, 0.45)
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.62, 0.28)
	glass.emission_energy_multiplier = 3.2
	for part in [
		["Fuss", Vector3(0, 0.02, 0), 0.09, 0.1, 0.04, metal],
		["Glas", Vector3(0, 0.14, 0), 0.065, 0.065, 0.2, glass],
		["Deckel", Vector3(0, 0.27, 0), 0.04, 0.09, 0.06, metal],
		["Griff", Vector3(0, 0.33, 0), 0.012, 0.012, 0.08, metal],
	]:
		var inst := MeshInstance3D.new()
		inst.name = part[0]
		var cyl := CylinderMesh.new()
		cyl.top_radius = part[2]
		cyl.bottom_radius = part[3]
		cyl.height = part[4]
		cyl.radial_segments = 10
		cyl.material = part[5]
		inst.mesh = cyl
		inst.position = part[1]
		lamp.add_child(inst)
	var light := OmniLight3D.new()
	light.name = "Licht"
	light.light_color = Color(1.0, 0.66, 0.34)
	light.light_energy = energy
	light.omni_range = 7.0
	light.omni_attenuation = 1.3
	light.shadow_enabled = false
	light.position = Vector3(0, 0.35, 0)
	light.set_script(load("res://scripts/flicker_light.gd"))
	light.set("strength", 0.08)
	light.set("speed", 4.0)
	light.set("wobble", 0.01)
	lamp.add_child(light)


## Cutscene: der Kapitän erzählt und gibt das Dynamit (scripts/cutscene.gd).
## Kamerapositionen sind Weltkoordinaten von Level 5.
func _captain_cutscene(root: Node3D) -> void:
	var scene := Node3D.new()
	scene.name = "KapitaenSzene"
	scene.set_script(load("res://scripts/cutscene.gd"))
	root.add_child(scene)
	var camera := Camera3D.new()
	camera.name = "Camera"
	camera.fov = 50.0
	scene.add_child(camera)
	var c := CAPTAIN_POS
	var wall := Vector3(0, 1.4, -30)
	var shots := [
		[0.0, Vector3(-2.6, 1.8, -17.6), c + Vector3(0, 0.3, 0)],
		[4.4, Vector3(-4.6, 1.5, -19.0), c + Vector3(0, 0.4, 0)],
		[4.5, c + Vector3(2.4, 0.75, 1.5), c + Vector3(-0.5, 0.3, 0.0)],
		[12.8, c + Vector3(2.0, 0.7, 1.2), c + Vector3(-0.5, 0.32, 0.0)],
		[12.9, c + Vector3(3.0, 1.6, -1.6), wall],
		[17.2, c + Vector3(5.5, 1.7, -2.8), wall],
		[17.3, c + Vector3(2.4, 0.8, -1.4), c + Vector3(-0.5, 0.3, 0.0)],
		[22.0, c + Vector3(2.1, 0.75, -1.2), c + Vector3(-0.5, 0.32, 0.0)],
	]
	var anim := Animation.new()
	anim.length = 22.0
	var pos := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(pos, NodePath("Camera:position"))
	var rot := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(rot, NodePath("Camera:quaternion"))
	for shot in shots:
		var eye: Vector3 = shot[1]
		anim.track_insert_key(pos, shot[0], eye)
		anim.track_insert_key(rot, shot[0], Transform3D().looking_at(shot[2] - eye, Vector3.UP).basis.get_rotation_quaternion())
	var lines := anim.add_track(Animation.TYPE_METHOD)
	anim.track_set_path(lines, NodePath("."))
	for line in [
		[0.5, "Kapitän", "Wer ist da? … Ach, du bist es. Dem Himmel sei Dank!"],
		[4.6, "Kapitän", "Ich habe mich in diesen Gängen verirrt. Überall Fels, kein Ausgang."],
		[8.6, "Kapitän", "Dann hat mich ein Skorpion erwischt. Mein Bein … ich komme nicht mehr weiter."],
		[13.0, "Kapitän", "Nimm das Dynamit, das ich gefunden habe. Siehst du das rote Kreuz dort?"],
		[17.4, "Kapitän", "Dahinter ist Luft. Spreng dir einen Ausweg frei! Und hüte dich vor den Skorpionen."],
	]:
		anim.track_insert_key(lines, line[0], {"method": &"say", "args": [line[1], line[2]]})
	anim.track_insert_key(lines, 21.7, {"method": &"clear_text", "args": []})
	var library := AnimationLibrary.new()
	library.add_animation(&"cutscene", anim)
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	player.add_animation_library(&"", library)
	scene.add_child(player)


# ---------- Level 6 ----------

func _level_6() -> Node3D:
	var root := _level_root("Level6", "res://scripts/level_6_flow.gd")
	root.set("villager", NodePath("Dorfbewohner"))
	root.set("captain", NodePath("Kapitaen"))
	_env(root, Color(0.62, 0.72, 0.82), 0.45, Color(0.75, 0.82, 0.9), 0.85)
	_pass_sky(root)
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
	_pickup_prop(root, "Eispickel", Vector3(0, 0.5, -3), "res://scenes/props/ice_axe.tscn", "ice_axe", "Zwei Eispickel aufgenommen.")
	_checkpoint(root, "l6_axt", Vector3(0, 1, -12))
	var wind1 := _area_box(root, "Wind1", Vector3(0, 2.5, -17), Vector3(5, 3, 4), "res://scripts/wind_gust.gd")
	wind1.set("push", Vector3.ZERO)
	_slab(root, "Windfels1", Vector3(3.2, 2.2, -17), Vector3(0.8, 2.2, 5), "", STONE)
	_coin(root, Vector3(-1, 1.4, -10))
	_coin(root, Vector3(1, 2.4, -20))
	_coin(root, Vector3(0, 8.9, -60))
	_open_band(root, "VorWand1", -26, -34, -3, 3, 2.0, SNOW)
	# Eiswände so breit wie der Pass (kein Umgehen) und hoch: Wand 1 5 m, Wand 2 6 m.
	_ice_wall(root, "Wand1", Vector3(0, 2, -28), Vector3(6.4, 5, 2.35), 3)
	_open_band(root, "Plateau1", -30, -42, -4, 4, 7.0, SNOW)
	# Erster Eiswicht: Säule auf dem Plateau, man kann links an ihm vorbei
	var col0 := _static(root, "Eissaeule0", Vector3(2.0, 7.0, -37.5), "")
	_shape_box(col0, Vector3(1.4, 3.2, 1.4), Vector3(0, 1.6, 0), _surface(ICE, 0.15))
	_ice_wraith(root, "Eiswicht0", "Eissaeule0", 3.0)
	_checkpoint(root, "l6_wand1", Vector3(0, 7, -33))
	# Statt Eisbrücke und Schneebrett (glitchten, Paul 13.12.): ein fester Schneehang über die
	# ganze Passbreite vom Plateau hinauf zum Grat, oben ein breiter Auslauf. Kein Absturz möglich.
	_ramp(root, "Schneehang", -56, -42, 8.5, 7.0, -3.3, 3.7, "stone", SNOW)
	_slab(root, "GratAuslauf", Vector3(0.2, 8.25, -57.75), Vector3(7.0, 0.5, 3.5), "stone", SNOW)
	var wind2 := _area_box(root, "Wind2", Vector3(0, 9.5, -49), Vector3(6, 3, 8), "res://scripts/wind_gust.gd")
	wind2.set("push", Vector3.ZERO)
	_jewel(root, "Juwel2", Vector3(3.0, 8.5, -53), "jewel_l6_2")
	_open_band(root, "NachBruecke", -56, -68, -2.2, 2.2, 8.5, SNOW)
	_ramp(root, "ZumPass", -68, -58, 10.0, 8.5, -2, 2, "stone", SNOW)
	_checkpoint(root, "l6_grat", Vector3(0, 9, -64))
	# Boden in der Nische bis zum Brunnen (früher stand der Brunnen über der Leere)
	var niche := _static(root, "NischeBoden", Vector3(-4.6, 9.655, -65.7), "stone")
	niche.rotation.x = atan2(1.5, 10.0)
	_shape_box(niche, Vector3(5.3, 0.45, 6.4), Vector3.ZERO, _surface(SNOW))
	var well := (load("res://scenes/brunnen.tscn") as PackedScene).instantiate()
	well.name = "Brunnen"
	well.position = Vector3(-5, 9.928, -66)
	root.add_child(well)
	_slab(root, "VorWand2", Vector3(0, 9.75, -68.85), Vector3(4.4, 0.5, 1.9), "stone", SNOW)
	_ice_wall(root, "Wand2", Vector3(0, 10, -70), Vector3(4.8, 6, 4.25), 4)
	_open_band(root, "NachWand2", -74, -88, -4, 4, 16.0, SNOW)
	_checkpoint(root, "l6_wand2", Vector3(0, 16.0, -84))
	_seitenweg(root)
	# Versteckte Hinweise auf die Schamanenhöhle: Spuren, warmes Flackern, Rauch, Notiz
	var hints := Node3D.new()
	hints.name = "SchamanenHinweise"
	hints.set_script(load("res://scripts/shaman_hints.gd"))
	hints.set("glow_light", NodePath("../Eisplatte/Schimmer"))
	hints.set("plate_mesh", NodePath("../Eisplatte/Platte"))
	root.add_child(hints)
	_gletscherfeld(root)
	_eisfall(root)
	_aussicht(root)
	_geier(root)
	_kill(root, "Abgrund", Vector3(0, -8, -85), Vector3(60, 2, 210))
	_dressing(root, "res://scenes/level6/pass_dressing.tscn", "FelsDressing")
	# Meshy-Modelle (Eisfassaden, verschneite Felsen, Brocken, Bäume): tools/act2/build_pass_meshy.gd
	_dressing(root, "res://scenes/level6/pass_meshy.tscn", "MeshyDeko")
	var weather := Node3D.new()
	weather.name = "PassWetter"
	weather.set_script(load("res://scripts/pass_snow.gd"))
	# Kein Schnee in Spalte und Schamanenhöhle
	var shelters: Array[AABB] = [AABB(Vector3(CAVE_X1 - 1.0, SIDE_FLOOR - 2.0, SIDE_Z - CAVE_HALF - 1.0), Vector3(SIDE_X0 - 0.8 - CAVE_X1 + 1.0, 9.0, CAVE_HALF * 2.0 + 2.0))]
	weather.set("shelters", shelters)
	root.add_child(weather)
	return root


## Himmel mit Verlauf statt Einheitsfarbe, dünnerer Nebel, damit die Stadt im Tal lesbar bleibt.
func _pass_sky(root: Node) -> void:
	var world := root.get_node("Welt") as WorldEnvironment
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.36, 0.52, 0.74)
	sky_mat.sky_horizon_color = Color(0.78, 0.84, 0.9)
	sky_mat.ground_bottom_color = Color(0.5, 0.56, 0.6)
	sky_mat.ground_horizon_color = Color(0.78, 0.84, 0.9)
	sky_mat.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	world.environment.background_mode = Environment.BG_SKY
	world.environment.sky = sky
	world.environment.fog_density = 0.012


func _open_band(parent: Node, node_name: String, z0: float, z1: float, x0: float, x1: float, floor_y: float, color: Color) -> void:
	var length := absf(z0 - z1)
	var width := x1 - x0
	var body := _static(parent, node_name, Vector3((x0 + x1) * 0.5, floor_y - 0.25, (z0 + z1) * 0.5), "stone")
	_shape_box(body, Vector3(width, 0.5, length), Vector3.ZERO, _surface(color))
	# Niedrige Kante als seitliche Begrenzung des Pfades.
	var curb := _surface(color.darkened(0.15))
	_shape_box(body, Vector3(0.35, 0.4, length), Vector3(-width * 0.5, 0.4, 0), curb)
	_shape_box(body, Vector3(0.35, 0.4, length), Vector3(width * 0.5, 0.4, 0), curb)


## Eiswand: Block "size" (Breite, Höhe, Tiefe), Vorderseite bei z = 0,225, oben ein Absatz.
## Die Griffe liegen gleichmäßig an der Wand, der letzte oben 0,75 m hinter der Kante.
func _ice_wall(parent: Node, node_name: String, pos: Vector3, size: Vector3, grips: int) -> void:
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
	box.size = Vector3(size.x + 0.2, 2.2, 2.2)
	shape.shape = box
	shape.position = Vector3(0, 1.0, 1.2)
	area.add_child(shape)
	node.add_child(area)
	var wall := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _surface(ICE, 0.15)
	wall.mesh = mesh
	wall.position = Vector3(0, size.y * 0.5, 0.225 - size.z * 0.5)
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
			mark.position = Vector3(0, size.y + 0.05, -0.75)
		else:
			mark.position = Vector3(0, size.y * t, 0.35)
		node.add_child(mark)
		paths.append(NodePath(String(mark.name)))
	node.set("holds", paths)
	parent.add_child(node)


## Schneegeier (scripts/snowball_bird.gd): einer über Schneehang und Wand 2, zwei über dem
## Gletscherfeld. Vor dem Eisfall endet ihre Zone, dort fliegen sie davon.
func _geier(root: Node) -> void:
	var birds := [
		["GeierGrat", AABB(Vector3(-5, 4, -74), Vector3(10, 26, 34)), 0.0, 2.0],
		["GeierGletscher1", AABB(Vector3(-FIELD_HALF, FIELD_Y - 4, FIELD_Z1), Vector3(FIELD_HALF * 2, 24, FIELD_Z0 - FIELD_Z1)), 0.0, 2.0],
		["GeierGletscher2", AABB(Vector3(-FIELD_HALF, FIELD_Y - 4, FIELD_Z1), Vector3(FIELD_HALF * 2, 24, FIELD_Z0 - FIELD_Z1)), PI, 4.0],
	]
	for b in birds:
		var bird := Node3D.new()
		bird.name = b[0]
		bird.set_script(load("res://scripts/snowball_bird.gd"))
		bird.set("zone", b[1])
		bird.set("start_angle", b[2])
		bird.set("first_delay", b[3])
		root.add_child(bird)


## Feuerstelle: Steinkranz, gekreuzte Scheite und Flammen (Partikel) über der Glut.
func _campfire_dressing(fire: Node3D) -> void:
	var stone_mat := _mat(Color(0.2, 0.19, 0.18))
	for i in 9:
		var a := TAU * float(i) / 9.0
		var stone := MeshInstance3D.new()
		stone.name = "Stein%d" % i
		var sphere := SphereMesh.new()
		sphere.radius = 0.16
		sphere.height = 0.2
		sphere.material = stone_mat
		stone.mesh = sphere
		stone.position = Vector3(cos(a) * 0.62, 0.07, sin(a) * 0.62)
		stone.scale = Vector3(1.0 + 0.2 * sin(a * 3.0), 1.0, 1.0)
		fire.add_child(stone)
	var wood := _mat(Color(0.22, 0.13, 0.07))
	for i in 3:
		var piece := MeshInstance3D.new()
		piece.name = "Scheit%d" % i
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.06
		cyl.bottom_radius = 0.07
		cyl.height = 0.85
		cyl.material = wood
		piece.mesh = cyl
		piece.position = Vector3(0, 0.16, 0)
		piece.rotation_degrees = Vector3(0, 60.0 * i, 72.0)
		fire.add_child(piece)
	var flames := CPUParticles3D.new()
	flames.name = "Flammen"
	flames.amount = 36
	flames.lifetime = 0.8
	flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	flames.emission_sphere_radius = 0.2
	flames.direction = Vector3.UP
	flames.spread = 12.0
	flames.gravity = Vector3(0, 1.2, 0)
	flames.initial_velocity_min = 0.5
	flames.initial_velocity_max = 1.0
	flames.scale_amount_min = 0.6
	flames.scale_amount_max = 1.1
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0.1))
	flames.scale_amount_curve = curve
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.75, 0.25, 0.9))
	ramp.set_color(1, Color(0.85, 0.18, 0.04, 0.0))
	flames.color_ramp = ramp
	var quad := QuadMesh.new()
	quad.size = Vector2(0.32, 0.42)
	var flame_mat := StandardMaterial3D.new()
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# weicher runder Fleck statt Rechteck
	var soft := Gradient.new()
	soft.set_color(0, Color(1, 1, 1, 1))
	soft.set_color(1, Color(1, 1, 1, 0))
	var blob := GradientTexture2D.new()
	blob.gradient = soft
	blob.fill = GradientTexture2D.FILL_RADIAL
	blob.fill_from = Vector2(0.5, 0.5)
	blob.fill_to = Vector2(0.5, 0.0)
	blob.width = 64
	blob.height = 64
	flame_mat.albedo_texture = blob
	flame_mat.vertex_color_use_as_albedo = true
	flame_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	quad.material = flame_mat
	flames.mesh = quad
	flames.position = Vector3(0, 0.25, 0)
	fire.add_child(flames)


## Eiswicht (scripts/ice_wraith.gd) in einer Eissäule: steht in ihr, bis er herausbricht.
func _ice_wraith(root: Node, node_name: String, column_name: String, leash := 5.0) -> void:
	var col := root.get_node(column_name) as Node3D
	var body := CharacterBody3D.new()
	body.name = node_name
	body.position = col.position + Vector3(0, 0.05, 0)
	body.set_script(load("res://scripts/ice_wraith.gd"))
	body.set("column", NodePath("../" + column_name))
	body.set("leash", leash)
	var shape := CollisionShape3D.new()
	shape.name = "Form"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.55
	capsule.height = 2.0
	shape.shape = capsule
	shape.position.y = 1.0
	body.add_child(shape)
	root.add_child(body)


## Unsichtbarer Block (nur Kollision).
func _collider_only(parent: Node, node_name: String, center: Vector3, size: Vector3) -> void:
	var body := _static(parent, node_name, center, "stone")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)


## Seitenweg zum Schamanen: hinter einer rissigen Eisplatte neben dem Brunnen eine Spalte nach
## Westen (x < 0), dahinter eine Höhle mit Feuerstelle. Fels und Decke: build_cave_shells.gd.
const SIDE_Z := -64.2         # Mitte der Spalte (z)
const SIDE_FLOOR := 9.7       # Boden von Spalte und Höhle
const SIDE_X0 := -6.4         # Spalte beginnt in der Passwand
const SIDE_X1 := -18.0        # Spalte endet, Höhle beginnt
const CAVE_X1 := -28.0        # Rückwand der Höhle
const CAVE_HALF := 4.0        # halbe Breite der Höhle (z)

const SHAMAN_GLB := "res://assets/level6/schamane.glb"

func _seitenweg(root: Node) -> void:
	var plate := StaticBody3D.new()
	plate.name = "Eisplatte"
	plate.position = Vector3(-6.45, SIDE_FLOOR, SIDE_Z)
	plate.rotation_degrees.y = 90.0   # lokales +z zeigt in den Pass (+x)
	plate.set_script(load("res://scripts/breakable_ice.gd"))
	plate.set("flag_name", "l6_eisplatte_offen")
	var form := CollisionShape3D.new()
	form.name = "Form"
	var box := BoxShape3D.new()
	box.size = Vector3(2.6, 2.9, 0.4)
	form.shape = box
	form.position = Vector3(0, 1.45, 0)
	plate.add_child(form)
	# Die halb offene rechte Hälfte (24° um ihre Außenkante zum Pass hin aufgeschwenkt)
	var wing := CollisionShape3D.new()
	wing.name = "FormFluegel"
	var wing_box := BoxShape3D.new()
	wing_box.size = Vector3(1.4, 2.9, 0.25)
	wing.shape = wing_box
	wing.rotation_degrees.y = 24.0
	wing.position = Vector3(1.456, 1.45, 0) + Basis(Vector3.UP, deg_to_rad(24.0)) * Vector3(-0.72, 0, 0)
	plate.add_child(wing)
	var mesh := MeshInstance3D.new()
	mesh.name = "Platte"
	# Meshy-Eisplatte, mittig gerissen, rechte Hälfte halb offen (tools/act2/extract_ice_plate.gd)
	mesh.mesh = load("res://assets/level6/eisplatte_riss.res")
	mesh.position = Vector3(0, -0.04, 0)
	plate.add_child(mesh)
	var area := Area3D.new()
	area.name = "Bereich"
	area.collision_layer = 0
	area.collision_mask = 2
	var ashape := CollisionShape3D.new()
	var abox := BoxShape3D.new()
	abox.size = Vector3(2.8, 2.4, 1.8)
	ashape.shape = abox
	ashape.position = Vector3(0, 1.2, 1.0)
	area.add_child(ashape)
	plate.add_child(area)
	var glow := OmniLight3D.new()
	glow.name = "Schimmer"
	glow.light_color = Color(1.0, 0.62, 0.3)
	glow.light_energy = 1.6
	glow.omni_range = 4.5
	glow.position = Vector3(0, 1.3, -1.4)
	plate.add_child(glow)
	root.add_child(plate)
	# Boden der Spalte und der Höhle (Wände und Decke sind die Felsschalen)
	# Nur Kollision: sichtbar ist der Felsboden der Schalen
	_collider_only(root, "SeitenwegBoden", Vector3((SIDE_X0 + SIDE_X1) * 0.5 - 0.3, SIDE_FLOOR - 0.25, SIDE_Z), Vector3(SIDE_X0 - SIDE_X1 + 0.6, 0.5, 2.6))
	_collider_only(root, "HoehleBoden", Vector3((SIDE_X1 + CAVE_X1) * 0.5, SIDE_FLOOR - 0.25, SIDE_Z), Vector3(SIDE_X1 - CAVE_X1 + 0.6, 0.5, CAVE_HALF * 2.0 + 0.6))
	for i in 4:
		var x := lerpf(SIDE_X0 - 1.8, SIDE_X1 - 1.5, float(i) / 3.0)   # nicht ins Feuer
		_coin(root, Vector3(x, SIDE_FLOOR + 0.5, SIDE_Z + (0.5 if i % 2 == 0 else -0.5)))
	# Feuerstelle des Schamanen
	var fire := Node3D.new()
	fire.name = "Feuerstelle"
	fire.position = Vector3(CAVE_X1 + 4.0, SIDE_FLOOR, SIDE_Z)
	var flame := OmniLight3D.new()
	flame.name = "Feuer"
	flame.light_color = Color(1.0, 0.55, 0.25)
	flame.light_energy = 2.2
	flame.omni_range = 9.0
	flame.shadow_enabled = true
	flame.position = Vector3(0, 0.8, 0)
	fire.add_child(flame)
	var embers := MeshInstance3D.new()
	embers.name = "Glut"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.38
	cyl.bottom_radius = 0.45
	cyl.height = 0.1
	var ember_mat := StandardMaterial3D.new()
	ember_mat.albedo_color = Color(0.2, 0.08, 0.04)
	ember_mat.emission_enabled = true
	ember_mat.emission = Color(1.0, 0.35, 0.1)
	ember_mat.emission_energy_multiplier = 1.5
	cyl.material = ember_mat
	embers.mesh = cyl
	embers.position = Vector3(0, 0.06, 0)
	fire.add_child(embers)
	_campfire_dressing(fire)
	root.add_child(fire)
	_checkpoint(root, "l6_schamane", Vector3(SIDE_X1 - 2.0, SIDE_FLOOR, SIDE_Z))
	# Der Schamane hinter seinem Feuer, Blick zum Eingang (+x). Laden: scripts/shaman.gd
	var shaman_glb := SHAMAN_GLB if ResourceLoader.exists(SHAMAN_GLB) else "res://assets/village/villager.glb"
	var shaman := _character(root, "Schamane", Vector3(CAVE_X1 + 2.2, SIDE_FLOOR, SIDE_Z), shaman_glb, Vector3(0, 90, 0), 1.75)
	shaman.set_script(load("res://scripts/shaman.gd"))
	shaman.set("talk_radius", 3.8)   # man steht vor dem Feuer, er dahinter


## Gletscherfeld: 56 m offenes Eis auf y 16, zwei Gletscherspalten quer über das Feld.
## Direkt geht es über schmale Eiszungen in der Mitte (dort stehen später die Eiswichte),
## außen über Schneebrücken (Umweg, im Zickzack).
const FIELD_Z0 := -88.0
const FIELD_Z1 := -147.0
const FIELD_HALF := 9.0
const FIELD_Y := 16.0
const CREVASSES := [
	# [z Nordrand, z Südrand, Schneebrücke x0, x1]
	[-104.0, -107.5, 6.0, 8.6],
	[-124.0, -127.5, -8.6, -6.0],
]

func _gletscherfeld(root: Node) -> void:
	var edges: Array[float] = [FIELD_Z0]
	for c in CREVASSES:
		edges.append(float(c[0]))
		edges.append(float(c[1]))
	edges.append(FIELD_Z1)
	var piece := 0
	var i := 0
	while i < edges.size():
		_open_band(root, "Gletscher%d" % piece, edges[i], edges[i + 1], -FIELD_HALF, FIELD_HALF, FIELD_Y, SNOW)
		piece += 1
		i += 2
	var n := 1
	for c in CREVASSES:
		var z0 := float(c[0])
		var z1 := float(c[1])
		var mid := (z0 + z1) * 0.5
		var gap := z0 - z1
		# Eiszunge in der Mitte (direkter Weg) und Schneebrücke außen (Umweg)
		_slab(root, "Eiszunge%d" % n, Vector3(0, FIELD_Y - 0.25, mid), Vector3(2.0, 0.5, gap + 0.2), "stone", ICE)
		var bx0 := float(c[2])
		var bx1 := float(c[3])
		_slab(root, "Schneebruecke%d" % n, Vector3((bx0 + bx1) * 0.5, FIELD_Y - 0.25, mid), Vector3(bx1 - bx0, 0.5, gap + 0.2), "stone", SNOW)
		# Spaltenwände aus Eis bis tief hinunter, unten der Tod
		_slab(root, "SpalteNord%d" % n, Vector3(0, FIELD_Y - 4.0, z0 - 0.2), Vector3(FIELD_HALF * 2.0 + 1.5, 7.5, 0.4), "", ICE)
		_slab(root, "SpalteSued%d" % n, Vector3(0, FIELD_Y - 4.0, z1 + 0.2), Vector3(FIELD_HALF * 2.0 + 1.5, 7.5, 0.4), "", ICE)
		_kill(root, "SpalteGrund%d" % n, Vector3(0, FIELD_Y - 5.5, mid), Vector3(FIELD_HALF * 2.0 + 2.0, 2.0, gap))
		n += 1
	# Eissäulen gliedern das Feld; aus ihnen brechen später die Eiswichte
	var k := 1
	for p in [Vector3(-3.5, FIELD_Y, -96), Vector3(3.0, FIELD_Y, -116), Vector3(-2.5, FIELD_Y, -136), Vector3(4.5, FIELD_Y, -139)]:
		var col := _static(root, "Eissaeule%d" % k, p, "")
		k += 1
		_shape_box(col, Vector3(1.4, 3.2, 1.4), Vector3(0, 1.6, 0), _surface(ICE, 0.15))
	# In jeder Säule ein Eiswicht (Paul, 14.12.: auch die letzten beiden, schwerer)
	for e in [["Eiswicht1", 1], ["Eiswicht2", 2], ["Eiswicht3", 3], ["Eiswicht4", 4]]:
		_ice_wraith(root, e[0], "Eissaeule%d" % e[1])
	_checkpoint(root, "l6_gletscher", Vector3(0, FIELD_Y, -92))
	_coin(root, Vector3(7.3, 16.4, -105.8))   # auf der Schneebrücke (Umweg)


## Eisfall: zwei Eiswände übereinander (je 4,5 m), dazwischen ein Absatz mit Juwel 3.
func _eisfall(root: Node) -> void:
	_ice_wall(root, "Wand3", Vector3(0, FIELD_Y, -148), Vector3(9.4, 4.5, 2.75), 3)
	_jewel(root, "Juwel3", Vector3(2.6, FIELD_Y + 4.9, -149.4), "jewel_l6_3")
	_ice_wall(root, "Wand4", Vector3(0, FIELD_Y + 4.5, -150.3), Vector3(9.4, 4.5, 4.0), 3)
	_checkpoint(root, "l6_eisfall", Vector3(0, FIELD_Y, -144))


## Aussicht mit Portal hinter dem Eisfall (Boden y 25).
const VISTA_Y := 25.0
const VISTA_Z0 := -154.2
const VISTA_Z1 := -178.0

func _aussicht(root: Node) -> void:
	_open_band(root, "Aussicht", VISTA_Z0, VISTA_Z1, -8, 8, VISTA_Y, SNOW)
	# Kante zum Tal: niedriger Schneewall, darüber eine unsichtbare Grenze (Blick bleibt frei)
	_slab(root, "AussichtRand", Vector3(0, VISTA_Y + 0.4, VISTA_Z1 - 0.2), Vector3(16.6, 0.8, 0.4), "stone", SNOW)
	_collider_only(root, "AussichtGrenze", Vector3(0, VISTA_Y + 2.5, VISTA_Z1 - 0.2), Vector3(16.6, 5.0, 0.4))
	_character(root, "Dorfbewohner", Vector3(2, VISTA_Y, -162), "res://assets/village/villager.glb", Vector3(0, 160, 0), 1.7)
	_character(root, "Kapitaen", Vector3(-2, VISTA_Y, -162), "res://assets/prolog/captain.glb", Vector3(0, 200, 0), 1.8)
	var vista := _area_box(root, "AussichtTrigger", Vector3(0, VISTA_Y + 1.0, -160), Vector3(8, 3, 3), "res://scripts/cutscene_trigger.gd")
	vista.set("cutscene", NodePath("../AussichtCutscene"))
	vista.set("once_flag", "l6_vista_seen")
	vista.set("note_id", "lost_city_glimpse")
	# Schwenk von den Gefährten auf die Stadtsilhouette (StadtFerne), Issue 12
	_cutscene(root, "AussichtCutscene", 9.0, [
		[0.0, Vector3(0.6, VISTA_Y + 2.4, -155.5), Vector3(0, VISTA_Y + 1.3, -166)],
		[2.2, Vector3(0.4, VISTA_Y + 2.5, -157), Vector3(-1, VISTA_Y + 1.3, -170)],
		[6.5, Vector3(-5.5, VISTA_Y + 2.7, -167), Vector3(-15, VISTA_Y, -251)],
		[9.0, Vector3(-6, VISTA_Y + 2.7, -168.5), Vector3(-15, VISTA_Y, -251)]],
		[[".", 3.6, "say", ["", "Im Tal stehen die Tore. Das ist die verlorene Stadt."]],
		[".", 8.8, "clear_text", []]])
	_city_silhouette(root)
	_portal(root, Vector3(0, VISTA_Y, -170), "res://scenes/act2_end.tscn")


func _city_silhouette(parent: Node) -> void:
	# Tor aus Level 1 als Umriss links neben dem Portal (dort ist die Sicht vom Aussichtspunkt
	# frei), Säulen daneben, ein gedämpft grünes Tal darunter. Nur Kulisse, keine Kollision.
	var holder := Node3D.new()
	holder.name = "StadtFerne"
	# Wie früher 7,2 m unter der Aussicht und 81 m hinter ihrem Anfang
	holder.position = Vector3(0, VISTA_Y - 7.2, VISTA_Z0 - 97.0)
	parent.add_child(holder)
	for entry in [
			["Tor", "res://assets/ruins/gate_realistic.glb", 18.0, Vector3(-15, 8.57, 0), -8.0],
			["SaeuleL1", "res://assets/ruins/pillar.glb", 3.4, Vector3(-27, 0, 4), 4.0],
			["SaeuleR1", "res://assets/ruins/pillar.glb", 3.4, Vector3(15, 0, -2), -6.0],
			["SaeuleL2", "res://assets/ruins/pillar.glb", 2.6, Vector3(-36, 0, 10), 12.0],
			["SaeuleR2", "res://assets/ruins/ruin_pillar_broken.glb", 10.0, Vector3(22, 4.76, 4), -20.0]]:
		var model := (load(entry[1]) as PackedScene).instantiate() as Node3D
		model.name = entry[0]
		model.scale = Vector3.ONE * float(entry[2])
		model.position = entry[3]
		model.rotation_degrees.y = entry[4]
		holder.add_child(model)
	var valley := MeshInstance3D.new()
	valley.name = "Tal"
	var plane := PlaneMesh.new()
	plane.size = Vector2(320, 130)
	plane.material = _mat(Color(0.36, 0.45, 0.33), 1.0)
	valley.mesh = plane
	valley.position = Vector3(0, -0.3, -10)   # erst hinter der Aussicht, nicht unter dem Pass
	holder.add_child(valley)


# Hebel -> Steg, ohne das Hebel-Skript anzufassen.
# Liegt als eigene Datei, der Builder setzt nur die Pfade.
