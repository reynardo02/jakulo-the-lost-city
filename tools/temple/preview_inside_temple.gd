extends SceneTree
## Bilder vom Inneren des Tempels (Inside the Temple) aus festen Kamerapunkten.
## Aufruf: xvfb-run godot --path . -s res://tools/temple/preview_inside_temple.gd -- <ordner>
## Nur einzelne Bilder: ONLY=halle1_ueberblick,halle2_tor vor den Aufruf setzen.

const SPOTS := [
	# name, position, ziel
	["eingang", Vector3(0, 4.2, 2.5), Vector3(0, 1.5, -14)],
	["halle1_wand", Vector3(-4, 2.2, -16), Vector3(-12, 3, -26)],
	["halle1_ueberblick", Vector3(0, 11, -14), Vector3(0, -1, -34)],
	["halle1_waechter", Vector3(3, 1.8, -17), Vector3(5.8, 2.6, -14)],
	["halle2_schlange", Vector3(6, 2.4, -78), Vector3(15.5, 2.7, -92)],
	["halle2_tor", Vector3(0, 2.0, -119), Vector3(0, 2.5, -128)],
	["halle1_schlange_links", Vector3(-4, 3, -30), Vector3(-12, 3, -28)],
	["halle1_schlange_rechts", Vector3(4, 3, -30), Vector3(12, 3, -28)],
	["halle3_ueberblick", Vector3(0, 13, -142), Vector3(0, -1, -172)],
]

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var folder: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_node("GameState").clear_checkpoint()
	var scene: Node3D = load("res://scenes/inside_temple.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	scene.set_physics_process(false)
	scene.set_process(false)
	var cam := Camera3D.new()
	cam.fov = 70
	scene.add_child(cam)
	for spot in SPOTS.filter(func(s): return OS.get_environment("ONLY") == "" or s[0] in OS.get_environment("ONLY").split(",")):
		cam.position = spot[1]
		cam.look_at(spot[2])
		cam.make_current()
		for hall in scene.halls:
			hall.roof.visible = spot[0].ends_with("ueberblick") == false
		for k in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [folder, spot[0]])
	quit()
