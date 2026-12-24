extends SceneTree
## Bilder von Level 8. Aufruf: godot --path . --rendering-driver vulkan -s res://tools/preview_level_8.gd -- <Ordner> [Filter]
## Der Spielstand bleibt unberührt (GameState.saving_enabled ist bei Skript-Hauptschleifen aus).

## [Name, Spielerposition, Blickrichtung (Grad um y, 0 = Norden, 90 = Westen), Neigung, Fackel]
const STANDS := [
	["01_start", Vector3(0, 5.2, 22), 0, -4, false],
	["02_platz", Vector3(0, 0.2, 1), 0, -2, false],
	["03_markt", Vector3(4, 0.2, -14), -60, -4, false],
	["04_tor", Vector3(0, 0.2, -31), 0, 2, false],
	["05_eingang_ost", Vector3(12, 0.2, -31), -100, 0, false],
	["06_eingang_west", Vector3(-10, 0.2, -12), 90, 0, false],
	["07_vorhalle", Vector3(0, 0.2, -48.5), 0, 0, false],
	["08_seitengang", Vector3(9.8, 0.2, -47.6), 0, -6, false],
	["10_wasser_treppe", Vector3(-28, -1.8, -12.5), 90, -10, false],
	["11_kanal", Vector3(-41, -4.8, -4), 90, -12, false],
	["12_graben", Vector3(-63, -4.8, -9), 0, -10, false],
	["13_galerie", Vector3(-63, -4.8, -22), 0, -4, false],
	["14_see", Vector3(-63.2, -4.8, -41.5), 80, -6, false],
	["15_insel", Vector3(-79.4, -4.8, -42.6), 50, 2, false],
	["16_rueckweg", Vector3(-57, -4.8, -44), -90, 0, false],
	["20_grab_treppe", Vector3(27, -1.0, -34), -90, -10, true],
	["21_halle1", Vector3(39.4, -8.8, -34), -90, -4, true],
	["22_spiegel", Vector3(45.6, -8.8, -40.4), 40, -6, true],
	["23_schutt", Vector3(50, -8.8, -26), 180, -4, true],
	["24_gas", Vector3(50, -8.8, -18), 180, -6, true],
	["25_halle2", Vector3(66.4, -8.8, -34), -90, -4, true],
	["26_feuer", Vector3(72.0, -8.8, -21.4), 100, -4, true],
	["27_gruft", Vector3(84.6, -11.8, -52.4), 0, 0, true],
	["28_schrein", Vector3(85.4, -11.8, -58), -90, 0, true],
	["29_gang_zurueck", Vector3(74, -11.8, -55), 90, 0, true],
	["30_aufgang", Vector3(18, 0.2, -8.5), -90, 4, false],
	["31_garten", Vector3(36.5, 5.2, -8.5), -90, -4, false],
	["32_garten_nord", Vector3(46, 5.2, -4), 0, 6, false],
	["33_absatz", Vector3(55.5, 5.2, 3), -90, 6, false],
	["34_terrasse2", Vector3(64, 8.9, 2.5), -40, -4, false],
	["35_wasserrad", Vector3(74.5, 8.9, -17), 10, 6, false],
	["36_rinne", Vector3(74.4, 16.0, -28.9), 90, -8, false],
	["37_grosse_luecke", Vector3(53.2, 16.0, -27.4), 90, -6, false],
	["39_turmtreppe", Vector3(41.8, 15.2, -26.8), 80, 6, false],
	["60_haus_jori_mara", Vector3(-11.5, 0.2, -33.4), 100, -4, false],
	["61_bei_jori_mara", Vector3(-17.4, 0.2, -31.9), 70, -4, false],
	["62_haus_fischer", Vector3(-39, -4.8, -4.5), 190, -4, false],
	["63_beim_fischer", Vector3(-37.6, -4.8, 3.2), 180, -6, false],
	["64_haus_weberin", Vector3(71.5, 8.9, -18.6), -90, -2, false],
	["65_bei_der_weberin", Vector3(78.4, 8.9, -18.6), -90, -4, false],
	["66_tanzende_steine", Vector3(-68.6, -6.6, -41.1), 80, -6, false],
	["67_nische", Vector3(-63.4, -6.3, -16), 90, -6, false],
	["68_glyphen", Vector3(65.6, -11.8, -55), 80, -10, true],
	["38_turm", Vector3(35.6, 20.2, -26.2), 100, -12, false],
]
## Freie Kamera: [Name, Ort, Ziel]
const VIEWS := [
	["40_oben", Vector3(0, 110, 40), Vector3(0, -5, -30)],
	["41_west", Vector3(-20, 40, 14), Vector3(-66, -5, -30)],
	["42_ost", Vector3(10, 44, 14), Vector3(60, 5, -22)],
	["43_pyramide", Vector3(0, 9, -6), Vector3(0, 16, -70)],
	["44_aquaedukt", Vector3(47, 12, -2), Vector3(56, 13, -28)],
	["45_wasserfall", Vector3(-70, 2, -34), Vector3(-84, 0, -52)],
	["47_schrein", Vector3(85.0, -10.2, -56.4), Vector3(89.6, -10.8, -58)],
	["48_bogenschuetzen", Vector3(-62.4, -3.2, -40.5), Vector3(-63, -3.8, -46)],
	["49_waechter", Vector3(11.4, 1.8, -31.6), Vector3(15.6, 1.5, -34)],
	["50_tor_nah", Vector3(-6, 3.0, -36.5), Vector3(0.6, 3.6, -46.6)],
	["51_marktstand", Vector3(-8.0, 1.9, -1.0), Vector3(-10.5, 1.2, -5)],
	["52_spiegel_nah", Vector3(45.2, -7.4, -39.6), Vector3(43, -7.8, -42)],
	["53_leerer_fuss", Vector3(79.0, -7.4, -28.8), Vector3(77, -8.2, -31)],
	["54_loser_spiegel", Vector3(48.4, -7.2, -8.4), Vector3(47, -8.2, -6.6)],
	["55_haeuser", Vector3(71.5, 11.2, -22.5), Vector3(80.9, 10.8, -18.6)],
	["70_geschwister", Vector3(-18.2, 1.8, -31.4), Vector3(-22.0, 1.2, -30.4)],
	["71_haus_aussen", Vector3(-9.0, 4.2, -38.0), Vector3(-19, 1.8, -31)],
	["72_wimpel", Vector3(0, 6.5, -32.0), Vector3(0, 2.0, 2)],
	["73_steine_seite", Vector3(-71.0, -3.2, -34.5), Vector3(-74.8, -6.0, -42)],
	["46_priester", Vector3(10.5, 1.8, -14.6), Vector3(15, 1.2, -17.2)],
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
	for item in ["sling", "ice_axe", "shield", "dynamite", "gas_mask", "super_jump", "city_map"]:
		state.add_item(item)
	state.grant_torch(false)
	for flag in ["villager_freed", "james_followed", "l8_james_water", "l8_james_tomb", "l8_james_terrace", "l8_torch_hint"]:
		state.set_flag(flag)
	if args.size() > 2 and args[2] == "offen":
		for flag in ["l8_sluice_1", "l8_sluice_2", "l8_eye_1", "l8_eye_2", "l8_mirror_taken", "l8_mirror_set", "l8_fire", "l8_tomb_blasted", "l8_gate_open", "l8_slab_down",
				"l8_wheel", "l8_seal_water_set", "l8_seal_tomb_set", "l8_seal_terrace_set", "l8_jaguar"]:
			state.set_flag(flag)
	var began := Time.get_ticks_msec()
	level = (load("res://scenes/level_8.tscn") as PackedScene).instantiate()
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
		var deep: bool = v[1].y < -5.0 and v[1].x > 20.0
		state.torch_on = deep
		state._emit_torch()
		level.player.global_position = Vector3(v[1].x, v[2].y - 0.5, v[1].z) + (v[1] - v[2]).normalized() * 1.8 if deep else Vector3(-39, -4.8, -8) if v[1].x < -15.0 else (Vector3(39, 5.2, -8.5) if v[1].x > 20.0 else Vector3(0, 0.2, 0))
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
