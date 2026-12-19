extends SceneTree
## Bildfolge: Schleuder ziehen und loslassen (Level 4, mit Fackel, damit man sieht, dass sie
## beim Schleudern weggelegt wird). Oben die Spielerkamera, unten von vorn-seitlich.
## Aufruf: xvfb-run godot --path . --script res://tools/preview_sling.gd -- <ausgabe.png>

const W := 480
const H := 400
## Zeitpunkte (s) ab Drücken; RELEASE = Loslassen
const TIMES := [0.0, 0.12, 0.25, 0.6, 1.0, 1.04, 1.1, 1.25, 1.6]
const RELEASE := 1.02


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(W, H)
	var state := root.get_node("GameState")
	state.clear_checkpoint()
	state.grant_torch()
	state.add_item("sling")
	var scene: Node3D = load("res://scenes/level_4.tscn").instantiate()
	for area in scene.find_children("*", "Area3D", true, false):
		area.collision_mask = 0
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.global_position = Vector3(0, 0.1, -10)
	var side := SubViewport.new()
	side.size = Vector2i(W, H)
	side.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	scene.add_child(side)
	var cam := Camera3D.new()
	cam.fov = 45
	side.add_child(cam)
	var lamp := OmniLight3D.new()   # Aufheller fürs Bild, die Fackel liegt beim Zielen weg
	lamp.omni_range = 6.0
	lamp.light_energy = 1.2
	cam.add_child(lamp)
	for i in 60:
		await physics_frame
	var sheet := Image.create(W * TIMES.size(), H * 2, false, Image.FORMAT_RGBA8)
	Input.action_press("sling")
	var t := 0.0
	var released := false
	var hz := float(Engine.physics_ticks_per_second)
	for n in TIMES.size():
		while t < TIMES[n]:
			await physics_frame
			t += 1.0 / hz
			if not released and t >= RELEASE:
				Input.action_release("sling")
				released = true
		var vis := player.get_node("visuals") as Node3D
		var game_cam := root.get_camera_3d()
		var fwd := -game_cam.global_basis.z
		fwd = Vector3(fwd.x, 0, fwd.z).normalized()
		var right := fwd.cross(Vector3.UP)
		cam.global_position = player.global_position + fwd * 1.2 - right * 1.6 + Vector3.UP * 1.5
		cam.look_at(player.global_position + Vector3(0, 1.3, 0) + fwd * 0.45)
		state.show_message("")
		var holder := player.find_child("SchleuderHand", true, false) as Node3D
		if holder:
			var d := holder.global_position - (player.global_position + Vector3.UP * 1.4)
			var aim := -game_cam.global_basis.z
			print("t=%.2f Hand %s Ziel %s waagrecht %.0f°" % [t, d.normalized(), aim, rad_to_deg(Vector2(d.x, d.z).angle_to(Vector2(aim.x, aim.z)))])
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(n * W, 0))
		var img2 := side.get_texture().get_image()
		img2.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(img2, Rect2i(Vector2i.ZERO, img2.get_size()), Vector2i(n * W, H))
	sheet.save_png(OS.get_cmdline_user_args()[0])
	quit()
