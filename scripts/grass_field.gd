extends Node
## Verteilt Grashalme über alle Gras-Bodenkacheln, die direkte Kinder dieses Knotens sind.
## Die Halme werden in Blöcken (chunk_size) zu MultiMeshes gebündelt -> wenige Draw Calls,
## und Godot kann Blöcke außerhalb der Kamera wegschneiden.

const BLADE_SHADER := preload("res://assets/terrain/materials/grass_blades.gdshader")
const GRASS_TEXTURE := preload("res://assets/terrain/materials/grass_albedo.png")
const TILE_HALF := 2.0   # Bodenkacheln sind 4 x 4 m, Grasoberfläche bei lokal y = 0

@export var tile_scenes: PackedStringArray = [
	"res://assets/terrain/ground_straight.glb",
	"res://assets/terrain/ground_end.glb",
	"res://assets/terrain/ground_narrow.glb",
	"res://assets/terrain/ground_corner_inner.glb",
	"res://assets/terrain/ground_corner_outer.glb",
]
@export var blades_per_m2: float = 40.0
@export var blade_height: Vector2 = Vector2(0.18, 0.42)   ## min / max in Metern
@export var blade_width: float = 0.05
@export var chunk_size: float = 16.0
@export var visibility_range: float = 60.0                ## Meter, danach werden Halme ausgeblendet
@export var random_seed: int = 1234
@export var clearing := Rect2()
## World-space x/z endpoints, at most eight paths. High-grass hiding zones stay separate.
@export var worn_paths: Array[Vector4] = []
@export var path_half_width: float = 0.8
@export_range(0.0, 1.0) var path_opacity: float = 0.82
@export_range(0.0, 1.0) var path_grass_retention: float = 0.0
## Farbvielfalt: Halme werden fleckenweise gelblicher oder sattgrüner (0 = alle gleich wie bisher).
@export_range(0.0, 1.0) var color_variation: float = 0.0
## Halme wie der Boden beleuchten (0 = wie bisher, Halme von hinten sehr dunkel).
@export_range(0.0, 1.0) var up_normal_blend: float = 0.0
## Wildblumen pro m² (0 = keine). Sie stehen nicht auf ausgetretenen Pfaden.
@export var flowers_per_m2: float = 0.0
@export var flower_colors: PackedColorArray = [
	Color(1.0, 0.84, 0.22), Color(0.96, 0.95, 0.88), Color(0.72, 0.42, 0.95), Color(1.0, 0.42, 0.28),
]

var _style_rng := RandomNumberGenerator.new()   # eigener Zufall: Halmpositionen bleiben wie bisher


func _ready() -> void:
	var path_material: ShaderMaterial
	if not worn_paths.is_empty():
		path_material = ShaderMaterial.new()
		path_material.shader = preload("res://assets/terrain/worn_path.gdshader")
		var padded := worn_paths.duplicate()
		padded.resize(8)
		path_material.set_shader_parameter("paths", padded)
		path_material.set_shader_parameter("path_count", mini(worn_paths.size(), 8))
		path_material.set_shader_parameter("width", path_half_width)
		path_material.set_shader_parameter("opacity", path_opacity)
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	_style_rng.seed = random_seed + 77
	var chunks := {}   # Vector2i -> Array[Transform3D]
	var flower_chunks := {}
	# Grafikstufe "Niedrig" (Autoload GameSettings): halb so viele Halme
	var settings := get_node_or_null("/root/GameSettings")
	var density := blades_per_m2 * (float(settings.call("grass_factor")) if settings else 1.0)
	var per_tile := int(density * (TILE_HALF * 2.0) * (TILE_HALF * 2.0))
	var flower_density := flowers_per_m2 * (float(settings.call("grass_factor")) if settings else 1.0)

	for tile in get_children():
		if tile.has_method("random_top_point"):
			_scatter_on_island(tile, rng, chunks, density)
			continue
		if not (tile is Node3D and tile.scene_file_path in tile_scenes):
			continue
		var xf: Transform3D = (tile as Node3D).global_transform
		if path_material:
			for mi in tile.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).material_overlay = path_material
		_scatter_tile(xf, rng, chunks, per_tile, flower_density, flower_chunks)
	for xf in _extra_surfaces():
		_scatter_tile(xf, rng, chunks, per_tile, flower_density, flower_chunks)

	var mesh := _make_blade_mesh()
	_build_chunks(chunks, mesh, "Grass", settings)
	if not flower_chunks.is_empty():
		_build_chunks(flower_chunks, _make_flower_mesh(), "Flowers", settings)


