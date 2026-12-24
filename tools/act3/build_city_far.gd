extends SceneTree
## Baut Jakulo für die Ferne aus Level 8 (assets/level8/city_far.res), gezeigt von
## scripts/act3/city_model.gd in Level 6, Level 7 und im Abspann.
## Aufruf: godot --headless --path . -s res://tools/act3/build_city_far.gd
##
## Übernommen wird, was man von außen sieht: Mauern, Treppen, Wasser und Rasen werden je Material
## zu einer Fläche verschmolzen, von Modellen (Häuser, Bäume, Pyramide) nur Datei und Plätze.
## Kleinkram, Figuren, Gras und die Grüfte unter der Erde bleiben weg. Unter Platz, Terrassen und
## Pyramide kommen Sockel bis zum Talboden: In Level 8 sieht sie nie jemand von außen.

const Data := preload("res://scripts/act3/city_model_data.gd")
const OUT := "res://assets/level8/city_far.res"
const MIN_BLOCK := 0.7          ## kleinere Steinteile sieht man aus 100 m nicht
const MIN_MODEL := 1.6
## Hausrat in den Häusern und kleine Pflanzen: aus der Ferne nicht zu sehen, kosten aber Ladezeit
const SKIP := ["sleeping_mat", "loom", "wall_shelf", "stone_hearth", "clay_pots", "monstera", "fern_large",
	"heliconia", "lily_pad_realistic", "swamp_log", "spring_well"]
const CLIFF_Z := 28.0           ## ab hier gehört alles zum Fels mit der Tür
const LOW := -12.9
const PLINTHS := [
	[Vector3(-25.2, LOW, -62.6), Vector3(25.2, -0.55, 5.2)],       # Platz und Vorhalle
	[Vector3(-6.6, LOW, 4.0), Vector3(6.6, -1.0, 16.0)],           # Tempeltreppe
	[Vector3(-9.0, LOW, 16.0), Vector3(9.0, -1.0, 30.0)],
	[Vector3(34.0, LOW, -37.0), Vector3(84.0, -0.5, 10.0)],        # Terrassen
	[Vector3(24.6, LOW, -12.1), Vector3(34.0, -1.0, -4.9)],
	[Vector3(25.2, LOW, -37.2), Vector3(37.4, -0.5, -24.0)],       # Turm und Gräbertreppe
	[Vector3(-34.0, LOW, -15.8), Vector3(-24.0, -9.0, -9.2)],      # Treppe ins Wasserviertel
	[Vector3(-93.3, LOW, -57.3), Vector3(-33.0, -11.9, 10.3)],     # Seebett
]

