extends Node3D
## Lokale Ausstattung der Nebenfiguren und des Dorfplatzes.
const BARREL := preload("res://assets/props/barrel.glb")
const CRATE := preload("res://assets/props/crate.glb")
const STUMP := preload("res://assets/deco/tree_stump.glb")
const FIRE := preload("res://assets/deco/campfire.glb")
const PALETTE := [Color("dc4830"), Color("ffbf30"), Color("14877e"), Color("ffdc86")]
var materials := {}


func _ready() -> void:
	var host := get_node("../Schiesstand/Spielleiter")
	_hat(host, false)
	_hat($Gaertner/Model, true)
	_collar($Gaertner/Model, Color("226557"))
	_collar(host, Color("bc3824"))
	_collar($Kraeutersammler/Model, Color("4a3683"))
	var animator := $Kraeutersammler.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	animator.play("Idle")
	animator.speed_scale = 0.78
	_camp()
	_prop(CRATE, Vector3(-10, 0, -1.5), 0.84, 0.38)
	_prop(BARREL, Vector3(-11, 0, -1.8), 1.1, 0)
	_prop(BARREL, Vector3(11.9, 0, 4.1), 0.95, 0)
	_prop(CRATE, Vector3(11.1, 0, 4.6), 0.68, 0.2)
	_prop(CRATE, Vector3(-11, 0, 12), 1.0, -0.3)
	_prop(CRATE, Vector3(-11, 0.94, 12), 0.7, 0.15)
	_garland(Vector3(-4.9, 3.9, 10.9), Vector3(4.9, 3.9, 10.9))
	_garland(Vector3(-12, 4, 3), Vector3(-4.9, 3.9, 10.9))
	_garland(Vector3(4.9, 3.9, 10.9), Vector3(12.4, 4, 4))
	_garland(Vector3(-12, 4, 3), Vector3(-12, 4, 12))
	_garland(Vector3(12.4, 4, 4), Vector3(12.4, 4, 13))


func _prop(scene: PackedScene, point: Vector3, size: float, yaw: float) -> Node3D:
	var prop := scene.instantiate() as Node3D
	prop.position = point
	prop.scale *= size
	prop.rotation.y = yaw
	add_child(prop)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.6 if scene == STUMP or scene == FIRE else 0.42
	cylinder.height = 0.35 if scene == FIRE else 0.8
	shape.shape = cylinder
	shape.position.y = cylinder.height / 2.0
	body.add_child(shape)
	prop.add_child(body)
	return prop


func _mount(actor: Node, bone: String) -> Node3D:
	var skeleton := actor.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var mount := BoneAttachment3D.new()
	skeleton.add_child(mount)
	mount.bone_name = bone
	var pivot := Node3D.new()
	mount.add_child(pivot)
	# Die importierten Skelette verwenden Zentimeter.
	pivot.scale = Vector3.ONE * 100
	return pivot


func _frustum(parent: Node3D, y: float, bottom: float, top: float, height: float, color: Color) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.radial_segments = 20
	shape.rings = 1
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = height
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.position.y = y
	if not materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		materials[color] = mat
	part.material_override = materials[color]
	parent.add_child(part)
	return part


func _hat(actor: Node, wide: bool) -> void:
	var head := _mount(actor, "Head")
	head.position = Vector3(0, 3, 5.5) if wide else Vector3(0, 5, 9)
	if wide:
		_frustum(head, 0.19, 0.235, 0.055, 0.14, Color("b59561"))
		_frustum(head, 0.12, 0.235, 0.235, 0.01, Color("866440"))
		_frustum(head, 0.18, 0.17, 0.15, 0.015, Color("466456"))
	else:
		var cloth := Color("913f32")
		_frustum(head, 0.135, 0.124, 0.13, 0.05, cloth)
		_frustum(head, 0.165, 0.13, 0.128, 0.01, Color("ae7950"))
		_frustum(head, 0.206, 0.128, 0.078, 0.072, cloth)


func _collar(actor: Node, cloth: Color) -> void:
	var neck := _mount(actor, "Head")
	# Stoffbahnen mit Falten und abwechselnd langen Saumspitzen.
	var fabric := SurfaceTool.new()
	fabric.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	for row in 5:
		var ring := PackedVector3Array()
		for i in 32:
			var angle := TAU * i / 32
			var pleat := i % 2
			var r: float = [0.092, 0.148, 0.225, 0.245, 0.25][row]
			r += 0.004 * row * pleat
			var y: float = [0.012, -0.035, -0.08, -0.104, -0.125][row]
			y -= 0.015 * row * absf(cos(angle))
			if row >= 3:
				y -= 0.035 * pleat
			ring.append(Vector3(sin(angle) * r, y, cos(angle) * r * 0.76 - 0.035))
		rings.append(ring)
	for row in 4:
		for i in 32:
			var j := (i + 1) % 32
			var color := cloth if row != 3 else Color("efae39")
			if row == 2 and i % 4 < 2:
				color = cloth.lightened(0.35)
			fabric.set_color(color)
			for index in [i, j, j + 32, i, j + 32, i + 32]:
				fabric.add_vertex(rings[row + (index >> 5)][index % 32])
	fabric.generate_normals()
	var shawl := MeshInstance3D.new()
	shawl.mesh = fabric.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	shawl.material_override = material
	neck.add_child(shawl)


func _garland(start: Vector3, end: Vector3) -> void:
	var across := (end - start).normalized()
	var mesh := ImmediateMesh.new()
	var cloth := StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo = true
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, cloth)
	var last := start
	for i in 12:
		var t := (i + 1) / 12.0
		var point := start.lerp(end, t) - Vector3.UP * sin(t * PI) * 0.65
		mesh.surface_set_color(Color("6a3b1a"))
		var down := Vector3.DOWN * 0.025
		for v in [last, point, last + down, last + down, point, point + down]:
			mesh.surface_add_vertex(v)
		mesh.surface_set_color(PALETTE[i % 4])
		mesh.surface_add_vertex(last + across * 0.07)
		mesh.surface_add_vertex(point - across * 0.07)
		mesh.surface_add_vertex((last + point) * 0.5 + Vector3.DOWN * 0.48)
		last = point
	mesh.surface_end()
	var flags := MeshInstance3D.new()
	flags.mesh = mesh
	add_child(flags)


func _camp() -> void:
	var fire := _prop(FIRE, Vector3(6, 0, 7), 1.1, 0.2)
	_prop(STUMP, Vector3(7.5, 0, 6), 0.65, 1.7)
	_prop(STUMP, Vector3(4.5, 0, 6.3), 0.75, 0.3)
	var light := OmniLight3D.new()
	light.light_color = Color("ff8024")
	light.position.y = 0.6
	light.omni_range = 3.0
	fire.add_child(light)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.emission_enabled = true
	glow.emission = Color("ff560e")
	glow.emission_energy_multiplier = 2.2
	glow.albedo_color = Color("ff8418")
	for i in 7:
		var flame := _frustum(fire, 0.29, 0.094, 0, 0.35 + (i % 3) * 0.09, Color.ORANGE)
		flame.material_override = glow
		flame.position += Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 7) * 0.16
		flame.rotation.z = sin(i * 3.1 + 1) * 0.3
		var flicker := flame.create_tween().set_loops()
		flicker.tween_property(flame, "scale:y", 0.42, 0.18 + i * 0.013)
		flicker.tween_property(flame, "scale:y", 1.18, 0.23 - i * 0.009)
