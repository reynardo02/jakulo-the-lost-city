extends Node
## Tritt des Spielers (Taste "kick": C, Controller Viereck). Hängt als Kind "Tritt" am Spieler.
## Spielt die Meshy-Animation "Roundhouse Kick" (aufs Spielerskelett übertragen,
## assets/character/anims/roundhouse_kick.res) als Zustand "Kick" im AnimationTree. Der Kick
## macht einen Ausfallschritt: Die Hüfte bleibt in der Animation am Platz, den Schritt geht
## der Spieler selbst (ROOT, aus retarget.gd ... strip). Im Moment des Treffers (IMPACT) trifft
## er alles der Gruppe "kick_target" um den Fuß (CONTACT): kick_hit(von). Ein Eiswicht
## braucht drei Tritte. Steht ein Ziel nah, dreht sich der Spieler so, dass der Fuß es trifft.
##
## Trittfolge: Wer kurz nach einem Tritt (CHAIN_WINDOW) wieder tritt, macht den hohen Tritt
## (Zustand "HighKick"), danach den Sprungdrehkick ("SpinKick"), dann beginnt es von vorn. Ein
## Druck nach dem Treffer wird gemerkt und schließt direkt an. Alle drei treffen gleich stark.
## (Der frühere "Spartan Kick" liegt noch in assets/character/anims/spartan_kick.res.)

signal kicked(hit: bool)

const STATE := "Kick"
const ANIM_RES := "res://assets/character/anims/roundhouse_kick.res"
## Die Animation dauert 2,7 s; vor TRIM steht er nur. Der Rest läuft SPEED-fach schneller.
const SOURCE_LENGTH := 2.7
const TRIM := 0.55
const SPEED := 2.25
const SOURCE_IMPACT := 1.47
const KICK_TIME := (SOURCE_LENGTH - TRIM) / SPEED
const IMPACT := (SOURCE_IMPACT - TRIM) / SPEED
const DODGE_FROM := IMPACT + 0.12
const COOLDOWN := 0.15
## So lange (s) nach dem Ende eines Tritts zählt der nächste zur Folge.
const CHAIN_WINDOW := 0.5
## Waagrechter Hüftweg (m, Blick +z) alle 0,1 s der Originalzeit.
const ROOT: Array[Vector2] = [Vector2(0.000, 0.000), Vector2(0.002, 0.016), Vector2(0.016, 0.048), Vector2(0.024, 0.070), Vector2(0.021, 0.078), Vector2(0.014, 0.063), Vector2(-0.010, 0.061), Vector2(-0.071, 0.103), Vector2(-0.183, 0.195), Vector2(-0.325, 0.323), Vector2(-0.470, 0.439), Vector2(-0.649, 0.552), Vector2(-0.872, 0.640), Vector2(-1.110, 0.670), Vector2(-1.279, 0.601), Vector2(-1.350, 0.630), Vector2(-1.448, 0.686), Vector2(-1.567, 0.714), Vector2(-1.630, 0.724), Vector2(-1.689, 0.761), Vector2(-1.746, 0.810), Vector2(-1.777, 0.867), Vector2(-1.766, 0.914), Vector2(-1.743, 0.949), Vector2(-1.757, 0.986), Vector2(-1.788, 1.021), Vector2(-1.807, 1.043), Vector2(-1.815, 1.056)]
## Wo der Fuß beim Treffer ist, vom Startpunkt aus (m, Blick +z), und wie weit er trifft.
const CONTACT := Vector2(-1.52, 1.29)
const CONTACT_RADIUS := 1.4
## Die drei Tritte der Folge. root wie ROOT (alle 0,1 s der Originalzeit), contact wie CONTACT.
const CHAIN := [
	{"state": STATE, "trim": TRIM, "speed": SPEED, "time": KICK_TIME, "impact": IMPACT, "root": ROOT, "contact": CONTACT},
	{"state": "HighKick", "trim": 0.45, "speed": 1.7, "time": 0.735, "impact": 0.38, "contact": Vector2(0.78, 1.05),
		"root": [Vector2(0.000, 0.000), Vector2(-0.001, 0.001), Vector2(0.001, 0.005), Vector2(0.008, 0.012), Vector2(0.023, 0.041), Vector2(0.055, 0.094), Vector2(0.109, 0.183), Vector2(0.175, 0.284), Vector2(0.229, 0.366), Vector2(0.246, 0.461), Vector2(0.277, 0.542), Vector2(0.317, 0.601), Vector2(0.365, 0.664), Vector2(0.425, 0.734), Vector2(0.483, 0.773), Vector2(0.555, 0.814), Vector2(0.615, 0.858), Vector2(0.647, 0.894)]},
	{"state": "SpinKick", "trim": 0.35, "speed": 1.75, "time": 0.748, "impact": 0.525, "contact": Vector2(0.75, 1.8),
		"root": [Vector2(0.000, 0.000), Vector2(0.037, 0.058), Vector2(0.092, 0.143), Vector2(0.151, 0.227), Vector2(0.216, 0.315), Vector2(0.294, 0.414), Vector2(0.382, 0.518), Vector2(0.454, 0.652), Vector2(0.556, 0.827), Vector2(0.671, 0.963), Vector2(0.774, 1.105), Vector2(0.863, 1.196), Vector2(0.950, 1.236), Vector2(1.024, 1.259), Vector2(1.090, 1.277), Vector2(1.141, 1.228), Vector2(1.160, 1.174)]},
]
## So weit dreht sich der Spieler zu einem Ziel (m), bevor er tritt.
const AIM_RANGE := 3.0
const WHOOSH := preload("res://assets/music/sounds/stone_whoosh.wav")
const THUD := preload("res://assets/music/sounds/stone_hit.wav")

