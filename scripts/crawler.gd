extends CharacterBody3D
## Skorpion: kurze Patrouille, hört Schritte, stößt nach einer Ankündigung.
## Im Stand gilt nur touch_radius. Die Schlinge betäubt.

signal lunged

@export var patrol_offset: Vector3 = Vector3(2.4, 0, 0)
@export var patrol_speed: float = 1.1
@export var notice_radius: float = 6.0
@export var sneak_radius: float = 2.5
@export var touch_radius: float = 0.8
@export var lunge_distance: float = 2.2
@export var windup: float = 0.55
@export var stun_time: float = 3.0
@export var note_id: String = "scorpion"

enum State { PATROL, WINDUP, LUNGE, STUN }
var state := State.PATROL

var _start := Vector3.ZERO
var _to_end := true
var _state_time := 0.0
var _lunge_dir := Vector3.FORWARD
var _hurt_done := false
var _noted := false

@onready var _model: Node3D = $Model


func _ready() -> void:
	add_to_group("sling_target")
	_start = global_position
	$Touch.body_entered.connect(_on_touch)


func notice_radius_for(loudness: float) -> float:
	if loudness <= 0.001:
		return touch_radius
	return lerpf(sneak_radius, notice_radius, clampf(loudness, 0.0, 1.0))


func can_be_hit() -> bool:
	return state != State.STUN


func get_sling_point() -> Vector3:
	return global_position + Vector3.UP * 0.25


func sling_hit() -> void:
	state = State.STUN
	_state_time = stun_time
	_hurt_done = false
	velocity = Vector3.ZERO


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += get_gravity().y * delta
	else:
		velocity.y = 0.0
	_state_time -= delta
	var player := get_tree().get_first_node_in_group("player") as Node3D
	match state:
		State.PATROL:
			_patrol(delta, player)
		State.WINDUP:
			_bob(1.0)
			if _state_time <= 0.0:
				state = State.LUNGE
				_state_time = lunge_distance / 7.0
				_hurt_done = false
				lunged.emit()
		State.LUNGE:
			velocity.x = _lunge_dir.x * 7.0
			velocity.z = _lunge_dir.z * 7.0
			if _state_time <= 0.0:
				state = State.PATROL
				velocity.x = 0.0
				velocity.z = 0.0
		State.STUN:
			velocity.x = 0.0
			velocity.z = 0.0
			_bob(0.2)
			if _state_time <= 0.0:
				state = State.PATROL
	move_and_slide()


func _patrol(_delta: float, player: Node3D) -> void:
	if player != null:
		_maybe_note(player)
		var flat := player.global_position - global_position
		flat.y = 0.0
		var loud := 0.0
		if player.has_method("movement_loudness"):
			loud = player.movement_loudness()
		if flat.length() <= notice_radius_for(loud):
			_lunge_dir = flat.normalized() if flat.length() > 0.05 else -global_basis.z
			state = State.WINDUP
			_state_time = windup
			velocity.x = 0.0
			velocity.z = 0.0
			return
	var target := _start + patrol_offset if _to_end else _start
	var to := target - global_position
	to.y = 0.0
	if to.length() < 0.15:
		_to_end = not _to_end
		return
	var step := to.normalized()
	velocity.x = step.x * patrol_speed
	velocity.z = step.z * patrol_speed
	_model.rotation.y = atan2(step.x, step.z)
	_bob(0.35)


func _bob(amount: float) -> void:
	_model.position.y = sin(Time.get_ticks_msec() * 0.01) * 0.04 * amount


func _maybe_note(player: Node3D) -> void:
	if _noted or note_id == "":
		return
	if global_position.distance_to(player.global_position) < notice_radius + 2.0:
		_noted = true
		GameState.unlock_note(note_id)


func _on_touch(body: Node3D) -> void:
	if state != State.LUNGE or _hurt_done or not body.is_in_group("player"):
		return
	_hurt_done = true
	GameState.hurt(body, "Der Skorpion stößt zu!")
	if body.has_method("knockback"):
		body.knockback(_lunge_dir * 4.0)
