extends Node3D
## Ferne Stadt im Tal (Level 6). Der Passnebel färbt alles in 80 m Entfernung fast weiß,
## dann wirken Tal und Ruinen wie verschneit. Deshalb:
## - Ruinen und Bäume bekommen Materialien ohne Nebel (Stein behält seine Farbe).
## - Das Tal ("Tal") bekommt valley.gdshader: Gras mit eigenem Dunst zum Horizont.
## - Im Tal stehen Dschungelbäume, damit es grün und bewachsen aussieht.
## - Die Stadt liegt tief unter der Aussicht: Pyramide, Mauern, Häuser, davor die Tore.
##   Zwischen Aussicht und Tal fällt eine Felswand ab, damit man von oben hinunterschaut.

const VALLEY_SHADER := preload("res://assets/level6/valley.gdshader")
const ROCK := preload("res://assets/cave/mountain_rock.tres")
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
## Oberkante der Felswand unter der Aussicht (Weltkoordinaten): Mitte der Kante und Breite
@export var cliff_edge := Vector3(0, 24.5, -178.4)
@export var cliff_width := 220.0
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
	_build_cliff()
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


func _build_cliff() -> void:
	# Senkrechte Felswand direkt unter der Kante der Aussicht bis zum Talboden.
	# Von oben sieht man nur ihre Kante, darunter liegt das Tal.
	var top := to_local(cliff_edge)
	var floor_y := -1.0
	var rock_mat := ROCK.duplicate() as ShaderMaterial
	rock_mat.set_shader_parameter("snow_strength", 0.0)
	var box := BoxMesh.new()
	box.size = Vector3(cliff_width, top.y - floor_y, 3.0)
	box.material = rock_mat
	var rock := MeshInstance3D.new()
	rock.name = "Felswand"
	rock.mesh = box
	rock.position = Vector3(top.x, (top.y + floor_y) * 0.5, top.z + 1.5)   # Vorderseite bündig mit der Kante
	add_child(rock)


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
		var tree := (TREES[rng.randi() % TREES.size()] as PackedScene).instantiate() as Node3D
		tree.name = "Baum%d" % planted
		tree.position = Vector3(pos.x, -0.3, pos.y)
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