var kicking := false
var chain := 0          ## welcher Tritt der Folge läuft (0 bis 2)
var _chain_left := 0.0
var _queued := false
var _t := 0.0
var _cool := 0.0
var _struck := false
var _sound: AudioStreamPlayer3D
var _ready_anim := false
var _start := Vector3.ZERO
var _yaw := 0.0
var _moved := Vector2.ZERO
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
				transition.xfade_time = 0.12
				machine.add_transition(pair[0], pair[1], transition)
	_ready_anim = true


## Kopie ohne das Stehen am Anfang (TRIM) und SPEED-fach schneller.
func _trimmed(source: Animation) -> Animation:
	var out := Animation.new()
	out.length = KICK_TIME
	out.loop_mode = Animation.LOOP_NONE
	for t in source.get_track_count():
		var track := out.add_track(source.track_get_type(t))
		out.track_set_path(track, source.track_get_path(t))
		for k in source.track_get_key_count(t):
			var time := source.track_get_key_time(t, k)
			if time < TRIM - 0.001:
				continue
			out.track_insert_key(track, (time - TRIM) / SPEED, source.track_get_key_value(t, k))
	return out


func can_kick() -> bool:
	var roll := _player.get_node_or_null("Rolle")
	if roll and roll.rolling:
		return false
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
		_chain_left = maxf(0.0, _chain_left - delta)
		if Input.is_action_just_pressed("kick"):
			start_kick()
		return
	_t += delta
	var data: Dictionary = CHAIN[chain]
	if _struck and Input.is_action_just_pressed("kick"):
		_queued = true
	var step := _root_at(data.trim + minf(_t, data.time) * data.speed) - _root_at(data.trim)
	var move := step - _moved
	_moved = step
	_player.move_and_collide(Basis(Vector3.UP, _yaw) * Vector3(move.x, 0.0, move.y))
	_player.visuals.global_rotation.y = _yaw
	if not _struck and _t >= data.impact:
		_struck = true
		_strike()
	if _t >= data.time:
		var follow := _queued
		finish_kick()
		if follow:
			_cool = 0.0
			start_kick()


## Erst nach dem Treffer darf eine Rolle die Rückbewegung abkürzen.
func can_follow_with_roll() -> bool:
	return kicking and _struck and _t >= float(CHAIN[chain].impact) + 0.12


func finish_kick() -> void:
	kicking = false
	_queued = false
	_cool = COOLDOWN
	_chain_left = CHAIN_WINDOW
	_player.set("action_anim", "")


## Startet einen Tritt (Tests rufen das direkt). false, wenn es gerade nicht geht.
func start_kick() -> bool:
	if not can_kick():
		return false
	var moves := _player.get_node_or_null("Kampf")
	chain = (chain + 1) % CHAIN.size() if _chain_left > 0.0 else 0
	if chain > 0 and (moves == null or not moves.has_state(CHAIN[chain].state)):
		chain = 0
	kicking = true
	_queued = false
	_t = 0.0
	_struck = false
	_moved = Vector2.ZERO
	_aim()
	_start = _player.global_position
	_yaw = _player.visuals.global_rotation.y
	if _ready_anim:
		var state: String = CHAIN[chain].state
		_player.set("action_anim", state)
		var playback = _player.get("playback")
		if playback:
			playback.travel(state, true)
	_sound.stream = WHOOSH
	_sound.pitch_scale = 1.2 + 0.12 * chain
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
		# so drehen, dass der Fuß (er trifft seitlich vorn) das Ziel trifft
		var contact: Vector2 = CHAIN[chain].contact
		_player.visuals.global_rotation.y = atan2(flat.x, flat.z) - atan2(contact.x, contact.y)


func _root_at(time: float) -> Vector2:
	var root: Array = CHAIN[chain].root
	var f := clampf(time / 0.1, 0.0, float(root.size() - 1))
	var i := mini(int(f), root.size() - 2)
	return (root[i] as Vector2).lerp(root[i + 1], f - float(i))


func _forward() -> Vector3:
	var yaw: float = _player.visuals.global_rotation.y
	return Vector3(sin(yaw), 0.0, cos(yaw))


## Wo der Fuß beim Treffer ist (Welt).
func contact_point() -> Vector3:
	var local: Vector2 = CHAIN[chain].contact - _root_at(CHAIN[chain].trim)
	return _start + Basis(Vector3.UP, _yaw) * Vector3(local.x, 0.0, local.y)


func _strike() -> void:
	var hit := false
	var foot := contact_point()
	for node in get_tree().get_nodes_in_group("kick_target"):
		if not (node is Node3D) or (node.has_method("can_be_kicked") and not node.can_be_kicked()):
			continue
		var flat := (node as Node3D).global_position - foot
		var dy := absf((node as Node3D).global_position.y - _player.global_position.y)
		flat.y = 0.0
		var reach := CONTACT_RADIUS + float(node.get("kick_reach") if node.get("kick_reach") != null else 0.0)
		if flat.length() > reach or dy > 1.6:
			continue
		node.kick_hit(_player.global_position)
		hit = true
	if hit:
		_sound.stream = THUD
		_sound.pitch_scale = 0.8
		_sound.play()
	kicked.emit(hit)
