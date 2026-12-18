extends Node
## Greifen des Spielers, z. B. beim Fangen eines Falters (scripts/butterfly.gd). Hängt als Kind
## "Greifen" am Spieler. Spielt die Meshy-Animation "Collect Object" (aufs Spielerskelett
## übertragen, assets/character/anims/grab.res) als Zustand "Greifen" im AnimationTree.
## Der Spieler dreht sich zum Ziel und steht still, bis die Bewegung vorbei ist. Im Moment
## des Zugreifens (GRAB_AT) meldet sich `grabbed`, beim Wegstecken (STASH_AT) `stashed`;
## `hand_position()` sagt, wo die Hand ist.

signal grabbed
signal stashed

const STATE := "Greifen"
const ANIM_RES := "res://assets/character/anims/grab.res"
## Ausschnitt der Originalanimation (6 s: bückt sich ab 0,5 s, Hände unten bei 1,25 s,
## steckt das Gefundene ab 2,8 s mit rechts weg, steht bis 4,7 s wieder) und Tempo
const TRIM_START := 0.5
const TRIM_END := 4.8
const SPEED := 2.0
## Zeitpunkte in der Originalanimation (s): Zugreifen, Wegstecken
const SOURCE_GRAB := 1.2
const SOURCE_STASH := 3.1
const GRAB_TIME := (TRIM_END - TRIM_START) / SPEED
const GRAB_AT := (SOURCE_GRAB - TRIM_START) / SPEED
const STASH_AT := (SOURCE_STASH - TRIM_START) / SPEED
const HAND_BONE := "mixamorig_RightHand"
## So nah (m, waagrecht) tritt der Spieler beim Bücken an das Ziel heran: Die Hände sind
## in der Animation gut 0,3 m vor dem Körper.
const REACH := 0.45
## Weiter tritt er nicht heran (m), auch wenn das Ziel weiter weg ist.
const MAX_STEP := 1.4

var grabbing := false
var _t := 0.0
var _fired := false
var _stashed := false
var _step := Vector3.ZERO   # waagrechter Schritt zum Ziel, verteilt auf die Zeit bis GRAB_AT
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
	_stashed = false
	var flat := target - _player.global_position
	flat.y = 0.0
	_step = Vector3.ZERO
	if flat.length() > 0.05:
		_player.visuals.global_rotation.y = atan2(flat.x, flat.z)
		_step = flat.normalized() * clampf(flat.length() - REACH, 0.0, MAX_STEP)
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
	var before := minf(_t / GRAB_AT, 1.0)
	_t += delta
	var move := _step * (minf(_t / GRAB_AT, 1.0) - before)
	if move.length_squared() > 0.0:
		_player.move_and_collide(move)
	if not _fired and _t >= GRAB_AT:
		_fired = true
		grabbed.emit()
	if not _stashed and _t >= STASH_AT:
		_stashed = true
		stashed.emit()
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
