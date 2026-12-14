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
	_check(scene.get_tree().get_nodes_in_group("ice_wraith").size() == 4, "vier Eiswichte im Level")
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

	# Zwei Wirbel zerschlagen ihn (Eiswicht und Spieler stehen still, damit nur der Wirbel zählt)
	w0.set_physics_process(false)
	player.set_physics_process(false)
	player.global_position = w0.global_position + Vector3(-1.3, 0.0, 0.0)
	var coins_before: int = state.coins
	for n in scene.get_children():
		if n.get_script() == load("res://scripts/coin.gd"):
			coins_before += 1
	var spin := player.get_node("Wirbel")
	_check(spin.start_spin(), "Wirbel startet")
	await create_timer(0.8).timeout
	_check(not w0.shell and is_instance_valid(w0), "erster Wirbel: Panzer ab")
	await create_timer(1.6).timeout
	_check(spin.start_spin(), "zweiter Wirbel startet")
	await create_timer(1.0).timeout
	var coins_after: int = state.coins
	for n in scene.get_children():
		if n.get_script() == load("res://scripts/coin.gd") and not n.collected:
			coins_after += 1
	_check(not is_instance_valid(w0) or w0.state == w0.State.DEAD, "zweiter Wirbel: zerschlagen")
	_check(coins_after == coins_before + 2, "zwei Münzen fallen (%d -> %d)" % [coins_before, coins_after])
	player.set_physics_process(true)

	# höchstens drei wach
	var all := scene.get_tree().get_nodes_in_group("ice_wraith")
	for w in all:
		if is_instance_valid(w) and not w.is_awake():
			w.emerge()
	await create_timer(1.0).timeout
	player.global_position = Vector3(0, 16.2, -116)
	await _frames(10)
	var awake := 0
	for w in scene.get_tree().get_nodes_in_group("ice_wraith"):
		if w.is_awake():
			awake += 1
	_check(awake <= 3, "höchstens drei wach (%d)" % awake)
	quit(1 if _failed else 0)
