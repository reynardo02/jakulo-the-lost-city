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
	await _test_level("res://scenes/level_5.tscn", "res://scenes/switch_chamber.tscn", ["l5_einfahrt", "l5_hoehle", "l5_labyrinth", "l5_tief"])
	await _test_level("res://scenes/level_6.tscn", "res://scenes/act2_end.tscn", ["l6_axt", "l6_wand1", "l6_grat", "l6_wand2", "l6_schamane", "l6_gletscher", "l6_eisfall"])
	_test_level3_portal()
	await _test_level5_maze()
	await _test_level6()
	var end := load("res://scenes/act2_end.tscn") as PackedScene
	check(end != null, "Akt-2-Abschluss lädt")
	print("ACT2 TEST FAILURES: ", failures)
	quit(1 if failures else 0)


func _test_notes() -> void:
	var state = root.get_node("GameState")
	for id in ["cave", "torch", "scorpion", "spider", "mine", "dynamite", "rival", "ice_axe", "pass", "lost_city_glimpse"]:
		check(state.NOTES.has(id), "Notiz %s" % id)
	check(state.LEVELS[state.level_index("level_4")].scene == "res://scenes/level_4.tscn", "LEVELS level_4")
	check(state.LEVELS[state.level_index("level_5")].scene == "res://scenes/level_5.tscn", "LEVELS level_5")
	check(state.LEVELS[state.level_index("level_6")].scene == "res://scenes/level_6.tscn", "LEVELS level_6")


func _test_scorpion_count() -> void:
	var level: Node3D = (load("res://scenes/level_4.tscn") as PackedScene).instantiate()
	var count := 0
	for node in level.get_children():
		if node.get_script() == load("res://scripts/giant_scorpion.gd"):
			count += 1
			var model := node.get_node("Model") as Node3D
			check(model.scale.x > 2.0, "Level 4: %s ist groß" % node.name)
	check(count >= 1 and count <= 3, "Level 4: höchstens 3 große Skorpione (%d)" % count)
	# Spuren des Kapitäns: Lager mit Logbuchseite (Notiz) in der Quellhalle
	var camp := level.get_node_or_null("KapitaensLager")
	check(camp != null and camp.get("note_id") == "captain_log", "Level 4: Lager des Kapitäns mit Logbuchseite")
	check(root.get_node("GameState").NOTES.has("captain_log"), "Notiz captain_log existiert")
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
			check(frames.multimesh.instance_count >= 5, "Level 5: Holzrahmen als MultiMesh (%d)" % frames.multimesh.instance_count)
			check(timber.find_children("*", "CollisionObject3D", true, false).is_empty(), "Level 5: Rahmen ohne Physik-Körper")
			check(timber.find_children("*", "OmniLight3D", true, false).size() >= 3, "Level 5: Lampen leuchten")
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
	check(not flame.shadow_enabled and flame.omni_range >= 12.0 and absf(flame.light_energy - 2.9) <= 0.15, "Level 4: gedimmte Fackel, mindestens 12 m, ohne Schatten")
	var lanterns := 0
	for node in level.get_children():
		if node.scene_file_path == "res://scenes/props/wall_lantern.tscn":
			lanterns += 1
			for light in node.find_children("*", "OmniLight3D", false, false):
				check(not (light as OmniLight3D).shadow_enabled, "Level 4: %s ohne Schatten" % node.name)
	check(lanterns >= 11, "Level 4: Wandlaternen statt Wandfackeln (%d)" % lanterns)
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
	# Seit der Rückkehr zum großen Baum führt deren Höhlenportal nach Level 4 (Akt 2).
	var text := FileAccess.get_file_as_string("res://scenes/level_3_return.tscn")
	check(text.contains("next_scene = \"res://scenes/level_4.tscn\""), "Rückkehr zum großen Baum: Portal führt nach Level 4")


