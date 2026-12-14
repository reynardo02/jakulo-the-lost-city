extends SceneTree
## Baut die Szenen der Meshy-Gegenstände (Dezember 2026):
##   scenes/props/fackel.tscn    Fackel in der Hand (Meshy-Stiel + Flamme aus torch.glb)
##   scenes/props/dynamite.tscn  geworfene Dynamitstange
##   scenes/props/schlinge.tscn  Schlinge zum Aufsammeln (Level 3)
## Die GLBs liegen in assets/props/ und sind mit gltf-transform verkleinert (weld, simplify,
## Texturen 1024, dequantize). Meshy liefert sie zentriert auf ±0,95 m; hier werden sie auf
## Spielmaß gebracht und mit dem Fuß auf y = 0 gestellt.
## Aufruf: godot --headless --path . -s res://tools/items/build_item_models.gd


func _initialize() -> void:
	_fackel()
	_dynamit()
	_schlinge()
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


## Stiel 1,35 m wie die alte torch.glb (Stab 1,2 m + Wicklung). Die Flamme kommt aus
## torch.glb, damit player_torch.gd sie wie bisher über "Flame*" findet und schaltet.
func _fackel() -> void:
	var root := Node3D.new()
	root.name = "fackel"
	var model := _model("res://assets/props/fackel.glb", 1.35)
	root.add_child(model)
	var old := (load("res://assets/props/torch.glb") as PackedScene).instantiate()
	var flame := old.get_node("Flame").duplicate() as Node3D
	flame.position = Vector3(0, 1.22, 0)
	root.add_child(flame)
	old.free()
	_save(root, "res://scenes/props/fackel.tscn")


## Bündel 0,26 m hoch, Luntenspitze bei (0,03, 0,26, 0) wie der Funke in dynamite.gd.
func _dynamit() -> void:
	var root := Node3D.new()
	root.name = "dynamite"
	root.add_child(_model("res://assets/props/dynamit.glb", 0.26))
	_save(root, "res://scenes/props/dynamite.tscn")


## Liegt flach im Modell. Zum Aufsammeln aufgerichtet (Tasche zeigt zur Seite), 0,7 m breit
## wie die alte sling.glb bei Maßstab 0,37. Ursprung = Mitte.
func _schlinge() -> void:
	var root := Node3D.new()
	root.name = "schlinge"
	var model := _model("res://assets/props/schlinge.glb", 1.9, Vector3(80, 0, 0))
	root.add_child(model)
	_save(root, "res://scenes/props/schlinge.tscn")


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
