extends CharacterBody3D
## Steinwächter von Jakulo (Level 8). Schlafend steht er als Statue da, nur sein Blick (Sichtkegel
## am Boden) ist wach: Wer darin zu lange steht, weckt ihn. Schleichen hilft. Hat Leo in Level 7
## den Tempelschatz genommen, sind alle von Anfang an wach. Wach geht er langsam auf Leo zu, hebt
## die Fäuste (roter Ring) und schlägt. Tritte und Wirbel prallen ab, nur Dynamit zerbricht ihn.

signal destroyed

enum State { SLEEP, WALK, WINDUP, RECOVER, HOME, DEAD }

const MODEL := "res://assets/props/level8/stone_guardian.glb"
const STATUE := preload("res://assets/temple/giant_statue.glb")
const WarnRing := preload("res://scripts/act3/warn_ring.gd")
const CONE := preload("res://assets/village/guard_cone.gdshader")
const CLANK := preload("res://assets/music/sounds/stone_hit.wav")
const RUMBLE := preload("res://assets/music/sounds/rumble.wav")
const HEIGHT := 2.9
const VIEW := 7.5
const VIEW_ANGLE := deg_to_rad(34.0)
const SPEED := 1.75
const REACH := 2.3        ## m, ab hier holt er aus
const RING := 1.9
const WINDUP := 1.15
const RECOVER_TIME := 1.7
const SLAM_HIT := 1.8     ## s, so spät trifft die Faust in "Slam" den Boden
const WALK_TEMPO := 1.5   ## "Walk" an SPEED angepasst
const CONE_STEPS := 24

@export var flag_name := ""
@export var leash := 15.0

var state := State.SLEEP
var detection := 0.0
var _home := Vector3.ZERO
var _home_yaw := 0.0
var _time := 0.0
var _step := 0.0
var _player: CharacterBody3D
var _figure := Node3D.new()
var _anim: AnimationPlayer
var _eyes: Array[OmniLight3D] = []
var _eye_mat: StandardMaterial3D
var _cone: MeshInstance3D
var _cone_mat: ShaderMaterial
var _ring: Node3D
var _audio := AudioStreamPlayer3D.new()


func _ready() -> void:
	if flag_name != "" and GameState.has_flag(flag_name):
		state = State.DEAD
		hide()
		queue_free()
		return
	for group in ["stone_guard", "kick_target", "spin_target", "blast_victim"]:
		add_to_group(group)
	collision_layer = 1
	collision_mask = 1
	_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	_home = global_position
	_home_yaw = rotation.y
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.6
	capsule.height = HEIGHT
	shape.shape = capsule
	shape.position.y = HEIGHT / 2
	add_child(shape)
	add_child(_figure)
	_build_figure()
	_build_cone()
	_audio.bus = &"Sounds"
	_audio.position.y = 1.5
	_audio.max_distance = 30.0
	add_child(_audio)
	if GameState.has_flag(Decisions.TREASURE_TAKEN):
		wake(false)
	_look_awake(is_awake())


func is_awake() -> bool:
	return state not in [State.SLEEP, State.DEAD]


func _build_figure() -> void:
	var path := MODEL if ResourceLoader.exists(MODEL) else ""
	var model := ((load(path) as PackedScene) if path != "" else STATUE).instantiate() as Node3D
	_figure.add_child(model)
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		# Mit Skelett steht der Kasten schon in Metern, der Knoten selbst trägt nur den Meshy-Maßstab
		var part := mesh.get_aabb() if mesh.skin else model.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	var k := HEIGHT / maxf(box.size.y, 0.01)
	model.scale = Vector3.ONE * k
	model.position = Vector3(-box.get_center().x, -box.position.y, -box.get_center().z) * k
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		_anim = players[0]
		for clip in ["Idle", "Walk"]:
			if _anim.has_animation(clip):
				_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_eye_mat = StandardMaterial3D.new()
	_eye_mat.albedo_color = Color(0.35, 0.25, 0.08)
	_eye_mat.emission_enabled = true
	_eye_mat.emission = Color(1.0, 0.72, 0.2)
	if path == "":
		var ball := SphereMesh.new()
		ball.radius = 0.07
		ball.height = 0.14
		for side in [-1, 1]:
			var eye := MeshInstance3D.new()
			eye.mesh = ball
			eye.material_override = _eye_mat
			eye.position = Vector3(side * 0.13, HEIGHT * 0.86, 0.42)
			_figure.add_child(eye)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.72, 0.25)
	glow.omni_range = 3.2
	glow.position = Vector3(0, HEIGHT * 0.86, 0.75)
	_figure.add_child(glow)
	_eyes.append(glow)


