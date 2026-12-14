extends SceneTree
## Level 4: Licht-Vorschau aus Spielersicht, je Grafikstufe ein Bild.
## Aufruf (mit Fenster, Forward Plus):
##   godot --path . --script res://tools/preview_level_4_light.gd -- [high|low|both]
## Ergebnis: screenshots/level_4_<stelle>_<stufe>.png
## Die Stufe wird nur im Speicher gesetzt, user://settings.cfg bleibt unberührt.

# Name, Spielerposition, Blickziel, Wandlaternen, die leuchten sollen (die übrigen sind aus)
const SHOTS := [
	["mund", Vector3(0, 0.1, 0), Vector3(0, 1.0, -8), []],
	["dunkelgang", Vector3(0, 0.1, -62.6), Vector3(0, 0.4, -70), []],
	["dunkelgang_laterne", Vector3(0, 0.1, -62.6), Vector3(0, 0.4, -70), ["LaterneDunkel2"]],
	["untere_sohle", Vector3(0, -5.9, -98.5), Vector3(0, -5.6, -106), []],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var settings := root.get_node("GameSettings")
	var args := OS.get_cmdline_user_args()
	var mode: String = args[0] if not args.is_empty() else "both"
	var qualities: Array = ["high", "low"] if mode == "both" else [mode]
	for quality in qualities:
		settings.quality = quality
		settings.apply_all()
		for shot in SHOTS:
			await _capture(shot, quality)
	quit()


func _capture(shot: Array, quality: String) -> void:
	root.get_node("GameState").clear_checkpoint()
	# Fackel als Ausrüstung: für die Bilder brennt sie
	root.get_node("GameState").grant_torch()
	var scene: Node3D = load("res://scenes/level_4.tscn").instantiate()
	for area in scene.find_children("*", "Area3D", true, false):
		area.collision_mask = 0
	var player := scene.get_node("Player") as CharacterBody3D
	player.collision_layer = 0
	root.add_child(scene)
	current_scene = scene
	player.set_physics_process(false)
	player.global_position = shot[1]
	var look: Vector3 = shot[2]
	player.look_at(Vector3(look.x, player.global_position.y, look.z), Vector3.UP, true)
	# Skorpione anhalten, damit sie im Bild an ihrem Startpunkt stehen
	for body in scene.find_children("Skorpion*", "CharacterBody3D", false, false):
		body.set_physics_process(false)
	for lantern in scene.find_children("Laterne*", "Node3D", false, false):
		if not shot[3].has(String(lantern.name)):
			(lantern.get_node("Licht") as Light3D).visible = false
	# Kamera ähnlich der Spielerkamera, etwas über die rechte Schulter, damit die
	# Figur den Gang nicht verdeckt
	var cam := Camera3D.new()
	scene.add_child(cam)
	var back := (player.global_position - Vector3(look.x, player.global_position.y, look.z)).normalized()
	var side := back.cross(Vector3.UP).normalized()
	cam.global_position = player.global_position + back * 1.8 - side * 0.7 + Vector3(0, 1.8, 0)
	cam.look_at(look)
	cam.current = true
	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := "res://screenshots/level_4_%s_%s.png" % [shot[0], quality]
	root.get_texture().get_image().save_png(path)
	print("gespeichert: ", path)
	scene.queue_free()
	await process_frame
