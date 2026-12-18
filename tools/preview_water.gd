extends SceneTree
## Bilder vom Wasser in allen Leveln (Seen, Flüsse, Sumpf, Meer).
## Aufruf: xvfb-run godot --path . --script res://tools/preview_water.gd -- <ordner> [prefix] [nur_level]
const SHOTS := {
	"level_1": [
		["l1_teich", Vector3(7, 3.2, -78), Vector3(0, 0, -91)],
		["l1_teich_nah", Vector3(4, 2.6, -84), Vector3(-1, 0, -91)],
		["l1_meer", Vector3(6, 3.5, 12), Vector3(-6, -0.5, 40)],
	],
	"level_2": [
		["l2_krokodile", Vector3(0, 3.2, -15), Vector3(0, 0, -32)],
	],
	"green_path": [
		["gp_see", Vector3(0, 3.0, -2), Vector3(0, -0.5, -20)],
		["gp_ufer", Vector3(11, 2.6, -28), Vector3(14, -0.8, -33)],
		["gp_insel", Vector3(2, 3.0, -40), Vector3(-6, -0.5, -58)],
	],
	"level_3": [
		["l3_sumpf", Vector3(4, 3.5, 2), Vector3(0, -0.5, -22)],
		["l3_sumpf2", Vector3(-10, 4.0, -60), Vector3(5, -0.5, -80)],
	],
	"level_1_beach": [
		["strand_meer", Vector3(4, 3.0, 8), Vector3(-4, -0.5, 40)],
	],
}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp/shots"
	var prefix: String = args[1] if args.size() > 1 else ""
	var only: String = args[2] if args.size() > 2 else ""
	root.size = Vector2i(1280, 720)
	root.get_node("GameState").clear_checkpoint()
	for level in SHOTS:
		if only != "" and level != only:
			continue
		var scene: Node = load("res://scenes/%s.tscn" % level).instantiate()
		for area in scene.find_children("*", "Area3D", true, false):
			area.collision_mask = 0
		root.add_child(scene)
		current_scene = scene
		for p in get_nodes_in_group("player"):
			(p as Node).process_mode = Node.PROCESS_MODE_DISABLED
		for c in scene.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
		var cam := Camera3D.new()
		cam.far = 800
		scene.add_child(cam)
		cam.current = true
		for s in SHOTS[level]:
			cam.global_position = s[1]
			cam.look_at(s[2])
			for i in 10:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s%s.png" % [out, prefix, s[0]])
			print("Bild: ", s[0])
		scene.queue_free()
		await process_frame
	quit()
