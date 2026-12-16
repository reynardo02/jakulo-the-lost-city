extends CharacterBody3D
## Jaguar (Level 1). Streift in seinem Revier umher. Kommt der Spieler näher, schleicht er
## auf ihn zu, duckt sich mit einem Knurren (der rote Ring zeigt, wo er landen will) und springt
## dann in gerader Linie auf diese Stelle. Ausweichen: zur Seite laufen oder wegrollen
## (Rolle = unverwundbar, player.is_dodging()). Wer getroffen wird, verliert ein Leben und wird
## weggestoßen. Nach max_misses verfehlten Sprüngen gibt er auf und verschwindet im Dickicht.
## Verlässt der Spieler das Revier, kehrt er um.

signal gave_up

enum State { ROAM, STALK, CROUCH, LEAP, RECOVER, LEAVE }

## Ab dieser Entfernung (m) bemerkt er den Spieler.
@export var notice_radius: float = 16.0
## Aus dieser Entfernung springt er.
@export var pounce_range: float = 7.5
@export var min_pounce_range: float = 3.0
@export var roam_speed: float = 1.6
@export var stalk_speed: float = 2.6
## Warnzeit vor dem Sprung (s): so lange duckt er sich und knurrt.
@export var crouch_time: float = 0.9
## Flugzeit des Sprungs (s).
@export var leap_time: float = 0.6
## Er springt etwas über die Stelle hinaus, an der der Spieler stand.
@export var overshoot: float = 1.5
@export var recover_time: float = 1.4
@export var hit_radius: float = 1.5
@export var knockback_force: float = 8.0
## Nach so vielen verfehlten Sprüngen gibt er auf (0 = nie).
@export var max_misses: int = 3
## Revier: Mittelpunkt (global, y egal) und Radius. Außerhalb jagt er nicht.
@export var territory_center: Vector3 = Vector3.ZERO
@export var territory_radius: float = 18.0
## Wohin er beim Aufgeben läuft (global). Dort verschwindet er.
@export var leave_point: Vector3 = Vector3.ZERO
@export var max_height_diff: float = 2.5
@export var note_id: String = "jaguar"

const GROWL := preload("res://assets/music/sounds/jaguar_growl.wav")
const ROAR := preload("res://assets/music/sounds/jaguar_roar.wav")
const GAIT_SHADER := preload("res://assets/animals/jaguar_gait.gdshader")

var state: State = State.ROAM
var misses := 0

var _t := 0.0
var _gait := 0.0
var _gait_amount := 0.0
var _crouch := 0.0
var _stretch := 0.0
var _target := Vector3.ZERO
var _roam_target := Vector3.ZERO
var _roam_wait := 0.0
var _hit_this_leap := false
var _noted := false
var _materials: Array[ShaderMaterial] = []
var _sound: AudioStreamPlayer3D
var _ring: MeshInstance3D
var _rng := RandomNumberGenerator.new()

@onready var _model: Node3D = $Model


func _ready() -> void:
	add_to_group("jaguar")
	_rng.seed = hash(name)
	if territory_center == Vector3.ZERO:
		territory_center = global_position
	if leave_point == Vector3.ZERO:
		leave_point = territory_center + Vector3(territory_radius + 10.0, 0, 0)
	_roam_target = global_position
	# Gang-Shader statt des Meshy-Materials, die Fell-Textur bleibt.
	for mesh in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := mesh as MeshInstance3D
		var source := mi.get_active_material(0) as BaseMaterial3D
		var mat := ShaderMaterial.new()
		mat.shader = GAIT_SHADER
		if source != null:
			mat.set_shader_parameter("albedo_tex", source.albedo_texture)
		mi.material_override = mat
		_materials.append(mat)
	_sound = AudioStreamPlayer3D.new()
	_sound.unit_size = 8.0
	_sound.max_db = 4.0
	add_child(_sound)
	_ring = _make_ring()


func _physics_process(delta: float) -> void:
	if global_position.y < -20.0:
		queue_free()
		return
	_t += delta
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	match state:
		State.ROAM:
			_roam(delta, player)
		State.STALK:
			_stalk(delta, player)
		State.CROUCH:
			_crouch_phase(delta, player)
		State.LEAP:
			_leap(delta, player)
		State.RECOVER:
			_recover(delta, player)
		State.LEAVE:
			_leave(delta)
	if state != State.LEAP and state != State.LEAVE:
		if not is_on_floor():
			velocity.y += get_gravity().y * delta
		else:
			velocity.y = minf(velocity.y, 0.0)
	move_and_slide()
	_animate(delta)


