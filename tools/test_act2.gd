extends SceneTree
## Lädt Level 4 bis 6 und prüft Portal, Brunnen, Checkpoints, Gegner und ein paar Skriptregeln.
## Aufruf: godot --headless --path . --script res://tools/test_act2.gd

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures += 1


func _run() -> void:
	_test_notes()
	_test_scorpion_count()
	_test_glb_magic()
	await _test_push()
	await _test_player_torch()
	await _test_level("res://scenes/level_4.tscn", "res://scenes/level_5.tscn", ["l4_mund", "l4_tropf", "l4_untere", "l4_stollen"])
	await _test_level("res://scenes/level_5.tscn", "res://scenes/level_6.tscn", ["l5_einfahrt", "l5_wahl", "l5_sumpf", "l5_ausgang"])
	await _test_level("res://scenes/level_6.tscn", "res://scenes/act2_end.tscn", ["l6_axt", "l6_wand1", "l6_grat", "l6_wand2"])
	_test_level3_portal()
	await _test_choice_and_blast()
	var end := load("res://scenes/act2_end.tscn") as PackedScene
	check(end != null, "Akt-2-Abschluss lädt")
	print("ACT2 TEST FAILURES: ", failures)
	quit(1 if failures else 0)


func _test_notes() -> void:
	var state = root.get_node("GameState")
	for id in ["cave", "torch", "scorpion", "spider", "mine", "dynamite", "rival", "rival_left_note", "ice_axe", "pass", "lost_city_glimpse"]:
		check(state.NOTES.has(id), "Notiz %s" % id)
	check(state.LEVELS[3].scene == "res://scenes/level_4.tscn", "LEVELS level_4")
	check(state.LEVELS[4].scene == "res://scenes/level_5.tscn", "LEVELS level_5")
	check(state.LEVELS[5].scene == "res://scenes/level_6.tscn", "LEVELS level_6")


func _test_scorpion_count() -> void:
	var level: Node3D = (load("res://scenes/level_4.tscn") as PackedScene).instantiate()
	var count := 0
	for node in level.get_children():
		if node.get_script() == load("res://scripts/giant_scorpion.gd"):
			count += 1
			var model := node.get_node("Model") as Node3D
			check(model.scale.x > 2.0, "Level 4: %s ist groß" % node.name)
	check(count >= 1 and count <= 3, "Level 4: höchstens 3 große Skorpione (%d)" % count)
	level.free()

func _test_glb_magic() -> void:
	var script = load("res://scripts/prop_mesh.gd")
	check(script.is_real_glb("res://assets/props/torch.glb"), "Fackel-GLB ist echt")
	check(script.is_real_glb("res://assets/animals/scorpion.glb"), "Skorpion-GLB ist echt")
	check(script.is_real_glb("res://assets/animals/cave_spider.glb"), "Spinnen-GLB ist echt")
	check(not script.is_real_glb("res://assets/props/dynamite.glb"), "Dynamit bleibt prozedural")


func _test_push() -> void:
	var packed := load("res://scenes/player.tscn") as PackedScene
	check(packed != null, "Spieler-Szene lädt")
	if packed == null:
		return
	var player := packed.instantiate()
	root.add_child(player)
	player.global_position = Vector3(0, 2, 0)
	await physics_frame
	var before: float = player.global_position.x
	player.add_push(Vector3(6, 0, 0))
	await physics_frame
	check(player.global_position.x > before + 0.01, "add_push schiebt den Spieler (%.3f -> %.3f)" % [before, player.global_position.x])
	player.queue_free()
	await process_frame


func _test_level(path: String, next_scene: String, checkpoints: Array) -> void:
	var packed := load(path) as PackedScene
	check(packed != null, path + " lädt")
	if packed == null:
		return
	var level := packed.instantiate()
	root.add_child(level)
	await process_frame
	var wells := 0
	var bodies := 0
	for node in level.find_children("*", "", true, false):
		if node.is_in_group("brunnen"):
			wells += 1
		if node is CollisionObject3D:
			bodies += 1
	if level is CollisionObject3D:
		bodies += 1
	check(wells == 1, path + " hat einen Brunnen (%d)" % wells)
	check(bodies < 350, path + " hat %d Physik-Körper, Grenze 350" % bodies)
	var portal := _find_portal(level)
	check(portal != null and str(portal.get("next_scene")) == next_scene, path + " Portal -> " + next_scene)
	var ids := {}
	for id in checkpoints:
		ids[id] = false
	for node in level.find_children("*", "", true, false):
		if "checkpoint_id" in node and str(node.get("checkpoint_id")) in ids:
			ids[node.get("checkpoint_id")] = true
	for id in checkpoints:
		check(ids[id], path + " Checkpoint " + id)
	var player := level.find_children("*", "CharacterBody3D", true, false)
	var has_player := false
	for node in player:
		if node.is_in_group("player"):
			has_player = true
	check(has_player, path + " hat den Spieler")
	check(level.get_node_or_null("FelsDressing") != null, path + " FelsDressing")
	if path.ends_with("level_5.tscn"):
		var timber := level.get_node_or_null("Stollenausbau")
		check(timber != null, "Level 5: Stollenausbau")
		if timber != null:
			var frames := timber.get_node("Kappen") as MultiMeshInstance3D
			check(frames.multimesh.instance_count >= 10, "Level 5: Holzrahmen als MultiMesh (%d)" % frames.multimesh.instance_count)
			check(timber.find_children("*", "CollisionObject3D", true, false).is_empty(), "Level 5: Rahmen ohne Physik-Körper")
			check(timber.find_children("*", "OmniLight3D", true, false).size() >= 4, "Level 5: Lampen leuchten")
	if path.ends_with("level_4.tscn"):
		var mund_hidden := true
		for child in level.get_node("Mund").get_children():
			if child is MeshInstance3D and (child as MeshInstance3D).visible:
				mund_hidden = false
		check(mund_hidden, "Level 4: Kistenmesh Mund ist versteckt, Kollision bleibt")
	level.queue_free()
	await process_frame


