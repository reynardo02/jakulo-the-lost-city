extends Node
## Greifen des Spielers, z. B. beim Fangen eines Falters (scripts/butterfly.gd). Hängt als Kind
## "Greifen" am Spieler. Spielt die Meshy-Animation "Collect Object" (aufs Spielerskelett
## übertragen, assets/character/anims/grab.res) als Zustand "Greifen" im AnimationTree.
## Der Spieler dreht sich zum Ziel und steht still, bis die Bewegung vorbei ist. Im Moment
## des Zugreifens (GRAB_AT) meldet sich `grabbed`; `hand_position()` sagt, wo die Hand ist.

signal grabbed

const STATE := "Greifen"
const ANIM_RES := "res://assets/character/anims/grab.res"
## Ausschnitt der Originalanimation (s) und Tempo
const TRIM_START := 0.0
const TRIM_END := 2.0
const SPEED := 1.4
## Zeitpunkt des Zugreifens in der Originalanimation (s)
const SOURCE_GRAB := 0.9
const GRAB_TIME := (TRIM_END - TRIM_START) / SPEED
const GRAB_AT := (SOURCE_GRAB - TRIM_START) / SPEED
const HAND_BONE := "mixamorig_RightHand"

var grabbing := false
var _t := 0.0
var _fired := false
var _ready_anim := false
@onready var _player := get_parent() as CharacterBody3D


func _ready() -> void:
	_setup_state.call_deferred()


func _setup_state() -> void:
	var tree := _player.get("animation_tree") as AnimationTree
	if tree == null or not ResourceLoader.exists(ANIM_RES):
		return
	var anim_player := tree.get_node_or_null(tree.anim_player) as AnimationPlayer
	var machine := tree.tree_root as AnimationNodeStateMachine
	if anim_player == null or machine == null:
		return
	var library := anim_player.get_animation_library(&"extra")
	if library == null:
		library = AnimationLibrary.new()
		anim_player.add_animation_library(&"extra", library)
	if not library.has_animation(STATE):
		library.add_animation(STATE, _trimmed(load(ANIM_RES) as Animation))
	if not machine.has_node(STATE):
		var node := AnimationNodeAnimation.new()
		node.animation = "extra/" + STATE
		machine.add_node(STATE, node)
		for other in ["Idle_9", "Walking", "Sprint", "Crouch_Idle", "Crouch_Walk"]:
			if not machine.has_node(other):
				continue
			for pair in [[other, STATE], [STATE, other]]:
				if machine.has_transition(pair[0], pair[1]):
					continue
				var transition := AnimationNodeStateMachineTransition.new()
				transition.xfade_time = 0.15
				machine.add_transition(pair[0], pair[1], transition)
	_ready_anim = true


## Kopie von TRIM_START bis TRIM_END, SPEED-fach schneller.
func _trimmed(source: Animation) -> Animation:
	var out := Animation.new()
	out.length = GRAB_TIME
	out.loop_mode = Animation.LOOP_NONE
	for t in source.get_track_count():
		var track := out.add_track(source.track_get_type(t))
		out.track_set_path(track, source.track_get_path(t))
		for k in source.track_get_key_count(t):
			var time := source.track_get_key_time(t, k)
			if time < TRIM_START - 0.001 or time > TRIM_END + 0.001:
				continue
			out.track_insert_key(track, (time - TRIM_START) / SPEED, source.track_get_key_value(t, k))
	return out


## Greift nach `target` (Weltposition). false, wenn gerade etwas anderes läuft.
func start_grab(target: Vector3) -> bool:
	if grabbing or not _player.is_on_floor() or _player.get("current_vine"):
		return false
	grabbing = true
	_t = 0.0
	_fired = false
	var flat := target - _player.global_position
	if Vector2(flat.x, flat.z).length() > 0.05:
		_player.visuals.global_rotation.y = atan2(flat.x, flat.z)
	_player.velocity = Vector3.ZERO
	if _ready_anim:
		_player.set("action_anim", STATE)
		var playback = _player.get("playback")
		if playback:
			playback.travel(STATE, true)
	return true


func _physics_process(delta: float) -> void:
	if not grabbing:
		return
	_t += delta
	if not _fired and _t >= GRAB_AT:
		_fired = true
		grabbed.emit()
	if _t >= GRAB_TIME:
		grabbing = false
		if _player.get("action_anim") == STATE:
			_player.set("action_anim", "")


## Weltposition der rechten Hand (oder vor der Brust, falls das Skelett fehlt).
func hand_position() -> Vector3:
	var skeleton := _player.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton:
		var bone := skeleton.find_bone(HAND_BONE)
		if bone >= 0:
			return skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
	return _player.global_position + Vector3(0, 1.1, 0) + _player.visuals.global_basis.z * 0.4