func _scatter_tile(xf: Transform3D, rng: RandomNumberGenerator, chunks: Dictionary,
		per_tile: int, flower_density: float, flower_chunks: Dictionary) -> void:
	for i in per_tile:
		var local := Vector3(rng.randf_range(-TILE_HALF, TILE_HALF), 0.0, rng.randf_range(-TILE_HALF, TILE_HALF))
		var pos: Vector3 = xf * local
		if clearing.has_point(Vector2(pos.x, pos.z)):
			continue
		var on_path := _on_path(Vector2(pos.x, pos.z))
		if on_path and (path_grass_retention <= 0.0 or rng.randf() >= path_grass_retention):
			continue
		var h := rng.randf_range(blade_height.x, blade_height.y)
		if on_path:
			h *= 0.55
		var basis := Basis(Vector3.UP, rng.randf() * TAU) \
				* Basis(Vector3.RIGHT, rng.randf_range(-0.25, 0.25)) \
				* Basis.from_scale(Vector3(1.0, h, 1.0))
		var key := Vector2i(floori(pos.x / chunk_size), floori(pos.z / chunk_size))
		if not chunks.has(key):
			chunks[key] = []
		chunks[key].append(Transform3D(basis, pos))
	_scatter_flowers(xf, flower_density, flower_chunks)


## Für durchgehende Wiesen ohne einzelne GLB-Kacheln.
func _extra_surfaces() -> Array[Transform3D]:
	return []


