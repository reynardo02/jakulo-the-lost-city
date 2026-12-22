extends AnimatableBody3D
## Wache im Dorf der Ureinwohner.
## Sieht in einem Sichtkegel nach vorn (+Z der Szene) und hört einen Spieler, der in ihrer
## Nähe nicht schleicht. Solange sie den Spieler wahrnimmt, steigt ihre Entdeckungsanzeige;
## ist sie voll, verfolgt sie ihn. Erst bei Sichtkontakt in Greifnähe wird er gefangen.
## Wer geduckt im hohen Gras steckt (Player.is_hidden()), wird nur aus nächster Nähe bemerkt.
##
## Steht fest oder patrouilliert zwischen ihrem Startpunkt und Start + `patrol_offset`.
##
## Häuser und andere feste Hindernisse (Physik-Ebene 1) verdecken die Sicht; der Sichtkegel am
## Boden endet deshalb an ihnen. Hören allein reicht nicht für eine Verfolgung: dann kommt die
## Wache nur nachsehen. Hat sie den Spieler entdeckt, rennt sie los, ruft „Da ist er!“ und
## alarmiert die Wachen in `alarm_radius`, die zur gemeldeten Stelle laufen. Verliert sie ihn
## hinter einer Ecke, läuft sie dorthin, wohin er unterwegs war, und weicht Hindernissen aus.

@export_group("Wahrnehmung")
@export var view_distance: float = 13.5       ## Reichweite des Sichtkegels in Metern
@export var view_angle: float = 40.0          ## halber Öffnungswinkel des Sichtkegels in Grad
@export var hear_radius: float = 3.5          ## so nah hört sie einen Spieler, der nicht schleicht
@export var touch_radius: float = 1.3         ## so nah bemerkt sie jeden, auch versteckt und von hinten
@export var detect_time_near: float = 0.4     ## Sekunden bis zur Entdeckung direkt vor der Wache
@export var detect_time_far: float = 1.6      ## ... und am Rand der Sichtweite
@export var sneak_factor: float = 0.7         ## Schleichen bremst die Anzeige auf diesen Anteil
@export var forget_time: float = 2.0          ## Sekunden, bis eine volle Anzeige wieder leer ist
@export var costs_life: bool = false          ## an = Entdeckung kostet ein Leben wie jeder andere Tod
@export var note_id: String = "natives"       ## Notiz im Buch, sobald der Spieler der Wache nahe kommt
@export var show_view_cone: bool = true
@export var search_duration: float = 4.0
@export var chase_speed: float = 5.4          ## Rennen bei Verfolgung (Spieler: gehen 5, sprinten 7,75)
@export var pursuit_radius: float = 16.0      ## so weit entfernt sie sich höchstens von ihrem Posten
@export var alarm_radius: float = 22.0        ## so weit hören andere Wachen den Alarmruf
@export var heard_max_detection: float = 0.6  ## nur gehört, nicht gesehen: Anzeige steigt höchstens so weit

enum Awareness { PATROL, INVESTIGATE, CHASE, SEARCH, RETURN }
var awareness := Awareness.PATROL
var _last_known := Vector3.ZERO
var _search_left := 0.0
var _sees_player := false
var _heard_until := 0
var _hurry := false          # rennt (Verfolgung, Alarm, letzte bekannte Stelle)
var _alarm_cooldown := 0.0   # nicht bei jedem Frame neu alarmieren
var _share_left := 0.0       # Takt, in dem sie anderen Wachen die Position weitergibt
var _shout: Label3D
var _shout_left := 0.0
var _whistle: AudioStreamPlayer3D
var _cone_left := 0.0
var _detour_sign := 1.0      # auf welcher Seite sie zuletzt an einem Hindernis vorbeiging
var _stuck_left := 0.0       # Zeit, bis sie aufgibt, wenn sie dem Ziel nicht näher kommt
var _best_distance := INF
var _stuck_target := Vector3.ZERO
var _path := PackedVector3Array()   # Wegpunkte um Häuser herum (scripts/guard_paths.gd)
var _path_target := Vector3.INF
var _path_age := 0.0