# ---------- Zustände ----------

func _roam(delta: float, player: Node3D) -> void:
	if player != null and _can_hunt(player):
		_maybe_note()
		_set_state(State.STALK)
		return
	var flat := _roam_target - global_position
	flat.y = 0.0
	if flat.length() < 0.6:
		_halt()
		_roam_wait -= delta
		if _roam_wait <= 0.0:
			var a := _rng.randf() * TAU
			var r := _rng.randf_range(0.3, 0.7) * territory_radius
			_roam_target = territory_center + Vector3(cos(a) * r, 0, sin(a) * r)
			_roam_wait = _rng.randf_range(1.0, 2.5)
		return
	_walk(flat.normalized(), roam_speed)


func _stalk(_delta: float, player: Node3D) -> void:
	if player == null or not _can_hunt(player):
		_set_state(State.ROAM)
		return
	var flat := _flat_to(player)
	var distance := flat.length()
	var dir := flat / maxf(distance, 0.01)
	if distance <= pounce_range and distance >= min_pounce_range and _sees(player):
		_face(dir)
		_halt()
		_target = player.global_position
		_set_state(State.CROUCH)
		_play(GROWL, 1.0)
		return
	if distance < min_pounce_range:
		# Zu nah für einen Sprung: ein paar Schritte zurück.
		_walk(-dir, stalk_speed)
		_face(dir)
		return
	_walk(dir, stalk_speed)


func _crouch_phase(_delta: float, player: Node3D) -> void:
	_halt()
	# Bis kurz vor dem Sprung folgt der Blick dem Spieler, danach steht das Ziel fest.
	if player != null and _t < crouch_time * 0.55:
		_target = player.global_position
	var dir := _target - global_position
	dir.y = 0.0
	if dir.length() > 0.05:
		_face(dir.normalized())
	_show_ring(_target)
	if _t >= crouch_time:
		_start_leap()


func _start_leap() -> void:
	var land := _landing_point()
	var flat := land - global_position
	flat.y = 0.0
	var g := -get_gravity().y
	velocity = flat / leap_time
	velocity.y = 0.5 * g * leap_time + (land.y - global_position.y) / leap_time
	_hit_this_leap = false
	_hide_ring()
	_play(ROAR, 1.0)
	_set_state(State.LEAP)


func _leap(delta: float, player: Node3D) -> void:
	velocity.y += get_gravity().y * delta
	if player != null and not _hit_this_leap:
		var to := player.global_position - global_position
		if Vector2(to.x, to.z).length() <= hit_radius and absf(to.y) < 1.6:
			_hit_this_leap = true
			if not (player.has_method("is_dodging") and player.is_dodging()):
				_strike(player)
	if _t > 0.15 and is_on_floor():
		_halt()
		if not _hit_this_leap:
			misses += 1
		_set_state(State.RECOVER)
	elif _t > leap_time * 2.5:
		_set_state(State.RECOVER)


func _recover(_delta: float, _player: Node3D) -> void:
	_halt()
	if _t < recover_time:
		return
	if max_misses > 0 and misses >= max_misses:
		_give_up()
	else:
		_set_state(State.STALK)


func _leave(_delta: float) -> void:
	var flat := leave_point - global_position
	flat.y = 0.0
	if flat.length() < 1.0 or _t > 12.0:
		set_physics_process(false)
		var tween := create_tween()
		tween.tween_property(_model, "scale", Vector3.ONE * 0.01, 0.4)
		tween.tween_callback(queue_free)
		return
	# Durchs Dickicht: keine Kollision mehr, Höhe bleibt.
	collision_mask = 0
	velocity.y = 0.0
	_walk(flat.normalized(), stalk_speed * 1.6)


func _give_up() -> void:
	_set_state(State.LEAVE)
	GameState.flash_message("Der Jaguar gibt auf und verschwindet im Dickicht.", 2.0)
	gave_up.emit()


# ---------- Hilfen ----------

func _set_state(next: State) -> void:
	state = next
	_t = 0.0
	if next != State.CROUCH:
		_hide_ring()


func _can_hunt(player: Node3D) -> bool:
	var to := player.global_position - global_position
	if absf(to.y) > max_height_diff:
		return false
	if Vector2(to.x, to.z).length() > notice_radius:
		return false
	var home := player.global_position - territory_center
	return Vector2(home.x, home.z).length() <= territory_radius


