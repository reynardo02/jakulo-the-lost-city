extends SceneTree
## Issue 12 und Dorfbewohner-Fackel: Begrüßung in Level 4 und Stadtblick in Level 6 als
## Cutscenes, einmalig, überspringbar. Dorfbewohner kündigt in Level 3 das Wiedersehen an.
## Aufruf: godot --headless --path . -s res://tools/test_act2_cutscenes.gd

var _failed := false
var state: Node


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FAIL ") + text)
	if not ok:
		_failed = true


func _load(path: String) -> Node3D:
	if current_scene:
		var old := current_scene
		current_scene = null
		old.free()
	var scene: Node3D = (load(path) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 3:
		await process_frame
	return scene


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	root.push_input(event)


func _hold_x(cut: Node) -> void:
	for code in [KEY_SPACE, KEY_E]:
		_key(code, true)
		_key(code, false)
	_key(KEY_X, true)
	await _wait(0.55)
	_key(KEY_X, false)
	await _wait(0.1)
	_key(KEY_X, true)
	await _wait(0.55)
	check(cut.get("is_playing"), "Leertaste, E und kurze X-Eingaben überspringen nicht")
	await _wait(0.6)
	_key(KEY_X, false)
	await process_frame


func _run() -> void:
	state = root.get_node("GameState")
	await _test_level_3()
	await _test_level_4()
	await _test_level_6()
	root.get_node("Menu").quit_game(1 if _failed else 0)


func _test_level_3() -> void:
	for freed in [true, false]:
		state.reset()
		state.set_flag("villager_freed", freed)
		var level := await _load("res://scenes/level_3.tscn")
		var cut := level.get_node("EndeCutscene")
		var anim := (cut.get_node("AnimationPlayer") as AnimationPlayer).get_animation(&"cutscene")
		var has_fourth := false
		for t in anim.get_track_count():
			if anim.track_get_type(t) != Animation.TYPE_METHOD:
				continue
			for k in anim.track_get_key_count(t):
				if anim.method_track_get_name(t, k) == &"villager_say" and anim.method_track_get_params(t, k) == [3]:
					has_fourth = anim.track_get_key_time(t, k) < anim.length
		check(has_fourth, "Level 3 (befreit=%s): Abschluss-Cutscene spielt Zeile 4" % freed)
		cut.call("_build_ui")
		level.get_node("Ablauf").call("villager_say", 3)
		var line: String = cut.get("_caption").text
		check(line.contains("Wir sehen uns wieder"), "Level 3 (befreit=%s): \"%s\"" % [freed, line])


func _test_level_4() -> void:
	state.reset()
	var level := await _load("res://scenes/level_4.tscn")
	var cut := level.get_node("Begruessung")
	var player := level.get_node("Player")
	check(cut.get("is_playing"), "Level 4: Begrüßung läuft beim Betreten")
	check(not state.has_torch, "Level 4: am Anfang noch keine Fackel")
	check(not player.is_physics_processing(), "Level 4: Steuerung während der Cutscene gesperrt")
	await _wait(1.0)
	check((cut.get("_caption").text as String).contains("wiedersehen") or (cut.get("_caption").text as String).contains("wieder"), "Level 4: Dorfbewohner: \"%s\"" % cut.get("_caption").text)
	# Dauer hängt davon ab, wie lange Amaru spricht
	for i in 40:
		if not cut.get("is_playing"):
			break
		await _wait(0.5)
	check(not cut.get("is_playing"), "Level 4: Begrüßung zu Ende")
	check(state.has_torch and not state.torch_on, "Level 4: Fackel bekommen, noch aus")
	check(state.has_note("torch"), "Level 4: Notiz Fackel")
	check(player.is_physics_processing(), "Level 4: Steuerung wieder frei")
	check(state.toggle_torch() and state.is_torch_lit(), "Level 4: Spieler zündet sie an")

	# Tod: Level lädt neu, Zustand bleibt
	level = await _load("res://scenes/level_4.tscn")
	check(not level.get_node("Begruessung").get("is_playing"), "Level 4 nach Tod: keine Begrüßung")
	check(state.has_torch and state.torch_on, "Level 4 nach Tod: Fackel bleibt, wie sie war")

	# Game Over: Stand beim Betreten (ohne Fackel), Notiz bleibt
	check(state.restore_level_start(), "Level 4: Game Over setzt auf Levelanfang zurück")
	check(not state.has_torch, "Level 4 nach Game Over: Fackel zunächst weg")
	level = await _load("res://scenes/level_4.tscn")
	check(not level.get_node("Begruessung").get("is_playing"), "Level 4 nach Game Over: keine Begrüßung")
	check(state.has_torch and not state.torch_on, "Level 4 nach Game Over: Fackel wieder da, aus")

	# Überspringen
	state.reset()
	level = await _load("res://scenes/level_4.tscn")
	cut = level.get_node("Begruessung")
	await _wait(0.8)
	await _hold_x(cut)
	check(not cut.get("is_playing"), "Level 4: Begrüßung lässt sich überspringen")
	check(state.has_torch and not state.torch_on, "Level 4: nach Überspringen Fackel da, aus")


func _test_level_6() -> void:
	state.reset()
	var level := await _load("res://scenes/level_6.tscn")
	var cut := level.get_node("AussichtCutscene")
	var trigger := level.get_node("AussichtTrigger") as Area3D
	check(not cut.get("is_playing"), "Level 6: Stadtblick läuft nicht beim Levelstart")
	var player := level.get_node("Player") as Node3D
	trigger.body_entered.emit(player)
	await process_frame
	check(cut.get("is_playing"), "Level 6: Stadtblick startet an der Aussicht")
	await _wait(4.5)
	check((cut.get("_caption").text as String) == "Tief unten im Tal liegt sie. Das ist Jakulo, die verlorene Stadt.", "Level 6: Text unverändert")
	var cam := cut.get_node("Camera") as Camera3D
	var to_city := ((level.get_node("StadtFerne/Stadt") as Node3D).global_position - cam.global_position).normalized()
	await _wait(3.0)
	to_city = ((level.get_node("StadtFerne/Stadt") as Node3D).global_position - cam.global_position).normalized()
	check(-cam.global_basis.z.dot(to_city) > 0.98, "Level 6: Kamera schwenkt auf die Stadt (%.3f)" % -cam.global_basis.z.dot(to_city))
	await _hold_x(cut)
	check(not cut.get("is_playing"), "Level 6: Stadtblick lässt sich überspringen")
	check(state.has_note("lost_city_glimpse"), "Level 6: Notiz verlorene Stadt")
	level = await _load("res://scenes/level_6.tscn")
	trigger = level.get_node("AussichtTrigger") as Area3D
	trigger.body_entered.emit(level.get_node("Player"))
	await process_frame
	check(not level.get_node("AussichtCutscene").get("is_playing"), "Level 6 nach Tod: Stadtblick nicht erneut")
	state.flags.erase("l6_vista_seen")   # wie Game Over vor dem Stadtblick-Flag, Notiz bleibt
	level = await _load("res://scenes/level_6.tscn")
	(level.get_node("AussichtTrigger") as Area3D).body_entered.emit(level.get_node("Player"))
	await process_frame
	check(not level.get_node("AussichtCutscene").get("is_playing"), "Level 6 nach Game Over: Stadtblick nicht erneut")
	var old := current_scene
	current_scene = null
	old.free()
