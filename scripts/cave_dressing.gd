extends Node3D
## Blendet die flachen Kisten-Meshes der genannten Körper aus. Die Kollision bleibt,
## die begehbare Fläche ändert sich nicht. Das sichtbare Felsmesh liegt in dieser Szene.


@export var hide_bodies: PackedStringArray = PackedStringArray()


func _ready() -> void:
	var level := get_parent()
	if level == null:
		return
	for body_name in hide_bodies:
		var body := level.get_node_or_null(NodePath(body_name))
		if body == null:
			continue
		for child in body.get_children():
			if child is MeshInstance3D:
				(child as MeshInstance3D).visible = false
