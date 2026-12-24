extends RefCounted
## Pfeil der Tempelfallen als ein Mesh: Holzschaft, Obsidianspitze, Sehnenwicklung, drei Federn.
## Spitze nach +y, Mitte im Ursprung. Für plate_dart_trap.gd, dart_wall.gd und liegende Pfeile.

const LENGTH := 0.85

static var _mesh: ArrayMesh
static var _trail: ArrayMesh


static func mesh() -> ArrayMesh:
	if _mesh:
		return _mesh
	_mesh = ArrayMesh.new()
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.011
	shaft.bottom_radius = 0.013
	shaft.height = LENGTH
	shaft.radial_segments = 7
	shaft.rings = 1
	_add(shaft, [Transform3D()], Color(0.52, 0.36, 0.2), 0.8)
	var tip := CylinderMesh.new()
	tip.top_radius = 0.0
	tip.bottom_radius = 0.036
	tip.height = 0.13
	tip.radial_segments = 4
	tip.rings = 1
	# Flach wie eine geschlagene Klinge
	_add(tip, [Transform3D(Basis.from_scale(Vector3(1, 1, 0.4)), Vector3(0, LENGTH / 2 + 0.05, 0))], Color(0.1, 0.11, 0.14), 0.18)
	var wrap := CylinderMesh.new()
	wrap.top_radius = 0.019
	wrap.bottom_radius = 0.019
	wrap.height = 0.05
	wrap.radial_segments = 7
	wrap.rings = 1
	_add(wrap, [Transform3D(Basis(), Vector3(0, LENGTH / 2 - 0.03, 0)), Transform3D(Basis(), Vector3(0, -LENGTH / 2 + 0.2, 0))], Color(0.82, 0.74, 0.58), 0.9)
	# Federn als schräg geschnittene Blätter
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var out := Vector3(cos(TAU * i / 3), 0, sin(TAU * i / 3))
		var low := -LENGTH / 2
		var points := [out * 0.012 + Vector3.UP * (low + 0.18), out * 0.05 + Vector3.UP * (low + 0.12), out * 0.055 + Vector3.UP * (low - 0.01), out * 0.012 + Vector3.UP * (low + 0.02)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_normal(out.cross(Vector3.UP))
			st.add_vertex(points[k])
	st.set_material(_mat(Color(0.18, 0.42, 0.36), 0.95))
	st.commit(_mesh)
	return _mesh


## Blasser Luftstreif hinter einem fliegenden Pfeil (Kind des Pfeils).
static func trail() -> MeshInstance3D:
	if _trail == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side in [Vector3.RIGHT, Vector3.BACK]:
			var low := -LENGTH / 2
			for p: Array in [[-1, 0], [1, 0], [0, 1]]:
				st.set_color(Color(1, 0.95, 0.85, 0.0 if p[1] else 0.34))
				st.add_vertex(side * 0.022 * p[0] + Vector3.UP * (low - 1.0 * p[1]))
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.vertex_color_use_as_albedo = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		st.set_material(mat)
		_trail = st.commit()
	var node := MeshInstance3D.new()
	node.mesh = _trail
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


static func _add(part: PrimitiveMesh, places: Array, color: Color, rough: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for place: Transform3D in places:
		st.append_from(part, 0, place)
	st.set_material(_mat(color, rough))
	st.commit(_mesh)


static func _mat(color: Color, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Hauch von Eigenlicht: Im dunklen Tempel sieht man den Pfeil kommen
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.22
	return mat
