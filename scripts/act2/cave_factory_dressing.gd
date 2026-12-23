extends Node3D
## Deko der Höhlenfabrik: Säulen, Regale, Fässer, Schrott, Schmelztiegel, Loren, Geröll, Lichtstrahlen,
## Funken und Staub. Nichts davon gehört zu einem Rätsel. Größere Stücke halten den Spieler auf.
## Wird von cave_factory.gd (build) erzeugt; die Wege und Sprünge bleiben frei.

const SHAFT := preload("res://assets/cave/factory_stone/light_shaft.gdshader")

var lvl: Node3D
var up := 6.0


func build(level: Node3D) -> void:
	lvl = level
	up = level.UP
	_entry_hall()
	_well()
	_sand_part()
	_dam_and_pit()
	_machine_floor()
	_shafts()
	_air()


## Modell in Höhe `height` aufstellen. `solid` 0 = nur Optik, sonst Anteil der Grundfläche, der sperrt.
func put(asset: String, at: Vector3, height: float, yaw := 0.0, solid := 0.85) -> Node3D:
	var path := "props/" + asset
	var model: Node3D = lvl.prop(path, at, height, yaw)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.visibility_range_end = 130.0 if height > 3.0 else 85.0
	if solid > 0.0:
		var extent: Vector3 = lvl.bounds[path].size * model.scale.x
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(extent.x * solid, height, extent.z * solid)
		shape.shape = box
		body.add_child(shape)
		body.position = at + Vector3.UP * height / 2
		body.rotation.y = yaw
		add_child(body)
	return model


func _fire(at: Vector3, height: float) -> void:
	put("stone_brazier", at, height, 0.3, 0.7)
	lvl.light(at + Vector3.UP * (height + 0.6), Color(1.0, 0.62, 0.3), 7, 1.0)
	var p := GPUParticles3D.new()
	p.amount = 44
	p.lifetime = 0.8
	p.preprocess = 0.8
	p.position = at + Vector3.UP * height * 0.92
	p.visibility_aabb = AABB(Vector3(-1, -0.5, -1), Vector3(2, 3, 2))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = height * 0.24
	pm.direction = Vector3.UP
	pm.spread = 8.0
	pm.initial_velocity_min = 0.7
	pm.initial_velocity_max = 1.5
	pm.gravity = Vector3(0, 0.8, 0)
	var shrink := CurveTexture.new()
	shrink.curve = Curve.new()
	shrink.curve.add_point(Vector2(0, 1))
	shrink.curve.add_point(Vector2(1, 0))
	pm.scale_curve = shrink
	p.process_material = pm
	var ball := SphereMesh.new()
	ball.radius = 0.1 * height
	ball.height = 0.34 * height
	ball.radial_segments = 8
	ball.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(1.0, 0.42, 0.1, 0.45)
	ball.material = mat
	p.draw_pass_1 = ball
	add_child(p)


func _entry_hall() -> void:
	for z in [-19.5, -28.4, -39.5]:
		for x in [-16.3, 16.3]:
			put("factory/stone_pillar", Vector3(x, 0, z), 12.4, 0.0, 0.8)
	# Mit Abstand zu den Kerben des Geheimgangs (z -37,3): Das Regal verdeckte sie von der Halle aus.
	put("factory/tool_shelf", Vector3(17.0, 0, -31.8), 3.4, -PI / 2)
	put("factory/barrel_stack", Vector3(15.6, 0, -43.0), 1.9, -0.7)
	put("factory/barrel_stack", Vector3(-10.0, 0, -14.0), 1.7, 0.2)
	put("factory/scrap_heap", Vector3(-15.6, 0, -49.3), 1.7, 0.5)
	put("mine_cart", Vector3(-3.5, 0, -30), 1.4, 0.12)
	_rails(Vector3(-3.5, 0, -14), Vector3(-3.5, 0, -44))
	put("gear_wall", Vector3(17.75, 3.2, -14.8), 4.0, -PI / 2, 0.0)
	put("wall_chains", Vector3(-17.7, 3.0, -23.8), 3.0, PI / 2, 0.0)
	put("cave_boulders", Vector3(-16.2, 0, -44.2), 1.6, 1.1)


## Der Brunnenraum bleibt schlicht: nur Feuerschalen und Tropfsteine in den Ecken.
func _well() -> void:
	var r: AABB = lvl.WELL_ROOM
	var y := r.position.y
	_fire(Vector3(-19.6, y, -26.0), 1.1)
	_fire(Vector3(-6.6, y, -28.5), 1.1)
	put("stalagmites", Vector3(-19.6, y, -33.6), 2.6, 0.4)
	put("stalagmites", Vector3(-6.4, y, -20.5), 2.0, 2.0)
	put("cave_boulders", Vector3(-12.6, y, -34.2), 1.1, 0.8)
	put("factory/barrel_stack", Vector3(-9.2, lvl.MID_ROOM.position.y, -30.9), 1.3, -0.6)


