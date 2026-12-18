extends Node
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

	for cell: Vector2i in tiles:
		var edges := Vector4(
			float(not tiles.has(cell + Vector2i.LEFT)),
			float(not tiles.has(cell + Vector2i.RIGHT)),
			float(not tiles.has(cell + Vector2i.UP)),
			float(not tiles.has(cell + Vector2i.DOWN))
		)
		tiles[cell].set_instance_shader_parameter("bank_edges", edges)
