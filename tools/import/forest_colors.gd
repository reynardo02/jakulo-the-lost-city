@tool
extends EditorScenePostImport
## Die Blattadern und Rindenfarben liegen im Farbkanal der Blender-Meshes.
func _post_import(scene: Node) -> Object:
	for mesh in scene.find_children("*", "MeshInstance3D", true, false):
		var material := mesh.get_active_material(0) as StandardMaterial3D
		material.vertex_color_use_as_albedo = true
	return scene