func _sand_part() -> void:
	# In den Nischen auf Steinsockeln, sonst halb im Treibsand versunken
	for spot: Array in [["factory/foundry_crucible", Vector3(-50.5, 0, -67.5), 5.5, PI / 2], ["factory/gear_machine", Vector3(51.5, 0, -93.5), 5.0, -PI / 2],
			["factory/foundry_crucible", Vector3(48.0, 0, -67.5), 5.0, -PI / 2]]:
		var at: Vector3 = spot[1]
		lvl._block(at + Vector3(-3, -1, -3.4), at + Vector3(3, 0.5, 3.4), lvl._floor_mat)
		put(spot[0], at + Vector3.UP * 0.5, spot[2], spot[3])
		lvl.light(at + Vector3(0, 6, 0), Color(1.0, 0.66, 0.35), 13, 1.2)
	put("factory/scrap_heap", Vector3(-22, -0.7, -72), 3.4, 0.4)
	put("factory/scrap_heap", Vector3(24, -0.8, -79), 3.0, 2.1)
	put("factory/scrap_heap", Vector3(-40, -0.6, -86), 3.8, 1.2)
	var cart := put("mine_cart", Vector3(21, -0.7, -98), 2.0, 0.8)
	cart.rotation.z = 0.35
	put("cave_boulders", Vector3(-18, -0.5, -95), 2.4, 0.3)
	put("cave_boulders", Vector3(39, -0.6, -74), 3.2, 1.8)
	put("cave_boulders", Vector3(-44, -0.4, -100), 2.8, 2.6)
	put("factory/barrel_stack", Vector3(-9, 0, -54.6), 1.9, 0.3)
	put("factory/tool_shelf", Vector3(12, 0, -53.6), 3.6, PI)
	put("factory/barrel_stack", Vector3(27, 0, -55.0), 2.0, 2.4)
	put("factory/scrap_heap", Vector3(-30, 0, -55.5), 2.0, 1.0)


func _dam_and_pit() -> void:
	put("factory/barrel_stack", Vector3(8.5, up, -104.2), 1.9, 0.4)
	put("factory/scrap_heap", Vector3(-12, up, -104.6), 1.9, 0.2)
	put("factory/foundry_crucible", Vector3(-24, up, -105), 4.6, 0.0)
	put("factory/foundry_crucible", Vector3(24, up, -105), 4.6, PI)
	put("factory/tool_shelf", Vector3(36, up, -103), 3.4, PI)
	for x in [-24.0, 24.0]:
		lvl.light(Vector3(x, up + 5, -105), Color(1.0, 0.6, 0.28), 11, 1.3)


func _machine_floor() -> void:
	# Zwei Reihen Säulen tragen eine Kranbahn
	for row: Array in [[-20.0, [-165.5, -186.0, -208.5]], [22.0, [-165.5, -182.5, -199.2]]]:
		for z: float in row[1]:
			put("factory/stone_pillar", Vector3(row[0], up, z), 13.0, 0.0, 0.8)
		var last: float = row[1][2]
		lvl._block(Vector3(row[0] - 0.45, up + 13.0, last - 1.5), Vector3(row[0] + 0.45, up + 13.9, -163.5), lvl._iron_mat, false)
		lvl._block(Vector3(row[0] - 0.75, up + 13.9, last - 1.5), Vector3(row[0] + 0.75, up + 14.05, -163.5), lvl._iron_mat, false)
	_rails(Vector3(-25.5, up, -162), Vector3(-25.5, up, -220))
	put("mine_cart", Vector3(-25.5, up, -170), 1.7, 0.0)
	put("mine_cart", Vector3(-25.5, up, -203), 1.7, PI)
	# Links hinten: James' Lager und die Schrottnische
	put("explorer_camp", Vector3(-39, up, -204.5), 1.6, 0.8)
	lvl.light(Vector3(-39, up + 1.8, -203), Color(1.0, 0.65, 0.35), 8, 1.0)
	put("factory/scrap_heap", Vector3(-50.5, up, -223), 3.4, 0.7)
	put("factory/foundry_crucible", Vector3(-39.5, up, -220), 5.0, 0.6)
	lvl.light(Vector3(-39, up + 5, -218), Color(1.0, 0.6, 0.28), 12, 1.2)
	put("factory/tool_shelf", Vector3(-20, up, -235.6), 3.6, 0.0)
	put("factory/tool_shelf", Vector3(-15.4, up, -235.0), 3.6, -0.2)
	put("factory/barrel_stack", Vector3(-9.0, up, -230.6), 2.0, 0.6)
	put("factory/barrel_stack", Vector3(-7.4, up, -214.0), 1.8, -0.5)
	_fire(Vector3(-3.9, up, -213.4), 1.2)
	_fire(Vector3(3.9, up, -213.4), 1.2)
	# Kesselhaus und Rand der Grube
	put("factory/barrel_stack", Vector3(31, up, -165.2), 2.0, 2.6)
	put("factory/tool_shelf", Vector3(38.5, up, -163.6), 3.4, PI)
	put("factory/scrap_heap", Vector3(40, up, -196.5), 2.4, 1.4)
	put("factory/foundry_crucible", Vector3(31, up, -197), 4.4, PI)
	lvl.light(Vector3(31, up + 5, -197), Color(1.0, 0.6, 0.28), 11, 1.2)
	put("gear_wall", Vector3(47.7, up + 9.5, -193), 5.0, -PI / 2, 0.0)
	put("gear_wall", Vector3(-47.7, up + 3.4, -165.0), 4.0, PI / 2, 0.0)
	# Zahnradwerk
	put("factory/barrel_stack", Vector3(-45.6, up, -174.8), 1.9, 1.2)
	put("factory/scrap_heap", Vector3(-34, up, -164.8), 2.2, 0.3)
	put("cave_boulders", Vector3(-52, up, -216.8), 2.6, 0.5)
	put("cave_boulders", Vector3(43.0, up, -192.6), 1.8, 1.9)


