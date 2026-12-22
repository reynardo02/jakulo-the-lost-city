extends SceneTree
var level
func _initialize(): _run.call_deferred()
func shot(n, pos, look, fov := 60.0):
	var cam := Camera3D.new(); level.add_child(cam)
	cam.global_position = pos; cam.look_at(look); cam.fov = fov; cam.make_current()
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/deco_%s.png" % n)
	cam.queue_free()
func _run():
	root.size = Vector2i(1280, 720)
	var st = root.get_node("GameState"); st.reset()
	level = load("res://scenes/switch_chamber.tscn").instantiate(); root.add_child(level); current_scene = level
	for i in 10: await process_frame
	level.player.global_position = Vector3(0, 0.1, 30)
	await shot("kammer", Vector3(0, 5.5, -74), Vector3(0, 2.0, -102), 65)
	await shot("tuer", Vector3(0, 2.2, -90), Vector3(0, 3.0, -104), 70)
	await shot("kaefig", Vector3(-5.5, 2.0, -80), Vector3(-10.5, 0.8, -85), 60)
	await shot("truhe", Vector3(7.8, 1.6, -84.5), Vector3(10.8, 0.5, -86), 55)
	await shot("lager", Vector3(0, 1.8, -8), Vector3(2.5, 0.4, -15), 60)
	await shot("gang", Vector3(0, 1.7, -24), Vector3(0, 1.2, -40), 65)
	# Schlag im Kampf
	st.set_flag("james_refused")
	level.james.show(); level.james.global_position = Vector3(0, 0, -88); level.james.face(Vector3(0,0,-85))
	level.player.global_position = Vector3(0, 0.05, -86)
	level.player.set_physics_process(false)
	level._james_swing()
	await create_timer(0.55).timeout
	await shot("schlag_ausholen", Vector3(3.0, 1.6, -86.5), Vector3(0, 1.3, -87.2), 50)
	await create_timer(0.35).timeout
	await shot("schlag_treffer", Vector3(3.0, 1.6, -86.5), Vector3(0, 1.0, -87.2), 50)
	quit()
