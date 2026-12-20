extends Node3D

signal struck

func _ready() -> void:
	add_to_group("sling_target")
	# Farbige Ringe auf der dem Schützen zugewandten Seite.
	for i in 5:
		var disc := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.85 - i * 0.17
		cylinder.bottom_radius = cylinder.top_radius
		cylinder.height = 0.09
		disc.mesh = cylinder
		disc.rotation.x = PI / 2
		disc.position.z = i * 0.012
		var paint := StandardMaterial3D.new()
		paint.albedo_color = [Color("63361e"), Color("fff3bc"), Color("b82e18"), Color("fff3bc"), Color("d73518")][i]
		disc.material_override = paint
		add_child(disc)


func get_sling_radius() -> float:
	return 0.85


func can_be_hit() -> bool:
	return is_visible_in_tree()


func sling_hit() -> void:
	if can_be_hit():
		hide()
		struck.emit()
