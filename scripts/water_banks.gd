extends Node
const GRASS := preload("res://assets/terrain/materials/grass_ground.tres")
## Nur Außenkanten der 4-m-Wasserblöcke als Ufer markieren.
## Die Kollision bleibt auch bei überlappenden Blöcken erhalten.

func _ready() -> void:
	var tiles := {}
	for block in get_children():
		var surface := block.find_child("WaterSurface", true, false) as MeshInstance3D
		if surface == null:
			continue
		var pos := surface.global_position
		var cell := Vector2i((Vector2(pos.x, pos.z) / 4.0).round())
		if tiles.has(cell):
			surface.hide()
			continue
		tiles[cell] = surface

	var shore := SurfaceTool.new()
	shore.begin(Mesh.PRIMITIVE_TRIANGLES)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.94
	for cell: Vector2i in tiles:
		var edges := Vector4(
			float(not tiles.has(cell + Vector2i.LEFT)),
			float(not tiles.has(cell + Vector2i.RIGHT)),
			float(not tiles.has(cell + Vector2i.UP)),
			float(not tiles.has(cell + Vector2i.DOWN))
		)
		tiles[cell].set_instance_shader_parameter("bank_edges", edges)
		for i in 4:
			if edges[i] > 0.0:
				var outward: Vector3 = [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK][i]
				_add_bank(shore, tiles[cell].global_position, outward, noise)
	if not tiles.is_empty():
		shore.generate_normals()
		var bank := MeshInstance3D.new()
		bank.name = "Ufer"
		bank.mesh = shore.commit()
		bank.material_override = GRASS
		add_child(bank)


## Ein flacher Grasrand verdeckt den offenen Spalt unter der angehobenen Wasserfläche.
## Gleiche Weltkoordinaten ergeben an den Kachelgrenzen dieselben Höhen und Breiten.
func _add_bank(st: SurfaceTool, center: Vector3, outward: Vector3, noise: FastNoiseLite) -> void:
	var along := outward.cross(Vector3.UP)
	var last: Array[Vector3] = []
	for i in 25:
		var edge := center + outward * 2.0 + along * (i / 6.0 - 2.0)
		var n := noise.get_noise_2d(edge.x, edge.z)
		var row: Array[Vector3] = [
			edge + outward * 0.55 + Vector3.DOWN * 0.17,
			edge + Vector3.UP * (0.09 + n * 0.04),
			edge - outward * (0.18 + n * 0.12) + Vector3.UP * (0.065 + n * 0.04),
			edge - outward * (0.40 + n * 0.22) + Vector3.DOWN * 0.13,
		]
		if i > 0:
			for j in 3:
				for v in [last[j], row[j], last[j+1], last[j+1], row[j], row[j+1]]:
					st.add_vertex(v)
		last = row
