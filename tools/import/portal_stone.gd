@tool
extends EditorScenePostImport

func _post_import(scene: Node) -> Object:
	var stairs := get_source_file().ends_with("summit_stairs.glb")
	var stone := StandardMaterial3D.new()
	stone.uv1_triplanar = true
	stone.uv1_world_triplanar = true
	stone.uv1_scale = Vector3.ONE * (0.32 if stairs else 0.22)
	stone.roughness = 0.94
	if stairs:
		stone.albedo_texture = preload("res://assets/ruins/materials/stone_floor_albedo.png")
	else:
		stone.albedo_texture = preload("res://assets/cave/textures/rock_face_diffuse_1k.jpg")
		stone.normal_enabled = true
		stone.normal_texture = preload("res://assets/cave/textures/rock_face_nor_gl_1k.jpg")
		stone.normal_scale = 0.7
	for mesh in scene.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = stone
	return scene
