extends SceneTree
## Baut die Dynamitszene. Fackel und Schleuder werden in Blender vorbereitet
## und direkt in ihren Szenen eingerichtet (inklusive Flammen-Shader).
## Aufruf: godot --headless --path . -s res://tools/items/build_item_models.gd


func _initialize() -> void:
	_dynamit()
	quit()


## Meshy-Modelle sind 1,9 m hoch und um den Ursprung zentriert.
const MESHY_HALF := 0.95


func _model(glb: String, height: float, rot_deg := Vector3.ZERO) -> Node3D:
	var model := (load(glb) as PackedScene).instantiate() as Node3D
	model.name = "Model"
	var s := height / (2.0 * MESHY_HALF)
	model.scale = Vector3.ONE * s
	model.rotation_degrees = rot_deg
	model.position = Vector3(0, MESHY_HALF * s, 0) if rot_deg == Vector3.ZERO else Vector3.ZERO
	return model


## Bündel 0,26 m hoch, Luntenspitze bei (0,03, 0,26, 0) wie der Funke in dynamite.gd.
func _dynamit() -> void:
	var root := Node3D.new()
	root.name = "dynamite"
	root.add_child(_model("res://assets/props/dynamit.glb", 0.26))
	_save(root, "res://scenes/props/dynamite.tscn")


func _save(root: Node, path: String) -> void:
	for child in root.get_children():
		_own(child, root)
	var packed := PackedScene.new()
	packed.pack(root)
	var err := ResourceSaver.save(packed, path)
	print(path, " -> ", error_string(err))
	root.free()


## Nur die direkten Kinder bekommen den Besitzer; GLB-Instanzen bleiben Instanzen.
func _own(node: Node, owner: Node) -> void:
	node.owner = owner
	if node.scene_file_path != "":
		return
	for child in node.get_children():
		_own(child, owner)
