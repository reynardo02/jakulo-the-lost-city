extends Node3D
## Ferne Stadt im Tal (Level 6). Der Passnebel färbt alles in 80 m Entfernung fast weiß,
## dann wirken Tal und Ruinen wie verschneit. Deshalb:
## - Ruinen und Bäume bekommen Materialien ohne Nebel (Stein behält seine Farbe).
## - Das Tal ("Tal") bekommt valley.gdshader: Gras mit eigenem Dunst zum Horizont.
## - Im Tal stehen Dschungelbäume, damit es grün und bewachsen aussieht.

const VALLEY_SHADER := preload("res://assets/level6/valley.gdshader")
const TREES := [
	preload("res://assets/nature/tree_large.glb"),
	preload("res://assets/nature/tree_medium.glb"),
	preload("res://assets/nature/palm.glb"),
]
## Bäume im Tal (lokale Koordinaten, Ruinen stehen bei x -36..22, z -2..10)
@export var tree_count := 70
@export var tree_area := Rect2(-200, -170, 400, 230)
## Vor und um die Ruinen bleibt frei, damit der Blick vom Pass auf die Tore fällt
@export var clearing := Rect2(-60, -16, 100, 80)
## Der helle Kalkstein wirkt in der Bergsonne wie Schnee: Ruinen etwas wärmer und dunkler
@export var stone_tint := Color(0.82, 0.76, 0.64)


func _ready() -> void:
	var valley := get_node_or_null("Tal") as MeshInstance3D
	if valley:
		var mat := ShaderMaterial.new()
		mat.shader = VALLEY_SHADER
		valley.material_override = mat
	for child in get_children():
		if child != valley:
			_strip_fog(child, stone_tint)
	_plant_trees()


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
