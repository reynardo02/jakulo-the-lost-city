extends Node
## Umfallen und Aufstehen des Spielers, z. B. wenn der Jaguar ihn erwischt. Hängt als Kind
## "Sturz" am Spieler. Spielt die Meshy-Animationen "Knock Down" (action 187) und "Arise"
## (action 3), mit tools/ice_climb_anim/retarget.gd ... strip aufs Spielerskelett übertragen
## (assets/character/anims/knock_down.res, arise.res), als Zustände "Sturz" und "Aufstehen"
## im AnimationTree. Solange er am Boden liegt und aufsteht, gibt es keine Steuerung
## (player.stagger) und weitere Treffer werfen ihn nicht noch einmal um.

const FALL_STATE := "Sturz"
const RISE_STATE := "Aufstehen"
const FALL_RES := "res://assets/character/anims/knock_down.res"
const RISE_RES := "res://assets/character/anims/arise.res"
## Vom Umfallen nur bis TRIM_FALL (dann liegt er), FALL_SPEED-fach schneller.
const TRIM_FALL := 1.7
const FALL_SPEED := 1.3
const RISE_SPEED := 1.35
const FALL_TIME := TRIM_FALL / FALL_SPEED
## So lange bleibt er liegen.
const LIE_TIME := 0.35

var down := false
var _t := 0.0
var _rise_time := 1.4
var _rising := false
var _ready_anim := false
@onready var _player := get_parent() as CharacterBody3D


func _ready() -> void:
	_setup_states.call_deferred()


func _setup_states() -> void:
	var tree := _player.get("animation_tree") as AnimationTree
	if tree == null or not ResourceLoader.exists(FALL_RES) or not ResourceLoader.exists(RISE_RES):
		return
	var anim_player := tree.get_node_or_null(tree.anim_player) as AnimationPlayer
	var machine := tree.tree_root as AnimationNodeStateMachine
	if anim_player == null or machine == null:
		return
	var library := anim_player.get_animation_library(&"extra")
	if library == null:
		library = AnimationLibrary.new()
		anim_player.add_animation_library(&"extra", library)
	var rise := _scaled(load(RISE_RES) as Animation, 0.0, -1.0, RISE_SPEED)
	_rise_time = rise.length
	if not library.has_animation(FALL_STATE):
		library.add_animation(FALL_STATE, _scaled(load(FALL_RES) as Animation, 0.0, TRIM_FALL, FALL_SPEED))
	if not library.has_animation(RISE_STATE):
		library.add_animation(RISE_STATE, rise)
	for state in [FALL_STATE, RISE_STATE]:
		if machine.has_node(state):
			continue
		var node := AnimationNodeAnimation.new()
		node.animation = "extra/" + state
		machine.add_node(state, node)
	var links := [[FALL_STATE, RISE_STATE, 0.3]]
	for other in ["Idle_9", "Walking", "Sprint", "Crouch_Idle", "Crouch_Walk", "Jump_with_Arms_Open", "Kick", "Rolle"]:
		if machine.has_node(other):
			links.append([other, FALL_STATE, 0.1])
			links.append([RISE_STATE, other, 0.25])
	for link in links:
		if machine.has_transition(link[0], link[1]):
			continue
		var transition := AnimationNodeStateMachineTransition.new()
		transition.xfade_time = link[2]
		machine.add_transition(link[0], link[1], transition)
	_ready_anim = true


## Ausschnitt von `from` bis `to` (to < 0: bis zum Ende), `speed`-fach schneller.
func _scaled(source: Animation, from: float, to: float, speed: float) -> Animation:
	var end := source.length if to < 0.0 else to
	var out := Animation.new()
	out.length = (end - from) / speed
	out.loop_mode = Animation.LOOP_NONE
	for t in source.get_track_count():
		var track := out.add_track(source.track_get_type(t))
		out.track_set_path(track, source.track_get_path(t))
		for k in source.track_get_key_count(t):
			var time := source.track_get_key_time(t, k)
			if time < from - 0.001 or time > end + 0.001:
				continue
			out.track_insert_key(track, (time - from) / speed, source.track_get_key_value(t, k))
	return out


## Wirft den Spieler um. `push` ist der Rückstoß (Richtung weg vom Angreifer).
## false, wenn er schon liegt oder an der Liane hängt.
func knock_down(push: Vector3) -> bool:
	if down or _player.get("current_vine"):
		return false
	var roll := _player.get_node_or_null("Rolle")
	if roll != null and roll.rolling:
		return false
	# Ein laufender Tritt bricht ab, sonst überschreibt er gleich die Sturz-Animation.
	var kick := _player.get_node_or_null("Tritt")
	if kick != null and kick.kicking:
		kick.finish_kick()
	down = true
	_rising = false
	_t = 0.0
	var total := FALL_TIME + LIE_TIME + _rise_time
	_player.stagger(push, total)
	# Nur ein kleiner Hüpfer: das Hochfliegen steckt schon in der Animation.
	_player.velocity.y = 1.6
	_player.set("is_sprinting", false)
	# Er fällt nach hinten: Blick zum Angreifer, also gegen den Rückstoß.
	var flat := Vector3(push.x, 0.0, push.z)
	if flat.length() > 0.05:
		_player.visuals.global_rotation.y = atan2(-flat.x, -flat.z)
	_travel(FALL_STATE)
	return true


func _physics_process(delta: float) -> void:
	if not down:
		return
	_t += delta
	if not _rising and _t >= FALL_TIME + LIE_TIME:
		_rising = true
		_travel(RISE_STATE)
	if _t >= FALL_TIME + LIE_TIME + _rise_time:
		down = false
		_player.set("action_anim", "")
		_player.update_animation()


func _travel(state: String) -> void:
	if not _ready_anim:
		return
	_player.set("action_anim", state)
	var playback = _player.get("playback")
	if playback:
		playback.travel(state, true)
