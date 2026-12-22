extends Node3D
## Ferne Stadt im Tal (Level 6). Der Passnebel färbt alles in 80 m Entfernung fast weiß,
## dann wirken Tal und Ruinen wie verschneit. Deshalb:
## - Ruinen und Bäume bekommen Materialien ohne Nebel (Stein behält seine Farbe).
## - Das Tal ("Tal") bekommt valley.gdshader: Gras mit eigenem Dunst zum Horizont.
## - Im Tal stehen Dschungelbäume, damit es grün und bewachsen aussieht.
## - Die Stadt liegt tief unter der Aussicht: Pyramide, Mauern, Häuser, davor die Tore.
## - Zwischen Aussicht und Tal fällt ein Berghang ab (oben Schnee, dann Fels, unten Gras) mit
##   einem Serpentinenpfad zur Stadt. Links, rechts und hinten umschließen Berge den Talkessel.

const VALLEY_SHADER := preload("res://assets/level6/valley.gdshader")
const SLOPE_SHADER := preload("res://assets/level6/slope.gdshader")
const ROCK_TEX := preload("res://assets/cave/textures/rocky_terrain_diffuse_1k.jpg")
const PYRAMID := preload("res://assets/temple/temple_pyramid.glb")
const SHRINE := preload("res://assets/temple/temple_shrine.glb")
const STATUE := preload("res://assets/temple/giant_statue.glb")
const WALL := preload("res://assets/ruins/stone_wall_realistic.glb")
const BIG_GATE := preload("res://assets/ruins/temple_gate_large.glb")
const TREES := [
	preload("res://assets/nature/tree_large.glb"),
	preload("res://assets/nature/tree_medium.glb"),
	preload("res://assets/nature/palm.glb"),
]
## Bäume im Tal (lokale Koordinaten, Ruinen stehen bei x -36..22, z -2..10)
@export var tree_count := 160
@export var tree_area := Rect2(-280, -300, 560, 400)
## In der Stadt und davor bleibt frei, damit der Blick vom Pass auf die Stadt fällt
@export var clearing := Rect2(-95, -110, 190, 220)
## Oberkante des Hangs unter der Aussicht (Weltkoordinaten, Mitte der Kante)
@export var cliff_edge := Vector3(0, 24.5, -178.4)
## Fuß des Hangs (lokales z) und Pfad vom Pass hinunter zum Stadttor (lokal x, z)
@export var slope_foot_z := 36.0
@export var path_points := PackedVector2Array([Vector2(0, 121), Vector2(-26, 106), Vector2(22, 90),
		Vector2(-22, 74), Vector2(18, 58), Vector2(-6, 42), Vector2(0, 16)])

var _noise := FastNoiseLite.new()
var _top := Vector3.ZERO
## Der helle Kalkstein wirkt in der Bergsonne wie Schnee: Ruinen etwas wärmer und dunkler
@export var stone_tint := Color(0.82, 0.76, 0.64)


func _ready() -> void:
	var valley := get_node_or_null("Tal") as MeshInstance3D
	if valley:
		var mat := ShaderMaterial.new()
		mat.shader = VALLEY_SHADER
		valley.material_override = mat
	_build_city()
	for child in get_children():
		if child != valley:
			_strip_fog(child, stone_tint)
	_build_slope()
	_plant_trees()


func _place(scene: PackedScene, pos: Vector3, scale_f: float, yaw_deg: float, node_name: String) -> Node3D:
	var node := scene.instantiate() as Node3D
	node.name = node_name
	node.position = pos
	node.scale = Vector3.ONE * scale_f
	node.rotation_degrees.y = yaw_deg
	add_child(node)
	return node


func _build_city() -> void:
	# Stufenpyramide in der Mitte, dahinter der Talkessel
	_place(PYRAMID, Vector3(0, 0, -55), 2.2, 0.0, "Pyramide")
	_place(BIG_GATE, Vector3(0, 0, -18), 2.4, 0.0, "Pyramidentor")
	_place(STATUE, Vector3(-12, 0, -16), 1.6, 15.0, "WaechterL")
	_place(STATUE, Vector3(12, 0, -16), 1.6, -15.0, "WaechterR")
	# Stadtmauer vorn mit Lücke für die Tore (Mauerstück: 0,96 x 0,73 m bei Maßstab 1)
	var i := 0
	for x in [-82.0, -63.0, -44.0, 30.0, 49.0, 68.0, 87.0]:
		_place(WALL, Vector3(x, 7.3, 14), 20.0, 0.0, "Mauer%d" % i)
		i += 1
	# Seitenmauern
	for z in [-5.0, -24.0, -43.0, -62.0, -81.0]:
		_place(WALL, Vector3(-92, 7.3, z), 20.0, 90.0, "MauerL%d" % i)
		_place(WALL, Vector3(96, 7.3, z), 20.0, 90.0, "MauerR%d" % i)
		i += 1
	# Häuser auf beiden Seiten der Pyramide
	var rng := RandomNumberGenerator.new()
	rng.seed = 7071
	var houses := 0
	for row in 4:
		for col in 7:
			var x := -84.0 + col * 28.0 + rng.randf_range(-4, 4)
			var z := 4.0 - row * 22.0 + rng.randf_range(-3, 3)
			if absf(x) < 40.0 and z < 4.0:
				continue   # Platz der Pyramide und des Tors
			if absf(x) < 24.0:
				continue   # Hauptweg zu den Toren
			_place(SHRINE, Vector3(x, 0, z), rng.randf_range(2.2, 3.2), rng.randf_range(-20, 20) + (180.0 if row % 2 else 0.0), "Haus%d" % houses)
			houses += 1