func _landing_point() -> Vector3:
	var flat := _target - global_position
	flat.y = 0.0
	var dist := flat.length()
	var dir := flat / maxf(dist, 0.01) if dist > 0.01 else _forward()
	var land := global_position + dir * (dist + overshoot)
	land.y = _target.y
	return land


func _flat_to(node: Node3D) -> Vector3:
	var flat := node.global_position - global_position
	flat.y = 0.0
	return flat


func _sees(player: Node3D) -> bool:
	var from := global_position + Vector3.UP * 0.6
	var to := player.global_position + Vector3.UP * 0.9
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	var skip: Array[RID] = [get_rid()]
	if player is CollisionObject3D:
		skip.append((player as CollisionObject3D).get_rid())
	query.exclude = skip
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _walk(dir: Vector3, speed: float) -> void:
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	_face(dir)


func _halt() -> void:
	velocity.x = 0.0
	velocity.z = 0.0


func _face(dir: Vector3) -> void:
	if dir.length_squared() < 0.0001:
		return
	_model.rotation.y = lerp_angle(_model.rotation.y, atan2(dir.x, dir.z), 0.25)


func _forward() -> Vector3:
	return Vector3(sin(_model.rotation.y), 0, cos(_model.rotation.y))


func _strike(player: Node3D) -> void:
	var push := _flat_to(player)
	push = push.normalized() if push.length() > 0.05 else _forward()
	GameState.hurt(player, "Der Jaguar erwischt dich!")
	if player.has_method("stagger"):
		player.stagger(push * knockback_force + Vector3.UP * 3.0, 0.5)
	elif player.has_method("knockback"):
		player.knockback(push * knockback_force)


func _maybe_note() -> void:
	if _noted or note_id == "":
		return
	_noted = true
	GameState.unlock_note(note_id)


func _play(stream: AudioStream, pitch: float) -> void:
	_sound.stream = stream
	_sound.pitch_scale = pitch * _rng.randf_range(0.93, 1.07)
	_sound.play()


# ---------- Darstellung ----------

func _animate(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	var moving := state in [State.ROAM, State.STALK, State.LEAVE] and speed > 0.1
	_gait_amount = move_toward(_gait_amount, 1.0 if moving else 0.0, delta * 4.0)
	_gait += delta * clampf(speed, 0.0, 6.0) * 0.55
	var crouch_goal := 0.0
	var stretch_goal := 0.0
	match state:
		State.STALK:
			crouch_goal = 0.35
		State.CROUCH:
			crouch_goal = 1.0
		State.LEAP:
			stretch_goal = 1.0
		State.RECOVER:
			crouch_goal = 0.2
	_crouch = move_toward(_crouch, crouch_goal, delta * (6.0 if crouch_goal > _crouch else 3.0))
	_stretch = move_toward(_stretch, stretch_goal, delta * 8.0)
	var tail := 7.0 if state == State.CROUCH else 2.0
	for mat in _materials:
		mat.set_shader_parameter("gait_phase", fposmod(_gait, 1.0))
		mat.set_shader_parameter("gait_amount", _gait_amount)
		mat.set_shader_parameter("crouch", _crouch)
		mat.set_shader_parameter("stretch", _stretch)
		mat.set_shader_parameter("tail_speed", tail)
	# Im Flug neigt sich der Körper mit der Flugbahn.
	if state == State.LEAP:
		var pitch := atan2(velocity.y, maxf(Vector2(velocity.x, velocity.z).length(), 0.1))
		_model.rotation.x = -pitch * 0.5
	else:
		_model.rotation.x = lerpf(_model.rotation.x, 0.0, 0.2)


func _make_ring() -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.15
	torus.outer_radius = 1.45
	torus.rings = 32
	torus.ring_segments = 6
	ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.15, 0.1, 0.8)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = false
	ring.material_override = mat
	ring.scale = Vector3(1, 0.15, 1)
	ring.top_level = true
	ring.visible = false
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	return ring


func _show_ring(at: Vector3) -> void:
	_ring.visible = true
	_ring.global_position = Vector3(at.x, at.y + 0.06, at.z)
	var s := 1.0 + 0.08 * sin(_t * 18.0)
	_ring.scale = Vector3(s, 0.15, s)


func _hide_ring() -> void:
	if _ring != null:
		_ring.visible = false
