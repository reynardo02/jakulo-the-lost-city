extends SceneTree
## Vorher/Nachher der Fels-Schalen. Vorher blendet das Dressing aus und zeigt die Kästen.
## Aufruf (Fenster, Forward Plus):
##   godot --path . --script res://tools/preview_act2_visual.gd
## Bilder: screenshots/act2_<level>_<stelle>_<vorher|nachher>.png

const SHOTS := [
	["level_4", "mund", Vector3(0, 0.1, 1.5), Vector3(0, 1.2, -10)],
	["level_4", "quelle", Vector3(0, 0.1, -38), Vector3(-2, 1.4, -48)],
	["level_4", "dunkelgang", Vector3(0, 0.1, -56), Vector3(0, 1.0, -68)],
	["level_4", "untere", Vector3(0, -5.9, -90), Vector3(0, -5.2, -100)],
	["level_5", "einfahrt", Vector3(0, 0.1, 2), Vector3(0, 1.2, -12)],
	["level_5", "kreuzung", Vector3(0, 0.1, -17), Vector3(-4, 1.2, -24)],
	["level_6", "anstieg", Vector3(0, 0.2, 3), Vector3(0, 2.2, -16)],
	["level_6", "grat", Vector3(0, 6.6, -48), Vector3(0, 8, -64)],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var settings := root.get_node("GameSettings")
	settings.quality = "high"
	settings.apply_all()
	for shot in SHOTS:
		await _capture(shot, false)
		await _capture(shot, true)
	quit()


func _capture(shot: Array, after: bool) -> void:
	var level_name: String = shot[0]
	root.get_node("GameState").clear_checkpoint()
	root.get_node("GameState").grant_torch()
	var scene: Node3D = load("res://scenes/%s.tscn" % level_name).instantiate()
	for area in scene.find_children("*", "Area3D", true, false):
		area.collision_mask = 0
	var player := scene.get_node("Player") as CharacterBody3D
	player.collision_layer = 0
	root.add_child(scene)
	current_scene = scene
	player.set_physics_process(false)
	var dressing := scene.get_node_or_null("FelsDressing")
	if dressing != null:
		dressing.visible = after
	if not after:
		for body_name in ["Mund", "LehreVorne", "Quelle", "Dunkelgang", "UntereSohle", "Stollenmund", "Einfahrt", "Kreuzung", "Abkuerzung", "Ausgang", "Windfels1", "Windfels2"]:
			var body := scene.get_node_or_null(body_name)
			if body == null:
				continue
			for child in body.get_children():
				if child is MeshInstance3D:
					(child as MeshInstance3D).visible = true
	player.global_position = shot[2]
	var look: Vector3 = shot[3]
	player.look_at(Vector3(look.x, player.global_position.y, look.z), Vector3.UP, true)
	for body in scene.find_children("Skorpion*", "CharacterBody3D", false, false):
		body.set_physics_process(false)
	var cam := Camera3D.new()
	scene.add_child(cam)
	var back := (player.global_position - Vector3(look.x, player.global_position.y, look.z)).normalized()
	var side := back.cross(Vector3.UP).normalized()
	cam.global_position = player.global_position + back * 2.2 - side * 0.55 + Vector3(0, 1.7, 0)
	cam.look_at(look)
	cam.current = true
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var tag := "nachher" if after else "vorher"
	var path := "res://screenshots/act2_%s_%s_%s.png" % [level_name, shot[1], tag]
	root.get_texture().get_image().save_png(path)
	print("gespeichert: ", path)
	scene.queue_free()
	await process_frame
