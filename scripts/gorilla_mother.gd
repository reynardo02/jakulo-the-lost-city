extends CharacterBody3D
## Gorillamutter (Vergessener Tempel). Sitzt am Nest im Tempelhof. Springt ihr Kind
## (scripts/gorilla_baby.gd) den Spieler an, ruft das attack(): sie brüllt kurz und stürmt quer
## über den Hof, stößt ihn um (ein Leben weg) und geht zurück ans Nest.
## Kommt der Spieler dem Nest selbst zu nahe, warnt sie (Brusttrommeln) und stürmt ebenfalls los.
##
## Modell: assets/animals/gorilla_mother.glb (Meshy-Rig), Animationen Idle, Walk, Run,
## ChestPound, Attack. Fehlt eine, bleibt die vorige stehen.

signal charged

enum State { CALM, WARN, CHARGE, STRIKE, RETURN }

## Das Kind, um das sie sich sorgt (Mittelpunkt des Schutzkreises).
@export var baby_path: NodePath
## Radius (m) um das Kind, aufrecht und geduckt.
@export var protect_radius: float = 4.0
@export var sneak_radius: float = 4.0
## So lange warnt sie, bevor sie losstürmt (s).
@export var warn_time: float = 1.3
@export var charge_speed: float = 7.5
@export var walk_speed: float = 2.2
@export var hit_radius: float = 1.6
@export var knockback_force: float = 7.0
## Länger als so viele Sekunden stürmt sie nicht hinterher.
@export var max_charge_time: float = 3.0
## Wenn ihr Kind sie ruft: so schnell (m/s) und so lange (s) stürmt sie höchstens.
@export var rescue_speed: float = 10.0
@export var rescue_time: float = 6.0
@export var note_id: String = ""

const ROAR := preload("res://assets/music/sounds/jaguar_roar.wav")
const GROWL := preload("res://assets/music/sounds/jaguar_growl.wav")

var state: State = State.CALM
var _t := 0.0
var _home := Vector3.ZERO
var _home_yaw := 0.0
var _anim: AnimationPlayer
var _anim_name := ""
var _sound: AudioStreamPlayer3D
var _hit := false
var _baby: Node3D
var _rescue := false
var _nest := Vector3.ZERO

@onready var _model: Node3D = $Model


func _ready() -> void:
	add_to_group("gorilla")
	_home = global_position
	_home_yaw = global_rotation.y
	_baby = get_node_or_null(baby_path) as Node3D
	# Das Nest bleibt, wo das Kind am Anfang sitzt, auch wenn es herumhüpft.
	_nest = _baby.global_position if _baby else _home
	var players := _model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		_anim = players[0] as AnimationPlayer
		for loop_name in ["Idle", "Walk", "Run"]:
			if _anim.has_animation(loop_name):
				_anim.get_animation(loop_name).loop_mode = Animation.LOOP_LINEAR
	_sound = AudioStreamPlayer3D.new()
	_sound.unit_size = 10.0
	_sound.volume_db = -12.0
	_sound.max_db = -8.0
	add_child(_sound)
	_play_anim("Idle")


## Das Kind hat den Spieler angesprungen: sofort losstürmen.
func attack(player: Node3D) -> void:
	if state == State.CHARGE or state == State.STRIKE:
		return
	_rescue = true
	_hit = false
	_face(player.global_position - global_position)
	_play(ROAR, 0.7)
	_set_state(State.CHARGE)
	charged.emit()
	_play_anim("Run")


## Mittelpunkt des Schutzkreises.
func nest() -> Vector3:
	return _nest


## Ist der Spieler gerade dort, wo sie ihn nicht duldet?
func is_intruder(player: Node3D) -> bool:
	if player == null:
		return false
	var to := player.global_position - nest()
	if absf(to.y) > 3.0:
		return false
	var sneaking: bool = player.get("is_sneaking") == true
	var radius := sneak_radius if sneaking else protect_radius
	return Vector2(to.x, to.z).length() < radius


