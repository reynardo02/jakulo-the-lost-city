extends Node3D
## Blendet die flachen Kisten-Meshes der genannten Körper aus. Die Kollision bleibt,
## die begehbare Fläche ändert sich nicht. Das sichtbare Felsmesh liegt in dieser Szene.
## Die Felsschalen bekommen zusätzlich eine Kollision nur für die Kamera (Ebene CAMERA_LAYER):
## Die Kamerafeder stößt so an den sichtbaren Fels (z. B. tief hängende Decke), Spieler und
## Gegner merken davon nichts, sie laufen weiter auf den alten Kästen.

const CAMERA_LAYER := 1 << 9   ## Physik-Ebene 10 "Kamera"


@export var hide_bodies: PackedStringArray = PackedStringArray()
## Felsschalen auch für Spieler und Gegner fest (Ebene 1 "Welt"). Level 6: Der Pass ist nur von
## niedrigen Randsteinen begrenzt. Ohne feste Schalen sprang man darüber in den Spalt vor der
## Felswand oder lief durch Fels, der über den Weg ragt.
@export var solid_shells: bool = false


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
	_add_camera_collision()


func _add_camera_collision() -> void:
	var shells := get_node_or_null("Schalen")
	if shells == null:
		return
	for mesh_instance in shells.find_children("*", "MeshInstance3D", true, false):
		var mi := mesh_instance as MeshInstance3D
		if mi.mesh == null:
			continue
		var body := StaticBody3D.new()
		body.name = "KameraFels"
		body.collision_layer = CAMERA_LAYER | (1 if solid_shells else 0)
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var trimesh := mi.mesh.create_trimesh_shape()
		trimesh.backface_collision = true
		shape.shape = trimesh
		body.add_child(shape)
		mi.add_child(body)
