extends SceneTree
## Vorschau: Fackel in der Hand (Level 4, Mund). Bilder nach screenshots/hand_torch_<n>.png
## Aufruf (mit Fenster): godot --path . --script res://tools/preview_hand_torch.gd

const VIEWS := [
	["vorn", Vector3(0.4, 1.3, -2.4)],
	["seite", Vector3(-2.4, 1.4, -0.3)],
	["hinten", Vector3(0.9, 2.0, 2.6)],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(960, 720)
	var state := root.get_node("GameState")
	state.clear_checkpoint()
	state.grant_torch()
	var scene: Node3D = load("res://scenes/level_4.tscn").instantiate()
	for area in scene.find_children("*", "Area3D", true, false):
		area.collision_mask = 0
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	player.global_position = Vector3(0, 0.1, -10)
	player.global_rotation = Vector3.ZERO
	var cam := Camera3D.new()
	cam.fov = 50
	scene.add_child(cam)
	for i in 30:
		await process_frame
	for view in VIEWS:
		cam.global_position = player.global_position + view[1]
		cam.look_at(player.global_position + Vector3(0, 1.0, 0))
		cam.make_current()
		for i in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://screenshots/hand_torch_%s.png" % view[0])
	quit()
