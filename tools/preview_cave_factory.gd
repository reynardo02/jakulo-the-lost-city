extends SceneTree
## Bilder aus der Höhlenfabrik aus der Spielerkamera: Eingangshalle, Brunnenraum, Förderhalle,
## Schlucht, Verteilerhalle, die drei Werke, Sackgasse, Aufzug und Portal.
## Aufruf (Forward+ mit lavapipe): xvfb-run godot --path . -s res://tools/preview_cave_factory.gd -- <ordner>

var folder := "/tmp"
var level: Node3D
var state: Node

const SPOTS := [
	["01_stollen", Vector3(0, 0, -8), 0.0, -0.08],
	["02_eingangshalle", Vector3(7, 0, -15), 0.25, -0.02],
	["03_geruest", Vector3(13, 0, -26), 0.55, 0.05],
	["04_brunnenraum", Vector3(-10.2, -7, -24), 0.8, -0.12],
	["05_foerderband", Vector3(0, 6, -54.5), 0.0, -0.2],
	["06_treibsand", Vector3(-2.5, 0, -58), 0.35, 0.0],
	["07_schlucht", Vector3(0, 6, -105), 0.0, -0.12],
	["08_verteilerhalle", Vector3(0, 6, -150), 0.0, 0.02],
	["09_zahnradwerk", Vector3(-28, 6, -164), 1.3, 0.1],
	["10_kesselhaus", Vector3(28, 6, -162), -PI / 2, -0.05],
	["11_sandschleuse", Vector3(11.5, 6, -191), 0.05, -0.15],
	["12_sackgasse", Vector3(-11.5, 6, -181), 0.0, -0.05],
]


const VIEWS := [
	["20_halle_ueberblick", Vector3(14, 12, -13), Vector3(-2, 2, -40)],
	["21_brunnenraum", Vector3(-9, -2.5, -21), Vector3(-15, -7, -29)],
	["22_foerderhalle", Vector3(8, 14, -54), Vector3(0, 4, -85)],
	["23_schlucht", Vector3(8, 13, -104), Vector3(0, 6, -128)],
	["24_verteiler", Vector3(12, 15, -147), Vector3(0, 6, -170)],
	["25_zahnradwerk", Vector3(-27.5, 16, -150.5), Vector3(-40, 8, -165)],
	["26_kesselhaus", Vector3(27.5, 12, -151), Vector3(40, 6, -164)],
	["27_sandschleuse", Vector3(5, 13, -191), Vector3(16, 6, -204)],
]


func _initialize() -> void:
	_run.call_deferred()


func _shot(name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/cf_%s.png" % [folder, name])
	print("Bild ", name)


func _stand(pos: Vector3, yaw: float, pitch := -0.18) -> void:
	var player: CharacterBody3D = level.player
	player.global_position = pos + Vector3.UP * 0.05
	player.visuals.global_rotation.y = yaw + PI
	var pivot := player.get_node("CameraPivot") as Node3D
	pivot.global_rotation = Vector3(pitch, yaw, 0)
	player.reset_physics_interpolation()
	for i in 8:
		await physics_frame


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		folder = args[0]
	var only := args[1] if args.size() > 1 else ""
	state = root.get_node("GameState")
	state.reset()
	state.add_item("james_coin_bag", 40)
	state.set_flag("cf_james_seen")
	level = (load("res://scenes/cave_factory.tscn") as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
	for i in 5:
		await process_frame
	for spot: Array in SPOTS:
		if only != "" and not spot[0].contains(only):
			continue
		await _stand(spot[1], spot[2], spot[3])
		await _shot(spot[0])
	# Überblicke mit freier Kamera
	var cam := Camera3D.new()
	cam.fov = 70
	level.add_child(cam)
	for view: Array in VIEWS:
		if only != "" and not view[0].contains(only):
			continue
		cam.global_position = view[1]
		cam.look_at(view[2])
		cam.make_current()
		await _shot(view[0])
	level.player.get_node("CameraPivot/SpringArm3D/Camera3D").make_current()
	if only == "" or only.contains("tor"):
		for flag in ["cf_fix_gears", "cf_fix_steam", "cf_fix_sand"]:
			state.set_flag(flag)
		level._update_gate(true)
		await _stand(Vector3(0, 6, -170), 0.0, 0.05)
		await _shot("13_tor_offen")
		await _stand(Vector3(0, 18, -189), 0.0, -0.05)
		await _shot("14_pass_portal")
	quit()