const PATHS := preload("res://scripts/guard_paths.gd")

@export_group("Patrouille")
@export var patrol_offset: Vector3 = Vector3.ZERO  ## Ziel der Patrouille relativ zum Start (0 = steht fest)
@export var patrol_speed: float = 1.6
@export var patrol_pause: float = 1.5         ## Wartezeit an beiden Enden
@export var turn_speed: float = 3.0           ## rad/s beim Umdrehen
@export var look_sweep: float = 0.0           ## feste Wache: schwenkt den Blick um so viele Grad hin und her
@export var look_sweep_time: float = 6.0      ## Dauer eines ganzen Schwenks

@export_group("Animation")
@export var walk_animation: StringName = &"Walk"
@export var idle_animation: StringName = &"Idle"

const EYE_HEIGHT := 1.5

@onready var _model: Node3D = $Model
@onready var _mark: Label3D = $Mark

var detection := 0.0   # 0 .. 1

var _anim: AnimationPlayer
var _cone: MeshInstance3D
var _cone_material: ShaderMaterial
var _player: Node3D
var _start := Vector3.ZERO
var _base_yaw := 0.0
var _to_end := true
var _pause_left := 0.0
var _time := 0.0
var _caught := false


func _ready() -> void:
	add_to_group("guards")
	_start = global_position
	_base_yaw = rotation.y
	for p in _model.find_children("*", "AnimationPlayer", true, false):
		_anim = p
		break
	for animation in [walk_animation, idle_animation]:
		if _anim and _anim.has_animation(animation):
			_anim.get_animation(animation).loop_mode = Animation.LOOP_LINEAR
	_build_cone()
	_build_shout()
	_play(idle_animation)
	# Wegekarte gleich beim Laden bauen, nicht erst beim ersten Alarm (sonst ruckelt es kurz)
	(func() -> void:
		if is_inside_tree():
			PATHS.for_guard(self)).call_deferred()


func _exit_tree() -> void:
	GameState.report_detection(self, 0.0)


func _physics_process(delta: float) -> void:
	if _caught:
		return
	_time += delta
	_alarm_cooldown = maxf(_alarm_cooldown - delta, 0.0)
	if _shout_left > 0.0:
		_shout_left -= delta
		_shout.visible = _shout_left > 0.0
	_cone_left -= delta
	if _cone_left <= 0.0 and _cone.visible:
		_cone_left = 0.1
		_update_cone()
	_perceive(delta)
	if not _caught:
		_move(delta)


# ---------- Bewegung ----------

func _move(delta: float) -> void:
	if awareness != Awareness.PATROL:
		_alert_move(delta)
		return
	if patrol_offset.length_squared() < 0.01:
		if look_sweep > 0.0:
			rotation.y = _base_yaw + deg_to_rad(look_sweep) * sin(_time * TAU / look_sweep_time)
		return
	if _pause_left > 0.0:
		_pause_left -= delta
		_play(idle_animation)
		return
	var target := _start + patrol_offset if _to_end else _start
	var to_target := target - global_position
	to_target.y = 0.0
	if to_target.length() < 0.1:
		_to_end = not _to_end
		_pause_left = patrol_pause
		return
	# erst in Laufrichtung drehen, dann gehen
	var want_yaw := atan2(to_target.x, to_target.z)
	rotation.y = rotate_toward(rotation.y, want_yaw, turn_speed * delta)
	if absf(angle_difference(rotation.y, want_yaw)) > 0.3:
		_play(idle_animation)
		return
	_safe_step(to_target.normalized() * minf(patrol_speed * delta, to_target.length()))
	_play(walk_animation)


func _play(animation: StringName, speed_scale: float = 1.0) -> void:
	if not _anim:
		return
	_anim.speed_scale = speed_scale
	if _anim.has_animation(animation) and _anim.current_animation != animation:
		_anim.play(animation, 0.25)