func _physics_process(delta: float) -> void:
	_t += delta
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	match state:
		State.CALM:
			_halt()
			if is_intruder(player) and not _is_down(player):
				_set_state(State.WARN)
				_face((player.global_position - global_position))
				_play_anim("ChestPound")
				_play(ROAR, 0.75)
				GameState.flash_event("Die Gorillamutter warnt dich! Weg von ihrem Kind!", warn_time)
			else:
				_face_slowly(Vector3(sin(_home_yaw), 0, cos(_home_yaw)), delta)
		State.WARN:
			_halt()
			if player:
				_face(player.global_position - global_position)
			if not is_intruder(player):
				# Rechtzeitig zurückgewichen: sie beruhigt sich.
				_play(GROWL, 0.6)
				_set_state(State.RETURN)
			elif _t >= warn_time:
				_hit = false
				_set_state(State.CHARGE)
				charged.emit()
				_play_anim("Run")
		State.CHARGE:
			if player == null or _is_down(player):
				_set_state(State.RETURN)
			else:
				var flat := _flat(player.global_position - global_position)
				if flat.length() <= hit_radius:
					_strike(player)
				elif _rescue and _t > rescue_time:
					_set_state(State.RETURN)
				elif not _rescue and (_t > max_charge_time or _flat(player.global_position - nest()).length() > protect_radius + 5.0):
					_set_state(State.RETURN)
				else:
					_walk(flat.normalized(), rescue_speed if _rescue else charge_speed)
		State.STRIKE:
			_halt()
			if _t > 0.9:
				_set_state(State.RETURN)
		State.RETURN:
			var back := _flat(_home - global_position)
			if back.length() < 0.4:
				global_position = Vector3(_home.x, global_position.y, _home.z)
				_set_state(State.CALM)
				_play_anim("Idle")
			elif is_intruder(player) and _t > 1.0 and not _is_down(player):
				_set_state(State.CALM)
			else:
				_play_anim("Walk")
				_walk(back.normalized(), walk_speed)
	if not is_on_floor():
		velocity.y += get_gravity().y * delta
	else:
		velocity.y = minf(velocity.y, 0.0)
	move_and_slide()


func _strike(player: Node3D) -> void:
	_set_state(State.STRIKE)
	_play_anim("Attack")
	_play(GROWL, 0.7)
	# Weg vom Kind schubsen, dann kommt man nicht gleich wieder in den Kreis.
	var push := _flat(player.global_position - (global_position if _rescue else nest()))
	push = push.normalized() if push.length() > 0.1 else _flat(player.global_position - global_position).normalized()
	push *= knockback_force
	if GameState.try_block(player, global_position):
		if player.has_method("stagger"):
			player.stagger(push * 0.6, 0.4)
		return
	if player.has_method("knock_down"):
		if not player.knock_down(push):
			return
	elif player.has_method("stagger"):
		player.stagger(push, 0.5)
	GameState.hurt(player, "Die Gorillamutter stößt dich weg!")


func _is_down(player: Node3D) -> bool:
	return player != null and player.has_method("is_knocked_down") and player.is_knocked_down()


func _set_state(next: State) -> void:
	if next == State.RETURN or next == State.CALM:
		_rescue = false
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
	dir.y = 0.0
	if dir.length() > 0.05:
		global_rotation.y = atan2(dir.x, dir.z)


func _face_slowly(dir: Vector3, delta: float) -> void:
	var target := atan2(dir.x, dir.z)
	global_rotation.y = lerp_angle(global_rotation.y, target, minf(1.0, delta * 3.0))


func _play_anim(anim_name: String) -> void:
	if _anim == null or _anim_name == anim_name or not _anim.has_animation(anim_name):
		return
	_anim_name = anim_name
	_anim.play(anim_name, 0.25)


func _play(stream: AudioStream, pitch: float) -> void:
	_sound.stream = stream
	_sound.pitch_scale = pitch
	_sound.play()
