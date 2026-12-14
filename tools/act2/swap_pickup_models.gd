extends SceneTree
## Ersetzt in Level 4 und 5 die einfachen Münzen (simple_coin.gd) durch das Meshy-Modell
## (scenes/coin.tscn) und die Kugel-Juwelen durch den Rubin aus Level 3. Diese Level werden
## nicht mehr aus build_act2.gd neu gebaut (Handänderungen), daher dieses Werkzeug.
## Level 6 baut build_act2.gd direkt mit den neuen Modellen.
## Aufruf: godot --headless --path . -s res://tools/act2/swap_pickup_models.gd

const LEVELS := ["res://scenes/level_4.tscn", "res://scenes/level_5.tscn"]
const COIN_SCENE := "res://scenes/coin.tscn"
const JEWEL_GLB := "res://assets/level3/jewel_t2.glb"
const COIN_LIFT := Vector3(0, 0.35, 0)


func _initialize() -> void:
	for path in LEVELS:
		var root := (load(path) as PackedScene).instantiate()
		var coins := 0
		var jewels := 0
		for node in root.find_children("*", "Area3D", true, false):
			var script := node.get_script() as Script
			if script == null:
				continue
			if script.resource_path.ends_with("simple_coin.gd"):
				_swap_coin(root, node as Area3D)
				coins += 1
			elif script.resource_path.ends_with("item_pickup.gd") and str(node.get("item_id")) == "jewel":
				if _swap_jewel(root, node as Area3D):
					jewels += 1
		var packed := PackedScene.new()
		var err := packed.pack(root)
		if err == OK:
			err = ResourceSaver.save(packed, path)
		print(path, ": Münzen ", coins, ", Juwelen ", jewels, " -> ", err)
		root.free()
	quit()


func _swap_coin(root: Node, old: Area3D) -> void:
	var parent := old.get_parent()
	var coin := (load(COIN_SCENE) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	var index := old.get_index()
	var old_name := old.name
	coin.transform = Transform3D(Basis().scaled(Vector3.ONE * 2.0), old.position + COIN_LIFT)
	parent.remove_child(old)
	old.free()
	coin.name = old_name
	parent.add_child(coin)
	parent.move_child(coin, index)
	coin.owner = root


func _swap_jewel(root: Node, area: Area3D) -> bool:
	if area.get_node_or_null("Model") != null:
		return false
	for child in area.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh is SphereMesh:
			area.remove_child(child)
			child.free()
	var model := Node3D.new()
	model.name = "Model"
	model.position = Vector3(0, -0.3, 0)
	area.add_child(model)
	model.owner = root
	var gem := (load(JEWEL_GLB) as PackedScene).instantiate() as Node3D
	gem.name = "Rubin"
	gem.scale = Vector3.ONE * 0.73
	gem.position = Vector3(0, 0.25, 0)
	model.add_child(gem)
	gem.owner = root
	var glow := OmniLight3D.new()
	glow.name = "Glow"
	glow.light_color = Color(1, 0.2, 0.25)
	glow.light_energy = 1.2
	glow.omni_range = 2.5
	glow.position = Vector3(0, 0.3, 0)
	area.add_child(glow)
	glow.owner = root
	return true