## Level 5: Kapitän, Dynamit, Sprengwände und ein lösbares Labyrinth.
func _test_level5_maze() -> void:
	var state = root.get_node("GameState")
	state.reset()
	var maze = load("res://tools/act2/level5_maze.gd")
	# Das Raster: ohne Sprengen kommt man nicht zum Ausgang, mit 1–3 schon; 4 ist freiwillig.
	check(_maze_reaches_exit(maze, []) == false, "Labyrinth: ohne Sprengen kein Ausgang")
	check(_maze_reaches_exit(maze, ["1", "2"]) == false, "Labyrinth: Sprengwand 3 ist nötig")
	check(_maze_reaches_exit(maze, ["1", "2", "3"]), "Labyrinth: mit Sprengwand 1–3 lösbar")
	var packed := load("res://scenes/level_5.tscn") as PackedScene
	var level := packed.instantiate()
	root.add_child(level)
	current_scene = level
	await process_frame
	var walls := {}
	for node in level.find_children("Sprengwand*", "StaticBody3D", false, false):
		walls[node.name] = node
	check(walls.size() == 4, "Level 5 hat vier Sprengwände (%d)" % walls.size())
	for wall in walls.values():
		check(wall.is_in_group("blast_target") and not wall.is_open, "%s ist zu und markiert" % wall.name)
	var scorpions := 0
	for node in level.get_children():
		if node.get_script() == load("res://scripts/giant_scorpion.gd"):
			scorpions += 1
			check(node.get("needs_sight") == true, "Level 5: %s braucht Sicht" % node.name)
	check(scorpions == 3, "Level 5: drei große Skorpione (%d)" % scorpions)
	check(level.get_node_or_null("KapitaenSzene/Camera") != null, "Level 5: Cutscene mit Kamera")
	check(level.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n.get("pickup_flag") != null and str(n.get("pickup_flag")).begins_with("jewel_l5")).size() == 2, "Level 5: zwei Juwelen")
	# Kapitän übergibt das Dynamit (auch beim Überspringen der Cutscene)
	check(state.has_item("sling"), "Level 5: Schlinge ist da (auch beim Direktstart)")
	for name in ["SkorpionA", "SkorpionB", "SkorpionC"]:
		check(level.get_node(name).is_in_group("sling_target"), "Level 5: %s ist ein Schlingenziel" % name)
	var hud_sling = state.get("_sling_box")
	check(hud_sling != null and hud_sling.visible, "HUD zeigt die Schlinge")
	check(not state.has_item("dynamite"), "Dynamit: vor dem Kapitän nicht da")
	level.give_dynamite()
	check(state.has_item("dynamite") and state.has_flag("l5_captain_met"), "Dynamit: der Kapitän gibt es")
	check(state.has_note("rival") and state.has_note("dynamite"), "Dynamit: Notizen freigeschaltet")
	check(state.has_item("mine_map") and state.has_note("mine_map"), "Kapitän gibt die Grubenkarte")
	# Hinterhalt: Pfeil steckt, Schatten weg, Kapitän nennt keinen Namen vor dem Schuss
	var ambush := level.get_node("Hinterhalt")
	check(ambush.get("_dead") == true, "Hinterhalt: Kapitän ist nach der Szene tot")
	check(ambush.get("_arrow") != null and is_instance_valid(ambush.get("_arrow")), "Hinterhalt: Pfeil steckt")
	var shadow = ambush.get("_shadow")
	check(shadow == null or not shadow.visible, "Hinterhalt: Schatten ist verschwunden")
	var scene_text := FileAccess.get_file_as_string("res://scenes/level_5.tscn")
	check(not scene_text.contains("James"), "Kapitänsszene: James wird nicht beim Namen genannt")
	check(ambush.get("_dead") == true and level.get_node("KapitaenSzene/AnimationPlayer").get_animation("cutscene").length > 30.0, "Kapitänsszene: mit Pfeil und Schatten")
	var hud_dyn = state.get("_dynamite_box")
	check(hud_dyn.visible and hud_dyn.offset_top > hud_sling.offset_top, "HUD zeigt Dynamit unter der Schlinge")
	# Schlinge gegen Skorpion B: Treffer erledigt ihn
	var scorpion_b := level.get_node("SkorpionB")
	scorpion_b.sling_hit()
	check(scorpion_b.get("is_dead") == true, "Schlingentreffer erledigt Skorpion B")
	# Explosion vor Sprengwand 1 sprengt sie, Wand 2 weit weg bleibt zu.
	var dyn = root.get_node("Dynamite")
	var wall1: Node3D = walls["Sprengwand1"]
	var wall2: Node3D = walls["Sprengwand2"]
	var player := level.get_node("Player") as Node3D
	player.global_position = Vector3(0, 0.2, -20)
	var lives_before: int = state.lives
	dyn.explode(wall1.get_landing_point(player.global_position))
	await process_frame
	check(wall1.is_open and state.has_flag("l5_spreng_1"), "Dynamit sprengt Wand 1")
	check(not wall2.is_open, "Wand 2 bleibt zu")
	check(state.lives == lives_before, "Spieler weit genug weg: kein Schaden")
	await create_timer(0.1).timeout
	var shape := wall1.get_node("Form") as CollisionShape3D
	check(shape.disabled, "Gesprengte Wand hat keine Kollision mehr")
	# Skorpion in der Nähe der Explosion stirbt (die Explosion trifft auch Sprengwand 2 daneben)
	var scorpion := level.get_node("SkorpionA") as Node3D
	dyn.explode(scorpion.global_position + Vector3(1.5, 0, 0))
	check(wall2.is_open, "Explosion beim Skorpion öffnet auch Sprengwand 2")
	wall2 = walls["Sprengwand4"]
	check(scorpion.get("is_dead") == true, "Dynamit erledigt Skorpion A")
	# zu nah: ein Leben weniger
	dyn.explode(player.global_position + Vector3(1.0, 0, 0))
	check(state.lives == lives_before - 1, "Explosion direkt daneben kostet ein Leben")
	# Begehbarkeit: Kapsel in Spielergröße von Zelle zu Zelle über den Lösungsweg.
	var space := (level as Node3D).get_world_3d().direct_space_state
	check(not _walkable(space, maze.cell(0, 6), maze.cell(0, 7)), "Sprengwand 3 versperrt den Weg")
	level.get_node("Sprengwand3").call("_open", false)
	await physics_frame
	await physics_frame
	var route: Array = [Vector3(0, 0, -10), Vector3(0, 0, -20), Vector3(0, 0, -28)]
	for c in [[3, 0], [3, 1], [3, 2], [4, 2], [5, 2], [5, 3], [4, 3], [4, 4], [3, 4], [2, 4], [2, 5], [1, 5], [0, 5], [0, 6], [0, 7], [1, 7], [1, 6], [2, 6], [3, 6], [3, 7]]:
		route.append(maze.cell(c[0], c[1]))
	route.append(Vector3(0, 0, -72))
	var blocked := []
	for i in route.size() - 1:
		if not _walkable(space, route[i], route[i + 1], level.find_children("Skorpion*", "CharacterBody3D", false, false)):
			blocked.append("%s -> %s" % [route[i], route[i + 1]])
	check(blocked.is_empty(), "Lösungsweg begehbar %s" % [blocked])
	# Wurf landet und zündet
	dyn.throw_to(player.global_position + Vector3.UP, wall2.get_landing_point(player.global_position))
	await create_timer(dyn.FUSE_TIME + 1.6).timeout
	check(wall2.is_open, "Geworfene Stange sprengt Wand 4")
	current_scene = null
	level.queue_free()
	await process_frame
	# Nach dem Neuladen bleiben gesprengte Wände offen, das Dynamit bleibt.
	var again := packed.instantiate()
	root.add_child(again)
	current_scene = again
	await process_frame
	check(again.get_node("Sprengwand1").is_open and again.get_node("Sprengwand2").is_open, "Neu laden: gesprengte Wände bleiben offen")
	check(again.get_node("Sprengwand4").is_open, "Neu laden: Wand 4 bleibt offen")
	check(state.has_item("dynamite"), "Neu laden: Dynamit bleibt")
	current_scene = null
	again.queue_free()
	await process_frame
	state.reset()