# ---------- Wahrnehmung ----------

func _perceive(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
	var noticed := 0.0   # Anstieg pro Sekunde
	_sees_player = false
	if is_instance_valid(_player) and _player.is_physics_processing():
		noticed = _notice_rate()
	else:
		return
	if noticed > 0.0:
		# nur gehört: die Anzeige steigt nicht bis zur Verfolgung
		var cap := 1.0 if _sees_player else maxf(detection, heard_max_detection)
		detection = minf(detection + noticed * delta, cap)
	else:
		detection = maxf(detection - delta / forget_time, 0.0)
	if _sees_player:
		_last_known = _player.global_position
		_search_left = search_duration
		if detection >= 1.0:
			if awareness != Awareness.CHASE:
				_spotted()
			awareness = Awareness.CHASE
			_hurry = true
			_share_left -= delta
			if _share_left <= 0.0:
				_share_left = 0.5
				_raise_alarm(false)
		elif detection > 0.2 and awareness != Awareness.CHASE:
			awareness = Awareness.INVESTIGATE
	elif awareness == Awareness.CHASE:
		# hinter einer Ecke verloren: dorthin laufen, wohin er unterwegs war
		awareness = Awareness.INVESTIGATE
		_last_known = _predicted_position()
	GameState.report_detection(self, detection)
	_update_signs()
	if detection >= 0.7 and global_position.distance_to(_player.global_position) <= touch_radius and _has_line_of_sight(_player.get("is_sneaking") == true):
		_caught = true
		_mark.text = "!"
		_play(idle_animation)
		GameState.player_caught(_player, costs_life)


## Wie schnell die Anzeige gerade steigt (0 = Spieler wird nicht wahrgenommen).
func _notice_rate() -> float:
	var to_player := _player.global_position - global_position
	var flat := Vector3(to_player.x, 0.0, to_player.z)
	var dist := flat.length()
	if dist < view_distance + 4.0:
		GameState.unlock_note(note_id)
	var sneaking: bool = _player.get("is_sneaking") == true
	var hidden: bool = _player.has_method("is_hidden") and _player.is_hidden()
	if dist <= touch_radius:
		if _has_line_of_sight(sneaking) and absf(to_player.y) < 2.0:
			_sees_player = true
			return 1.0 / detect_time_near
	if hidden:
		return 0.0
	var rate := 0.0
	if dist <= view_distance and dist > 0.01:
		var angle := rad_to_deg(global_basis.z.normalized().angle_to(flat.normalized()))
		if angle <= view_angle and _has_line_of_sight(sneaking):
			_sees_player = true
			rate = 1.0 / lerpf(detect_time_near, detect_time_far, dist / view_distance)
			if sneaking:
				rate *= sneak_factor
	if Time.get_ticks_msec() < _heard_until:
		rate = maxf(rate, 1.0 / lerpf(detect_time_near, detect_time_far, 0.5))
	return rate

func hear_noise(origin: Vector3, radius: float) -> void:
	if _caught or global_position.distance_to(origin) > radius * hear_radius / 5.0:
		return
	if awareness == Awareness.CHASE:
		return
	_last_known = origin
	_heard_until = Time.get_ticks_msec() + 450
	_search_left = search_duration
	awareness = Awareness.INVESTIGATE


# ---------- Verständigung ----------

## Erste Entdeckung: rufen und die anderen Wachen holen.
func _spotted() -> void:
	_shout.text = "Da ist er!"
	_shout_left = 1.6
	_shout.visible = true
	if _whistle:
		_whistle.play()
	_raise_alarm(true)


## Gibt die Position des Spielers an die Wachen in Rufweite weiter.
func _raise_alarm(first: bool) -> void:
	if first and _alarm_cooldown > 0.0:
		return
	if first:
		_alarm_cooldown = 3.0
	for other in get_tree().get_nodes_in_group("guards"):
		if other == self or not other.has_method("hear_alarm"):
			continue
		if global_position.distance_to(other.global_position) <= alarm_radius:
			other.hear_alarm(_last_known, first)


## Eine andere Wache meldet den Spieler bei `where`: hinrennen und dort suchen.
func hear_alarm(where: Vector3, first: bool) -> void:
	if _caught or awareness == Awareness.CHASE:
		return
	_last_known = where
	_search_left = search_duration
	_hurry = true
	awareness = Awareness.INVESTIGATE
	detection = maxf(detection, 0.45)
	if first:
		_shout.text = "!"
		_shout_left = 0.9
		_shout.visible = true


## Wo der Spieler gleich sein wird: ein Stück in seiner Laufrichtung.
func _predicted_position() -> Vector3:
	var pos := _player.global_position
	var vel = _player.get("velocity")
	if vel is Vector3:
		var flat := Vector3(vel.x, 0.0, vel.z)
		pos += flat.limit_length(6.0) * 0.8
	return pos

func _safe_step(motion: Vector3) -> bool:
	# Do not walk through huts or step into water/pits while investigating.
	if test_move(global_transform, motion):
		return false
	var ahead := global_position + motion.normalized() * 0.65
	var query := PhysicsRayQueryParameters3D.create(ahead + Vector3.UP * 0.5, ahead + Vector3.DOWN * 0.8, 1)
	query.exclude = [get_rid()]
	if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return false
	global_position += motion
	return true

func _alert_move(delta: float) -> void:
	if awareness == Awareness.SEARCH:
		_search_left -= delta
		rotation.y += sin(_time * 1.8) * delta
		_play(idle_animation)
		if _search_left <= 0.0:
			awareness = Awareness.RETURN
		return
	var patrol_end := _start + patrol_offset
	var nearest := Geometry3D.get_closest_point_to_segment(global_position, _start, patrol_end) if patrol_offset.length_squared() > 0.01 else _start
	if global_position.distance_to(nearest) > pursuit_radius:
		awareness = Awareness.RETURN
		_hurry = false
	var target := _start if awareness == Awareness.RETURN else _last_known
	var offset := target - global_position
	offset.y = 0.0
	if offset.length() < 0.5:
		if awareness == Awareness.RETURN:
			awareness = Awareness.PATROL
			rotation.y = _base_yaw
		else:
			awareness = Awareness.SEARCH
			_search_left = search_duration
		_hurry = false
		_play(idle_animation)
		return
	var speed := chase_speed if _hurry and awareness != Awareness.RETURN else patrol_speed
	var step := minf(offset.length(), speed * delta)
	var dir := _free_direction(_path_direction(target, delta), step)
	# kommt sie einem festen Ziel nicht näher (zwischen zwei Häusern eingeklemmt), sucht sie hier
	if target.distance_to(_stuck_target) > 1.0 or awareness == Awareness.CHASE:
		_stuck_target = target
		_best_distance = INF
	if offset.length() < _best_distance - 0.3:
		_best_distance = offset.length()
		_stuck_left = 2.0
	else:
		_stuck_left -= delta
	if _stuck_left <= 0.0:
		dir = Vector3.ZERO
	if dir != Vector3.ZERO:
		rotation.y = rotate_toward(rotation.y, atan2(dir.x, dir.z), turn_speed * 2.0 * delta)
		_safe_step(dir * step)
		_play(walk_animation, speed / patrol_speed)
	else:
		_play(idle_animation)
		_best_distance = INF
		_stuck_left = 2.0
		if awareness != Awareness.RETURN:
			awareness = Awareness.SEARCH
			_search_left = search_duration
		elif dir == Vector3.ZERO:
			# auf dem Rückweg festgefahren: zurück auf den Posten
			global_position = _start
			awareness = Awareness.PATROL
			rotation.y = _base_yaw


## Richtung zum nächsten Wegpunkt auf dem Weg um die Häuser herum zum Ziel.
func _path_direction(target: Vector3, delta: float) -> Vector3:
	var direct := target - global_position
	direct.y = 0.0
	_path_age += delta
	if target.distance_to(_path_target) > 1.0 or _path_age > 0.6:
		_path_target = target
		_path_age = 0.0
		_path = PackedVector3Array()
		if not _clear_walk(target):
			_path = PATHS.for_guard(self).path(global_position, target)
	while _path.size() > 1 and Vector2(_path[0].x - global_position.x, _path[0].z - global_position.z).length() < 0.45:
		_path.remove_at(0)
	if _path.size() > 1:
		var to_point := _path[0] - global_position
		to_point.y = 0.0
		if to_point.length() > 0.05:
			return to_point.normalized()
	return direct.normalized()


## Kann sie geradeaus zum Ziel gehen, ohne an etwas hängen zu bleiben?
func _clear_walk(target: Vector3) -> bool:
	var motion := target - global_position
	motion.y = 0.0
	return not test_move(global_transform, motion)


## Richtung zum Ziel oder, wenn dort ein Haus steht, die nächste freie Richtung daneben.
func _free_direction(want: Vector3, step: float) -> Vector3:
	var probe := maxf(step, 0.6)
	for angle in [0.0, 0.6, -0.6, 1.1, -1.1, 1.6, -1.6, 2.1, -2.1]:
		var dir := want.rotated(Vector3.UP, angle * _detour_sign)
		if not test_move(global_transform, dir * probe):
			var ahead := global_position + dir * 0.65
			var query := PhysicsRayQueryParameters3D.create(ahead + Vector3.UP * 0.5, ahead + Vector3.DOWN * 0.8, 1)
			query.exclude = [get_rid()]
			if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
				if angle < 0.0:
					_detour_sign = -_detour_sign
				return dir
	return Vector3.ZERO


func _has_line_of_sight(sneaking: bool) -> bool:
	var from := global_position + Vector3.UP * EYE_HEIGHT
	var to := _player.global_position + Vector3.UP * (0.7 if sneaking else 1.2)
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	var exclude: Array[RID] = [get_rid()]
	if _player is CollisionObject3D:
		exclude.append((_player as CollisionObject3D).get_rid())
	query.exclude = exclude
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


# ---------- Anzeige ----------

func _update_signs() -> void:
	_mark.visible = (detection > 0.05 or awareness in [Awareness.SEARCH, Awareness.CHASE]) and _shout_left <= 0.0
	_mark.text = "!" if awareness == Awareness.CHASE else "?"
	_mark.modulate = Color(1.0, 0.9, 0.2).lerp(Color(1.0, 0.15, 0.1), detection)
	_cone_material.set_shader_parameter("alert", detection)


const CONE_STEPS := 48
const CONE_HEIGHT := 0.45   # über den Grashalmen, sonst verschwindet er darin
const SIGHT_RAY_HEIGHT := 1.2

## Sichtkegel als flacher Fächer knapp über dem Boden. Er endet an Häusern und anderen
## Hindernissen (_update_cone), damit man sieht, wo man sicher ist.
func _build_cone() -> void:
	var half := deg_to_rad(view_angle)
	_cone_material = ShaderMaterial.new()
	_cone_material.shader = preload("res://assets/village/guard_cone.gdshader")
	_cone_material.set_shader_parameter("radius", view_distance)
	_cone_material.set_shader_parameter("edge_normal", Vector2(-cos(half), sin(half)))
	_cone = MeshInstance3D.new()
	_cone.mesh = ArrayMesh.new()
	_cone.material_override = _cone_material
	_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cone.position.y = CONE_HEIGHT
	add_child(_cone)
	_cone.visible = show_view_cone
	_update_cone.call_deferred()


func _update_cone() -> void:
	if not is_inside_tree():
		return
	var half := deg_to_rad(view_angle)
	var space := get_world_3d().direct_space_state
	var origin := global_position + Vector3.UP * SIGHT_RAY_HEIGHT
	var lengths := PackedFloat32Array()
	var exclude: Array[RID] = [get_rid()]
	if is_instance_valid(_player) and _player is CollisionObject3D:
		exclude.append((_player as CollisionObject3D).get_rid())
	for i in CONE_STEPS + 1:
		var a := lerpf(-half, half, float(i) / CONE_STEPS)
		var local := Vector3(sin(a), 0.0, cos(a))
		var dir := (global_basis * local).normalized()
		dir.y = 0.0
		var query := PhysicsRayQueryParameters3D.create(origin, origin + dir.normalized() * view_distance, 1)
		query.exclude = exclude
		var hit := space.intersect_ray(query)
		lengths.append(view_distance if hit.is_empty() else maxf(origin.distance_to(hit.position), 0.3))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in CONE_STEPS:
		var a0 := lerpf(-half, half, float(i) / CONE_STEPS)
		var a1 := lerpf(-half, half, float(i + 1) / CONE_STEPS)
		var l0 := lengths[i]
		var l1 := lengths[i + 1]
		# UV: x = Anteil bis zum Ende des Strahls, y = Länge des Strahls (für den Rand im Shader)
		st.set_uv(Vector2(0.0, (l0 + l1) * 0.5))
		st.add_vertex(Vector3.ZERO)
		st.set_uv(Vector2(1.0, l1))
		st.add_vertex(Vector3(sin(a1), 0.0, cos(a1)) * l1)
		st.set_uv(Vector2(1.0, l0))
		st.add_vertex(Vector3(sin(a0), 0.0, cos(a0)) * l0)
	var mesh := _cone.mesh as ArrayMesh
	mesh.clear_surfaces()
	st.commit(mesh)


func _build_shout() -> void:
	_shout = Label3D.new()
	_shout.position = Vector3(0.0, 2.75, 0.0)
	_shout.pixel_size = 0.006
	_shout.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_shout.no_depth_test = true
	_shout.font_size = 72
	_shout.outline_size = 18
	_shout.modulate = Color(1.0, 0.2, 0.1)
	_shout.visible = false
	add_child(_shout)
	_whistle = AudioStreamPlayer3D.new()
	_whistle.stream = _make_whistle()
	_whistle.max_distance = 45.0
	_whistle.unit_size = 8.0
	_whistle.position.y = 1.6
	add_child(_whistle)


## Zwei kurze Pfiffe, zur Laufzeit erzeugt (kein Audio in LFS nötig).
static var _whistle_stream: AudioStreamWAV
static func _make_whistle() -> AudioStreamWAV:
	if _whistle_stream:
		return _whistle_stream
	var rate := 22050
	var data := PackedByteArray()
	var total := int(rate * 0.62)
	data.resize(total * 2)
	var phase := 0.0
	for i in total:
		var t := float(i) / rate
		var in_first := t < 0.22
		var in_second := t > 0.3
		var local := t if in_first else t - 0.3
		var length := 0.22 if in_first else 0.32
		var amp := 0.0
		var freq := 2100.0
		if in_first or in_second:
			amp = minf(local / 0.02, 1.0) * minf((length - local) / 0.04, 1.0)
			freq = 1900.0 + 500.0 * local / length if in_first else 2400.0 - 300.0 * local / length
		freq += 35.0 * sin(TAU * 28.0 * t)   # Triller wie eine Pfeife
		phase += TAU * freq / rate
		var v := sin(phase) * 0.8 + sin(phase * 2.0) * 0.12
		data.encode_s16(i * 2, int(clampf(v * amp * 0.55, -1.0, 1.0) * 32767.0))
	_whistle_stream = AudioStreamWAV.new()
	_whistle_stream.format = AudioStreamWAV.FORMAT_16_BITS
	_whistle_stream.mix_rate = rate
	_whistle_stream.data = data
	return _whistle_stream
