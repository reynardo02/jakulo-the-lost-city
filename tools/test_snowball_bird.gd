extends SceneTree
## Level 6, Schneegeier: kreist tief über dem Spieler in seiner Zone, zeigt vor jedem Wurf
## einen Zielring, Treffer stoßen, lassen taumeln und kosten je ein Leben, aus dem Ring
## gehen heißt ausweichen,
## an der Eiswand reißt der erste Treffer einen Pickel los und der zweite wirft ab,
## Fels über dem Kopf ist Deckung, außerhalb der Zone fliegt der Geier davon.
## Aufruf: godot --headless --path . -s res://tools/test_snowball_bird.gd

var _failed := false
var _scene: Node3D
var _player: CharacterBody3D
var _state: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FAIL ") + text)
	if not ok:
		_failed = true


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


## Wartet, bis der Ball des Geiers gelandet ist (oder höchstens `limit` Frames).
func _land(bird: Node, limit := 400) -> void:
	for i in limit:
		await physics_frame
		if not bird.ball_in_flight():
			return


func _place(pos: Vector3) -> void:
	_player.global_position = pos
	_player.velocity = Vector3.ZERO
	_player.air_momentum = Vector3.ZERO
	_player.stagger_left = 0.0
	await _frames(4)


func _run() -> void:
	_state = root.get_node("GameState")
	_state.clear_checkpoint()
	_state.add_item("ice_axe")
	_scene = load("res://scenes/level_6.tscn").instantiate()
	root.add_child(_scene)
	current_scene = _scene
	_player = _scene.get_node("Player") as CharacterBody3D
	await _frames(3)
	# Wind am Hang aus, sonst treibt er den Spieler während des Wurfs zur Seite
	for wind in ["Wind1", "Wind2"]:
		_scene.get_node(wind).process_mode = Node.PROCESS_MODE_DISABLED
	var grat := _scene.get_node("GeierGrat")
	var g1 := _scene.get_node("GeierGletscher1")
	var g2 := _scene.get_node("GeierGletscher2")
	_check(grat != null and g1 != null and g2 != null, "drei Geier im Level")
	_check(not grat.active and not grat.visible, "am Start ist kein Geier da")

	# Schneehang: der Geier kommt, kreist 12–15 m über dem Spieler
	await _place(Vector3(0, 8.0, -50))
	grat.first_delay = 99.0
	grat.set("_cooldown", 99.0)
	await _frames(240)
	_check(grat.active and grat.visible, "Geier kommt, wenn der Spieler am Hang ist")
	var above: float = grat.global_position.y - _player.global_position.y
	_check(above > 5.0 and above < 9.0, "kreist 6–8 m über dem Spieler (%.1f m)" % above)

	# Wurf auf den stehenden Spieler: Zielring, Geier fliegt darüber, Treffer, Stoß, Taumeln
	var lives: int = _state.lives
	_player.set_meta("snowball_hits", 0)
	_check(grat.throw_now(), "zielt")
	await _frames(2)
	var marker := _find_marker(grat)
	_check(marker != null, "Zielring am Boden")
	if marker:
		var ground: float = marker.global_position.y - _player.global_position.y
		_check(absf(ground) < 0.4, "Ring liegt auf dem Boden (%.2f m)" % ground)
	await create_timer(1.0).timeout
	_check(grat.is_aiming(), "nach 1 s steht der Ring noch (Zeit zum Ausweichen)")
	if marker:
		var flat := Vector2(grat.global_position.x - marker.global_position.x, grat.global_position.z - marker.global_position.z).length()
		_check(flat < 2.5, "Geier fliegt über den Ring (%.1f m daneben)" % flat)
	var start := _player.global_position
	await _land(grat)
	_check(_player.stagger_left > 0.3, "Spieler taumelt")
	_check(_state.lives == lives - 1, "ein Treffer kostet ein Leben (%d -> %d)" % [lives, _state.lives])
	await _frames(60)
	var moved := Vector2(_player.global_position.x - start.x, _player.global_position.z - start.z).length()
	_check(moved > 2.0 and moved < 4.5, "Stoß etwa 3 m (%.1f m)" % moved)

	# Ausweichen: Ring steht, Spieler geht 2,5 m zur Seite -> kein Treffer
	await _place(Vector3(0, 8.0, -50))
	lives = _state.lives
	grat.throw_now()
	await create_timer(0.7).timeout
	await _place(Vector3(2.5, 8.0, -50))
	await _land(grat)
	_check(_state.lives == lives, "aus dem Ring gegangen: kein Treffer")
	_state.lives = 9   # Wand und Gletscher sollen nicht ins Game Over laufen

	# Deckung: Felsdach über dem Spieler -> kein Wurf
	await _place(Vector3(0, 8.0, -50))
	var roof := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(14, 0.5, 14)
	shape.shape = box
	roof.add_child(shape)
	_scene.add_child(roof)
	roof.global_position = _player.global_position + Vector3(0, 4, 0)
	await _frames(2)
	_check(not grat.throw_now(), "unter einem Felsdach wirft er nicht")
	roof.queue_free()
	await _frames(2)

	# Wand 2: erster Treffer reißt einen Pickel los, zweiter wirft ab
	var wall := _scene.get_node("Wand2")
	_player.set_meta("snowball_hits", 0)
	await _place(Vector3(0, 9.6, -68.6))
	wall.climb_step()
	await create_timer(1.2).timeout
	_check(wall.is_climbing, "klettert an Wand 2")
	await _frames(120)   # Geier stellt sich vor die Wand
	_check(grat.throw_now(), "zielt auf den Kletterer")
	await _frames(2)
	var wall_marker := _find_marker(grat)
	_check(wall_marker != null, "Zielring auch an der Wand")
	await _land(grat)
	_check(wall.is_climbing, "erster Treffer: hängt noch an der Wand")
	_check(int(wall.get("_free")) >= 0, "ein Pickel ist los")
	await _frames(30)
	_check(grat.throw_now(), "zielt noch einmal")
	await _land(grat)
	_check(not wall.is_climbing, "zweiter Treffer kurz danach: fällt ab")
	_check(_player.is_physics_processing(), "Spieler fällt frei")
	await _frames(90)

	# Gletscher: zwei Geier, der Hanggeier fliegt davon
	await _place(Vector3(0, 16.2, -96))
	await _frames(200)
	_check(g1.active and g2.active, "über dem Gletscher kreisen zwei Geier")
	_check(not grat.active, "der Hanggeier ist davon")
	var apart: float = g1.global_position.distance_to(g2.global_position)
	_check(apart > 3.0, "die beiden kreisen nicht übereinander (%.1f m)" % apart)
	# vor dem Eisfall fliegen sie davon
	await _place(Vector3(0, 16.2, -147.5))
	await _frames(30)
	_check(not g1.active and not g2.active, "am Eisfall fliegen sie davon")
	await _frames(600)
	_check(not g1.visible and not g2.visible, "und sind weg")
	quit(1 if _failed else 0)


func _find_marker(bird: Node) -> Node3D:
	for child in bird.get_children():
		if child.get_child_count() > 0 and child.get_child(0) is MeshInstance3D \
				and (child.get_child(0) as MeshInstance3D).mesh is TorusMesh:
			return child
	return null