## Kapsel (Spielergröße) von a nach b, Höhe über dem Boden: frei?
func _walkable(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, ignore: Array = []) -> bool:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.6
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 1
	query.transform = Transform3D(Basis(), a + Vector3.UP * 1.0)
	query.motion = b - a
	var skip: Array[RID] = []
	for node in ignore:
		if node is CollisionObject3D:
			skip.append((node as CollisionObject3D).get_rid())
	query.exclude = skip
	var result := space.cast_motion(query)
	return result.size() == 2 and result[0] >= 0.999


func _maze_reaches_exit(maze, opened: Array) -> bool:
	var lines: Array = maze.MAP
	# Start: Zelle hinter Sprengwand 1 (Höhle), nur wenn 1 offen ist.
	if not ("1" in opened):
		return false
	var start := Vector2i(7, 1)
	var seen := {start: true}
	var queue := [start]
	while not queue.is_empty():
		var at: Vector2i = queue.pop_front()
		for step in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var edge: Vector2i = at + step
			if edge.y < 0 or edge.y >= lines.size():
				continue
			var ch: String = (lines[edge.y] as String)[edge.x]
			if ch == "A":
				return true
			if ch == "#" or (ch.is_valid_int() and not (ch in opened)):
				continue
			var next: Vector2i = at + step * 2
			if next.y < 0 or next.y >= lines.size() or seen.has(next):
				continue
			seen[next] = true
			queue.append(next)
	return false