func _build_chunks(chunks: Dictionary, mesh: Mesh, prefix: String, settings: Node) -> void:
	for key in chunks:
		var xforms: Array = chunks[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = xforms.size()
		for i in xforms.size():
			mm.set_instance_transform(i, xforms[i])
			# r: Zufall für die Farbe, g: Index der Blütenfarbe
			mm.set_instance_custom_data(i, Color(_style_rng.randf(), float(_style_rng.randi() % 4), 0.0, 0.0))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%d_%d" % [prefix, key.x, key.y]
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = visibility_range
		mmi.visibility_range_end_margin = 8.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		mmi.add_to_group("grass_chunks")
		if settings:
			settings.call("apply_grass", mmi)
		add_child(mmi)

## Organische Inseln (swamp_island.gd) liefern selbst Punkte auf ihrer Grasfläche.
func _scatter_on_island(island: Node, rng: RandomNumberGenerator, chunks: Dictionary, density: float) -> void:
	var count := int(density * float(island.call("top_area")))
	for i in count:
		var pos: Vector3 = island.call("random_top_point", rng)
		if clearing.has_point(Vector2(pos.x, pos.z)):
			continue
		var h := rng.randf_range(blade_height.x, blade_height.y)
		var basis := Basis(Vector3.UP, rng.randf() * TAU) 				* Basis(Vector3.RIGHT, rng.randf_range(-0.25, 0.25)) 				* Basis.from_scale(Vector3(1.0, h, 1.0))
		var key := Vector2i(floori(pos.x / chunk_size), floori(pos.z / chunk_size))
		if not chunks.has(key):
			chunks[key] = []
		chunks[key].append(Transform3D(basis, pos))


## Wildblumen auf einer Bodenkachel: einzeln oder in kleinen Grüppchen.
func _scatter_flowers(xf: Transform3D, density: float, flower_chunks: Dictionary) -> void:
	if density <= 0.0:
		return
	var area := (TILE_HALF * 2.0) * (TILE_HALF * 2.0)
	var count := int(density * area) + (1 if _style_rng.randf() < fmod(density * area, 1.0) else 0)
	for i in count:
		var pos: Vector3 = xf * Vector3(_style_rng.randf_range(-TILE_HALF, TILE_HALF), 0.0, _style_rng.randf_range(-TILE_HALF, TILE_HALF))
		if clearing.has_point(Vector2(pos.x, pos.z)) or _on_path(Vector2(pos.x, pos.z), path_half_width + 0.4):
			continue
		var s := _style_rng.randf_range(0.75, 1.25)
		var basis := Basis(Vector3.UP, _style_rng.randf() * TAU) \
				* Basis(Vector3.RIGHT, _style_rng.randf_range(-0.2, 0.2)) * Basis.from_scale(Vector3.ONE * s)
		var key := Vector2i(floori(pos.x / chunk_size), floori(pos.z / chunk_size))
		if not flower_chunks.has(key):
			flower_chunks[key] = []
		flower_chunks[key].append(Transform3D(basis, pos))


func _on_path(point: Vector2, half_width := -1.0) -> bool:
	var limit := path_half_width if half_width < 0.0 else half_width
	for line in worn_paths:
		var a := Vector2(line.x, line.y)
		var b := Vector2(line.z, line.w)
		var closest := Geometry2D.get_closest_point_to_segment(point, a, b)
		if point.distance_to(closest) < limit:
			return true
	return false


## Ein Halm: 1 m hoch (wird pro Instanz skaliert), spitz zulaufend, leicht gebogen
func _make_blade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 3
	var pts: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	for s in segments + 1:
		var t := float(s) / segments          # 0 = Wurzel, 1 = Spitze
		var w := blade_width * (1.0 - t) * 0.5
		var lean := t * t * 0.18
		pts.append(Vector3(-w, t, lean)); uvs.append(Vector2(0.0, 1.0 - t))
		pts.append(Vector3(w, t, lean)); uvs.append(Vector2(1.0, 1.0 - t))
	for s in segments:
		var a := s * 2
		for idx in [a, a + 1, a + 2, a + 1, a + 3, a + 2]:
			st.set_color(Color(0, 0, 0, 0))
			st.set_normal(Vector3(0, 0.5, -1).normalized())
			st.set_uv(uvs[idx])
			st.add_vertex(pts[idx])
	var mesh := st.commit()
	mesh.surface_set_material(0, _make_material())
	return mesh


## Eine Wildblume (echte Größe, ca. 0,4 m): dünner Stiel, Blüte aus drei gekreuzten Rauten.
## Vertex-Farbe a = 1 markiert die Blüte, der Shader färbt sie mit flower_colors.
func _make_flower_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := 0.42
	var w := 0.012
	var stem: Array[Vector3] = [Vector3(-w, 0, 0), Vector3(w, 0, 0), Vector3(-w * 0.6, top, 0.03), Vector3(w * 0.6, top, 0.03)]
	for idx in [0, 1, 2, 1, 3, 2]:
		st.set_color(Color(0, 0, 0, 0))
		st.set_normal(Vector3(0, 0.5, -1).normalized())
		st.set_uv(Vector2(0.5, 1.0 - stem[idx].y / top))
		st.add_vertex(stem[idx])
	var c := Vector3(0, top + 0.02, 0.03)
	var r := 0.085
	for axis in [Vector3(r, 0, 0), Vector3(0, 0, r), Vector3(r, 0, r).normalized() * r]:
		var side: Vector3 = axis
		var up := Vector3(0, r * 0.6, 0) if axis != Vector3(r, 0, r).normalized() * r else Vector3(-r, 0, r).normalized() * r
		var quad: Array[Vector3] = [c - side, c - up, c + side, c + up]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_color(Color(1, 1, 1, 1))
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(0.5, 0.0))
			st.add_vertex(quad[idx])
	var mesh := st.commit()
	mesh.surface_set_material(0, _make_material())
	return mesh


func _make_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = BLADE_SHADER
	mat.set_shader_parameter("albedo_tex", GRASS_TEXTURE)
	mat.set_shader_parameter("color_variation", color_variation)
	mat.set_shader_parameter("up_normal_blend", up_normal_blend)
	var cols := PackedVector3Array()
	for i in 4:
		var col: Color = flower_colors[i % flower_colors.size()] if not flower_colors.is_empty() else Color.WHITE
		cols.append(Vector3(col.r, col.g, col.b))
	mat.set_shader_parameter("flower_colors", cols)
	return mat