func _look_awake(on: bool) -> void:
	_eye_mat.emission_energy_multiplier = 4.0 if on else 0.6
	for glow in _eyes:
		glow.light_energy = 1.6 if on else 0.35
	_cone.visible = not on
	if not on:
		_play("Idle")
		if _anim:
			_anim.seek(0.0, true)
			_anim.pause()  # schlafend steht er still wie eine Statue


func _play(clip: String, speed := 1.0) -> void:
	if _anim and _anim.has_animation(clip):
		_anim.play(clip, 0.25, speed)


# ---------- Blick ----------

func _build_cone() -> void:
	_cone_mat = ShaderMaterial.new()
	_cone_mat.shader = CONE
	_cone_mat.set_shader_parameter("radius", VIEW)
	_cone_mat.set_shader_parameter("edge_normal", Vector2(-cos(VIEW_ANGLE), sin(VIEW_ANGLE)))
	_cone = MeshInstance3D.new()
	_cone.material_override = _cone_mat
	_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cone.position.y = 0.12
	add_child(_cone)
	_update_cone.call_deferred()


## Fächer bis zur nächsten Wand, damit man sieht, wo man sicher ist.
func _update_cone() -> void:
	if not is_inside_tree():
		return
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	var lengths := PackedFloat32Array()
	for i in CONE_STEPS + 1:
		var a := lerpf(-VIEW_ANGLE, VIEW_ANGLE, float(i) / CONE_STEPS)
		lengths.append(_clear_length((global_basis * Vector3(sin(a), 0, cos(a))).normalized()))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in CONE_STEPS:
		var a0 := lerpf(-VIEW_ANGLE, VIEW_ANGLE, float(i) / CONE_STEPS)
		var a1 := lerpf(-VIEW_ANGLE, VIEW_ANGLE, float(i + 1) / CONE_STEPS)
		st.set_uv(Vector2(0.0, (lengths[i] + lengths[i + 1]) * 0.5))
		st.add_vertex(Vector3.ZERO)
		st.set_uv(Vector2(1.0, lengths[i + 1]))
		st.add_vertex(Vector3(sin(a1), 0.0, cos(a1)) * lengths[i + 1])
		st.set_uv(Vector2(1.0, lengths[i]))
		st.add_vertex(Vector3(sin(a0), 0.0, cos(a0)) * lengths[i])
	_cone.mesh = st.commit()


