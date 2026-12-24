extends Node
## Kampfbewegungen des Spielers (für den Endkampf in Level 9 gebaut, gelten im ganzen Spiel).
## Hängt als Kind "Kampf" am Spieler und trägt die Meshy-Animationen als Zustände in den
## AnimationTree ein:
##
## - FightIdle   Kampfhaltung statt Idle, solange ein Endgegner der Gruppe "boss_fight" nah ist
## - HighKick, SpinKick   zweiter und dritter Tritt einer Folge (kick_attack.gd)
## - AxeSpin     echter Körperschwung beim Pickel-Wirbel (spin_attack.gd)
## - HitReact    Zusammenzucken bei einem Treffer mit Rückstoß (player.knockback)
## - ShieldPush  Gegenstoß mit dem Schild nach einem geblockten Treffer
## - PitchThrow  Ausholen und Werfen beim Dynamit
## - JumpAttack, PushLow, Kneel, Victory   Szenen in Level 9 (show_state)
## - ArrowShot, KneelHurt, KneelUp   vom Pfeil getroffen, auf einem Knie, wieder hoch (Level 9)
##
## "Weiche" Bewegungen (SOFT) enden, sobald der Spieler losläuft: Sie sperren die Steuerung nicht.

## Zustand -> [Datei, von, bis (-1 = Ende), Tempo, Schleife, tiefer (m)]
## "tiefer": Beim Übertragen steht die Hüfte auf Spielerhöhe, obwohl die Haltung breitbeinig oder
## kniend ist. Ohne den Abzug schweben die Füße.
const STATES := {
	"FightIdle": ["fight_idle", 0.0, -1.0, 1.0, true, 0.09],
	"HighKick": ["high_kick", 0.45, 1.7, 1.7, false, 0.01],
	"SpinKick": ["spin_kick", 0.35, 1.66, 1.75, false, 0.15],
	"AxeSpin": ["axe_spin", 0.2, 1.9, 1.7 / 0.7, false, 0.09],
	"HitReact": ["hit_react", 0.0, 0.8, 1.5, false, 0.0],
	"ShieldPush": ["shield_push", 0.9, 1.75, 1.7, false, 0.15],
	"PitchThrow": ["pitch_throw", 1.3, 2.9, 2.1, false, 0.0],
	"JumpAttack": ["jump_attack", 1.4, 3.7, 1.25, false, 0.1],
	"PushLow": ["push_low", 0.0, 2.6, 1.0, false, 0.45],
	"Kneel": ["blade_spin", 2.2, 3.8, 0.8, true, 0.0],
	"Victory": ["victory", 0.0, -1.0, 0.9, false, 0.0],
	"ArrowShot": ["arrow_shot", 0.0, 0.75, 1.0, false, 0.0],
	"KneelHurt": ["kneel_down", 0.0, 0.4, 0.25, true, 0.0],
	"KneelUp": ["kneel_down", 0.35, 2.4, 1.0, false, 0.0],
}
const DIR := "res://assets/character/anims/"
const SOFT := ["HitReact", "ShieldPush", "PitchThrow"]
## In dieser Nähe (m) zu einem Endgegner nimmt der Spieler die Kampfhaltung ein.
const GUARD_RANGE := 18.0

## Kampfhaltung statt Idle (player.update_animation fragt das ab).
var guard := false
var _left := 0.0
var _soft := ""
var _check := 0.0
var _ready_anim := false
@onready var _player := get_parent() as CharacterBody3D


func _ready() -> void:
	_setup_states.call_deferred()


