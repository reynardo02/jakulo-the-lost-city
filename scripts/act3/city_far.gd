extends "res://scripts/city_vista.gd"
## Jakulo von der Tempeltreppe aus (Level 7): dieselbe Stadt wie im Ausblick von Level 6, aber
## ohne dessen Berghang. Das Gelände drumherum baut level_7_valley.gd. Die Pyramide trägt ihre
## goldene Spitze.


func height_at(x: float, z: float) -> float:
	var at := Vector3(x, 0, z) + position
	return (get_parent().valley.far_height(at.x, at.z) as float) - position.y


func _build_slope() -> void:
	var pyramid := get_node("Pyramide") as Node3D
	var top := AABB()
	var first := true
	for mesh: MeshInstance3D in pyramid.find_children("*", "MeshInstance3D", true, false):
		var box := (global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
		top = box if first else top.merge(box)
		first = false
	var cap := MeshInstance3D.new()
	cap.name = "Goldspitze"
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 5.0
	cone.height = 7.0
	cone.radial_segments = 4
	cone.rings = 1
	cap.mesh = cone
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.74, 0.25)
	gold.metallic = 0.6
	gold.roughness = 0.3
	gold.emission_enabled = true
	gold.emission = Color(1.0, 0.6, 0.15)
	gold.emission_energy_multiplier = 0.9
	gold.disable_fog = true
	cap.material_override = gold
	cap.rotation.y = PI / 4
	cap.position = Vector3(top.get_center().x, top.end.y + 2.6, top.get_center().z)
	add_child(cap)
	_build_plain()


## Vor der Mauer: Prachtstraße von der Tempeltreppe zum Tor, Felder, Kanal und Hütten.
func _build_plain() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	_strip(Rect2(-4.5, -16, 9, 82), Color(0.72, 0.6, 0.42), 0.16)
	_strip(Rect2(-190, 24, 380, 7), Color(0.16, 0.5, 0.55), 0.1, true)
	_strip(Rect2(-6, 23, 12, 9), Color(0.6, 0.52, 0.4), 0.5)
	var greens := [Color(0.5, 0.56, 0.16), Color(0.32, 0.5, 0.14), Color(0.74, 0.62, 0.22), Color(0.24, 0.42, 0.13)]
	for side in [-1, 1]:
		for col in 5:
			for row in 2:
				var x: float = side * (22.0 + col * 24.0)
				_strip(Rect2(x - 10.5, 37 + row * 15, 21, 12.5), greens[rng.randi() % 4], 0.12)
	var hut := preload("res://assets/village/hut.glb")
	var houses: Array[Transform3D] = []
	for i in 34:
		var side := 1 if i % 2 else -1
		houses.append(_stand(side * rng.randf_range(12, 120), rng.randf_range(16.5, 22.0) if i % 3 else rng.randf_range(33.0, 35.5), rng.randf_range(0, TAU), rng.randf_range(0.8, 1.15)))
	_crowd(hut, houses, Color(0.95, 0.88, 0.76))


func _stand(x: float, z: float, yaw: float, size: float, sink := 0.2) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * size), Vector3(x, height_at(x, z) - sink, z))


func _strip(area: Rect2, color: Color, lift: float, shiny := false) -> void:
	var node := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = area.size
	node.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.12 if shiny else 1.0
	mat.metallic = 0.3 if shiny else 0.0
	node.material_override = mat
	node.position = Vector3(area.get_center().x, lift, area.get_center().y)
	add_child(node)


func _crowd(scene: PackedScene, spots: Array[Transform3D], tint := Color.WHITE) -> void:
	crowd(self, scene, spots, tint)


## Viele gleiche Modelle als MultiMesh, je Fläche des Modells eines.
static func crowd(parent: Node3D, scene: PackedScene, spots: Array[Transform3D], tint := Color.WHITE) -> void:
	if spots.is_empty():
		return
	var model := scene.instantiate() as Node3D
	parent.add_child(model)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var local := model.global_transform.affine_inverse() * mesh.global_transform
		if mesh.mesh == null or not mesh.visible:
			continue
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		var copy := mesh.mesh.duplicate() as Mesh
		for i in copy.get_surface_count():
			var mat := mesh.get_active_material(i)
			if mat is BaseMaterial3D:
				mat = mat.duplicate()
				mat.albedo_color *= tint
			copy.surface_set_material(i, mat)
		many.mesh = copy
		many.instance_count = spots.size()
		for i in spots.size():
			many.set_instance_transform(i, spots[i] * local)
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)
	model.free()


## Dschungel im ganzen Kessel: dicht neben Tempel und Treppe, um die Stadt herum bis an den Berg.
func _plant_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6061
	# In Stücken von 60 m, damit alles außerhalb des Bildes wegfällt
	var groups := {}
	for i in 2000:
		var x := rng.randf_range(-175, 175)
		var z := rng.randf_range(-190, 250)
		var inside := absf(x) < 104.0 and z < 20.0 and z > -96.0
		var fields := absf(x) < 134.0 and z >= 14.0 and z < 68.0
		# Tempel und Treppe (lokal z 74 bis 260)
		var temple := absf(x) < 19.0 and z > 60.0
		if temple or fields and rng.randf() < 0.985 or inside and (absf(x) < 26.0 or rng.randf() < 0.86):
			continue
		if absf(z - 27.5) < 6.0 or height_at(x, z) > 46.0:
			continue
		var key := Vector3i(rng.randi() % 3, floori(x / 60.0), floori(z / 60.0))
		if not groups.has(key):
			groups[key] = [] as Array[Transform3D]
		groups[key].append(_stand(x, z, rng.randf() * TAU, rng.randf_range(1.3, 2.4), 0.4))
	for key: Vector3i in groups:
		_crowd(TREES[key.x], groups[key])
