extends SceneTree
## Listet alle Wasserflächen (sea.gdshader) einer Szene mit Position und Größe.
## Aufruf: godot --headless --path . -s res://tools/water_spots.gd -- res://scenes/level_1.tscn
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var path: String = OS.get_cmdline_user_args()[0]
	var scene: Node = load(path).instantiate()
	root.add_child(scene)
	await process_frame
	for n in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var mat := mi.material_override
		if mat == null and mi.mesh and mi.mesh.get_surface_count() > 0:
			mat = mi.get_active_material(0)
		if mat is ShaderMaterial and (mat as ShaderMaterial).shader and "sea" in (mat as ShaderMaterial).shader.resource_path:
			var box: AABB = mi.global_transform * mi.get_aabb()
			print("%s  pos=%s size=%s" % [scene.get_path_to(mi), box.get_center().snapped(Vector3.ONE * 0.1), box.size.snapped(Vector3.ONE * 0.1)])
	quit()
