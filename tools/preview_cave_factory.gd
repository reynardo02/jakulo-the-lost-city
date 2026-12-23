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
	["04_zwischenboden", Vector3(-9.5, -7, -21), 0.8, -0.2],
	["04b_brunnenraum", Vector3(-8, -17, -22.5), 0.6, -0.08],
	["05_foerderband", Vector3(0, 6, -54.5), PI, -0.2],
	["06_treibsand", Vector3(-2.5, 0, -58), 0.35, 0.0],
	["07_schlucht", Vector3(0, 6, -105), PI, -0.12],
	["08_steg_kranlasten", Vector3(0, 6, -143), PI, 0.05],
	["09_zahnradwerk", Vector3(-26, 6, -178), 1.3, 0.1],
	["10_kesselhaus", Vector3(24, 6, -172), -PI / 2 - 0.3, -0.05],
	["11_sandschleuse", Vector3(6, 6, -198), PI + 0.6, -0.15],
	["12_haupttor", Vector3(0, 6, -205), PI, 0.0],
]


const VIEWS := [
	["20_halle_ueberblick", Vector3(14, 12, -13), Vector3(-2, 2, -40)],
	["21_brunnenraum", Vector3(-7, -12.5, -21), Vector3(-16, -16, -31)],
	["22_riesenhalle", Vector3(40, 28, -56), Vector3(-5, 4, -150)],
	["23_schlucht", Vector3(25, 18, -100), Vector3(0, 6, -145)],
	["24_maschinenboden", Vector3(0, 26, -150), Vector3(0, 4, -210)],
	["25_zahnradwerk", Vector3(-25, 18, -166), Vector3(-42, 9, -180)],
	["26_kesselhaus", Vector3(24, 13, -168), Vector3(42, 5, -182)],
	["27_sandschleuse", Vector3(4, 16, -196), Vector3(26, 5, -220)],
	["29_grundriss", Vector3(0, 175, -141.9), Vector3(0, 0, -142)],
	["30_nische_links", Vector3(-20, 9, -84), Vector3(-56, 3, -64)],
	["28_halle_rueckblick", Vector3(-40, 26, -225), Vector3(10, 2, -90)],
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
		# Grundriss von oben: ohne Gewölbe, Nebel und Staub
		var plan: bool = "grundriss" in view[0]
		level.get_node("Fels").find_children("Rock_*Vault*", "MeshInstance3D", true, false).all(func(m: Node3D) -> bool:
			m.visible = not plan
			return true)
		(level.get_node("WorldEnvironment") as WorldEnvironment).environment.fog_enabled = not plan
		cam.make_current()
		await _shot(view[0])
	level.player.get_node("CameraPivot/SpringArm3D/Camera3D").make_current()
	if only == "" or only.contains("tor"):
		for flag in ["cf_fix_gears", "cf_fix_steam", "cf_fix_sand"]:
			state.set_flag(flag)
		level._update_gate(true)
		await _stand(Vector3(0, 6, -208), PI, 0.05)
		await _shot("13_tor_offen")
		await _stand(Vector3(0, 18, -230), PI, -0.05)
		await _shot("14_pass_portal")
	quit()
