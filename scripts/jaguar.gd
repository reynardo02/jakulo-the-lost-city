extends CharacterBody3D
## Jaguar (Level 1). Streift in seinem Revier umher. Kommt der Spieler näher, schleicht er
## auf ihn zu und warnt vor jedem Sprung mit Knurren und einem roten Ring.
## Nur eine während der Warnung begonnene Rolle legt das Sprungziel frühzeitig fest.

signal gave_up

enum State { ROAM, STALK, CROUCH, LEAP, RECOVER, LEAVE }

## Ab dieser Entfernung (m) bemerkt er den Spieler.
@export var notice_radius: float = 32.0
## Maximaler Abstand beim Absprung und maximale horizontale Sprungweite.
@export_range(3.0, 10.0) var pounce_range: float = 6.0
@export var roam_speed: float = 2.5
@export var stalk_speed: float = 10.0
## Warnzeit vor dem Sprung (s): so lange duckt er sich und knurrt.
@export var crouch_time: float = 0.85
## Flugzeit des Sprungs (s).
@export var leap_time: float = 0.42
## Kleine Zugabe hinter dem vorhergesagten Treffpunkt.
@export var overshoot: float = 0.3
@export var recover_time: float = 0.9
@export var hit_radius: float = 1.5
@export var knockback_force: float = 5.0
## Revier: Mittelpunkt (global, y egal) und Radius. Außerhalb jagt er nicht.
@export var territory_center: Vector3 = Vector3.ZERO
@export var territory_radius: float = 18.0
## Wohin er beim Aufgeben läuft (global). Dort verschwindet er.
@export var leave_point: Vector3 = Vector3.ZERO
@export var max_height_diff: float = 2.5
@export var note_id: String = "jaguar"
## Flag, das gesetzt wird, wenn er aufgibt. Ist es schon gesetzt, taucht er nicht mehr auf.
## Mehrere Jaguare in einem Level brauchen je ein eigenes.
@export var cleared_flag: String = "jaguar_evaded"
## Meldung, wenn er flieht.
@export var flee_message: String = "Der Jaguar flieht! Der Weg zum Tempel ist frei."

const GRACE_TIME := 1.2
const REQUIRED_DODGES := 3
const GROWL := preload("res://assets/music/sounds/jaguar_growl.wav")
const ROAR := preload("res://assets/music/sounds/jaguar_roar.wav")

var state: State = State.ROAM
var dodges := 0
var _rolled := false
var _entrance: StaticBody3D
const CELL_SIZE := 0.75
var _grid: AStarGrid2D
var _path := PackedVector2Array()
var _waypoint := 0
var _replan_in := 0.0

var _t := 0.0
var _anim: AnimationPlayer
var _anim_name := ""
var _target := Vector3.ZERO
var _roam_target := Vector3.ZERO
var _roam_wait := 0.0
var _hit_this_leap := false
## Nach dem Aufstehen des Spielers springt er erst nach dieser Schonzeit wieder.
var _grace := 0.0
var _noted := false
var _sound: AudioStreamPlayer3D
var _ring: MeshInstance3D
var _rng := RandomNumberGenerator.new()

@onready var _model: Node3D = $Model
@onready var _gate := get_node_or_null("../Tempelsperre") as StaticBody3D


func _ready() -> void:
	if GameState.has_flag(cleared_flag):
		_open_path()
		queue_free()
		return
	add_to_group("jaguar")
	_rng.seed = hash(name)
	if territory_center == Vector3.ZERO:
		territory_center = global_position
	if leave_point == Vector3.ZERO:
		leave_point = territory_center + Vector3(territory_radius + 10.0, 0, 0)
	_roam_target = global_position
	# Skelett und Animationen aus Blender (tools/blender/rig_jaguar.py).
	_anim = _model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	for loop_name in ["Idle", "Walk"]:
		_anim.get_animation(loop_name).loop_mode = Animation.LOOP_LINEAR
	_anim.play("Idle")
	_sound = AudioStreamPlayer3D.new()
	_sound.unit_size = 8.0
	_sound.volume_db = -12.0
	_sound.max_db = -8.0
	add_child(_sound)
	_ring = _make_ring()


func _physics_process(delta: float) -> void:
	if global_position.y < -20.0:
		# Ein Sturz darf den Weg zum Tempel nicht dauerhaft blockieren.
		global_position = territory_center + Vector3.UP
		velocity = Vector3.ZERO
		_set_state(State.STALK)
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
		if _gate and not _entrance:
			# Erst hinter dem Spieler schließen. Der Checkpoint bleibt außerhalb.
			_entrance = _gate.duplicate() as StaticBody3D
			_entrance.name = "Eingangssperre"
			_entrance.position.x = territory_center.x - territory_radius - 3.0
			get_parent().add_child(_entrance)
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