func _test_level6() -> void:
	var walls := 0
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
	check(walls == 4, "Level 6 hat vier Eiswände (Wand 1, 2 und den Eisfall) (%d)" % walls)
	check(bridges == 0, "Level 6: Eisbrücke ersetzt durch festen Schneehang (%d)" % bridges)
	check(level6.get_node_or_null("Schneehang") != null, "Level 6 hat den Schneehang zum Grat")
	# Paul 13.12.: weniger Münzen und Juwelen, Meshy-Modelle wie in Level 1–3
	var coins := 0
	var jewels := 0
	for node in level6.find_children("*", "Area3D", true, false):
		var script := node.get_script() as Script
		if script == null:
			continue
		if script.resource_path.ends_with("simple_coin.gd"):
			check(false, "Level 6: keine einfachen Münzen mehr (%s)" % node.name)
		elif script.resource_path.ends_with("/coin.gd"):
			coins += 1
		elif str(node.get("item_id")) == "jewel":
			jewels += 1
			check(node.get_node_or_null("Model/Rubin") != null, "Level 6: Juwel %s ist der Meshy-Rubin" % node.name)
	check(coins == 8, "Level 6: 8 Münzen (%d)" % coins)
	check(jewels == 2, "Level 6: 2 Juwelen (%d)" % jewels)
	check(root.get_node("GameState").has_item("dynamite"), "Level 6: Dynamit ist dabei (Schamanenhöhle)")
	var shaman_wall = level6.get_node_or_null("SprengwandSchamane")
	check(shaman_wall != null and shaman_wall.is_in_group("blast_target") and not shaman_wall.is_open, "Level 6: Sprengwand vor dem Seitenweg ist zu")
	check(level6.get_node_or_null("Eisplatte") == null, "Level 6: keine Eisplatte mehr")
	if shaman_wall:
		check(shaman_wall.get_node_or_null("Geroell/KreuzVL") != null and shaman_wall.get_node_or_null("Geroell/KreuzHL") != null, "Sprengwand Schamane: rotes Kreuz auf beiden Seiten")
		# Von der Passseite (Brunnen) aus geworfen
		var from := Vector3(-3.0, 9.8, -64.2)
		var landing: Vector3 = shaman_wall.get_landing_point(from)
		check(landing.x > shaman_wall.global_position.x, "Sprengwand Schamane: Stange landet auf der Passseite")
		root.get_node("Dynamite").explode(landing)
		await process_frame
		check(shaman_wall.is_open and root.get_node("GameState").has_flag("l6_schamane_gesprengt"), "Dynamit sprengt den Eingang zum Schamanen")
	var jewel3 := level6.get_node_or_null("Juwel3") as Node3D
	check(jewel3 != null and jewel3.global_position.z < -147.0, "Juwel 3 liegt am Eisfall")
	check(gusts == 2, "Level 6 hat zwei Windzonen (%d)" % gusts)
	await _test_ice_climb(level6)
	level6.queue_free()


