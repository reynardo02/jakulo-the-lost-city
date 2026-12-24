extends SceneTree
## Level 6, Schamane und Pickel-Wirbel: Laden (am Pass Wirbel 24, Flaschentrank 6, Lebenstrank 10,
## Geschichte kostenlos), Käufe bleiben nach Game Over, Wirbel per Halten und Loslassen,
## trifft Ziele im Umkreis, nicht an der Wand.
## Aufruf: godot --headless --path . -s res://tools/test_shaman_shop.gd

var _failed := false
var _hits := 0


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
	state.coins = 40
	state.grant_bottle()
	state.add_item("ice_axe")
	var scene: Node3D = load("res://scenes/level_6.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	var shaman := scene.get_node("Schamane")
	await _frames(3)
	_check(shaman != null and shaman.has_method("open_shop"), "Schamane in der Höhle")
	# hingehen
	player.global_position = shaman.global_position + Vector3(3.3, 0.1, 0)
	await _frames(10)
	_check(shaman.get("_near"), "vor dem Feuer ist man nah genug zum Reden")

	# Preise (Paul, 24.12.): James hat alle Münzen genommen. Wer danach alle findet, kann alles
	# kaufen; wer die Geheimkammer der Fabrik (12) samt James' Beutel verpasst, noch den Wirbel.
	var factory: Node3D = load("res://scenes/cave_factory.tscn").instantiate()
	factory.process_mode = Node.PROCESS_MODE_DISABLED
	factory.position.y = 500.0   # nicht durch den Spieler hindurch
	root.add_child(factory)
	await _frames(2)
	var found: int = _coins_in(factory, -INF) + factory.BAG_COINS + _coins_in(scene, shaman.global_position.z - 5.0) \
			+ int(scene.get_node("Eiswicht0").coin_reward)
	factory.free()
	_check(found >= shaman.spin_price + shaman.bottle_price + shaman.life_price, "alle Münzen (%d) reichen für alles im Laden" % found)
	_check(found - 12 - 5 >= shaman.spin_price, "ohne Geheimkammer und Beutel reicht es für den Wirbel (%d)" % (found - 17))

	# Laden
	shaman.open_shop()
	_check(shaman.is_shop_open() and paused, "Laden offen, Spiel pausiert")
	_check(state.has_note("shaman"), "Tagebuch: Schamane")
	shaman.choose("spin_attack")
	await process_frame
	await process_frame
	_check(state.coins == 16 and state.has_item("spin_attack"), "Wirbel gekauft (24 Münzen, Rest %d)" % state.coins)
	_check(shaman.is_shop_open(), "Laden bleibt offen")
	shaman.choose("spin_attack")
	await process_frame
	await process_frame
	_check(state.coins == 16, "zweimal kaufen geht nicht")
	shaman.choose("bottle_potion")
	await process_frame
	await process_frame
	_check(state.bottle_charges == 2 and state.coins == 10, "Flaschentrank: 2 Schlucke (Rest %d)" % state.coins)
	shaman.choose("life_potion")
	await process_frame
	await process_frame
	_check(state.max_lives == 4 and state.lives == 4 and state.coins == 0, "Lebenstrank: 4 Leben (Rest %d)" % state.coins)
	shaman.choose("story")
	await process_frame
	await process_frame
	_check(state.has_note("lost_city_story"), "Geschichte der Stadt im Tagebuch")
	shaman.choose("")
	await process_frame
	_check(not shaman.is_shop_open() and not paused, "Gehen schließt den Laden")

	# Trinken: zwei Schlucke
	state.lives = 2
	state.drink()
	_check(state.lives == 3 and state.bottle_charges == 1, "erster Schluck")
	state.drink()
	_check(state.lives == 4 and state.bottle_charges == 0, "zweiter Schluck, bis 4 Leben")

	# Game Over: Käufe bleiben, Geld bleibt ausgegeben
	_check(state.restore_level_start(), "Game Over setzt auf den Levelanfang")
	_check(state.coins == 0, "Münzen bleiben ausgegeben (%d)" % state.coins)
	_check(state.has_item("spin_attack") and state.max_lives == 4 and state.lives == 4, "Wirbel und 4 Leben bleiben")
	_check(state.bottle_charges == 2, "Flaschentrank bleibt")

	# zu wenig Münzen
	state.coins = 3
	state.max_lives = 3
	_check(not shaman.buy("life_potion") and state.max_lives == 3, "zu wenig Münzen: kein Kauf")

	# Wirbel per Halten und Loslassen
	var spin := player.get_node("Wirbel")
	await _frames(20)
	Input.action_press("ice_axe")
	await _frames(12)
	Input.action_release("ice_axe")
	await _frames(3)
	_check(not spin.spinning, "kurzer Druck: kein Wirbel")
	Input.action_press("ice_axe")
	await _frames(30)
	Input.action_release("ice_axe")
	await _frames(3)
	_check(spin.spinning, "halten und loslassen: Wirbel")
	var yaw0: float = player.visuals.global_rotation.y
	await _frames(20)
	_check(absf(angle_difference(player.visuals.global_rotation.y, yaw0)) > 0.5, "Figur dreht sich")
	await _frames(40)
	_check(not spin.spinning, "nach 0,7 s vorbei")
	_check(not spin.start_spin(), "danach kurz Pause")

	# Ziel im Umkreis wird getroffen, weiter weg nicht
	var hit_target := _HitTarget.new()
	scene.add_child(hit_target)
	hit_target.global_position = player.global_position + Vector3(-1.2, 0.0, 0.4)
	var far_target := _HitTarget.new()
	scene.add_child(far_target)
	far_target.global_position = player.global_position + Vector3(3.0, 0.0, 0.0)
	await create_timer(1.6).timeout
	_check(spin.start_spin(), "Wirbel nach der Pause wieder bereit")
	await create_timer(0.8).timeout
	_check(hit_target.hits == 1, "Ziel in 1,3 m: ein Treffer (%d)" % hit_target.hits)
	_check(far_target.hits == 0, "Ziel in 3 m: kein Treffer")

	# Der Eingang zum Schamanen geht nur mit Dynamit auf, nicht mit dem Wirbel
	state.flags.erase("l6_schamane_gesprengt")
	var wall := scene.get_node("SprengwandSchamane")
	var was_open: bool = wall.is_open
	player.global_position = wall.global_position + Vector3(1.0, 0.1, 0)
	await _frames(10)
	await create_timer(1.6).timeout
	spin.start_spin()
	await create_timer(0.9).timeout
	_check(wall.is_open == was_open, "Wirbel sprengt den Eingang zum Schamanen nicht")

	# ohne Kauf kein Wirbel
	state.use_item("spin_attack")
	await create_timer(1.6).timeout
	_check(not spin.start_spin(), "ohne Kauf kein Wirbel")
	quit(1 if _failed else 0)


## Münzen eines Levels, die vor `from_z` liegen (der Weg führt nach -z).
func _coins_in(level: Node, from_z: float) -> int:
	return level.find_children("*", "Area3D", true, false).filter(func(node: Node3D) -> bool:
		return node.scene_file_path == "res://scenes/coin.tscn" and node.global_position.z > from_z).size()


class _HitTarget extends Node3D:
	var hits := 0
	func _ready() -> void:
		add_to_group("spin_target")
	func spin_hit(_from: Vector3) -> void:
		hits += 1