## Höhe des Geländes (lokal). 0 = Talboden, _top.y = Kante der Aussicht.
func height_at(x: float, z: float) -> float:
	var t := clampf((z - slope_foot_z) / (_top.z - slope_foot_z), 0.0, 1.0)
	var front := _top.y * pow(minf(t, 1.0), 1.25)
	# Die Hangschulter steigt seitlich zu Bergflanken an
	front += maxf(absf(x) - 12.0, 0.0) * 0.4 * smoothstep(0.3, 1.0, t)
	var side := clampf((absf(x) - 125.0) * 0.9, 0.0, 135.0)
	var back := clampf((-z - 260.0) * 0.8, 0.0, 120.0)
	var h := maxf(front, maxf(side, back))
	# Unebenheiten wachsen mit der Höhe; direkt unter der Aussicht glatt, damit nichts durchragt
	var rough := clampf(h / 20.0, 0.0, 1.0) * (6.0 + h * 0.08)
	var near_vista := smoothstep(0.0, 14.0, maxf(absf(x) - 10.0, _top.z - 8.0 - z))
	h += _noise.get_noise_2d(x, z) * rough * near_vista
	if absf(x) < 10.0 and z > _top.z - 1.0:
		h = minf(h, _top.y - 0.3)
	return maxf(h, 0.05)


func _build_slope() -> void:
	_top = to_local(cliff_edge)
	_noise.seed = 616
	_noise.frequency = 0.012
	_noise.fractal_octaves = 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 5.0
	var x0 := -420.0
	var z0 := -430.0
	var nx := 169
	# Nur bis knapp hinter die Kante der Aussicht, sonst ragt der Hang in den Pass hinein
	var nz := int((_top.z + 4.0 - z0) / step) + 1
	for j in nz:
		for i in nx:
			var x := x0 + i * step
			var z := z0 + j * step
			st.add_vertex(Vector3(x, height_at(x, z), z))
	for j in nz - 1:
		for i in nx - 1:
			var a := j * nx + i
			st.add_index(a)
			st.add_index(a + 1)
			st.add_index(a + nx)
			st.add_index(a + 1)
			st.add_index(a + nx + 1)
			st.add_index(a + nx)
	st.generate_normals()
	var mat := ShaderMaterial.new()
	mat.shader = SLOPE_SHADER
	mat.set_shader_parameter("rock_tex", ROCK_TEX)
	mat.set_shader_parameter("floor_y", global_position.y)
	var world_path := PackedVector2Array()
	for point in path_points:
		world_path.append(Vector2(point.x + global_position.x, point.y + global_position.z))
	mat.set_shader_parameter("path_points", world_path)
	var terrain := MeshInstance3D.new()
	terrain.name = "Berghang"
	terrain.mesh = st.commit()
	terrain.material_override = mat
	add_child(terrain)


func _strip_fog(node: Node, tint: Color) -> void:
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mesh.material_override:
			mesh.material_override = _no_fog(mesh.material_override, tint)
			continue
		if mesh.mesh == null:
			continue
		for i in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(i)
			if mat:
				mesh.set_surface_override_material(i, _no_fog(mat, tint))


func _plant_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6061
	var planted := 0
	var tries := 0
	while planted < tree_count and tries < tree_count * 20:
		tries += 1
		var pos := Vector2(rng.randf_range(tree_area.position.x, tree_area.end.x),
				rng.randf_range(tree_area.position.y, tree_area.end.y))
		if clearing.has_point(pos):
			continue
		var ground := height_at(pos.x, pos.y)
		if ground > 22.0:
			continue   # oberhalb der Baumgrenze
		var tree := (TREES[rng.randi() % TREES.size()] as PackedScene).instantiate() as Node3D
		tree.name = "Baum%d" % planted
		tree.position = Vector3(pos.x, ground - 0.4, pos.y)
		tree.rotation.y = rng.randf() * TAU
		tree.scale = Vector3.ONE * rng.randf_range(1.4, 2.4)
		add_child(tree)
		_strip_fog(tree, Color.WHITE)
		planted += 1


func _no_fog(mat: Material, tint: Color) -> Material:
	if not mat is BaseMaterial3D:
		return mat
	var copy := mat.duplicate() as BaseMaterial3D
	copy.disable_fog = true
	copy.albedo_color *= tint
	return copy