var _tools := {}                ## [cliff, Schlüssel] -> [SurfaceTool, Material]
var _models := {}               ## [cliff, Datei, Knoten] -> Plätze


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.get_node("GameState").reset()
	var level := (load("res://scenes/level_8.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(level)
	current_scene = level
	for part: Node3D in level.parts:
		part.show()
	for part: Node3D in level.parts:
		var deep: bool = part == level.tombs
		for node: GeometryInstance3D in part.find_children("*", "GeometryInstance3D", true, false):
			if node.is_visible_in_tree():
				_take(node, part, deep)
	for pair: Array in PLINTHS:
		_box(pair[0], pair[1], level._wall_mat, false)
	_box(Vector3(-14, LOW, 29.4), Vector3(14, -1.0, 31.4), level._rock_mat, true)
	var foot := _bounds(level.plaza.get_node("Pyramide"))
	_box(Vector3(foot.position.x, LOW, foot.position.z), Vector3(foot.end.x, foot.position.y + 0.3, foot.end.z), level._wall_mat, false)
	var data := Data.new()
	data.stone = _commit(false)
	data.cliff = _commit(true)
	var count := 0
	for key: Array in _models:
		data.models.append({"scene": key[1], "node": key[2], "places": _models[key], "cliff": key[0]})
		count += _models[key].size()
	var err := ResourceSaver.save(data, OUT, ResourceSaver.FLAG_COMPRESS)
	print("%s: Fehler %d, %d Flächen, %d Modelle an %d Plätzen, %d KB" % [OUT, err, data.stone.get_surface_count(), data.models.size(), count,
		FileAccess.get_file_as_bytes(OUT).size() / 1024])
	quit(err)


func _bounds(node: Node3D) -> AABB:
	var box := AABB()
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var part := mesh.global_transform * mesh.get_aabb()
		box = part if not box.has_volume() else box.merge(part)
	return box


func _take(node: GeometryInstance3D, part: Node3D, deep: bool) -> void:
	if node is MultiMeshInstance3D:
		if node.has_meta("source"):
			var source: Array = node.get_meta("source")
			for spot: Transform3D in source[2]:
				var place := node.global_transform * spot
				# Der Ring aus Bäumen steht im Tal, dort pflanzt jedes Level selbst
				if absf(place.origin.x) < 100.0 and place.origin.y > -6.0 and place.origin.z < 40.0:
					_place(source[0], source[1], place, false)
		return
	var mesh := node as MeshInstance3D
	if mesh == null or mesh.mesh == null or mesh.skin != null:
		return
	var up: Node = mesh
	while up != part:
		if up is CharacterBody3D:
			return
		up = up.get_parent()
	var box := mesh.global_transform * mesh.get_aabb()
	if box.size.x > 300.0 or box.end.y < -11.0 or deep and box.end.y < 0.5:
		return
	var cliff := box.get_center().z > CLIFF_Z and absf(box.get_center().x) < 15.0
	var model := _model_root(mesh, part)
	if model != null:
		if _bounds(model).get_longest_axis_size() >= MIN_MODEL:
			_place(model.scene_file_path, model.get_path_to(mesh), mesh.global_transform, cliff)
		return
	if box.get_longest_axis_size() < MIN_BLOCK:
		return
	for i in mesh.mesh.get_surface_count():
		_melt(mesh.mesh, i, mesh.global_transform, mesh.get_active_material(i), cliff)


func _model_root(node: Node, part: Node) -> Node3D:
	while node != part:
		if node.scene_file_path.ends_with(".glb"):
			return node as Node3D
		node = node.get_parent()
	return null


func _place(file: String, node: NodePath, place: Transform3D, cliff: bool) -> void:
	if file.get_file().get_basename() in SKIP:
		return
	var key := [cliff, file, node]
	if not _models.has(key):
		_models[key] = [] as Array[Transform3D]
	_models[key].append(place)


func _box(a: Vector3, b: Vector3, mat: Material, cliff: bool) -> void:
	var cube := BoxMesh.new()
	cube.size = b - a
	_melt(cube, 0, Transform3D(Basis(), (a + b) / 2), mat, cliff)


## Fläche an die Fläche mit demselben Material hängen.
func _melt(mesh: Mesh, surface: int, place: Transform3D, mat: Material, cliff: bool) -> void:
	if mat == null:
		return
	var key := [cliff, _look(mat)]
	if not _tools.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[key] = [st, mat]
	(_tools[key][0] as SurfaceTool).append_from(mesh, surface, place)


## Gleiches Aussehen, gleicher Schlüssel (jedes Viertel hat eigene Kopien der Materialien).
func _look(mat: Material) -> String:
	if not mat is ShaderMaterial:
		return str(mat.get_instance_id())
	var out: String = mat.shader.resource_path
	for uniform: Dictionary in mat.shader.get_shader_uniform_list():
		var value: Variant = mat.get_shader_parameter(uniform.name)
		out += "|" + (value.resource_path if value is Resource else str(value))
	return out


func _commit(cliff: bool) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for key: Array in _tools:
		if key[0] != cliff:
			continue
		var st: SurfaceTool = _tools[key][0]
		st.index()
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _tools[key][1])
	return mesh
