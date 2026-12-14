extends Node
## Ausweichrolle des Spielers (Taste "dodge": UMSCHALT, Controller Touchpad).
## Hängt als Kind "Rolle" am Spieler. Spielt die Meshy-Animation "Roll Dodge" (aufs
## Spielerskelett übertragen, assets/character/anims/roll_dodge.res) als Zustand "Rolle" im
## AnimationTree. Die Hüfte bleibt in der Animation am Platz (retarget.gd ... strip), den Weg
## nach vorn geht der Spieler selbst (ROOT). Gerollt wird in Richtung des Sticks bzw. der
## gedrückten Bewegungstasten, sonst in Blickrichtung. Während der Rolle (INVULNERABLE) treffen
## Schneebälle, Eiswicht-Schläge und Eiszapfen nicht: player.is_dodging().

signal rolled

const STATE := "Rolle"
const ANIM_RES := "res://assets/character/anims/roll_dodge.res"
## Die Animation dauert 1,87 s; vor TRIM steht er, nach END geht er nur noch weiter.
const TRIM := 0.35
const END := 1.6
const SPEED := 2.8
const ROLL_TIME := (END - TRIM) / SPEED
## Unverwundbar zwischen diesen Zeitpunkten (Spielzeit ab Start).
const INVULNERABLE := Vector2(0.03, 0.4)
const COOLDOWN := 0.35
## Hüftweg nach vorn (m, Blick +z) alle 0,1 s der Originalzeit (seitliche Drift weggelassen).
const ROOT: Array[float] = [0.000, -0.007, -0.021, -0.027, -0.012, 0.059, 0.171, 0.301, 0.534, 0.868, 1.457, 2.044, 2.389, 2.539, 2.667, 2.797, 2.982, 3.184, 3.376]
const WHOOSH := preload("res://assets/music/sounds/stone_whoosh.wav")

var rolling := false
var _t := 0.0
var _cool := 0.0
var _yaw := 0.0
var _moved := 0.0
var _ready_anim := false
var _sound: AudioStreamPlayer3D
@onready var _player := get_parent() as CharacterBody3D


func _ready() -> void:
	_sound = AudioStreamPlayer3D.new()
	_sound.unit_size = 6.0
	_player.add_child.call_deferred(_sound)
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
		for other in ["Idle_9", "Walking", "Crouch_Idle", "Crouch_Walk"]:
			if not machine.has_node(other):
				continue
			for pair in [[other, STATE], [STATE, other]]:
				if machine.has_transition(pair[0], pair[1]):
					continue
				var transition := AnimationNodeStateMachineTransition.new()
				transition.xfade_time = 0.1
				machine.add_transition(pair[0], pair[1], transition)
	_ready_anim = true


## Kopie von TRIM bis END, SPEED-fach schneller.
func _trimmed(source: Animation) -> Animation:
	var out := Animation.new()
	out.length = ROLL_TIME
	out.loop_mode = Animation.LOOP_NONE
	for t in source.get_track_count():
		var track := out.add_track(source.track_get_type(t))
		out.track_set_path(track, source.track_get_path(t))
		for k in source.track_get_key_count(t):
			var time := source.track_get_key_time(t, k)
			if time < TRIM - 0.001 or time > END + 0.001:
				continue
			out.track_insert_key(track, (time - TRIM) / SPEED, source.track_get_key_value(t, k))
	return out


func can_roll() -> bool:
	if rolling or _cool > 0.0 or not _player.is_physics_processing():
		return false
	if not _player.is_on_floor() or _player.get("current_vine") or float(_player.get("stagger_left")) > 0.0:
		return false
	for child in ["Wirbel", "Tritt"]:
		var node := _player.get_node_or_null(child)
		if node and (node.get("spinning") or node.get("kicking")):
			return false
	for wall in get_tree().get_nodes_in_group("ice_wall"):
		if wall.get("is_climbing"):
			return false
	return true


## Gerade unverwundbar (Mitte der Rolle).
func is_invulnerable() -> bool:
	return rolling and _t >= INVULNERABLE.x and _t <= INVULNERABLE.y


func _physics_process(delta: float) -> void:
	_cool = maxf(0.0, _cool - delta)
	if not rolling:
		if Input.is_action_just_pressed("dodge") and not GameState.ui_just_closed():
			start_roll()
		return
	_t += delta
	_player.stagger_left = maxf(float(_player.get("stagger_left")), 0.05)
	var step := _root_at(TRIM + minf(_t, ROLL_TIME) * SPEED) - _root_at(TRIM)
	var move := step - _moved
	_moved = step
	var dir := Vector3(sin(_yaw), 0.0, cos(_yaw))
	_player.move_and_collide(dir * move)
	_player.visuals.global_rotation.y = _yaw
	if _t >= ROLL_TIME:
		rolling = false
		_cool = COOLDOWN
		_player.set("action_anim", "")


## Startet eine Rolle (Tests rufen das direkt, optional mit Richtung). false, wenn es nicht geht.
func start_roll(direction := Vector3.ZERO) -> bool:
	if not can_roll():
		return false
	if direction.length() < 0.1:
		direction = _input_direction()
	if direction.length() < 0.1:
		var yaw: float = _player.visuals.global_rotation.y
		direction = Vector3(sin(yaw), 0.0, cos(yaw))
	_yaw = atan2(direction.x, direction.z)
	rolling = true
	_t = 0.0
	_moved = 0.0
	_player.velocity.x = 0.0
	_player.velocity.z = 0.0
	_player.visuals.global_rotation.y = _yaw
	if _ready_anim:
		_player.set("action_anim", STATE)
		var playback = _player.get("playback")
		if playback:
			playback.travel(STATE, true)
	_sound.stream = WHOOSH
	_sound.pitch_scale = 0.8
	_sound.play()
	rolled.emit()
	return true


## Richtung aus den Bewegungstasten, relativ zur Kamera (wie in player.gd).
func _input_direction() -> Vector3:
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	if input_dir.length() < 0.2:
		return Vector3.ZERO
	var pivot := _player.get("camera_pivot") as Node3D
	if pivot == null:
		return Vector3.ZERO
	var b := pivot.global_transform.basis
	var d := -(b.x * input_dir.x + b.z * input_dir.y)
	d.y = 0.0
	return d.normalized()


func _root_at(time: float) -> float:
	var f := clampf(time / 0.1, 0.0, float(ROOT.size() - 1))
	var i := mini(int(f), ROOT.size() - 2)
	return lerpf(ROOT[i], ROOT[i + 1], f - float(i))