func _clear_length(dir: Vector3) -> float:
	var from := global_position + Vector3.UP * 1.2
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * VIEW, 1)
	query.exclude = [get_rid(), _player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return VIEW if hit.is_empty() else maxf(from.distance_to(hit.position), 0.3)


func _sees_player() -> bool:
	var flat := _player.global_position - global_position
	if absf(flat.y) > 2.0:
		return false
	flat.y = 0.0
	var dist := flat.length()
	if dist > VIEW or dist < 0.05:
		return false
	var dir := flat / dist
	return _forward().angle_to(dir) < VIEW_ANGLE and _clear_length(dir) >= dist - 0.4


func _watch(delta: float) -> void:
	var seen := _sees_player()
	# Geschlichen dauert es mehr als dreimal so lange.
	var rate: float = (0.32 if _player.is_sneaking else 1.15) if seen else -0.6
	detection = clampf(detection + rate * delta, 0.0, 1.0)
	_cone_mat.set_shader_parameter("alert", detection)
	_eye_mat.emission_energy_multiplier = lerpf(0.6, 4.0, detection)
	if seen and detection > 0.25:
		GameState.flash_message("Die Augen der Statue glimmen. Schleichen (%s) oder raus aus ihrem Blick!" % GameState.action_label("crouch"), 3.0)
	if detection >= 1.0:
		wake()


func wake(loud := true) -> void:
	if state != State.SLEEP:
		return
	state = State.WALK
	detection = 1.0
	if _cone:
		_look_awake(true)
	if loud:
		_sound(RUMBLE, 0.0, 1.2)
		GameState.unlock_note("stone_guards")
		GameState.flash_event("Der Steinwächter erwacht! Nur Dynamit zerbricht ihn (%s)." % GameState.action_label("dynamite"), 4.0)


# ---------- Gang und Schlag ----------

func _physics_process(delta: float) -> void:
	if state == State.DEAD or _player == null:
		return
	if state == State.SLEEP:
		if _player.is_physics_processing() and _player.global_position.distance_to(global_position) < VIEW + 4.0:
			_watch(delta)
		return
	velocity.x = 0.0
	velocity.z = 0.0
	velocity.y = velocity.y - 18.0 * delta if not is_on_floor() else -0.5
	if not _player.is_physics_processing():
		_play("Idle")
		return
	var to := _player.global_position - global_position
	var high := absf(to.y)
	to.y = 0.0
	var reachable := high < 2.5 and _player.global_position.distance_to(_home) < leash
	match state:
		State.WALK:
			if not reachable:
				state = State.HOME
			elif to.length() < REACH and _facing(to) > 0.8:
				_begin_windup()
			else:
				_walk(to, delta)
		State.HOME:
			var back := _home - global_position
			back.y = 0.0
			if reachable and to.length() < leash * 0.8:
				state = State.WALK
				GameState.unlock_note("stone_guards")
			elif back.length() > 0.4:
				_walk(back, delta)
			else:
				rotation.y = rotate_toward(rotation.y, _home_yaw, delta * 1.5)
				_play("Idle")
		State.WINDUP:
			_time += delta
			_ring.grow(_time / WINDUP)
			_figure.rotation.x = -0.16 * minf(_time / WINDUP * 1.5, 1.0) if _anim == null or not _anim.has_animation("Slam") else 0.0
			if _time >= WINDUP:
				_slam()
		State.RECOVER:
			_time += delta
			_figure.rotation.x = move_toward(_figure.rotation.x, 0.0, delta * 0.6)
			if _time >= RECOVER_TIME:
				state = State.WALK
	move_and_slide()


func _walk(to: Vector3, delta: float) -> void:
	rotation.y = rotate_toward(rotation.y, atan2(to.x, to.z), delta * 1.7)
	var dir := _forward()
	var pace := SPEED * clampf(_facing(to), 0.0, 1.0)
	velocity.x = dir.x * pace
	velocity.z = dir.z * pace
	_step += delta * pace
	if _anim and _anim.has_animation("Walk"):
		_play("Walk", WALK_TEMPO)
	else:
		_figure.rotation.z = sin(_step * 2.6) * 0.07
		_figure.position.y = absf(sin(_step * 2.6)) * 0.08
	if _step > 1.2:
		_step -= 1.2
		if to.length() < 14.0:
			_sound(CLANK, -8.0, 0.5)


func _begin_windup() -> void:
	state = State.WINDUP
	_time = 0.0
	_ring = WarnRing.make(RING)
	add_child(_ring)
	_ring.global_position = global_position + _forward() * 1.7 + Vector3.UP * 0.1
	_play("Slam", SLAM_HIT / WINDUP)
	_sound(RUMBLE, -6.0, 1.5)


func _slam() -> void:
	state = State.RECOVER
	_time = 0.0
	var at := _ring.global_position
	_ring.queue_free()
	_ring = null
	_figure.rotation.x = 0.28 if _anim == null or not _anim.has_animation("Slam") else 0.0
	_sound(CLANK, 4.0, 0.6)
	_shards(at, 12, 2.5)
	var to := _player.global_position - at
	var high := absf(to.y)
	to.y = 0.0
	if to.length() > RING + 0.3 or high > 1.4 or _player.is_dodging() or GameState.try_block(_player, global_position):
		return
	GameState.hurt(_player, "Der Steinwächter schlägt zu!")
	var push := (_player.global_position - global_position) * Vector3(1, 0, 1)
	_player.knockback(push.normalized() * 6.0)


func _forward() -> Vector3:
	return Vector3(sin(global_rotation.y), 0, cos(global_rotation.y))


func _facing(to: Vector3) -> float:
	return _forward().dot(to.normalized()) if to.length() > 0.05 else 1.0


# ---------- Treffer ----------

func kick_hit(_from: Vector3) -> void:
	_bounce()


func spin_hit(_from: Vector3) -> void:
	_bounce()


func _bounce() -> void:
	_sound(CLANK, 0.0, 1.3)
	_shards(global_position + Vector3.UP * 1.4 + _forward() * 0.6, 5, 1.5)
	GameState.flash_event("Das prallt am Stein ab. Hier hilft nur Dynamit (%s)." % GameState.action_label("dynamite"), 2.5)
	wake()


func blast_hit() -> void:
	if state == State.DEAD:
		return
	state = State.DEAD
	if flag_name != "":
		GameState.set_flag(flag_name)
	if _ring:
		_ring.queue_free()
	_cone.hide()
	collision_layer = 0
	for group in ["stone_guard", "kick_target", "spin_target", "blast_victim"]:
		remove_from_group(group)
	_sound(RUMBLE, 4.0, 1.0)
	_figure.hide()
	_shards(global_position + Vector3.UP * 1.4, 46, 5.0)
	_rubble()
	GameState.unlock_note("stone_guards")
	destroyed.emit()


## Ein paar Brocken bleiben liegen (ohne Kollision).
func _rubble() -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.55, 0.5, 0.42)
	var cube := BoxMesh.new()
	for i in 7:
		var node := MeshInstance3D.new()
		node.mesh = cube
		node.material_override = stone
		var a := TAU * i / 7
		node.position = Vector3(cos(a), 0.14, sin(a)) * Vector3(randf_range(0.3, 0.9), 1, randf_range(0.3, 0.9))
		node.rotation = Vector3(randf(), randf() * TAU, randf())
		node.scale = Vector3.ONE * randf_range(0.25, 0.5)
		add_child(node)


func _shards(at: Vector3, amount: int, speed: float) -> void:
	var burst := CPUParticles3D.new()
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * 0.13
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.6, 0.54, 0.45)
	cube.material = mat
	burst.mesh = cube
	burst.one_shot = true
	burst.amount = amount
	burst.lifetime = 1.1
	burst.explosiveness = 1.0
	burst.direction = Vector3.UP
	burst.spread = 75.0
	burst.initial_velocity_min = speed * 0.4
	burst.initial_velocity_max = speed
	burst.angular_velocity_max = 360.0
	burst.scale_amount_min = 0.5
	burst.scale_amount_max = 1.6
	get_parent().add_child(burst)
	burst.global_position = at
	burst.emitting = true
	burst.finished.connect(burst.queue_free)


func _sound(clip: AudioStream, volume: float, pitch: float) -> void:
	_audio.stream = clip
	_audio.volume_db = volume
	_audio.pitch_scale = pitch
	_audio.play()
