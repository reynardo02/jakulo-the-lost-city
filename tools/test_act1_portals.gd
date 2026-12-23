extends SceneTree
## Akt 1 der Reihe nach: Prolog → Level 1 → … → Rückkehr zum großen Baum → Level 4.
## In jedem Level wird das Zielportal gesucht, seine Szene mit der Reihenfolge in
## GameState.LEVELS verglichen, das Portal (falls nötig) über sein Flag geöffnet und der
## Spieler hineingestellt. Geprüft wird, dass wirklich das nächste Level geladen und im
## Buch freigeschaltet wird.
## Aufruf: godot --headless --path . -s res://tools/test_act1_portals.gd

const PORTAL_SCRIPT := "res://scripts/magic_portal.gd"
## Akt 1 endet mit dem Portal am großen Baum, dahinter beginnt Level 4.
const LAST_ACT1_LEVEL := "tree_return"
## Spielt das Level kurz an, bis der Portalwechsel passiert sein muss
## (level_completed wartet 2 s, dazu Laden der Szene).
const MAX_WAIT_FRAMES := 60 * 8
## Weitere Portale, die im Level stehen bleiben, aber nicht erreichbar sein dürfen:
## Level-ID → Portalpfad → Sperre (StaticBody3D), deren Kollision an sein muss.
## Rückkehr zum großen Baum: Das Portal am Ende des geheimen Pfads (zurück zum Tempel)
## kommt aus level_3.tscn mit. Der Rankenvorhang davor bleibt bei der Rückkehr zu.
const BLOCKED_EXITS := {
	"tree_return": {"Ausbau/GeheimerPfad/MagicPortal": "Ausbau/GeheimerPfad/Ranken/Sperre"},
}

var _state: Node
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
	print(("OK   " if ok else "FAIL ") + what)


func _portals(scene: Node) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for node in scene.find_children("*", "Node3D", true, false):
		var script := node.get_script() as Script
		if script and script.resource_path == PORTAL_SCRIPT:
			found.append(node)
	return found


## Wartet, bis eine neue Szene als current_scene geladen ist (nicht `old`).
func _wait_for_scene_change(old: Node) -> Node:
	for i in MAX_WAIT_FRAMES:
		await process_frame
		if current_scene != null and current_scene != old and current_scene.is_inside_tree():
			for k in 4:
				await physics_frame
			return current_scene
	return current_scene


func _run() -> void:
	_state = root.get_node("GameState")
	_state.reset()

	# Reihenfolge von Akt 1 aus der Levelliste des Buchs
	var chain: Array[Dictionary] = []
	for level: Dictionary in _state.LEVELS:
		chain.append(level)
		if level.id == LAST_ACT1_LEVEL:
			break
	_check(chain.size() < _state.LEVELS.size(), "Akt 1 endet in der Levelliste bei %s" % LAST_ACT1_LEVEL)
	var target_after_act1: Dictionary = _state.LEVELS[chain.size()]
	for level in chain + [target_after_act1]:
		_check(level.scene != "" and ResourceLoader.exists(level.scene), "Szene vorhanden: %s (%s)" % [level.id, level.scene])

	# Prolog → Level 1
	var prolog_next: String = load("res://scripts/prolog.gd").get_script_constant_map().get("NEXT_SCENE", "")
	_check(prolog_next == chain[0].scene, "Prolog führt nach %s (%s)" % [chain[0].id, prolog_next])

	change_scene_to_file(chain[0].scene)
	var scene: Node = await _wait_for_scene_change(null)

	for i in chain.size():
		var level: Dictionary = chain[i]
		var next: Dictionary = chain[i + 1] if i + 1 < chain.size() else target_after_act1
		if scene == null or scene.scene_file_path != level.scene:
			_check(false, "%s geladen (stattdessen %s)" % [level.id, scene.scene_file_path if scene else "nichts"])
			break
		_check(_state.current_level_index() == _state.level_index(level.id), "%s ist im Buch das aktuelle Level" % level.id)

		var exits: Array[Node3D] = []
		var blocked: Dictionary = BLOCKED_EXITS.get(level.id, {})
		for portal in _portals(scene):
			if portal.next_scene == "":
				continue
			var path := String(scene.get_path_to(portal))
			if blocked.has(path):
				var wall := scene.get_node_or_null(blocked[path]) as StaticBody3D
				var closed := wall != null and wall.get_children().any(
					func(shape: Node) -> bool: return shape is CollisionShape3D and not shape.disabled)
				_check(closed, "%s: Nebenportal %s (nach %s) ist versperrt" % [level.id, path, portal.next_scene])
			else:
				exits.append(portal)
		_check(exits.size() == 1, "%s hat genau ein erreichbares Ausgangsportal (%d)" % [level.id, exits.size()])
		if exits.is_empty():
			break
		var portal := exits[0]
		_check(portal.next_scene == next.scene, "%s: Portal führt nach %s (%s)" % [level.id, next.id, portal.next_scene])

		var flag: String = portal.required_flag
		if flag != "":
			_check(not portal.is_active(), "%s: Portal ist ohne '%s' verschlossen" % [level.id, flag])
			_state.set_flag(flag)
			for k in 3:
				await physics_frame
		if portal.get("require_bottle") and not _state.has_bottle:
			_check(not portal.is_active(), "%s: Portal ist ohne Trinkflasche verschlossen" % level.id)
			_state.grant_bottle()
			for k in 3:
				await physics_frame
		_check(portal.is_active(), "%s: Portal ist offen" % level.id)

		var player := scene.get_node_or_null("Player") as CharacterBody3D
		_check(player != null, "%s: Spieler vorhanden" % level.id)
		if player == null:
			break
		var area := portal.get_node("PortalArea") as Area3D
		player.velocity = Vector3.ZERO
		player.global_position = area.global_position
		scene = await _wait_for_scene_change(scene)
		_check(scene != null and scene.scene_file_path == next.scene,
			"%s → %s über das Portal" % [level.id, next.id])
		_check(_state.is_level_unlocked(next.id), "%s im Buch freigeschaltet" % next.id)

	print("Fehler: ", _failures)
	root.get_node("Menu").quit_game(_failures)
