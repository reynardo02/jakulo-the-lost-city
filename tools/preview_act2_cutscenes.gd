extends SceneTree
## Bilder der Cutscenes aus Issue 12: Begrüßung (Level 4), Stadtblick (Level 6) und die
## letzte Zeile des Dorfbewohners in Level 3.
## Aufruf: xvfb-run godot --path . --script res://tools/preview_act2_cutscenes.gd -- <ordner>

var state: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var args := OS.get_cmdline_user_args()
	var dir: String = args[0] if args.size() > 0 else "res://screenshots"
	state = root.get_node("GameState")
	state.reset()
	state.set_flag("villager_freed")
	# Level 3: Ende der Abschluss-Cutscene
	await _shot("res://scenes/level_3.tscn", "EndeCutscene", 14.5, dir + "/l3_wiedersehen.png",
		func(level: Node) -> void: level.get_node("Ablauf").call("show_ending"))
	state.reset()
	for t in [1.5, 4.0, 8.0]:
		await _shot("res://scenes/level_4.tscn", "Begruessung", t, dir + "/l4_begruessung_%d.png" % int(t * 10))
	state.reset()
	state.set_flag("villager_freed")
	state.set_flag("rival_rescued")
	for t in [1.0, 4.0, 8.5]:
		await _shot("res://scenes/level_6.tscn", "AussichtCutscene", t, dir + "/l6_stadtblick_%d.png" % int(t * 10))
	quit()


func _shot(path: String, cut_name: String, time: float, file: String, prepare := Callable()) -> void:
	var level: Node3D = (load(path) as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
	for i in 3:
		await process_frame
	if prepare.is_valid():
		prepare.call(level)
	var cut := level.get_node(cut_name)
	if not cut.get("is_playing"):
		cut.call("play")
	await process_frame
	var anim := cut.get_node("AnimationPlayer") as AnimationPlayer
	# Zeilen bis zu dieser Zeit abspielen (Methoden-Spuren), dann dort anhalten
	anim.seek(time, true)
	anim.pause()
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(file)
	print("Bild: ", file)
	current_scene = null
	level.free()
	await process_frame
