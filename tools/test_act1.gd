extends SceneTree
## godot --headless --fixed-fps 60 -s res://tools/test_act1.gd
var state: Node
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("OK " if ok else "FAIL ",what)

func visit(file: String) -> Node:
	if current_scene:
		current_scene.queue_free()
		await process_frame
	state.clear_checkpoint()
	var level := (load("res://scenes/"+file+".tscn") as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
	for i in 4:
		await physics_frame
	return level

func interact() -> void:
	var event := InputEventAction.new()
	event.action = "interact"
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)

func swim(dive: Node, target: Vector3) -> void:
	for frame in 340:
		if not is_instance_valid(dive):
			break
		var distance: Vector3 = target - dive.camera.position
		if distance.length()<0.45:
			break
		for direction in ["move_left","move_right","move_forward","move_backward","jump","crouch"]:
			Input.action_release(direction)
		if absf(distance.z)>0.22:
			Input.action_press("move_forward" if distance.z<0 else "move_backward")
		if absf(distance.x)>0.22:
			Input.action_press("move_left" if distance.x<0 else "move_right")
		if absf(distance.y)>0.22:
			Input.action_press("jump" if distance.y>0 else "crouch")
		await physics_frame
	for direction in ["move_left","move_right","move_forward","move_backward","jump","crouch"]:
		Input.action_release(direction)

func dive_key(dive: Node, code: Key) -> void:
	var start: float = dive.camera.position.y
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.keycode = code
	key.pressed = true
	Input.parse_input_event(key)
	for i in 8:
		await physics_frame
	key.pressed = false
	Input.parse_input_event(key)
	await physics_frame
	check(dive.camera.position.y < start-0.25, "Abtauchen mit "+OS.get_keycode_string(code))

func waterfall(player: CharacterBody3D, pool: Node) -> void:
	var center: Vector3 = pool.POOL
	var start := player.global_transform
	start.origin = center + Vector3(0,0.04,-1.9)
	for dir in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.UP]:
		var hit := KinematicCollision3D.new()
		var blocked := player.test_move(start,dir*5,hit)
		check(blocked and hit.get_collider().get_parent() == pool,"Felswand geschlossen %s" % dir)
	for side in [-1,1]:
		# Der Vorhang ist auch am schmalen oberen Rand 2,62 m breit.
		# Die Felsen müssen bereits innerhalb dieser Breite beginnen.
		var edge := center + Vector3(side*1.2,1.0,1.8)
		var ray := PhysicsRayQueryParameters3D.create(edge,edge+Vector3.FORWARD*3,1)
		var result := player.get_world_3d().direct_space_state.intersect_ray(ray)
		check(not result.is_empty() and result.collider.get_parent() == pool, "Fels überlappt den Vorhang %d" % side)
		# Seitlich am Fels entlanglaufen. Ein Durchtritt darf nur im Wasser liegen.
		player.position = center + Vector3(side*1.25,0.06,2.1)
		player.velocity = Vector3.ZERO
		Input.action_press("move_forward")
		var bypassed := false
		for i in 38:
			await physics_frame
			if player.position.z < center.z + 0.4 and absf(player.position.x-center.x) > 1.1:
				bypassed = true
		Input.action_release("move_forward")
		check(not bypassed, "Kein Vorbeilaufen am Wasserfall %d" % side)
	var jewels: int = state.get_item_count("jewel")
	player.position = center + Vector3(0,0.04,1.8)
	player.velocity = Vector3.ZERO
	for i in 6:
		await physics_frame
	Input.action_press("move_forward")
	for i in 70:
		await physics_frame
		if player.global_position.z < center.z-2.45:
			break
	Input.action_release("move_forward")
	check(player.global_position.z < center.z-2.4, "Durch den Wasserfall gelaufen")
	Input.action_press("move_right")
	for i in 14:
		await physics_frame
	Input.action_release("move_right")
	check(state.get_item_count("jewel") == jewels+1 and state.has_flag("jewel_gp_waterfall"),"Smaragd eingesammelt")
	pool._emerald()
	check(not pool.has_node("WasserfallSmaragd"), "Smaragd bleibt eingesammelt")

