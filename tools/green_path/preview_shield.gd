extends SceneTree
## Bilder vom Schild in der Hand: von vorn, von der Seite, aus der Spielerkamera, beim Gehen
## und beim Hochnehmen. Ohne Blocken ist kein Schild zu sehen.
##   xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility --path . \
##       --script res://tools/green_path/preview_shield.gd -- <ausgabe.png>

const W := 480
const H := 480
var _cells: Array[Image] = []


func _initialize() -> void:
	_run.call_deferred()


func _shot(cam: Camera3D, player: Node3D, offset: Vector3, look_y := 1.05) -> void:
	var fwd: Vector3 = player.call("get_visual_forward")
	var right := fwd.cross(Vector3.UP)
	cam.global_position = player.global_position + fwd * offset.z + right * offset.x + Vector3.UP * offset.y
	cam.look_at(player.global_position + Vector3(0, look_y, 0))
	cam.make_current()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	_cells.append(img)


func _run() -> void:
	root.size = Vector2i(W, H)
	var state := root.get_node("GameState")
	state.clear_checkpoint()
	state.add_item("shield")
	var scene: Node3D = load("res://scenes/green_path.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.global_position = Vector3(0, 0.1, -120)
	var cam := Camera3D.new()
	cam.fov = 40
	scene.add_child(cam)
	for k in 15:
		await physics_frame
	state.show_message("")
	await _shot(cam, player, Vector3(1.2, 1.5, 3.0))          # ohne Blocken
	Input.action_press("block")
	await physics_frame
	await physics_frame
	await physics_frame
	await _shot(cam, player, Vector3(1.2, 1.5, 3.0))          # beim Hochnehmen
	for k in 20:
		await physics_frame
	await _shot(cam, player, Vector3(1.2, 1.5, 3.0))          # vorn links
	await _shot(cam, player, Vector3(-1.4, 1.3, 2.2))         # vorn rechts
	await _shot(cam, player, Vector3(2.6, 1.2, 0.2))          # von links
	await _shot(cam, player, Vector3(-2.4, 1.3, 0.6))         # von rechts
	await _shot(cam, player, Vector3(0.6, 1.9, -3.2), 1.3)    # Spielerkamera
	await _shot(cam, player, Vector3(1.0, 1.3, -1.4), 1.1)    # hinten nah: Faust am Griff
	cam.fov = 22
	await _shot(cam, player, Vector3(-1.6, 1.4, 0.9), 1.15)   # Faust am Griff, links nah
	await _shot(cam, player, Vector3(0.2, 1.3, 2.0), 1.15)    # vorn nah
	cam.fov = 40
	Input.action_press("move_forward")
	for k in 25:
		await physics_frame
	await _shot(cam, player, Vector3(1.4, 1.4, 2.6))          # gehen mit Schild
	for k in 9:
		await physics_frame
	await _shot(cam, player, Vector3(1.4, 1.4, 2.6))
	Input.action_release("move_forward")
	Input.action_release("block")
	for k in 20:
		await physics_frame
	await _shot(cam, player, Vector3(1.2, 1.5, 3.0))          # wieder weg
	var cols := 4
	var rows := ceili(_cells.size() / float(cols))
	var sheet := Image.create(W * cols, H * rows, false, Image.FORMAT_RGBA8)
	for i in _cells.size():
		sheet.blit_rect(_cells[i], Rect2i(0, 0, W, H), Vector2i((i % cols) * W, (i / cols) * H))
	sheet.save_png(OS.get_cmdline_user_args()[0])
	quit()