func _stalk(delta: float, player: CharacterBody3D) -> void:
	if player == null or not _can_hunt(player):
		_set_state(State.ROAM)
		return
	var flat := _flat_to(player)
	var distance := flat.length()
	var dir := flat / maxf(distance, 0.01)
	if player.has_method("is_knocked_down") and player.is_knocked_down():
		# Liegt der Spieler am Boden, wartet er, bis er wieder steht, und gibt ihm dann
		# noch einen Moment Vorsprung.
		_grace = GRACE_TIME
		_halt()
		_face(dir)
		return
	_grace = maxf(0.0, _grace - get_physics_process_delta_time())
	if _grace > 0.0:
		_halt()
		_face(dir)
		return
	# Erst nah genug heranlaufen. Etwas Spielraum verhindert, dass die
	# Warnung an der Reichweitengrenze ständig neu startet.
	if distance <= pounce_range * 0.65 and _sees(player) and is_on_floor():
		_face(dir)
		_halt()
		_rolled = false
		var roll := player.get_node("Rolle")
		if not roll.is_connected("rolled", _on_roll):
			roll.connect("rolled", _on_roll)
		_target = player.global_position
		_set_state(State.CROUCH)
		_show_ring(_target)
		GameState.flash_event(_warn_text(), crouch_time)
		_play(GROWL, 1.0)
		return
	_walk(_chase_direction(player, flat, delta), stalk_speed)


## Auf der ebenen Lichtung sind alle Hindernisse statisch. Ihre echte
## Kollisionsform einmal mit etwas Platz für den Körper des Jaguars abtasten.
func _build_grid(player: CharacterBody3D) -> void:
	_grid = AStarGrid2D.new()
	var half := Vector2i(ceil(territory_radius / CELL_SIZE), ceil((territory_radius + 4.0) / CELL_SIZE))
	_grid.region = Rect2i(Vector2i.ZERO, half * 2 + Vector2i.ONE)
	_grid.cell_size = Vector2.ONE * CELL_SIZE
	_grid.offset = Vector2(territory_center.x, territory_center.z) - Vector2(half) * CELL_SIZE
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = ($Shape.shape as BoxShape3D).size + Vector3(0.55, 0.0, 0.55)
	query.shape = box
	query.collision_mask = collision_mask
	query.exclude = [get_rid(), player.get_rid()]
	var space := get_world_3d().direct_space_state
	for y in _grid.region.size.y:
		for x in _grid.region.size.x:
			var cell := Vector2i(x, y)
			var p := _grid.get_point_position(cell)
			query.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, territory_center.y + $Shape.position.y, p.y))
			if not space.intersect_shape(query, 1).is_empty():
				_grid.set_point_solid(cell)


## Direkt an Wurzeln kann die gerundete Position in einem gesperrten Feld liegen.
func _nearest_cell(pos: Vector3) -> Vector2i:
	var point := Vector2(pos.x, pos.z)
	var cell := Vector2i(((point - _grid.offset) / CELL_SIZE).round())
	var best := cell
	var distance := INF
	for y in range(cell.y - 3, cell.y + 4):
		for x in range(cell.x - 3, cell.x + 4):
			var id := Vector2i(x, y)
			if not _grid.region.has_point(id) or _grid.is_point_solid(id):
				continue
			var d := point.distance_squared_to(_grid.get_point_position(id))
			if d < distance:
				best = id
				distance = d
	return best


func _chase_direction(player: CharacterBody3D, flat: Vector3, delta: float) -> Vector3:
	if not _grid:
		_build_grid(player)
	_replan_in -= delta
	if _replan_in <= 0.0:
		_path = _grid.get_point_path(_nearest_cell(global_position), _nearest_cell(player.global_position))
		_waypoint = 1
		_replan_in = 0.25
	# Die gepolsterten Zellen halten die Laufbahn von Wurzeln und Stämmen frei.
	var here := Vector2(global_position.x, global_position.z)
	while _waypoint < _path.size():
		var step := _path[_waypoint] - here
		if step.length() < 0.22:
			_waypoint += 1
			continue
		return Vector3(step.x, 0, step.y).normalized()
	return flat.normalized()


func _on_roll() -> void:
	# Im Nahkampf kann die Rolle im ersten Physikschritt nach dem Absprung
	# starten. Bis zum ersten Kontakt zählt sie für denselben Angriff.
	if state == State.CROUCH or (state == State.LEAP and not _hit_this_leap and _t < leap_time):
		_rolled = true


func _crouch_phase(delta: float, player: CharacterBody3D) -> void:
	if player == null or not _can_hunt(player):
		_set_state(State.ROAM)
		return
	var flat := _flat_to(player)
	if flat.length() > pounce_range or not _sees(player):
		_set_state(State.STALK)
		return
	# Während der Warnung aufschließen, damit auch ein Sprint nur zu
	# einem kurzen Sprung führt. Eine Rolle fixiert den anvisierten Punkt.
	var gap := flat.length() - pounce_range * (0.90 if _rolled else 0.35)
	if gap > 0.0:
		_walk(flat.normalized(), minf(stalk_speed, gap / delta))
	else:
		_halt()
	if not _rolled:
		var motion := Vector3(player.velocity.x, 0.0, player.velocity.z)
		_target = global_position + (flat + motion.limit_length(8.0) * leap_time).limit_length(pounce_range)
	var dir := _target - global_position
	dir.y = 0.0
	if dir.length() > 0.05:
		_face(dir.normalized())
	_show_ring(_landing_point())
	if _t >= crouch_time:
		if not is_on_floor():
			_set_state(State.STALK)
			return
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


