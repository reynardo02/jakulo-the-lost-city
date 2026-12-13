extends Node3D
## Eiswand: Mit dem Eispickel klettert man Zug um Zug hoch. Jeder Druck auf die Pickel-Taste
## schlägt den Pickel ein und zieht den Spieler einen Schritt höher. Dazwischen hängt er an der
## Wand. Der letzte Schritt zieht ihn über die Kante auf den Absatz. Springen lässt los.
## Kein freier Kletter-Controller: Der Weg folgt den Griffen (holds), der letzte Griff liegt oben.

signal climbed

@export var required_item: String = "ice_axe"
@export var holds: Array[NodePath] = []
## Höchstens so viele Meter pro Schritt. Lange Abschnitte zwischen zwei Griffen werden geteilt.
@export var step_height: float = 0.6
## Dauer eines Zugs (Sekunden).
@export var step_time: float = 0.28
## So weit hängt der Spieler vor der Wandmitte (lokal +z).
@export var hang_distance: float = 0.5
@export var hint: String = "%s: Eispickel einschlagen"

## Nur lesen: hängt der Spieler gerade an dieser Wand?
var is_climbing: bool:
	get:
		return _climbing

## Nur lesen: wie viele Züge noch bis oben.
var steps_left: int:
	get:
		return maxi(_path.size() - _step, 0)

const AXE_MODEL := preload("res://scenes/props/ice_axe.tscn")
const HAND_BONE := "mixamorig_RightHand"
const HANG_ANIM := "Rope_Hang_Idle"   # wie an der Liane (player.gd VINE_ANIM)

var _near := false
var _climbing := false
var _busy := false
var _queued := false
var _path: Array[Vector3] = []   # lokale Fußpositionen, ein Eintrag pro Zug
var _step := 0
var _player: CharacterBody3D
var _axe: Node3D

@onready var _area: Area3D = $Area


func _ready() -> void:
	add_to_group("ice_wall")
	_area.body_entered.connect(func(b: Node3D) -> void:
		if b.is_in_group("player"):
			_near = true
			_show()
	)
	_area.body_exited.connect(func(b: Node3D) -> void:
		if b.is_in_group("player"):
			_near = false
			if not _climbing:
				GameState.show_message("")
	)


func _unhandled_input(event: InputEvent) -> void:
	if _climbing and event.is_action_pressed("jump"):
		get_viewport().set_input_as_handled()
		let_go()
		return
	if not event.is_action_pressed("ice_axe"):
		return
	if not _climbing and not _near:
		return
	get_viewport().set_input_as_handled()
	if not GameState.has_item(required_item):
		GameState.flash_message("Dafür brauchst du den Eispickel.", 1.6)
		return
	climb_step()


## Ein Zug nach oben. Beim ersten Mal greift der Spieler die Wand.
func climb_step() -> void:
	if _busy:
		_queued = true
		return
	if not _climbing:
		if not _grab():
			return
	if _step >= _path.size():
		return
	var target := _path[_step]
	_step += 1
	_busy = true
	_swing_axe()
	var tween := create_tween()
	var last := _step >= _path.size()
	if last:
		# Über die Kante: erst hoch bis über die Wand, dann nach vorn auf den Absatz.
		var lip := Vector3(_path[_step - 2].x if _step >= 2 else target.x, target.y, _hang_z())
		tween.tween_property(_player, "global_position", to_global(lip), step_time) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(_player, "global_position", to_global(target), step_time * 1.4) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		tween.tween_property(_player, "global_position", to_global(target), step_time) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.finished.connect(func() -> void:
		_busy = false
		_show()
		if last:
			_finish()
		elif _queued:
			_queued = false
			climb_step()
	)


## Loslassen: Der Spieler fällt von der Wand ein Stück nach hinten weg.
func let_go() -> void:
	if not _climbing or _busy:
		return
	_release()
	if is_instance_valid(_player):
		_player.velocity = global_basis.z.normalized() * 1.5
	_show()


