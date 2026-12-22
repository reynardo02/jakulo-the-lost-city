extends SceneTree
## Bilder vom Prolog, ohne weitere Angaben ab dem Erwachen am Strand (Level 1 als Kulisse).
## Aufruf: xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility \
##   --path . -s res://tools/preview_prolog.gd -- <ordner> [zeit1 zeit2 ...]
## Mit Zeiten spielt der Prolog ab 2 s vor der ersten Zeit (z. B. Dialog: 7 10 13 16, Sprünge 51.5 52.3 53 53.8).

var TIMES := [58.5, 63.5, 66.0, 69.0, 71.5, 73.8]

var _out := "user://preview_prolog"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	if args.size() > 1:
		TIMES = []
		for a in args.slice(1):
			TIMES.append(float(a))
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = Vector2i(1280, 720)
	var prolog := (load("res://scenes/prolog.tscn") as PackedScene).instantiate()
	root.add_child(prolog)
	await process_frame
	var anim := prolog.get_node("AnimationPlayer") as AnimationPlayer
	# Bis kurz vor die erste Zeit springen (z. B. den Sturm bis kurz vor dem Strand)
	anim.seek(maxf(TIMES[0] - 2.0, 0.0), true)
	if TIMES[0] < 55.0:
		prolog.fade(0.0, 0.01)   # das Aufblenden am Anfang wurde übersprungen
	Engine.time_scale = 2.0
	var shot := 0
	while shot < TIMES.size():
		await process_frame
		if anim.current_animation_position >= TIMES[shot]:
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			var path := "%s/prolog_%04.1f.png" % [_out, TIMES[shot]]
			img.save_png(path)
			print("gespeichert ", path)
			shot += 1
	quit()
