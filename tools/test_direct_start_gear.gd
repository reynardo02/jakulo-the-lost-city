extends SceneTree
## Ein Level direkt starten (wie F6 im Editor): Buch und Ausrüstung der Level davor sind da,
## nichts aus späteren Leveln. Aufruf: godot --headless --path . -s res://tools/test_direct_start_gear.gd

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FAIL ") + text)
	if not ok:
		_failed = true


func _run() -> void:
	var gs := root.get_node("GameState")
	# [Level, erwartet vorhanden, erwartet nicht vorhanden]
	var cases := [
		["level_1", [], ["book", "bottle", "sling", "shield"]],
		["level_2", ["book"], ["bottle", "sling", "shield"]],
		["level_3", ["book", "bottle", "shield"], ["gas_mask", "torch"]],
		["sulfur_gorge", ["book", "bottle", "sling", "shield", "gas_mask"], ["super_jump", "torch"]],
		["level_5", ["book", "bottle", "sling", "shield", "gas_mask", "super_jump", "torch"], ["dynamite", "ice_axe"]],
		["level_6", ["book", "torch", "dynamite", "mine_map", "super_jump"], ["ice_axe", "spin_attack"]],
		["level_7", ["book", "torch", "dynamite", "ice_axe"], ["spin_attack"]],
		["level_8", ["book", "torch", "sling", "shield", "gas_mask", "super_jump", "dynamite", "ice_axe", "lava_boots"], ["spin_attack"]],
		["level_9", ["book", "torch", "sling", "shield", "gas_mask", "super_jump", "dynamite", "ice_axe", "lava_boots"], ["spin_attack"]],
	]
	for case in cases:
		gs.reset()
		var index: int = gs.level_index(case[0])
		var path: String = gs.LEVELS[index].scene
		if not ResourceLoader.exists(path):
			print("SKIP %s (keine Szene)" % case[0])
			continue
		change_scene_to_file(path)
		await scene_changed
		for i in 10:
			await process_frame
		for id in case[1]:
			_check(_has(gs, id), "%s: %s da" % [case[0], id])
		for id in case[2]:
			_check(not _has(gs, id), "%s: %s noch nicht da" % [case[0], id])
	quit(1 if _failed else 0)


func _has(gs: Node, id: String) -> bool:
	match id:
		"book":
			return gs.has_flag("book_found")
		"bottle":
			return gs.has_bottle
		"torch":
			return gs.has_torch
	return gs.has_item(id)