func _setup_states() -> void:
	var tree := _player.get("animation_tree") as AnimationTree
	if tree == null:
		return
	var anim_player := tree.get_node_or_null(tree.anim_player) as AnimationPlayer
	var machine := tree.tree_root as AnimationNodeStateMachine
	if anim_player == null or machine == null:
		return
	var library := anim_player.get_animation_library(&"extra")
	if library == null:
		library = AnimationLibrary.new()
		anim_player.add_animation_library(&"extra", library)
	var skeletons := _player.find_children("*", "Skeleton3D", true, false)
	var down := Vector3.ZERO
	if not skeletons.is_empty():
		down = (skeletons[0] as Skeleton3D).global_basis.inverse() * Vector3.DOWN
	for state: String in STATES:
		var data: Array = STATES[state]
		var path := DIR + str(data[0]) + ".res"
		if machine.has_node(state) or not ResourceLoader.exists(path):
			continue
		if not library.has_animation(state):
			library.add_animation(state, _cut(load(path) as Animation, data, down * float(data[5])))
		var node := AnimationNodeAnimation.new()
		node.animation = "extra/" + state
		machine.add_node(state, node)
	var basics := ["Idle_9", "Walking", "Sprint", "Crouch_Idle", "Crouch_Walk", "Jump_with_Arms_Open"]
	for state: String in STATES:
		if not machine.has_node(state):
			continue
		for other: String in basics + ["FightIdle", "Kick", "Rolle", "Sturz", "Aufstehen"] + STATES.keys():
			if other == state or not machine.has_node(other):
				continue
			_link(machine, state, other)
			_link(machine, other, state)
	_ready_anim = true


func _link(machine: AnimationNodeStateMachine, from: String, to: String) -> void:
	if machine.has_transition(from, to):
		return
	var transition := AnimationNodeStateMachineTransition.new()
	var soft := ["FightIdle", "Kneel"].any(func(s: String) -> bool: return s in [from, to])
	transition.xfade_time = 0.45 if to == "KneelHurt" else 0.22 if soft else 0.1
	machine.add_transition(from, to, transition)


## Ausschnitt einer Animation, schneller oder langsamer, die Hüfte um `shift` versetzt.
func _cut(source: Animation, data: Array, shift: Vector3) -> Animation:
	var from: float = data[1]
	var to: float = source.length if data[2] < 0.0 else data[2]
	var speed: float = data[3]
	var out := Animation.new()
	out.length = (to - from) / speed
	out.loop_mode = Animation.LOOP_NONE
	if data[4]:
		# Ein Ausschnitt ohne passenden Anschluss schwingt hin und her
		out.loop_mode = Animation.LOOP_LINEAR if from == 0.0 and data[2] < 0.0 else Animation.LOOP_PINGPONG
	for t in source.get_track_count():
		var type := source.track_get_type(t)
		var track := out.add_track(type)
		out.track_set_path(track, source.track_get_path(t))
		for k in source.track_get_key_count(t):
			var time := source.track_get_key_time(t, k)
			if time < from - 0.001 or time > to + 0.001:
				continue
			var value: Variant = source.track_get_key_value(t, k)
			if type == Animation.TYPE_POSITION_3D:
				value = (value as Vector3) + shift
			out.track_insert_key(track, (time - from) / speed, value)
	return out


static func length_of(state: String) -> float:
	var data: Array = STATES[state]
	return (float(data[2]) - float(data[1])) / float(data[3])


func has_state(state: String) -> bool:
	return _ready_anim and (_player.animation_tree.tree_root as AnimationNodeStateMachine).has_node(state)


## Weiche Bewegung kurz zeigen. Läuft schon eine andere Aktion (Tritt, Rolle, Sturz), passiert nichts.
func flash(state: String) -> void:
	if not has_state(state) or not (_player.get("action_anim") in [""] + SOFT):
		return
	_soft = state
	_left = length_of(state)
	_player.set("action_anim", state)
	_player.playback.travel(state, true)


## Für Szenen, in denen die Steuerung ruht: Zustand einnehmen, bis reset_to_idle() ihn löst.
func show_state(state: String) -> void:
	if has_state(state) and _player.animation_tree.active:
		_player.playback.travel(state, true)


func _physics_process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.25
		guard = _boss_near()
	if _soft == "":
		return
	_left -= delta
	var walking := _player.is_on_floor() and Vector2(_player.velocity.x, _player.velocity.z).length() > 0.6
	if _left <= 0.0 or walking or _player.get("action_anim") != _soft:
		if _player.get("action_anim") == _soft:
			_player.set("action_anim", "")
		_soft = ""


func _boss_near() -> bool:
	if not _ready_anim:
		return false
	for node in get_tree().get_nodes_in_group("boss_fight"):
		if node is Node3D and (node as Node3D).is_visible_in_tree() and (node as Node3D).global_position.distance_to(_player.global_position) < GUARD_RANGE:
			return true
	return false
