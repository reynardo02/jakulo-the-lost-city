extends CharacterBody3D
## Gorillakind (Vergessener Tempel). Sitzt im Nest, bis der Spieler den Tempelhof betritt.
## Dann hüpft es ihm hinterher und springt ihn an, angekündigt durch Ducken und einen roten Ring
## an der Landestelle. Eine Rolle (oder ein Seitschritt aus dem Ring) lässt es ins Leere springen.
## Erwischt es den Spieler, klammert es sich fest, bis die Mutter herangestürmt ist und ihn
## umstößt (scripts/gorilla_mother.gd). Verlässt der Spieler den Hof, hüpft es zurück ins Nest.
##
## Das Meshy-Modell sitzt und hat kein Skelett: Hüpfen, Ducken und Atmen sind nur Bewegung
## des Modells (Kind "Modell").

signal pounced(player: Node3D)

enum State { SIT, CHASE, CROUCH, LEAP, RECOVER, CLING, HOME }

## Hof, in dem es jagt: Rechteck in x/z (global), y egal.
@export var territory: Rect2 = Rect2(-16, -68, 32, 52)
@export var mother_path: NodePath
## Hüpftempo beim Verfolgen (m/s). Gehen 5, Sprinten 7,75.
@export var chase_speed: float = 6.8
@export var home_speed: float = 4.0
## Ab diesem Abstand springt es; so weit trägt ein Sprung höchstens.
@export var pounce_range: float = 6.5
## Warnzeit vor dem Sprung (s).
@export var crouch_time: float = 0.5
@export var leap_time: float = 0.45
@export var recover_time: float = 0.55
@export var hit_radius: float = 1.2
## Nach dem Umstoßen gönnt es dem Spieler so viel Vorsprung (s), wenn er wieder steht.
@export var grace_time: float = 1.5

const GROWL := preload("res://assets/music/sounds/jaguar_growl.wav")

var state: State = State.SIT
var hits := 0
var dodges := 0
var _t := 0.0
var _home := Vector3.ZERO
var _home_yaw := 0.0
var _target := Vector3.ZERO
var _rolled := false
var _hit_this_leap := false
var _grace := 0.0
var _hop := 0.0
var _clinging_to: Node3D
var _ring: MeshInstance3D
var _sound: AudioStreamPlayer3D
var _mother: Node

@onready var _model: Node3D = get_node_or_null("Modell") as Node3D


func _ready() -> void:
	add_to_group("gorilla_baby")
	_home = global_position
	_home_yaw = global_rotation.y
	_mother = get_node_or_null(mother_path)
	_sound = AudioStreamPlayer3D.new()
	_sound.unit_size = 6.0
	add_child(_sound)
	_ring = _make_ring()


func _physics_process(delta: float) -> void:
	_t += delta
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var down: bool = player != null and player.has_method("is_knocked_down") and player.is_knocked_down()
	if down:
		_grace = grace_time
	elif _grace > 0.0:
		_grace -= delta
	match state:
		State.SIT:
			_halt()
			_face_slowly(player, delta)
			if _hunting(player) and _grace <= 0.0 and not down:
				_set_state(State.CHASE)
				_play(GROWL, 2.2)
				GameState.flash_message("Das Gorillababy will spielen! Weich ihm aus (%s)!" % GameState.action_label("dodge"), 2.0)
		State.CHASE:
			_chase(delta, player, down)
		State.CROUCH:
			_crouch(delta, player)
		State.LEAP:
			_leap(delta, player)
		State.RECOVER:
			_halt()
			if _t >= recover_time:
				_set_state(State.CHASE)
		State.CLING:
			_cling(player)
		State.HOME:
			var back := _flat(_home - global_position)
			if back.length() < 0.3:
				_halt()
				_set_state(State.SIT)
			elif _hunting(player) and _grace <= 0.0 and not down and _t > 1.0:
				_set_state(State.CHASE)
			else:
				_walk(back.normalized(), home_speed)
	if state != State.LEAP and state != State.CLING:
		if not is_on_floor():
			velocity.y += get_gravity().y * delta
		else:
			velocity.y = minf(velocity.y, 0.0)
	if state != State.CLING:
		move_and_slide()
	_animate(delta)


# ---------- Zustände ----------

func _chase(delta: float, player: CharacterBody3D, down: bool) -> void:
	if not _hunting(player):
		_go_home()
		return
	if down or _grace > 0.0:
		_halt()
		_face(_flat(player.global_position - global_position))
		return
	var flat := _flat(player.global_position - global_position)
	if flat.length() <= pounce_range * 0.8 and is_on_floor():
		_halt()
		_rolled = false
		var roll := player.get_node_or_null("Rolle")
		if roll and not roll.is_connected("rolled", _on_roll):
			roll.connect("rolled", _on_roll)
		_set_state(State.CROUCH)
		_play(GROWL, 2.6)
		return
	_walk(flat.normalized(), chase_speed)


func _crouch(delta: float, player: CharacterBody3D) -> void:
	if not _hunting(player):
		_hide_ring()
		_go_home()
		return
	var flat := _flat(player.global_position - global_position)
	# Weiter aufschließen, damit auch Wegrennen nur zu einem kurzen Sprung führt.
	var gap := flat.length() - pounce_range * 0.5
	if gap > 0.0:
		_walk(flat.normalized(), minf(chase_speed, gap / delta))
	else:
		_halt()
	if not _rolled:
		# Zielt dorthin, wo der Spieler gleich sein wird.
		var motion := Vector3(player.velocity.x, 0.0, player.velocity.z).limit_length(8.0)
		_target = global_position + (flat + motion * leap_time * 0.8).limit_length(pounce_range)
		_target.y = player.global_position.y
	_face(_flat(_target - global_position))
	_show_ring(_target)
	if _t >= crouch_time:
		_start_leap()