## Schienen mit Holzschwellen, flach auf dem Boden (nur Optik).
func _rails(a: Vector3, b: Vector3) -> void:
	var length := absf(b.z - a.z)
	var mid := (a + b) / 2
	var wood := StandardMaterial3D.new()
	wood.albedo_texture = preload("res://assets/cave/textures/wood_planks_diffuse_1k.jpg")
	wood.uv1_triplanar = true
	wood.uv1_world_triplanar = true
	for sx in [-0.55, 0.55]:
		lvl._block(mid + Vector3(sx - 0.05, 0.06, -length / 2), mid + Vector3(sx + 0.05, 0.16, length / 2), lvl._iron_mat, false)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	var plank := BoxMesh.new()
	plank.size = Vector3(1.7, 0.08, 0.26)
	many.mesh = plank
	many.instance_count = int(length / 0.9)
	for i in many.instance_count:
		var at := Vector3(a.x + lvl.rng.randf_range(-0.06, 0.06), a.y + 0.03, minf(a.z, b.z) + (i + 0.5) * 0.9)
		many.set_instance_transform(i, Transform3D(Basis(Vector3.UP, lvl.rng.randf_range(-0.05, 0.05)), at))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = wood
	add_child(node)


## Kühles Tageslicht fällt durch Löcher im Gewölbe, als Gegensatz zu Lampen und Glut.
func _shafts() -> void:
	for at: Vector3 in [Vector3(-24, 0, -78), Vector3(20, 0, -126), Vector3(-12, up, -181), Vector3(26, up, -214)]:
		var top: float = lvl.ceiling_at(at.x, at.z) - 1.5
		var height := top - at.y
		var cone := MeshInstance3D.new()
		var tube := CylinderMesh.new()
		tube.top_radius = 1.6
		tube.bottom_radius = 5.5
		tube.height = height
		tube.cap_top = false
		tube.cap_bottom = false
		tube.radial_segments = 32
		cone.mesh = tube
		var mat := ShaderMaterial.new()
		mat.shader = SHAFT
		cone.material_override = mat
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cone.position = Vector3(at.x, at.y + height / 2, at.z)
		add_child(cone)
		var hole: MeshInstance3D = lvl._lamp_mesh(Vector3(at.x, top + 0.3, at.z), Color(0.75, 0.88, 1.0), 1.7)
		hole.scale.y = 0.25
		var spot := SpotLight3D.new()
		spot.position = Vector3(at.x, top - 1.0, at.z)
		spot.rotation.x = -PI / 2
		spot.light_color = Color(0.72, 0.86, 1.0)
		spot.light_energy = 14.0
		spot.spot_range = height + 6.0
		spot.spot_angle = 11.0
		spot.spot_attenuation = 0.6
		spot.shadow_enabled = true
		add_child(spot)


## Funken über der Glut, Staub in der Halle.
func _air() -> void:
	_motes(Vector3(0, -4, -134), Vector3(48, 4, 24), 220, 7.0, Vector3(0.4, 1.7, 0), Color(1.0, 0.5, 0.15), 0.07, 3.0)
	_motes(Vector3(0, 14, -80), Vector3(44, 13, 26), 160, 14.0, Vector3(0.15, 0.05, 0.1), Color(0.8, 0.78, 0.7, 0.5), 0.05, 0.0)
	_motes(Vector3(0, 16, -196), Vector3(44, 11, 34), 200, 14.0, Vector3(0.1, 0.06, -0.12), Color(0.8, 0.78, 0.7, 0.5), 0.05, 0.0)


func _motes(at: Vector3, extents: Vector3, amount: int, life: float, drift: Vector3, color: Color, size: float, glow: float) -> void:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.position = at
	p.visibility_aabb = AABB(-extents - Vector3.ONE * 14, extents * 2 + Vector3.ONE * 28)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.direction = drift.normalized()
	pm.spread = 25.0
	pm.initial_velocity_min = drift.length() * 0.6
	pm.initial_velocity_max = drift.length() * 1.3
	pm.gravity = Vector3.ZERO
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.4
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = glow
	quad.material = mat
	p.draw_pass_1 = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
