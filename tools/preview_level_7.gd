extends SceneTree
## Bilder von Level 7. Aufruf: godot --path . --rendering-driver vulkan -s res://tools/preview_level_7.gd -- <Ordner> [Filter]
## Der Spielstand bleibt unberührt (GameState.saving_enabled ist bei Skript-Hauptschleifen aus).

## [Name, Spielerposition, Blickrichtung (Grad um y, 0 = Spielrichtung), Neigung, Fackel]
const STANDS := [
	["01_start", Vector3(0, 28.2, 4), 0, -8, false],
	["02_serpentine", Vector3(24, 25, -18), 30, -12, false],
	["03_eiswand", Vector3(-26, 15.2, -48.5), 0, 0, false],
	["04_dschungel", Vector3(14, 8, -82), -60, -6, false],
	["05_lager", Vector3(1.0, 0.8, -107), -25, -10, false],
	["06_liane", Vector3(0, 0.3, -117.5), 0, -4, false],
	["07_tor", Vector3(0, 0.3, -141), 0, 4, false],
	["08_winde", Vector3(5.0, 0.3, -153.5), -20, 6, false],
	["09_halle", Vector3(0, 0.2, -165), 0, -14, true],
	["10_landung", Vector3(1.0, 0.2, -188), 80, -6, true],
	["11_gang", Vector3(0, 0.2, -194), 0, -2, true],
	["12_hebel", Vector3(0, 0.2, -210.5), 0, 2, true],
	["13_zeichen", Vector3(2.0, 0.2, -213), -90, 2, true],
	["14_altarkammer", Vector3(0, 0.2, -224), 0, -4, true],
	["15_schatz", Vector3(0, 0.2, -242), 0, -6, true],
	["16_ausblick", Vector3(0, 0.2, -258), 0, -10, false],
	["17_treppe", Vector3(0, -6.4, -277), 0, -12, false],
	["18_sims", Vector3(0, -25.8, -324), 0, 2, false],
	["19_portal", Vector3(0, -22.4, -332), 0, 0, false],
	["20_fassade", Vector3(3, 0.2, -260), 170, 8, false],
]
## Freie Kamera: [Name, Ort, Ziel]
const VIEWS := [
	["30_hang", Vector3(45, 45, 5), Vector3(0, 8, -70)],
	["31_tempel", Vector3(34, 34, -130), Vector3(0, 0, -200)],
	["32_tor_nah", Vector3(3, 2.2, -148), Vector3(1, 4, -160)],
	["33_stadt", Vector3(0, 12, -262), Vector3(0, -12, -420)],
	["34_treppe_seite", Vector3(24, 10, -290), Vector3(0, -12, -295)],
	["35_plattenfeld", Vector3(0, 7, -165), Vector3(0, 0, -176)],
	["36_schlange", Vector3(-1.4, 1.2, -113.6), Vector3(-3.6, 0.5, -115.5)],
	["37_kugel", Vector3(4.6, 2.2, -262), Vector3(0, 9, -250)],
	["38_bruecke", Vector3(5, 3.4, -226), Vector3(0, -0.5, -240)],
]

var level: Node3D
var out := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var only := args[1].split(",") if args.size() > 1 else PackedStringArray()
	root.size = Vector2i(1280, 720)
	var state := root.get_node("GameState")
	state.reset()
	state.set_flag("villager_freed")
	state.set_flag("l7_james_gate")
	state.set_flag("l7_guard_talk")
	state.set_flag("l7_vista")
	if not "37" in only:
		state.set_flag("l7_ball_done")
	state.set_flag("l7_bridge")
	var began := Time.get_ticks_msec()
	level = (load("res://scenes/level_7.tscn") as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
	print("Aufbau: %d ms" % (Time.get_ticks_msec() - began))
	await _frames(60)
	for s: Array in STANDS:
		if not _wanted(s[0], only):
			continue
		level.player.global_position = s[1]
		level.player.velocity = Vector3.ZERO
		(level.player.get_node("CameraPivot") as Node3D).global_rotation = Vector3(0, PI + deg_to_rad(s[2]), 0)
		(level.player.get_node("CameraPivot/SpringArm3D") as Node3D).rotation.x = deg_to_rad(s[3])
		level.player.visuals.global_rotation.y = PI + deg_to_rad(s[2])
		state.torch_on = s[4]
		state._emit_torch()
		await _frames(28)
		await _shot(s[0])
	var cam := Camera3D.new()
	cam.fov = 60
	cam.far = 1500
	level.add_child(cam)
	for v: Array in VIEWS:
		if not _wanted(v[0], only):
			continue
		level.player.global_position = Vector3(0, 0.2, -165) if v[0].begins_with("35") else (Vector3(-3.0, 0.4, -113.0) if v[0].begins_with("36") else Vector3(0, 0.2, -228 if v[0].begins_with("38") else -140))
		cam.global_position = v[1]
		cam.look_at(v[2])
		cam.make_current()
		await _frames(28)
		await _shot(v[0])
	quit()


func _wanted(id: String, only: PackedStringArray) -> bool:
	if only.is_empty():
		return true
	for o in only:
		if id.contains(o):
			return true
	return false


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(id: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(id + ".png"))
	print("%s  fps %d  draws %d" % [id, Engine.get_frames_per_second(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
