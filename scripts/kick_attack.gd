extends Node
## Tritt des Spielers (Taste "kick": V, Controller L1). Hängt als Kind "Tritt" am Spieler.
## Spielt die Meshy-Animation "Spartan Kick" (aufs Spielerskelett übertragen,
## assets/character/anims/kick.res) als Zustand "Kick" im AnimationTree. Während des Tritts
## steht der Spieler; im Moment, in dem der Fuß vorn ist (IMPACT), trifft er alles der Gruppe
## "kick_target" vor sich in KICK_RANGE: kick_hit(von). Ein Eiswicht braucht drei Tritte.
## Steht ein Ziel nah, dreht sich der Spieler zum Treten dorthin.

signal kicked(hit: bool)

const STATE := "Kick"
const ANIM_RES := "res://assets/character/anims/kick.res"
## Die Animation dauert 1,43 s, der Fuß ist nach 0,62 s vorn. Sie wird auf KICK_TIME gestaucht.
const SOURCE_LENGTH := 1.433
const SOURCE_IMPACT := 0.62
const KICK_TIME := 1.0
const IMPACT := KICK_TIME * SOURCE_IMPACT / SOURCE_LENGTH
const COOLDOWN := 0.15
const KICK_RANGE := 1.9
## So weit dreht sich der Spieler zu einem Ziel (m), bevor er tritt.
const AIM_RANGE := 3.0
const WHOOSH := preload("res://assets/music/sounds/stone_whoosh.wav")
const THUD := preload("res://assets/music/sounds/stone_hit.wav")

var kicking := false
var _t := 0.0
var _cool := 0.0
var _struck := false
var _sound: AudioStreamPlayer3D
var _ready_anim := false
@onready var _player := get_parent() as CharacterBody3D


func _ready() -> void:
	_sound = AudioStreamPlayer3D.new()
	_sound.unit_size = 6.0
	_player.add_child.call_deferred(_sound)
	_setup_state.call_deferred()


## Fügt der State Machine des Spielers den Zustand "Kick" hinzu, mit Übergängen von und zu
## Stehen und Gehen (aufrecht wie geduckt).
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
		library.add_animation(STATE, load(ANIM_RES))
	if not machine.has_node(STATE):
		var node := AnimationNodeAnimation.new()
		node.animation = "extra/" + STATE
		node.use_custom_timeline = true
		node.timeline_length = KICK_TIME
		node.stretch_time_scale = true
		node.loop_mode = Animation.LOOP_NONE
		machine.add_node(STATE, node)
		for other in ["Idle_9", "Walking", "Crouch_Idle", "Crouch_Walk"]:
			if not machine.has_node(other):
				continue
			for pair in [[other, STATE], [STATE, other]]:
				if machine.has_transition(pair[0], pair[1]):
					continue
				var transition := AnimationNodeStateMachineTransition.new()
				transition.xfade_time = 0.12
				machine.add_transition(pair[0], pair[1], transition)
	_ready_anim = true


func can_kick() -> bool:
	if kicking or _cool > 0.0 or not _player.is_physics_processing():
		return false
	if not _player.is_on_floor() or _player.get("current_vine") or float(_player.get("stagger_left")) > 0.0:
		return false
	var spin := _player.get_node_or_null("Wirbel")
	if spin and spin.get("spinning"):
		return false
	for wall in get_tree().get_nodes_in_group("ice_wall"):
		if wall.get("is_climbing"):
			return false
	return true


func _physics_process(delta: float) -> void:
	_cool = maxf(0.0, _cool - delta)
	if not kicking:
		if Input.is_action_just_pressed("kick"):
			start_kick()
		return
	_t += delta
	# stehen bleiben (ohne Rückstoß): Eingaben sperren, solange getreten wird
	_player.stagger_left = maxf(float(_player.get("stagger_left")), 0.05)
	if not _struck and _t >= IMPACT:
		_struck = true
		_strike()
	if _t >= KICK_TIME:
		kicking = false
		_cool = COOLDOWN
		_player.set("action_anim", "")


## Startet einen Tritt (Tests rufen das direkt). false, wenn es gerade nicht geht.
func start_kick() -> bool:
	if not can_kick():
		return false
	kicking = true
	_t = 0.0
	_struck = false
	_aim()
	if _ready_anim:
		_player.set("action_anim", STATE)
		var playback = _player.get("playback")
		if playback:
			playback.travel(STATE, true)
	_sound.stream = WHOOSH
	_sound.pitch_scale = 1.2
	_sound.play()
	return true


## Zum nächsten Ziel vor (oder neben) dem Spieler drehen.
func _aim() -> void:
	var best: Node3D = null
	var best_d := AIM_RANGE
	for node in get_tree().get_nodes_in_group("kick_target"):
		if not (node is Node3D) or (node.has_method("can_be_kicked") and not node.can_be_kicked()):
			continue
		var flat := (node as Node3D).global_position - _player.global_position
		flat.y = 0.0
		if flat.length() < best_d:
			best_d = flat.length()
			best = node
	if best:
		var flat := best.global_position - _player.global_position
		_player.visuals.global_rotation.y = atan2(flat.x, flat.z)


func _forward() -> Vector3:
	var yaw: float = _player.visuals.global_rotation.y
	return Vector3(sin(yaw), 0.0, cos(yaw))


func _strike() -> void:
	var hit := false
	var forward := _forward()
	for node in get_tree().get_nodes_in_group("kick_target"):
		if not (node is Node3D) or (node.has_method("can_be_kicked") and not node.can_be_kicked()):
			continue
		var flat := (node as Node3D).global_position - _player.global_position
		var dy := absf(flat.y)
		flat.y = 0.0
		var reach := KICK_RANGE + float(node.get("kick_reach") if node.get("kick_reach") != null else 0.0)
		if flat.length() > reach or dy > 1.6:
			continue
		if flat.length() > 0.3 and flat.normalized().dot(forward) < 0.3:
			continue
		node.kick_hit(_player.global_position)
		hit = true
	if hit:
		_sound.stream = THUD
		_sound.pitch_scale = 0.8
		_sound.play()
	kicked.emit(hit)
