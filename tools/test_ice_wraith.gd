extends SceneTree
## Level 6, Eiswichte: schlafen in Eissäulen, brechen heraus, wenn der Spieler herankommt,
## gehen langsam auf ihn zu, holen 1 s aus und schlagen (1 Leben, Rückstoß), wer zurückweicht,
## wird verfehlt. Schlinge betäubt nur, zwei Wirbel zerschlagen ihn (2 Münzen), höchstens 3 wach.
## Aufruf: godot --headless --path . -s res://tools/test_ice_wraith.gd

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FAIL ") + text)
	if not ok:
		_failed = true


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	var state := root.get_node("GameState")
	state.reset()
	state.clear_checkpoint()
	state.add_item("ice_axe")
	state.grant_purchase("spin_attack")
	state.lives = 9
	var scene: Node3D = load("res://scenes/level_6.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	# Geier aus, damit sie nicht dazwischenwerfen
	for bird in scene.get_tree().get_nodes_in_group("snowball_bird"):
		bird.process_mode = Node.PROCESS_MODE_DISABLED
	var player := scene.get_node("Player") as CharacterBody3D
	var w0 := scene.get_node("Eiswicht0")
	await _frames(3)
	_check(scene.get_tree().get_nodes_in_group("ice_wraith").size() == 5, "fünf Eiswichte im Level")
	_check(not w0.is_awake(), "Eiswicht 0 schläft in der Säule")
	var col := scene.get_node("Eissaeule0") as StaticBody3D

	# herankommen: bricht heraus
	player.global_position = Vector3(-1.0, 7.1, -31.5)
	await _frames(20)
	_check(w0.is_awake(), "bricht heraus, wenn der Spieler in 8 m ist")
	var shape_off := true
	for c in col.get_children():
		if c is CollisionShape3D and not (c as CollisionShape3D).disabled:
			shape_off = false
	_check(shape_off, "die Säule ist danach weg")
	var start: Vector3 = w0.global_position
	player.set_physics_process(false)
	await create_timer(1.5).timeout
	var moved: float = (w0.global_position - start).length()
	_check(moved > 0.6 and moved < 2.5, "geht langsam auf den Spieler zu (%.1f m)" % moved)
	var anim := w0.get("_anim") as AnimationPlayer
	_check(anim != null and anim.current_animation == "eiswicht/walk" and anim.get_playing_speed() > 0.5, "Gehanimation läuft beim Gehen")

	# Hieb: steht man still in seiner Reichweite, trifft er
	player.global_position = w0.global_position + Vector3(-1.5, 0.1, 1.5)
	var lives: int = state.lives
	for i in 300:
		await physics_frame
		if state.lives < lives:
			break
	_check(state.lives == lives - 1, "Hieb kostet ein Leben")

	# Ausweichen: beim Ausholen zurück
	lives = state.lives
	await create_timer(0.8).timeout
	player.global_position = w0.global_position + Vector3(-1.2, 0.1, 0.6)
	for i in 120:
		await physics_frame
		if w0.state == w0.State.WINDUP:
			break
	_check(w0.state == w0.State.WINDUP, "holt vor dem Hieb aus")
	_check(String(anim.current_animation).contains("Slam") and anim.get_playing_speed() > 0.5, "Schlaganimation läuft beim Ausholen")
	var ring := w0.get_node_or_null("Warnring") as Node3D
	_check(ring != null and ring.visible, "roter Warnring am Boden zeigt den Aufschlag")
	await create_timer(0.4).timeout
	player.global_position = w0.global_position + Vector3(-4.0, 0.1, 2.0)
	await create_timer(1.2).timeout
	_check(w0.get_node_or_null("Warnring") == null, "Warnring ist nach dem Schlag weg")
	_check(state.lives == lives, "wer beim Ausholen zurückweicht, wird verfehlt")

	# Leine: läuft nicht beliebig weit und zappelt am Rand nicht hin und her
	player.global_position = Vector3(-3.0, 7.1, -41.0)
	var model := w0.get_node("Modell") as Node3D
	var last_rot := model.rotation.y
	var jumps := 0
	for i in 300:
		await physics_frame
		if absf(angle_difference(model.rotation.y, last_rot)) > 0.3:
			jumps += 1
		last_rot = model.rotation.y
	_check(jumps == 0, "dreht sich gleichmäßig, kein Umspringen am Rand (%d)" % jumps)
	var away: float = Vector2(w0.global_position.x - start.x, w0.global_position.z - start.z).length()
	_check(away < 4.5, "bleibt in der Nähe seiner Säule (%.1f m)" % away)

	# Schlinge betäubt nur
	w0.sling_hit()
	_check(w0.state == w0.State.STUNNED, "Schlinge betäubt")
	await create_timer(3.3).timeout
	_check(w0.is_awake() and w0.state != w0.State.STUNNED, "nach 3 s wieder wach")

	# Ein Wirbel zerschlägt ihn (Eiswicht und Spieler stehen still, damit nur der Wirbel zählt)
	w0.set_physics_process(false)
	player.set_physics_process(false)
	player.global_position = w0.global_position + Vector3(-1.3, 0.0, 0.0)
	var coins_before := _coins(scene, state)
	var spin := player.get_node("Wirbel")
	_check(spin.start_spin(), "Wirbel startet")
	await create_timer(0.8).timeout
	_check(not is_awake_safe(w0), "ein Wirbel-Treffer reicht")
	w0.set_physics_process(true)
	await create_timer(1.6).timeout
	_check(not is_instance_valid(w0) or w0.state == w0.State.DEAD, "zerschlagen")
	_check(_coins(scene, state) == coins_before + 2, "zwei Münzen fallen")
	player.set_physics_process(true)

	# Drei Tritte zerschlagen einen Eiswicht (Eiswicht 1 auf dem Gletscher)
	var w1 := scene.get_node("Eiswicht1")
	player.global_position = w1.global_position + Vector3(0.0, 0.1, 6.0)
	await _frames(5)
	w1.emerge()
	await create_timer(1.0).timeout
	w1.set_physics_process(false)
	player.global_position = w1.global_position + Vector3(0.0, 0.1, 1.3)
	await _frames(40)
	var kick := player.get_node("Tritt")
	coins_before = _coins(scene, state)
	_check(kick.start_kick(), "Tritt startet")
	var tree := player.get("animation_tree") as AnimationTree
	await create_timer(0.3).timeout
	var playback = tree.get("parameters/playback")
	_check(playback.get_current_node() == "Kick", "Meshy-Rundhauskick läuft im AnimationTree")
	var start_pos := player.global_position
	await create_timer(kick.IMPACT + 0.1 - 0.3).timeout
	_check(w1.health == 2 and w1.state == w1.State.HIT, "erster Tritt: Panzer bricht, er taumelt")
	await create_timer(kick.KICK_TIME - kick.IMPACT + 0.2).timeout
	for n in 2:
		await create_timer(0.3).timeout
		_check(kick.start_kick(), "Tritt %d startet" % (n + 2))
		await create_timer(kick.KICK_TIME + 0.1).timeout
	_check(w1.health <= 0, "drei Tritte treffen")
	w1.set_physics_process(true)
	_check(w1.state == w1.State.DYING or w1.state == w1.State.DEAD, "dritter Tritt: er stürzt")
	await create_timer(1.5).timeout
	_check(not is_instance_valid(w1) or w1.state == w1.State.DEAD, "nach dem Sturz zersprungen")
	_check(_coins(scene, state) == coins_before + 2, "zwei Münzen fallen nach den Tritten")
	# Ohne Ziel: der Rundhauskick macht einen Ausfallschritt
	player.global_position = Vector3(0.0, 16.1, -100.0)
	await create_timer(0.5).timeout
	var free_start := player.global_position
	_check(kick.start_kick(), "Tritt ins Leere")
	await create_timer(kick.KICK_TIME + 0.1).timeout
	var lunge := Vector2(player.global_position.x - free_start.x, player.global_position.z - free_start.z).length()
	_check(lunge > 1.2 and lunge < 2.6, "Ausfallschritt beim Kick (%.1f m)" % lunge)

	# Beim Ausholen hilft kein Tritt: der Schlag kommt trotzdem
	var w2 := scene.get_node("Eiswicht2")
	player.global_position = w2.global_position + Vector3(0.0, 0.1, 6.0)
	await _frames(5)
	w2.emerge()
	await create_timer(1.0).timeout
	player.global_position = w2.global_position + Vector3(0.0, 0.1, 1.4)
	for i in 120:
		await physics_frame
		if w2.state == w2.State.WINDUP:
			break
	_check(w2.state == w2.State.WINDUP, "Eiswicht 2 holt aus")
	w2.kick_hit(player.global_position)
	_check(w2.state == w2.State.WINDUP and w2.health == 2, "Tritt beim Ausholen: Schaden, aber kein Taumeln")
	lives = state.lives
	await create_timer(1.4).timeout
	_check(state.lives == lives - 1, "der Schlag trifft trotzdem")

	# Eiszapfen auf Abstand: Ring, Treffer bei Stillstand
	var w3 := scene.get_node("Eiswicht3")
	player.global_position = w3.global_position + Vector3(0.0, 0.1, 6.5)
	await _frames(5)
	w3.emerge()
	player.set_physics_process(false)
	var thrown := false
	for i in 400:
		await physics_frame
		if w3.state == w3.State.THROW:
			thrown = true
			break
	_check(thrown, "Eiswicht 3 wirft auf Abstand")
	var ring_found := false
	for n in scene.get_children():
		if n.name.begins_with("Zielring"):
			ring_found = true
	_check(ring_found, "roter Ring zeigt, wo der Eiszapfen einschlägt")
	lives = state.lives
	await create_timer(1.8).timeout
	_check(state.lives == lives - 1, "wer im Ring stehen bleibt, wird getroffen")
	player.set_physics_process(true)

	# fünf Eiswichte, in Spielernähe höchstens drei wach
	_check(scene.get_tree().get_nodes_in_group("ice_wraith").size() >= 2, "Eiswichte übrig")
	_check(scene.has_node("Eiswicht4"), "auch die letzte Säule hat einen Eiswicht")
	var all := scene.get_tree().get_nodes_in_group("ice_wraith")
	player.global_position = Vector3(0, 16.2, -128)
	await _frames(5)
	for w in all:
		if is_instance_valid(w) and not w.is_awake() and w.state == w.State.DORMANT:
			w.emerge()
	await create_timer(1.0).timeout
	var awake := 0
	for w in scene.get_tree().get_nodes_in_group("ice_wraith"):
		if w.is_awake() and (w as Node3D).global_position.distance_to(player.global_position) < 20.0:
			awake += 1
	_check(awake <= 3, "höchstens drei in der Nähe wach (%d)" % awake)
	quit(1 if _failed else 0)


func is_awake_safe(w: Node) -> bool:
	return is_instance_valid(w) and w.is_awake()


func _coins(scene: Node, state: Node) -> int:
	var n: int = state.coins
	for c in scene.get_children():
		if c.get_script() == load("res://scripts/coin.gd") and not c.collected:
			n += 1
	return n