## Die getragene Fackel folgt dem Spieler und zieht ihn nicht zu sich.
func _test_player_torch() -> void:
	var level: Node3D = (load("res://scenes/level_4.tscn") as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
	var player := level.get_node("Player") as Node3D
	var torch := level.get_node("SpielerFackel") as Node3D
	await process_frame
	check(player.global_position.distance_to(Vector3(0, 0.2, 4)) < 0.3, "Level 4: Spieler startet am Spawn, nicht am Fackelknoten")
	player.global_position = Vector3(0, 0.2, -44)
	await process_frame
	await process_frame
	check(torch.global_position.distance_to(player.global_position) < 0.01, "Level 4: Fackel folgt dem Spieler")
	var flame := torch.get_node("Flame") as OmniLight3D
	check(not flame.shadow_enabled and flame.omni_range >= 12.0 and flame.light_energy >= 4.0, "Level 4: Fackel hell, mindestens 12 m, ohne Schatten")
	for node in level.get_children():
		if node.get_script() == load("res://scripts/wall_torch.gd"):
			for light in node.find_children("*", "OmniLight3D", false, false):
				check(not (light as OmniLight3D).shadow_enabled, "Level 4: %s ohne Schatten" % node.name)
	# Fackel als Ausrüstung wie die Trinkflasche
	var state = root.get_node("GameState")
	state.reset()
	await process_frame
	check(not state.has_torch and not flame.visible, "Fackel: ohne Fackel kein Licht")
	check(not state.toggle_torch(), "Fackel: ohne Fackel lässt sich nichts schalten")
	check(state.grant_torch() and state.is_torch_lit(), "Fackel: vom Dorfbewohner, brennt")
	await process_frame
	check(flame.visible, "Fackel: Licht an")
	check(not state.grant_torch(), "Fackel: zweiter Fund stapelt nicht")
	check(state.toggle_torch() and not flame.visible, "Fackel: Taste schaltet aus")
	check(state.toggle_torch() and flame.visible, "Fackel: Taste schaltet an")
	check(not state.has_method("douse_torch"), "Fackel: wird nicht nass")
	current_scene = null
	level.free()
	await process_frame
	var again: Node3D = (load("res://scenes/level_4.tscn") as PackedScene).instantiate()
	root.add_child(again)
	current_scene = again
	await process_frame
	check(state.has_torch and state.is_torch_lit(), "Fackel: nach neuem Laden Besitz und Schalter bleiben")
	current_scene = null
	again.free()
	await process_frame


func _find_portal(level: Node) -> Node:
	for node in level.find_children("*", "", true, false):
		if node.get("next_scene") != null and str(node.get("next_scene")).begins_with("res://"):
			return node
	return null


func _test_level3_portal() -> void:
	var text := FileAccess.get_file_as_string("res://scenes/level_3.tscn")
	check(text.contains("next_scene = \"res://scenes/level_4.tscn\""), "Level 3 Portal führt nach Level 4")


func _test_choice_and_blast() -> void:
	var state = root.get_node("GameState")
	state.set_flag("rival_rescued", true)
	var packed := load("res://scenes/level_5.tscn") as PackedScene
	var level := packed.instantiate()
	root.add_child(level)
	await process_frame
	var open_rival := false
	var sites := 0
	for node in level.find_children("*", "", true, false):
		if node.is_in_group("blast_site"):
			sites += 1
			if str(node.get("site_id")) == "rival" and node.has_method("is_open") and node.is_open():
				open_rival = true
	check(sites == 2, "Level 5 hat zwei Sprengstellen (%d)" % sites)
	check(open_rival, "Gespeicherte Rettung öffnet die Stelle")
	var walls := 0
	level.queue_free()
	await process_frame
	state.set_flag("rival_rescued", false)
	var level6 := (load("res://scenes/level_6.tscn") as PackedScene).instantiate()
	root.add_child(level6)
	await process_frame
	var bridges := 0
	var gusts := 0
	for node in level6.find_children("*", "", true, false):
		if node.is_in_group("ice_wall"):
			walls += 1
		if node.is_in_group("ice_bridge"):
			bridges += 1
		if node.is_in_group("wind_gust"):
			gusts += 1
	check(walls == 3, "Level 6 hat drei Eiswände (%d)" % walls)
	check(bridges == 1, "Level 6 hat eine Eisbrücke")
	check(gusts == 2, "Level 6 hat zwei Windzonen (%d)" % gusts)
	level6.queue_free()
