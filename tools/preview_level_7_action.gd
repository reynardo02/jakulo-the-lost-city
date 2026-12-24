extends SceneTree
## Nahaufnahmen aus Level 7: Liane, Pfeile, Lavaschuhe und die neuen Spieler-Animationen.
## Aufruf: godot --path . --rendering-driver vulkan --fixed-fps 30 -s res://tools/preview_level_7_action.gd -- <Ordner> [liane|pfeil|schuhe|lauf|modelle|schlange|golem]

var level: Node3D
var state: Node
var out := ""
var cam := Camera3D.new()
var _forward := false   # jedes Bild neu gedrückt: ohne Fensterfokus lässt Godot Tasten los


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var part := args[1] if args.size() > 1 else ""
	root.size = Vector2i(1280, 720)
	state = root.get_node("GameState")
	state.reset()
	for flag in ["l7_james_gate", "l7_guard_talk", "l7_gate_open", "l7_levers", "l7_panther", "l7_vista"]:
		state.set_flag(flag)
	state.grant_torch(true)
	level = (load("res://scenes/level_7.tscn") as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
	level.add_child(cam)
	cam.fov = 50
	await _frames(20)
	if part in ["", "liane"]:
		await _vine()
	if part in ["", "pfeil"]:
		await _arrows()
	if part in ["", "schuhe"]:
		await _boots()
	if part in ["", "modelle"]:
		await _models()
	if part in ["", "golem"]:
		await _golem()
	if part in ["", "schlange"]:
		await _snake()
	if part in ["", "lauf"]:
		await _run_lava()
	quit()


func _vine() -> void:
	_put(Vector3(0, 0.2, -118.5))
	_view(Vector3(4.5, 3.6, -118.5), Vector3(0, 5.0, -124.5))
	await _frames(25)
	await _shot("50_liane")
	_put(Vector3(0, 1.6, -123.9))
	level.player.velocity = Vector3(0, 0, -6)
	await _frames(14)
	await _shot("51_liane_schwung")


func _arrows() -> void:
	var trap: Node3D
	for t in level.plate_traps:
		if t.get_script() == level.PlateDartTrap and t.active:
			trap = t
			break
	var at := trap.global_position
	_put(at + Vector3(2.0, 0.1, 5.0))
	_view(at + Vector3(0.4, 1.5, 2.9), at + Vector3(-1.0, 0.9, 0))
	await _frames(20)
	trap.trigger()
	for i in 60:
		await _frames(1)
		if not trap._darts.is_empty() and trap._darts[0].node.position.x > -1.6:
			break
	await _shot("52_pfeile_platte")
	_put(Vector3(-7.2, 0.1, -186.2))
	_view(Vector3(-8.2, 1.4, -186.0), Vector3(-10.0, 0.8, -187.6))
	await _frames(40)
	await _shot("53_pfeilwand")


func _models() -> void:
	for shot: Array in [
			["60_winde", Vector3(3.2, 0.1, -154.5), Vector3(4.6, 1.8, -154.8), Vector3(6.6, 0.7, -157.6)],
			["61_augenplatten", Vector3(0, 0.1, -167.6), Vector3(1.2, 2.2, -167.4), Vector3(0, 0, -171.0)],
			["62_altar", Vector3(1.6, 0.1, -338.0), Vector3(-1.4, 2.1, -337.4), Vector3(0, 0.9, -341.0)],
			["63_kugel", Vector3(3.0, 0.3, -352.0), Vector3(4.6, 9.6, -354.0), Vector3(0, 11.0, -345.5)]]:
		_put(shot[1])
		_view(shot[2], shot[3])
		await _frames(25)
		await _shot(shot[0])
	var tree: Node3D
	for node in level.valley.get_children():
		if node.scene_file_path.ends_with("banana_tree.glb"):
			if tree == null or absf(node.position.x) < absf(tree.position.x):
				tree = node
	if tree:
		_put(Vector3(0, 0.2, -110))
		_view(tree.position + Vector3(3.5, 2.6, 5.0), tree.position + Vector3(0, 2.0, 0))
		await _frames(20)
		await _shot("64_banane")


func _golem() -> void:
	var g: CharacterBody3D = level.golem
	var at := g.global_position
	_put(at + Vector3(15, 3.0, 3.0))
	_view(at + Vector3(9, 4.0, 5.5), at + Vector3(0, 1.6, 0))
	await _frames(15)
	await _shot("70_golem_saeule")
	_put(Vector3(at.x + 6, level.valley.height(at.x + 6, at.z + 1.0) + 0.1, at.z + 1.0))
	_view(at + Vector3(4.5, 2.2, 7.5), at + Vector3(2.0, 1.3, 0.5))
	await _frames(35)
	await _shot("71_golem_wach")
	for i in 300:
		await _frames(1)
		if g.state == g.State.WINDUP and g._timer < 0.35:
			break
	var p: Vector3 = g.global_position
	_view(p + Vector3(3.5, 2.4, 6.0), p + Vector3(0.8, 1.2, 0))
	await _shot("72_golem_schlag")
	g.kick_hit(level.player.global_position)
	await _frames(4)
	await _shot("73_golem_treffer")


func _snake() -> void:
	for jar in [false, true]:
		var snake: Node3D
		for one in level.snakes:
			if one.in_jar == jar:
				snake = one
				break
		if snake == null:
			continue
		var at := snake.global_position
		var id := "krug" if jar else "gras"
		_put(at + Vector3(0, 0.2, 9.0))
		_view(at + Vector3(1.9, 1.3, 1.9), at + Vector3(0, 0.45, 0.4))
		await _frames(10)
		await _shot("65_%s_0" % id)
		_put(at + Vector3(0, 0.2, 2.3))
		for i in 200:
			await _frames(1)
			if snake.state == "warn" and snake.time > 0.6:
				break
		await _shot("65_%s_1" % id)
		for i in 60:
			await _frames(1)
			if snake.state == "strike" and snake.time > 0.06:
				break
		await _shot("65_%s_2" % id)
		snake.flee()
		await _frames(22)
		await _shot("65_%s_3" % id)


func _boots() -> void:
	_put(Vector3(1.2, 0.1, -226.8))
	_view(Vector3(1.0, 1.7, -227.0), Vector3(0, 1.1, -229.0))
	await _frames(25)
	await _shot("54_schuhe")
	_put(Vector3(-3.0, 0.1, -226.0))
	_view(Vector3(-2.6, 1.3, -227.0), Vector3(-4.0, 0.2, -229.4))
	await _frames(20)
	await _shot("55_feldpost")


func _run_lava() -> void:
	state.add_item("lava_boots")
	_put(Vector3(0, 0.1, -234.8))
	level.player.visuals.global_rotation.y = PI
	var boots: Node = level.player.get_node("Lavaschuhe")
	_view(Vector3(2.0, 1.2, -236.8), Vector3(0, 0.8, -234.8))
	await _frames(20)
	boots.activate()
	for i in 3:
		await _frames(4)
		await _shot("56_stampfen_%d" % i)
	(level.player.get_node("CameraPivot") as Node3D).global_rotation = Vector3(0, PI, 0)
	_forward = true
	for i in 4:
		await _frames(5 if i else 14)
		var p: Vector3 = level.player.global_position
		_view(p + Vector3(2.4, 1.2, -2.2), p + Vector3(0, 0.8, 0))
		await _shot("57_lauf_%d" % i)
	_forward = false
	Input.action_release("move_forward")
	boots.left = 0.01
	for i in 4:
		await _frames(6)
		var p: Vector3 = level.player.global_position
		_view(p + Vector3(2.6, 1.2, -2.6), p + Vector3(0, 0.9, 0))
		await _shot("58_verbrannt_%d" % i)


func _put(pos: Vector3) -> void:
	level.player.global_position = pos
	level.player.velocity = Vector3.ZERO
	level.player.reset_physics_interpolation()


func _view(from: Vector3, to: Vector3) -> void:
	cam.global_position = from
	cam.look_at(to)
	cam.make_current()


func _frames(n: int) -> void:
	for i in n:
		if _forward:
			Input.action_press("move_forward")
		await physics_frame
		await process_frame


func _shot(id: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(id + ".png"))
	print(id)