## Eispickel: Item im HUD, ohne Pickel kein Klettern, jeder Druck ein Zug, oben über die Kante.
func _test_ice_climb(level6: Node) -> void:
	var state = root.get_node("GameState")
	check(InputMap.has_action("ice_axe"), "Eingabe ice_axe existiert")
	var wall = level6.get_node("Wand1")
	var player := level6.find_children("*", "CharacterBody3D", true, false)[0] as CharacterBody3D
	player.global_position = wall.to_global(Vector3(0, 0, 1.2))
	state.items.erase("ice_axe")
	state._update_item_hud()
	check(not state._ice_axe_box.visible, "HUD: kein Eispickel, solange man ihn nicht hat")
	state.add_item("ice_axe")
	check(state._ice_axe_box.visible, "HUD: Eispickel sichtbar")
	check(state._ice_axe_label.text.contains("drücken"), "HUD: Eispickel zeigt Taste (%s)" % state._ice_axe_label.text)
	var top: Vector3 = (wall.get_node("Griff3") as Node3D).global_position
	var presses := 0
	wall.climb_step()
	presses += 1
	check(wall.is_climbing, "Erster Druck greift die Wand")
	var axes := wall.find_children("Pickel*", "Node3D", false, false)
	check(axes.size() == 2 and axes.all(func(a): return a.visible), "Zwei Pickel an der Wand (%d)" % axes.size())
	var hands_used := {}
	var first_y := player.global_position.y
	while wall.is_climbing and presses < 20:
		while wall._busy:
			await process_frame
		if not wall.is_climbing:
			break
		var y := player.global_position.y
		check(y >= first_y - 0.01, "Hängt zwischen den Zügen, rutscht nicht")
		# Ohne Druck passiert nichts
		for i in 10:
			await process_frame
		check(absf(player.global_position.y - y) < 0.001, "Kein Hochgleiten ohne Tastendruck")
		hands_used[wall._lower_hand()] = true
		wall.climb_step()
		presses += 1
	while wall._busy:
		await process_frame
	check(not wall.is_climbing, "Oben angekommen")
	check(presses >= 4, "Mehrere Züge bis oben (%d)" % presses)
	check(hands_used.size() == 2, "Beide Hände schlagen abwechselnd ein")
	check(axes.all(func(a): return not a.visible), "Pickel oben wieder weggesteckt")
	check(player.global_position.distance_to(top) < 0.1, "Steht oben auf dem Absatz (%s, Griff %s)" % [player.global_position, top])
	check(player.is_physics_processing(), "Physik nach dem Klettern wieder an")
	# Loslassen mitten in der Wand
	player.global_position = wall.to_global(Vector3(0, 0, 1.2))
	wall.climb_step()
	while wall._busy:
		await process_frame
	wall.climb_step()
	while wall._busy:
		await process_frame
	wall.let_go()
	check(not wall.is_climbing and player.is_physics_processing(), "Springen lässt die Wand los")