func _grab() -> bool:
	_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	if _player == null or holds.is_empty():
		return false
	_build_path()
	if _path.is_empty():
		return false
	_climbing = true
	_queued = false
	_step = 0
	_player.velocity = Vector3.ZERO
	_player.set_physics_process(false)
	if _player.has_method("set_visual_orientation"):
		_player.set_visual_orientation(Vector3.UP, -global_basis.z.normalized())
	_hang_pose(true)
	_show_axe(true)
	_show()
	return true


## Fußpositionen (lokal) für jeden Zug: von unten an der Wand über die Griffe, Abschnitte
## länger als step_height geteilt. Der Weg zum letzten Griff (oben) ist ein einziger Zug.
func _build_path() -> void:
	_path.clear()
	var points: Array[Vector3] = []
	for path in holds:
		var mark := get_node_or_null(path) as Node3D
		if mark:
			points.append(mark.position)
	if points.is_empty():
		return
	var start := to_local(_player.global_position)
	var from := Vector3(0.0, clampf(start.y, 0.0, points[0].y), _hang_z())
	for i in points.size():
		var to := points[i]
		if i == points.size() - 1:
			_path.append(to)
			break
		to.z = _hang_z()
		var rise := to.y - from.y
		var count := maxi(1, ceili(rise / step_height - 0.001))
		for k in count:
			_path.append(from.lerp(to, float(k + 1) / float(count)))
		from = to


func _hang_z() -> float:
	return hang_distance


func _finish() -> void:
	_release()
	climbed.emit()
	if not GameState.has_note("ice_axe"):
		GameState.unlock_note("ice_axe")


func _release() -> void:
	_climbing = false
	_busy = false
	_queued = false
	_step = 0
	_show_axe(false)
	if is_instance_valid(_player):
		_hang_pose(false)
		_player.set_physics_process(true)
	if not _near:
		GameState.show_message("")
	else:
		_show()


## Arme über dem Kopf wie an der Liane, solange er hängt.
func _hang_pose(on: bool) -> void:
	var playback = _player.get("playback")
	if playback == null:
		return
	var tree := _player.get("animation_tree") as AnimationTree
	if tree == null or not tree.active:
		return
	var anim := HANG_ANIM
	if on:
		if not (tree.tree_root as AnimationNodeStateMachine).has_node(anim):
			anim = "Jump_with_Arms_Open"
		playback.travel(anim)
	else:
		playback.travel("Idle_9")


## Pickel in der rechten Hand, nur solange er an der Wand hängt.
func _show_axe(on: bool) -> void:
	if on and not is_instance_valid(_axe) and is_instance_valid(_player):
		var skeletons := _player.find_children("*", "Skeleton3D", true, false)
		if not skeletons.is_empty():
			var skeleton := skeletons[0] as Skeleton3D
			if skeleton.find_bone(HAND_BONE) >= 0:
				var hand := BoneAttachment3D.new()
				hand.name = "PickelHand"
				hand.bone_name = HAND_BONE
				skeleton.add_child(hand)
				var model := AXE_MODEL.instantiate() as Node3D
				model.position = Vector3(0, 0.05, 0.03)
				model.rotation_degrees = Vector3(0, 0, 180)
				hand.add_child(model)
				_axe = hand
	if is_instance_valid(_axe):
		_axe.visible = on


## Kleiner Ruck beim Einschlagen, damit jeder Zug spürbar ist.
func _swing_axe() -> void:
	if not is_instance_valid(_axe) or _axe.get_child_count() == 0:
		return
	var model := _axe.get_child(0) as Node3D
	var tween := create_tween()
	tween.tween_property(model, "rotation_degrees:x", -35.0, step_time * 0.35)
	tween.tween_property(model, "rotation_degrees:x", 0.0, step_time * 0.65)


func _exit_tree() -> void:
	if is_instance_valid(_axe):
		_axe.queue_free()


func _show() -> void:
	var key := GameState.action_label("ice_axe")
	if _climbing:
		# Nach dem ersten Zug kennt man die Tasten: Hinweis weg, damit er den Kletterer nicht verdeckt.
		if _step > 1:
			GameState.show_message("")
			return
		GameState.show_message("%s: weiter hoch\n%s: loslassen" % [key, GameState.action_label("jump")])
		return
	var text := hint % key if hint.contains("%s") else hint
	GameState.show_message(text)
