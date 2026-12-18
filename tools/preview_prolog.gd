extends SceneTree
## Bilder vom Prolog ab dem Erwachen am Strand (Level 1 als Kulisse).
## Aufruf: xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility \
##   --path . -s res://tools/preview_prolog.gd -- <ordner>

const TIMES := [36.5, 41.5, 44.0, 47.0, 49.5, 51.8]

var _out := "user://preview_prolog"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = Vector2i(1280, 720)
	var prolog := (load("res://scenes/prolog.tscn") as PackedScene).instantiate()
	root.add_child(prolog)
	await process_frame
	var anim := prolog.get_node("AnimationPlayer") as AnimationPlayer
	# Sturm überspringen: kurz vor dem Schnitt zum Strand weiter abspielen
	anim.seek(34.0, true)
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
