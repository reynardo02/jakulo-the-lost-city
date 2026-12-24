extends Node3D
## Die Stadt Jakulo zum Ansehen aus der Ferne (Level 6, Level 7, Abspann). Sie ist aus Level 8
## selbst gebaut (tools/act3/build_city_far.gd), also Haus für Haus dieselbe Stadt. Nach Umbauten
## an Level 8 das Werkzeug neu laufen lassen. Keine Kollision, keine Schatten.
## Der Ursprung liegt wie in Level 8 auf dem Platz, der Talboden GROUND_Y darunter.

const DATA := preload("res://assets/level8/city_far.res")
const GROUND_Y := -12.5

var with_cliff := true       ## Fels hinter der Tempeltreppe (in Level 7 kommt dort die Treppe an)
var clear_air := false       ## ohne Nebel des Levels
var icy := false             ## vereist (Abspann „Der Schatzjäger“)
var warm := Vector3.ONE      ## färbt den Stein, wo das Licht viel blauer ist als in Level 8

var _done := {}


func _ready() -> void:
	# Alle Modelle zugleich laden, das dauert sonst zwei Sekunden
	for entry: Dictionary in DATA.models:
		if not ResourceLoader.has_cached(entry.scene):
			ResourceLoader.load_threaded_request(entry.scene)
	_add_stone(DATA.stone, "Mauern")
	if with_cliff:
		_add_stone(DATA.cliff, "Fels")
	for entry: Dictionary in DATA.models:
		if entry.cliff and not with_cliff:
			continue
		var model := (_scene(entry.scene) as PackedScene).instantiate() as Node3D
		var source := model.get_node(entry.node as NodePath) as MeshInstance3D
		_add_many(self, source, entry.places, _dress)
		model.free()
	_done.clear()


func _scene(file: String) -> PackedScene:
	if ResourceLoader.load_threaded_get_status(file) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		return load(file)
	return ResourceLoader.load_threaded_get(file)


func _add_stone(mesh: ArrayMesh, title: String) -> void:
	var node := MeshInstance3D.new()
	node.name = title
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in mesh.get_surface_count():
		node.set_surface_override_material(i, _dress(mesh.surface_get_material(i)))
	add_child(node)


func _dress(mat: Material) -> Material:
	if mat == null or not (clear_air or icy or warm != Vector3.ONE):
		return mat
	if not _done.has(mat):
		var out := without_fog(mat) if clear_air else mat.duplicate() as Material
		if _has_tint(out):
			out.set_shader_parameter("tint", _tint(out) * warm)
		elif out is BaseMaterial3D:
			out.albedo_color *= Color(warm.x, warm.y, warm.z)
		if icy:
			freeze(out)
		_done[mat] = out
	return _done[mat]


static func _has_tint(mat: Material) -> bool:
	return mat is ShaderMaterial and mat.shader.code.contains("uniform vec3 tint ")


## Nicht gesetzt heißt im Shader: weiß.
static func _tint(mat: ShaderMaterial) -> Vector3:
	var value: Variant = mat.get_shader_parameter("tint")
	return value if value is Vector3 else Vector3.ONE


## Stein wird blass und blau, Rasen verschneit, Wasser gefriert.
static func freeze(mat: Material) -> void:
	if mat is BaseMaterial3D:
		mat.emission_enabled = true
		mat.emission = Color(0.6, 0.72, 0.85)
		mat.emission_energy_multiplier = 0.3
	elif mat is ShaderMaterial:
		if _has_tint(mat):
			mat.set_shader_parameter("tint", _tint(mat).lerp(Vector3(1.0, 1.25, 1.6), 0.75))
		if mat.get_shader_parameter("snow_line") != null:
			mat.set_shader_parameter("snow_line", -400.0)
		if mat.get_shader_parameter("flow") != null:
			mat.set_shader_parameter("flow", Vector2.ZERO)
			mat.set_shader_parameter("deep", Color(0.5, 0.68, 0.8))
			mat.set_shader_parameter("shallow", Color(0.78, 0.88, 0.95))


## Kopie eines Materials, die der Nebel des Levels nicht färbt.
static func without_fog(mat: Material) -> Material:
	var copy := mat.duplicate() as Material
	if copy is BaseMaterial3D:
		copy.disable_fog = true
	elif copy is ShaderMaterial:
		copy.shader = _clear_shader(copy.shader)
	return copy


static var _clear_shaders := {}

static func _clear_shader(shader: Shader) -> Shader:
	if not _clear_shaders.has(shader):
		var clear := Shader.new()
		var code := shader.code
		if code.contains("render_mode "):
			var at := code.find("render_mode ") + "render_mode ".length()
			code = code.insert(at, "fog_disabled, ")
		else:
			code = code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode fog_disabled;")
		clear.code = code
		_clear_shaders[shader] = clear
	return _clear_shaders[shader]


## Viele gleiche Modelle als MultiMesh, je Fläche des Modells eines.
static func crowd(parent: Node3D, scene: PackedScene, spots: Array[Transform3D], clear := false, frozen := false) -> void:
	if spots.is_empty():
		return
	var dress := func(mat: Material) -> Material:
		var out := without_fog(mat) if clear else mat
		if frozen:
			out = out.duplicate()
			freeze(out)
		return out
	var model := scene.instantiate() as Node3D
	parent.add_child(model)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or not mesh.visible:
			continue
		var local := model.global_transform.affine_inverse() * mesh.global_transform
		var places: Array[Transform3D] = []
		for spot in spots:
			places.append(spot * local)
		var node := _add_many(parent, mesh, places, dress)
		# Woher das Modell kommt, für tools/act3/build_city_far.gd (ohne Grafik ist das MultiMesh leer)
		node.set_meta("source", [scene.resource_path, model.get_path_to(mesh), places])
	model.free()


static func _add_many(parent: Node3D, source: MeshInstance3D, places: Array, dress: Callable) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	var copy := source.mesh.duplicate() as Mesh
	for i in copy.get_surface_count():
		copy.surface_set_material(i, dress.call(source.get_active_material(i)))
	many.mesh = copy
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node