func run() -> void:
	state = root.get_node("GameState")
	state.reset()
	var scene := await visit("level_2")
	var scout := scene.get_node("Player") as CharacterBody3D
	for p: Vector3 in [Vector3(-5,0,-191),Vector3(6,0,-201),Vector3(-6,0,-210),Vector3(4,0,-217)]:
		scout.position = p+Vector3.UP*0.1
		scout.velocity = Vector3.ZERO
		for i in 16:
			await physics_frame
		check(scout.hiding_zones>0 and scout.is_on_floor(),"Deckung bei %s, Position %s, Zonen %d" % [p, scout.position,scout.hiding_zones])
	scene = await visit("forgotten_temple")
	var gate := scene.get_node("MagicPortal")
	var player := scene.get_node("Player") as CharacterBody3D
	check(not gate.is_active(),"Portal wartet auf die Siegel")
	for x in [-1.7,-4.5,-1.7,3.5,-4.5]:
		player.position = Vector3(x,0.05,-236)
		await physics_frame
		await process_frame
		interact()
		if x == 3.5:
			check(not gate.is_active(),"Falsche Folge setzt das Rätsel zurück")
	check(gate.is_active(),"Mond, Stern und Sonne öffnen das Portal")
	scene = await visit("forgotten_temple")
	check(scene.get_node("MagicPortal").is_active(),"Siegel bleiben beim Neuladen aktiv")
	scene = await visit("green_path")
	player = scene.get_node("Player")
	var pool := scene.get_node("Landschaft")
	var before: int = state.coins
	player.position = pool.POOL + Vector3(0,0.15,1.8)
	for i in 20:
		await physics_frame
	interact()
	check(pool.swimming, "Einstieg vor dem Wasserfall im Grünen Pfad")
	if pool.swimming:
		var grotto := pool.get_child(-1)
		await dive_key(grotto,KEY_CTRL)
		await dive_key(grotto,KEY_SHIFT)
		await swim(grotto,Vector3(0,1.3,-12))
		await swim(grotto,Vector3(0,1.3,-25))
		for i in 4:
			await physics_frame
		check(not pool.swimming and state.coins == before + 5 and player.can_process(), "Grotte geschafft und zurück am Pfad")
	await waterfall(player,pool)
	Input.action_press("move_left")
	for i in 22:
		await physics_frame
	Input.action_release("move_left")
	for i in 8:
		await physics_frame
	var coins: int = state.coins
	interact()
	check(state.coins==coins+5 and player.is_on_floor(),"Wasserfalltruhe auf festem Boden")
	scene = await visit("peaceful_village")
	player = scene.get_node("Player")
	player.position = Vector3(-7.3,0.12,-14.2)
	for i in 12:
		await physics_frame
	var home := root.get_camera_3d()
	var village := scene.get_node("Landschaft")
	var count := village.get_child_count()
	interact()
	check(village.diving and player.is_on_floor(),"Tauchgang am Wasserfall startet")
	if village.diving:
		var dive := village.get_child(-1)
		dive.breath = 0.001
		for i in 4:
			await physics_frame
		check(not village.diving and root.get_camera_3d()==home and player.can_process(),"Luftmangel führt zurück ins Dorf")
		interact()
		dive = village.get_child(-1)
		dive.breath = 5
		dive.camera.position = dive.BUBBLES[0]
		await physics_frame
		await physics_frame
		check(dive.breath>8,"Luftblase füllt Vorrat auf")
		dive.camera.position = dive.eels[0].position
		await physics_frame
		await physics_frame
		check(dive.breath<6,"Aal kostet Luft")
		coins = state.coins
		interact()
		for i in 4:
			await physics_frame
		check(not village.diving and root.get_camera_3d()==home,"Freiwillig auftauchen")
		interact()
		dive = village.get_child(-1)
		for point in [Vector3(-1.7,2,-10),Vector3(1.7,4,-23),Vector3(-1.3,1.6,-36),Vector3(0,1.3,-48)]:
			if is_instance_valid(dive):
				await swim(dive,point)
		for i in 4:
			await physics_frame
		interact()
		check(state.coins==coins+10 and not village.diving and village.get_child_count()==count,"Schatz nur einmal, Rückkehr ins Dorf")
	scene = await visit("level_3_return")
	check(not scene.has_node("Teil1_Sumpf/HinweisAst"),"Kein Affenhinweis beim zweiten Besuch")
	print("Fehler: ",failures)
	root.get_node("Menu").quit_game(failures)