func _leap(delta: float, player: CharacterBody3D) -> void:
	velocity.y += get_gravity().y * delta
	if player != null and not _rolled and not _hit_this_leap:
		var to := player.global_position - global_position
		# Bei einer Wende noch begrenzt nachsteuern. Eine rechtzeitige Rolle
		# entzieht dem Jaguar das Ziel für den gesamten Sprung.
		var remaining := leap_time - _t
		if remaining > 0.08:
			var intercept := Vector2(to.x, to.z) / remaining + Vector2(player.velocity.x, player.velocity.z)
			var speed := Vector2(velocity.x, velocity.z).move_toward(intercept.limit_length(pounce_range / leap_time), 75.0 * delta)
			velocity.x = speed.x
			velocity.z = speed.y
		if Vector2(to.x, to.z).length() <= hit_radius and absf(to.y) < 1.6:
			_hit_this_leap = true
			if not (player.has_method("is_dodging") and player.is_dodging()):
				_strike(player)
	# Auch beim Landen auf tieferem Boden endet der Vortrieb nach der Flugzeit.
	var last_step := clampf((leap_time - _t) / delta, 0.0, 1.0)
	velocity.x *= last_step
	velocity.z *= last_step
	if (_t > 0.15 and is_on_floor()) or _t > leap_time * 2.5:
		_halt()
		if _rolled:
			_dodged()
		_set_state(State.RECOVER)


# Was Ausweichen bedeutet, überschreibt der Panther (scripts/act3/panther.gd): Den muss man treten.
func _warn_text() -> String:
	return "Jetzt rollen!  %s   ·   %d/%d" % [GameState.action_label("dodge"), dodges, REQUIRED_DODGES]


func _dodged() -> void:
	dodges += 1
	GameState.flash_event("Ausgewichen!  %d/%d" % [dodges, REQUIRED_DODGES], recover_time)


func _is_beaten() -> bool:
	return dodges >= REQUIRED_DODGES


func _recover(_delta: float, _player: Node3D) -> void:
	_halt()
	if _t < recover_time:
		return
	if _is_beaten():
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
	GameState.set_flag(cleared_flag)
	_open_path()
	GameState.flash_event(flee_message, 2.0)
	gave_up.emit()


func _open_path() -> void:
	if _gate:
		_gate.queue_free()
	if _entrance:
		_entrance.queue_free()
	var hint := get_node_or_null("../HinweisJaguar")
	if hint:
		hint.queue_free()


# ---------- Hilfen ----------

func _set_state(next: State) -> void:
	state = next
	_replan_in = 0.0
	_t = 0.0
	if next != State.CROUCH:
		_hide_ring()


func _can_hunt(player: Node3D) -> bool:
	var to := player.global_position - global_position
	if absf(to.y) > max_height_diff:
		return false
	if _entrance:
		return true
	if Vector2(to.x, to.z).length() > notice_radius:
		return false
	var home := player.global_position - territory_center
	# Die rechteckige Lichtung umfasst auch die Ecken und den Tempelausgang.
	return absf(home.x) <= territory_radius and absf(home.z) <= territory_radius + 4.0


func _landing_point() -> Vector3:
	var flat := _target - global_position
	flat.y = 0.0
	var dist := flat.length()
	var dir := flat / maxf(dist, 0.01) if dist > 0.01 else _forward()
	return global_position + dir * minf(dist + overshoot, pounce_range)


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
	push *= knockback_force
	if player.has_method("knock_down"):
		if not player.knock_down(push):
			return  # liegt schon
	elif player.has_method("stagger"):
		player.stagger(push, 0.5)
	GameState.hurt(player, "Der Jaguar wirft dich um!")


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

func _animate(_delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	var next := "Idle"
	var blend := 0.25
	match state:
		State.ROAM, State.STALK, State.LEAVE, State.CROUCH:
			if speed > 0.1:
				next = "Walk"
				# Walk ist für 1,6 m/s gemacht: schneller laufen = schneller abspielen.
				_anim.speed_scale = clampf(speed / 1.6, 0.6, 3.0)
			elif state == State.CROUCH:
				next = "Crouch"
				blend = 0.15
		State.LEAP:
			next = "Leap"
			blend = 0.08
		State.RECOVER:
			next = "Recover"
			blend = 0.1
	if next != "Walk":
		_anim.speed_scale = 1.0
	if next != _anim_name:
		_anim_name = next
		_anim.play(next, blend)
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
	_ring.global_position = Vector3(at.x, at.y + 0.2, at.z)   # über den Grasspitzen der Lichtung
	var s := 1.0 + 0.08 * sin(_t * 18.0)
	_ring.scale = Vector3(s, 0.15, s)


func _hide_ring() -> void:
	if _ring != null:
		_ring.visible = false
