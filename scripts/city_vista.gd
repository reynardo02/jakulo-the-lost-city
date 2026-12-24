extends Node3D
## Jakulo im Tal, gesehen vom Pass (Level 6 und Abspann). Der Passnebel färbt alles in 80 m
## Entfernung fast weiß, dann wirkt das Tal wie verschneit. Deshalb:
## - Die Stadt ist die echte Stadt aus Level 8 (scripts/act3/city_model.gd), hier ohne Nebel.
## - Das Tal ("Tal") bekommt valley.gdshader: Gras mit eigenem Dunst zum Horizont.
## - Im Tal stehen Dschungelbäume, damit es grün und bewachsen aussieht.
## - Zwischen Aussicht und Tal fällt ein Berghang ab (oben Schnee, dann Fels, unten Gras) mit
##   einem Serpentinenpfad zur Stadt. Links, rechts und hinten umschließen Berge den Talkessel.
##   Ein Ausläufer reicht bis an den Fels, aus dem Leo in Level 8 auf die Tempeltreppe tritt.
## Der Ursprung liegt auf dem Talboden, genau unter dem Platz der Stadt.

const VALLEY_SHADER := preload("res://assets/level6/valley.gdshader")
const SLOPE_SHADER := preload("res://assets/level6/slope.gdshader")
const ROCK_TEX := preload("res://assets/cave/textures/rocky_terrain_diffuse_1k.jpg")
const CityModel := preload("res://scripts/act3/city_model.gd")
const TREES := [
	preload("res://assets/nature/tree_large.glb"),
	preload("res://assets/nature/tree_medium.glb"),
	preload("res://assets/nature/palm.glb"),
]
## Bäume im Tal (lokale Koordinaten)
@export var tree_count := 420
@export var tree_area := Rect2(-280, -300, 560, 400)
## In der Stadt und davor bleibt frei, damit der Blick vom Pass auf die Stadt fällt
@export var clearing := Rect2(-100, -122, 198, 197)
## Oberkante des Hangs unter der Aussicht (Weltkoordinaten, Mitte der Kante)
@export var cliff_edge := Vector3(0, 24.5, -178.4)
## Fuß des Hangs (lokales z) und Pfad vom Pass hinunter zum Tempelfels (lokal x, z)
@export var slope_foot_z := 36.0
@export var path_points := PackedVector2Array([Vector2(0, 121), Vector2(-26, 106), Vector2(22, 92),
		Vector2(-22, 79), Vector2(16, 66), Vector2(-8, 53), Vector2(0, 38)])
@export var icy := false

var _noise := FastNoiseLite.new()
var _top := Vector3.ZERO
var city: Node3D


func _ready() -> void:
	var valley := get_node_or_null("Tal") as MeshInstance3D
	if valley:
		var mat := ShaderMaterial.new()
		mat.shader = VALLEY_SHADER
		valley.material_override = mat
		_trim(valley)
	_build_city()
	_build_slope()
	_plant_trees()


## Die Talebene endet am Fuß des Hangs. Sonst läge sie als grüne Fläche unter dem ganzen Pass.
func _trim(valley: MeshInstance3D) -> void:
	var plane := valley.mesh.duplicate() as PlaneMesh
	var far := valley.position.z - plane.size.y / 2
	plane.size.y = slope_foot_z + 20.0 - far
	valley.mesh = plane
	valley.position.z = far + plane.size.y / 2


func _build_city() -> void:
	city = CityModel.new()
	city.name = "Stadt"
	city.position.y = -CityModel.GROUND_Y
	city.clear_air = true
	city.icy = icy
	if not icy:
		city.warm = Vector3(1.0, 0.92, 0.78)
	add_child(city)


const STREET_Y := 12.1      ## Straßen im Süden der Stadt
const CLIFF_Y := 24.6       ## Oberkante des Felsens mit der Tür

## Höhe des Geländes (lokal). 0 = Talboden, _top.y = Kante der Aussicht.
func height_at(x: float, z: float) -> float:
	var t := clampf((z - slope_foot_z) / (_top.z - slope_foot_z), 0.0, 1.0)
	var front := _top.y * pow(minf(t, 1.0), 1.25)
	# Die Hangschulter steigt seitlich zu Bergflanken an
	front += maxf(absf(x) - 12.0, 0.0) * 0.4 * smoothstep(0.3, 1.0, t)
	var side := clampf((absf(x) - 125.0) * 0.9, 0.0, 135.0)
	var back := clampf((-z - 260.0) * 0.8, 0.0, 120.0)
	var h := maxf(front, maxf(side, back))
	if z > slope_foot_z - 2.0:
		# Schulter auf Höhe der Straßen, in der Mitte der Fels hinter der Tempeltreppe
		h = maxf(h, STREET_Y * (1.0 - smoothstep(88.0, 112.0, absf(x))))
		h = maxf(h, CLIFF_Y * (1.0 - smoothstep(13.0, 22.0, absf(x))) * (1.0 - smoothstep(46.0, 74.0, z)))
	# Unebenheiten wachsen mit der Höhe; direkt unter der Aussicht glatt, damit nichts durchragt
	var rough := clampf(h / 20.0, 0.0, 1.0) * (6.0 + h * 0.08)
	var near_vista := smoothstep(0.0, 14.0, maxf(absf(x) - 10.0, _top.z - 8.0 - z))
	# Am Rand der Stadt eben, damit die Straßen bündig in den Hang laufen
	var near_city := smoothstep(slope_foot_z + 4.0, slope_foot_z + 30.0, z) if absf(x) < 105.0 and z > slope_foot_z - 2.0 else 1.0
	h += _noise.get_noise_2d(x, z) * rough * near_vista * near_city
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


func _plant_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6061
	# In Stücken von 90 m, damit alles außerhalb des Bildes wegfällt
	var groups := {}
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
		var key := Vector3i(rng.randi() % TREES.size(), floori(pos.x / 90.0), floori(pos.y / 90.0))
		if not groups.has(key):
			groups[key] = [] as Array[Transform3D]
		var turn := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.4, 2.4))
		groups[key].append(Transform3D(turn, Vector3(pos.x, ground - 0.4, pos.y)))
		planted += 1
	for key: Vector3i in groups:
		CityModel.crowd(self, TREES[key.x], groups[key], true, icy)