func _start_leap() -> void:
	var flat := _flat(_target - global_position)
	var g := -get_gravity().y
	velocity = flat / leap_time
	velocity.y = 0.5 * g * leap_time + (_target.y - global_position.y) / leap_time
	_hit_this_leap = false
	_hide_ring()
	_set_state(State.LEAP)


func _leap(delta: float, player: CharacterBody3D) -> void:
	velocity.y += get_gravity().y * delta
	move_and_slide()
	if player != null and not _hit_this_leap:
		var to := player.global_position - global_position
		if Vector2(to.x, to.z).length() <= hit_radius and absf(to.y) < 1.6:
			_hit_this_leap = true
			var dodging: bool = player.has_method("is_dodging") and player.is_dodging()
			if not dodging and not _rolled:
				_grab(player)
				return
	var last_step := clampf((leap_time - _t) / delta, 0.0, 1.0)
	velocity.x *= last_step
	velocity.z *= last_step
	if (_t > 0.15 and (is_on_floor() or is_on_wall())) or _t > leap_time * 2.5:
		_halt()
		dodges += 1
		_set_state(State.RECOVER)


func _grab(player: CharacterBody3D) -> void:
	hits += 1
	_clinging_to = player
	collision_layer = 0
	collision_mask = 0
	_set_state(State.CLING)
	_play(GROWL, 2.0)
	GameState.flash_message("Das Gorillababy klammert sich an dich, die Mutter kommt!", 2.0)
	pounced.emit(player)
	if _mother and _mother.has_method("attack"):
		_mother.call("attack", player)


func _cling(player: CharacterBody3D) -> void:
	velocity = Vector3.ZERO
	if player == null:
		_release()
		return
	# Auf dem Rücken des Spielers, er kommt nicht weg, bis die Mutter da ist.
	global_position = player.global_position + Vector3(0, 1.1, 0)
	if player.has_method("stagger") and not (player.has_method("is_knocked_down") and player.is_knocked_down()):
		player.stagger(Vector3.ZERO, 0.15)
	if (player.has_method("is_knocked_down") and player.is_knocked_down()) or _t > 4.0:
		_release()


func _release() -> void:
	if _clinging_to:
		# Herunterspringen, neben den Spieler
		global_position = _clinging_to.global_position + Vector3(0.9, 0.1, 0.9)
	_clinging_to = null
	collision_mask = 1
	_go_home()


func _go_home() -> void:
	_set_state(State.HOME)


func _on_roll() -> void:
	if state == State.CROUCH or (state == State.LEAP and not _hit_this_leap):
		_rolled = true


# ---------- Hilfen ----------

func _hunting(player: Node3D) -> bool:
	if player == null:
		return false
	var p := player.global_position
	return territory.has_point(Vector2(p.x, p.z)) and absf(p.y - _home.y) < 3.0


func _set_state(next: State) -> void:
	if state == State.CROUCH and next != State.CROUCH:
		_hide_ring()
	state = next
	_t = 0.0


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _walk(dir: Vector3, speed: float) -> void:
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	_face(dir)


func _halt() -> void:
	velocity.x = 0.0
	velocity.z = 0.0


func _face(dir: Vector3) -> void:
	if dir.length() > 0.05:
		global_rotation.y = atan2(dir.x, dir.z)


func _face_slowly(player: Node3D, delta: float) -> void:
	var target := _home_yaw
	if player:
		var to := _flat(player.global_position - global_position)
		if to.length() < 14.0 and to.length() > 0.1:
			target = atan2(to.x, to.z)
	global_rotation.y = lerp_angle(global_rotation.y, target, minf(1.0, delta * 1.5))


## Hüpfen, Ducken und Atmen nur über das Modell.
func _animate(delta: float) -> void:
	if _model == null:
		return
	var moving := Vector2(velocity.x, velocity.z).length() > 0.3 and is_on_floor()
	match state:
		State.CROUCH:
			_model.position.y = 0.0
			_model.scale = _model.scale.lerp(Vector3(1.15, 0.75, 1.15), minf(1.0, delta * 12.0))
		State.LEAP:
			_model.scale = _model.scale.lerp(Vector3(0.9, 1.15, 0.9), minf(1.0, delta * 12.0))
			_model.rotation.x = -0.4
		_:
			_model.rotation.x = lerpf(_model.rotation.x, 0.0, minf(1.0, delta * 8.0))
			if moving:
				_hop += delta * 9.0
				_model.position.y = absf(sin(_hop)) * 0.35
				_model.scale = Vector3.ONE
			else:
				_model.position.y = lerpf(_model.position.y, 0.0, minf(1.0, delta * 10.0))
				var breathe := 1.0 + sin(_t * 2.6) * 0.02
				_model.scale = Vector3(1.0, breathe, 1.0)


func _make_ring() -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.95
	torus.outer_radius = 1.2
	torus.rings = 32
	torus.ring_segments = 6
	ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.45, 0.1, 0.8)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = mat
	ring.scale = Vector3(1, 0.15, 1)
	ring.top_level = true
	ring.visible = false
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	return ring


func _show_ring(at: Vector3) -> void:
	_ring.visible = true
	_ring.global_position = Vector3(at.x, at.y + 0.2, at.z)
	var s := 1.0 + 0.08 * sin(_t * 18.0)
	_ring.scale = Vector3(s, 0.15, s)


func _hide_ring() -> void:
	if _ring != null:
		_ring.visible = false


func _play(stream: AudioStream, pitch: float) -> void:
	_sound.stream = stream
	_sound.pitch_scale = pitch
	_sound.play()
