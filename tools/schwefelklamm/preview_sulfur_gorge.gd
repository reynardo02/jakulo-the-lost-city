extends SceneTree
## Vorschaubilder vom der Schwefelklamm aus festen Kamerapositionen.
##   xvfb-run godot --path . --script res://tools/schwefelklamm/preview_sulfur_gorge.gd -- <ordner>
## Mit Forward+ (lavapipe) sieht es aus wie im Spiel; ohne Grafiktreiber-Flags starten.

const SHOTS := [
	["01_eingang", Vector3(0.0, 2.2, 7.0), Vector3(0.0, 1.2, -14.0)],
	["02_geysire", Vector3(2.0, 3.0, -8.0), Vector3(-1.0, 1.0, -32.0)],
	["03_riegel", Vector3(-1.0, 2.0, -22.0), Vector3(0.0, 1.5, -31.0)],
	["04_see", Vector3(0.0, 3.5, -70.0), Vector3(0.0, -0.5, -100.0)],
	["05_steine", Vector3(-4.0, 3.0, -96.0), Vector3(1.0, 0.0, -112.0)],
	["06_steinschlag", Vector3(0.0, 2.5, -132.0), Vector3(0.0, 1.0, -165.0)],
	["07_gang", Vector3(0.0, 2.0, -200.0), Vector3(0.0, 1.5, -230.0)],
	["08_nische", Vector3(1.5, 2.0, -212.0), Vector3(-5.5, 1.0, -207.0)],
	["09_tafel", Vector3(0.0, 2.0, -264.0), Vector3(0.0, 1.8, -272.0)],
	["10_ueberblick", Vector3(25.0, 35.0, -60.0), Vector3(0.0, 0.0, -140.0)],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var out := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var state := root.get_node("GameState")
	state.clear_checkpoint()
	var scene: Node3D = load("res://scenes/sulfur_gorge.tscn").instantiate()
	for area in scene.find_children("*", "Area3D", true, false):
		area.collision_mask = 0
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	player.global_position = Vector3(0, 0.1, 4.0)
	# Zeit vorspulen, damit Geysire und Wellen gerade aktiv sein können
	for k in 120:
		await physics_frame
	var cam := Camera3D.new()
	cam.fov = 60.0
	scene.add_child(cam)
	cam.make_current()
	for k in 20:
		await physics_frame
	var only: PackedStringArray = OS.get_cmdline_user_args()[1].split(",") if OS.get_cmdline_user_args().size() > 1 else PackedStringArray()
	for shot in SHOTS:
		if not only.is_empty() and not (shot[0] as String).left(2) in only:
			continue
		cam.global_position = shot[1]
		cam.look_at(shot[2])
		for k in 6:
			await process_frame
		state.show_message("")
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(shot[0] + ".png"))
	quit()

