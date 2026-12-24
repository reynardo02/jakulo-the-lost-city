extends AnimatableBody3D
## Der Steinjaguar, Endgegner von Level 9. Modell und Bewegungen: assets/props/level9/stone_jaguar.glb
## (Meshy-Modell, Skelett aus tools/blender/rig_stone_jaguar.py). Die Halle (guardian_hall.gd)
## stellt Boden und Säulen, level_9.gd die Szenen und Checkpoints dazwischen.
##
## Phase 1  Ansprung: schleicht um Leo herum, duckt sich, roter Ring, Sprung. Danach kurz
##          benommen, die Goldadern liegen offen: Schlinge. 5 Treffer, mit dem Juwelenauge 3.
## Phase 2  Säulen: springt von Säule zu Säule, wirft Brocken aus der Kuppel und stürzt sich auf
##          Leo, wobei Bodenfelder wegbrechen. Dynamit an die Säule, auf der er sitzt, viermal.
## Phase 3  Nahkampf: angeschlagen, er hinkt. Prankenhiebe und Stampfer mit Ring, danach eine
##          Pause: Tritt (1) und Wirbel (2). Hilft James, treffen auch seine Pfeile (1).
##
## Er bewegt sich ohne Physik: Der Boden ist flach, Löcher meidet er (hall.firm()).

signal phase_done(phase: int)
signal struck(left: int)

enum State { STATUE, STALK, CROUCH, LEAP, STUN, TO_PILLAR, PERCH, FALL, CLOSE_IN, STRIKE, PAUSE, HURT, WAIT }

const MODEL := preload("res://assets/props/level9/stone_jaguar.glb")
const WarnRing := preload("res://scripts/act3/warn_ring.gd")
const Hall := preload("res://scripts/act3/guardian_hall.gd")
const ROAR := preload("res://assets/music/sounds/jaguar_roar.wav")
const GROWL := preload("res://assets/music/sounds/jaguar_growl.wav")
const STONE := preload("res://assets/music/sounds/stone_hit.wav")
const CRACK := preload("res://assets/music/sounds/stone_hit_2.wav")
const SLAM := preload("res://assets/music/sounds/wraith_slam.wav")
const LOOPS := ["Idle", "Walk", "Run", "Limp", "Stunned", "Perch", "Fall"]

const HITS_1 := 5
const HITS_1_EYE := 3
const HITS_2 := 4
const HITS_3 := 11
const RING := 2.5             ## Ring des Ansprungs (m)
const LOCK := 0.22            ## so lange vor dem Absprung folgt der Ring nicht mehr
const CROUCH_TIME := 0.8
const LEAP_TIME := 0.53
const STUN_TIME := 2.7
const PILLAR_TIME := 0.8       ## Sprung auf eine Säule
const PERCH_TIME := 7.5
const ROCK_EVERY := 2.0
const PAUSE_TIME := 2.0
const STRIKE_SPEED := 1.15     ## so viel schneller laufen die Clips der Hiebe, passend zu hit und end
const SWIPE := {"clips": ["SwipeL", "SwipeR"], "hit": 0.75, "ring": 2.0, "ahead": 2.1, "end": 1.17}
const STOMP := {"clips": ["Slam"], "hit": 1.06, "ring": 3.1, "ahead": 1.3, "end": 1.6}
const LIMIT := 10.6           ## Phase 3: so weit von der Mitte geht er zu Fuß (dahinter Löcher)

var hall: Node3D
var level: Node3D
var state := State.STATUE
var phase := 0
var hp := 0
var kick_reach := 1.1
var spin_reach := 1.1
var jumps := 0                ## Sprünge auf Leo in dieser Phase (Phase 2: Felder brechen)
var anim: AnimationPlayer
var _time := 0.0
var _wait := 0.0
var _veins: Array[StandardMaterial3D] = []
var _glow := 0.15
var _glow_to := 0.15
var _light := OmniLight3D.new()
var _ring: Node3D
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _side := 1.0
var _pillar: Node3D
var _last_pillar := -1
var _rock := 0.0
var _attack := {}
var _swing := 0
var _combo := 0
var _landed := false
var _audio := AudioStreamPlayer3D.new()
var _hint_bounce := 0.0
@onready var _player := get_tree().get_first_node_in_group("player") as CharacterBody3D


func _ready() -> void:
	sync_to_physics = false
	for group in ["sling_target", "kick_target", "spin_target"]:
		add_to_group(group)
	var model := MODEL.instantiate() as Node3D
	add_child(model)
	anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	for clip in LOOPS:
		anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var mat := mesh.mesh.surface_get_material(i).duplicate() as StandardMaterial3D
			mesh.set_surface_override_material(i, mat)
			_veins.append(mat)
	for part: Array in [[Vector3(0, 1.05, -0.1), Vector3(0.85, 1.1, 2.1)], [Vector3(0, 1.45, 1.15), Vector3(0.7, 0.8, 0.8)]]:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = part[1]
		shape.shape = box
		shape.position = part[0]
		add_child(shape)
	_light.light_color = Color(1.0, 0.68, 0.25)
	_light.omni_range = 6.0
	_light.position = Vector3(0, 1.4, 0.4)
	add_child(_light)
	_audio.bus = &"Sounds"
	_audio.max_distance = 60.0
	_audio.unit_size = 14.0
	_audio.position.y = 1.5
	add_child(_audio)
	play("Statue")
	glow(0.15, true)


func play(clip: String, blend := 0.2, speed := 1.0) -> void:
	if anim.has_animation(clip):
		anim.play(clip, blend, speed)


## Von vorn, auch wenn der Clip schon läuft.
func replay(clip: String, speed := 1.0) -> void:
	anim.stop(true)
	anim.play(clip, 0.12, speed)


func glow(value: float, now := false) -> void:
	_glow_to = value
	if now:
		_glow = value


func voice(clip: AudioStream, volume := 0.0, pitch := 1.0) -> void:
	_audio.stream = clip
	_audio.volume_db = volume
	_audio.pitch_scale = pitch
	_audio.play()


# ---------- Kampf ----------

func begin(which: int) -> void:
	phase = which
	jumps = 0
	_clear_ring()
	add_to_group("boss_fight")
	match which:
		1:
			hp = max_hits(1)
			_go(State.STALK)
			glow(0.7)
		2:
			hp = HITS_2
			glow(0.9)
			_to_pillar()
		3:
			hp = HITS_3
			glow(0.6)
			_go(State.CLOSE_IN)


static func max_hits(which: int) -> int:
	match which:
		1:
			return HITS_1_EYE if has_eye() else HITS_1
		2:
			return HITS_2
	return HITS_3


## Alle 24 Juwelen: Das Auge zeigt die Adern, drei Treffer reichen.
static func has_eye() -> bool:
	var state := (Engine.get_main_loop() as SceneTree).root.get_node("GameState")
	return state.has_flag("jewel_eye") or state.jewel_count() >= 24


## Für Szenen: steht still, das Level steuert ihn.
func hold(clip := "Idle") -> void:
	_clear_ring()
	_leave_pillar()
	state = State.WAIT
	remove_from_group("boss_fight")
	play(clip)


func _go(next: State) -> void:
	state = next
	_time = 0.0


func _physics_process(delta: float) -> void:
	_glow = lerpf(_glow, _glow_to, 1.0 - exp(-5.0 * delta))
	var pulse := 1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.004)
	for mat in _veins:
		mat.emission_energy_multiplier = _glow * pulse
	_light.light_energy = _glow * 0.9 * pulse
	_hint_bounce = maxf(0.0, _hint_bounce - delta)
	if state in [State.STATUE, State.WAIT] or _player == null:
		return
	if not level.scene_free():
		return
	_time += delta
	var to := (_player.global_position - global_position) * Vector3(1, 0, 1)
	match state:
		State.STALK:
			_stalk(to, delta)
		State.CROUCH:
			_aim(to, delta)
		State.LEAP:
			_fly(delta)
		State.STUN:
			if _time > (STUN_TIME if phase != 2 else 1.5):
				_recover()
		State.TO_PILLAR:
			var k := clampf(_time / PILLAR_TIME, 0.0, 1.0)
			global_position = _from.lerp(_to, k) + Vector3.UP * sin(k * PI) * 3.0
			if k >= 1.0:
				_perch()
		State.PERCH:
			_threaten(to, delta)
		State.FALL:
			var k := clampf(_time / 0.55, 0.0, 1.0)
			global_position = _from.lerp(_to, k * k)
			if k >= 1.0 and not _landed:
				_landed = true
				voice(SLAM, 4.0, 0.7)
				hall.dust(global_position + Vector3.UP * 0.4, 30, 4.0)
				play("Stunned", 0.1)
			if _time > 2.6:
				_after_blast()
		State.CLOSE_IN:
			_close_in(to, delta)
		State.STRIKE:
			_strike(delta)
		State.PAUSE:
			if _time > PAUSE_TIME:
				glow(0.6)
				_go(State.CLOSE_IN)
		State.HURT:
			if _time > 0.55:
				_recover()


func _recover() -> void:
	glow(0.7 if phase == 1 else 0.9 if phase == 2 else 0.6)
	match phase:
		1:
			_go(State.STALK)
			_side = -_side
		2:
			_to_pillar()
		_:
			_go(State.CLOSE_IN)


func forward() -> Vector3:
	return Vector3(sin(global_rotation.y), 0, cos(global_rotation.y))


func _turn(to: Vector3, delta: float, speed: float) -> void:
	if to.length() > 0.05:
		global_rotation.y = rotate_toward(global_rotation.y, atan2(to.x, to.z), delta * speed)


# ---------- Phase 1: Ansprung ----------

## Schleicht im Bogen um Leo herum, bis der Abstand für einen Sprung passt.
func _stalk(to: Vector3, delta: float) -> void:
	var d := to.length()
	var dir := to / maxf(d, 0.01)
	var way := dir.cross(Vector3.UP) * _side
	if d > 9.0:
		way = (way + dir * 1.6).normalized()
	elif d < 5.5:
		way = (way - dir * 1.4).normalized()
	var fast := d > 11.0
	var pace := 6.4 if fast else 3.3
	var next := global_position + way * pace * delta
	var firm: Vector3 = hall.firm(next + way * 1.2)
	if (firm - next - way * 1.2).length() > 0.3:
		_side = -_side
		next = global_position
	global_position = next
	_turn(way.lerp(dir, 0.35), delta, 4.4)
	play("Run" if fast else "Walk", 0.25, 1.4 if fast else 3.0)
	if _time > (1.1 if hp < max_hits(phase) else 1.7) and d < 14.0:
		_crouch()


func _crouch() -> void:
	_go(State.CROUCH)
	replay("Crouch", 1.15)
	voice(GROWL, 4.0, 0.7)
	glow(1.1)
	_ring = WarnRing.make(RING)
	hall.add_child(_ring)
	_to = hall.firm(_player.global_position)
	_ring.global_position = _to + Vector3.UP * 0.08


## Der Ring läuft Leo nach (ein wenig voraus) und bleibt kurz vor dem Absprung stehen.
func _aim(to: Vector3, delta: float) -> void:
	_turn(to, delta, 5.0)
	if _time < CROUCH_TIME - LOCK:
		var lead := _player.global_position + _player.velocity * Vector3(1, 0, 1) * 0.3
		_to = _to.lerp(hall.firm(lead), 1.0 - exp(-9.0 * delta))
		_to.y = Hall.FLOOR
		_ring.global_position = _to + Vector3.UP * 0.08
	_ring.grow(_time / (CROUCH_TIME + LEAP_TIME))
	if _time >= CROUCH_TIME:
		_from = global_position
		_leave_pillar()
		_go(State.LEAP)
		play("Leap", 0.08, 1.15)
		voice(ROAR, 2.0, 0.85)


func _fly(_delta: float) -> void:
	var k := clampf(_time / LEAP_TIME, 0.0, 1.0)
	global_position = _from.lerp(_to, k) + Vector3.UP * sin(k * PI) * (2.2 if _from.y < Hall.FLOOR + 1.0 else 1.0)
	if is_instance_valid(_ring):
		_ring.grow((CROUCH_TIME + _time) / (CROUCH_TIME + LEAP_TIME))
	if k < 1.0:
		return
	global_position = _to
	_clear_ring()
	jumps += 1
	voice(SLAM, 5.0, 0.8)
	level._shake(0.3)
	hall.dust(_to + Vector3.UP * 0.2, 26, 3.4)
	replay("Land")
	anim.queue("Stunned")
	var away := (_player.global_position - _to) * Vector3(1, 0, 1)
	if away.length() < RING + 0.25 and _player.global_position.y < Hall.FLOOR + 1.6 and not _player.is_dodging():
		if not GameState.try_block(_player, global_position + Vector3.UP):
			GameState.hurt(_player, "Der Steinjaguar begräbt dich fast unter sich!")
			_player.knock_down(away.normalized() * 5.0 if away.length() > 0.1 else forward() * 5.0)
		else:
			_player.knockback(away.normalized() * 6.0)
	if phase == 2:
		hall_breaks()
	_go(State.STUN if phase < 3 else State.PAUSE)
	glow(1.5 if phase != 2 else 1.0)
	if phase == 1 and GameState.first_hint("l9_sling"):
		GameState.flash_event("Er ist benommen! Triff die goldenen Adern mit der Schlinge (%s)." % GameState.action_label("sling"), 3.0)


func _clear_ring() -> void:
	if is_instance_valid(_ring):
		_ring.queue_free()
	_ring = null


# Schlinge: nur, solange die Adern offen liegen

func can_be_hit() -> bool:
	return phase == 1 and state == State.STUN


func get_sling_point() -> Vector3:
	return global_position + Vector3.UP * 1.15 + forward() * 0.5


func get_sling_radius() -> float:
	return 1.35 if has_eye() else 1.05


func sling_hit() -> void:
	if can_be_hit():
		_wound(1, get_sling_point())


# ---------- Phase 2: Säulen ----------

func _to_pillar() -> void:
	var next: Node3D = hall.pick_pillar(_player.global_position, _last_pillar)
	if next == null:
		return
	_pillar = next
	_last_pillar = next.number
	_from = global_position
	_to = next.global_position + Vector3.UP * Hall.PILLAR_HIGH
	var way := _to - _from
	global_rotation.y = atan2(way.x, way.z)
	replay("Leap", 0.83)
	voice(GROWL, 2.0, 0.8)
	_go(State.TO_PILLAR)


func _perch() -> void:
	global_position = _to
	_pillar.guest = self
	_go(State.PERCH)
	_rock = 1.0
	play("Perch")
	voice(ROAR, 3.0, 0.9)
	hall.dust(global_position, 12, 2.0)
	if GameState.first_hint("l9_pillar"):
		GameState.flash_event("Spreng ihm die Säule unter den Pfoten weg! Dynamit an ihren Fuß (%s)." % GameState.action_label("dynamite"), 4.0)


func _threaten(to: Vector3, delta: float) -> void:
	_turn(to, delta, 4.0)
	_rock -= delta
	if _rock <= 0.0 and _time < PERCH_TIME - 0.8:
		_rock = ROCK_EVERY
		replay("Roar", 1.2)
		anim.queue("Perch")
		voice(ROAR, 0.0, 1.05)
		hall.falling_rock(_player.global_position + _player.velocity * Vector3(1, 0, 1) * 0.5)
	if _time > PERCH_TIME:
		_crouch()


func _leave_pillar() -> void:
	if is_instance_valid(_pillar):
		_pillar.guest = null


## level_9.gd ruft das, wenn die Säule unter ihm gesprengt ist.
func blasted_off() -> void:
	if state not in [State.PERCH, State.CROUCH]:
		return
	_clear_ring()
	_from = global_position
	_to = hall.firm(Hall.ground(Hall.angle_of(global_position), Hall.R_A - 1.6))
	_landed = false
	_go(State.FALL)
	play("Fall", 0.1)
	voice(ROAR, 5.0, 0.65)
	hp -= 1
	glow(1.4)
	_shatter(18)
	struck.emit(hp)


func _after_blast() -> void:
	if hp <= 0:
		_finish()
	else:
		_to_pillar()


## Nach jedem Sprung auf Leo brechen zwei Felder des äußeren Rings weg.
func hall_breaks() -> void:
	var pairs := [["b2", "b14"], ["b4", "b12"], ["b6", "b10"]]
	if jumps <= pairs.size():
		for id: String in pairs[jumps - 1]:
			hall.drop(id)


# ---------- Phase 3: Nahkampf ----------

func _close_in(to: Vector3, delta: float) -> void:
	var d := to.length()
	# Außerhalb der Mitte trägt der Boden nicht überall: dort nur springen
	if d > 8.0 or Hall.radius_of(global_position) > LIMIT + 0.3 or Hall.radius_of(_player.global_position) > LIMIT + 2.6:
		play("Limp")
		_turn(to, delta, 2.5)
		if _time > 1.1:
			_crouch()
		return
	_turn(to, delta, 3.1)
	if d > 2.9:
		var next := global_position + forward() * 2.9 * delta
		if Hall.radius_of(next) < LIMIT:
			global_position = next
		play("Limp", 0.25, 1.85)
	elif _time > 0.3 and forward().dot(to / maxf(d, 0.01)) > 0.7:
		_begin_strike()


func _begin_strike() -> void:
	_swing += 1
	_attack = STOMP if _swing % 4 == 0 else SWIPE
	_combo = 1 if hp <= HITS_3 / 2 and _attack == SWIPE else 0
	_strike_start()


func _strike_start() -> void:
	_go(State.STRIKE)
	_landed = false
	replay(_attack.clips[_swing % _attack.clips.size()], STRIKE_SPEED)
	voice(GROWL, 2.0, 0.85)
	glow(1.1)
	_clear_ring()
	_ring = WarnRing.make(_attack.ring)
	hall.add_child(_ring)
	_ring.global_position = global_position + forward() * _attack.ahead + Vector3.UP * 0.08


func _strike(delta: float) -> void:
	if not _landed:
		_ring.grow(_time / _attack.hit)
		# In der ersten Hälfte dreht er sich noch mit
		if _time < _attack.hit * 0.45:
			_turn((_player.global_position - global_position) * Vector3(1, 0, 1), delta, 1.9)
			_ring.global_position = global_position + forward() * _attack.ahead + Vector3.UP * 0.08
		if _time >= _attack.hit:
			_landed = true
			_claw(_ring.global_position, _attack.ring)
			_clear_ring()
	if _time >= _attack.end:
		if _combo > 0:
			_combo -= 1
			_swing += 1
			_attack = SWIPE
			_strike_start()
			return
		_pause()


func _claw(at: Vector3, radius: float) -> void:
	voice(STONE, 4.0, 0.7)
	hall.dust(at, 14, 2.6)
	level._shake(0.2)
	var away := (_player.global_position - at) * Vector3(1, 0, 1)
	if away.length() > radius + 0.25 or _player.global_position.y > Hall.FLOOR + 1.4 or _player.is_dodging() or _player.is_knocked_down():
		return
	var push := (_player.global_position - global_position) * Vector3(1, 0, 1)
	if GameState.try_block(_player, global_position):
		_player.knockback(push.normalized() * 4.0)
		return
	GameState.hurt(_player, "Die Pranke des Steinjaguars!")
	_player.knock_down(push.normalized() * 5.0)


## Verschnaufpause: Jetzt wirken Tritt und Wirbel.
func _pause() -> void:
	_go(State.PAUSE)
	play("Stunned")
	glow(1.4)
	if GameState.first_hint("l9_melee"):
		GameState.flash_event("Er ist erschöpft! Tritt zu (%s) oder wirble mit den Pickeln." % GameState.action_label("kick"), 3.0)


func vulnerable() -> bool:
	return phase == 3 and state in [State.PAUSE, State.HURT]


func can_be_kicked() -> bool:
	return is_visible_in_tree() and state not in [State.STATUE, State.WAIT, State.PERCH, State.TO_PILLAR, State.LEAP, State.FALL]


func kick_hit(from: Vector3) -> void:
	_melee(1, from)


func spin_hit(from: Vector3) -> void:
	if can_be_kicked():
		_melee(2, from)


func _melee(points: int, from: Vector3) -> void:
	var at := global_position + Vector3.UP * 1.1 + (from - global_position).normalized() * 0.7
	if vulnerable():
		_wound(points, at)
		return
	voice(CRACK, 0.0, 1.3)
	hall.dust(at, 6, 1.5)
	if _hint_bounce <= 0.0:
		_hint_bounce = 6.0
		GameState.flash_message("Das prallt am Stein ab." if phase < 3 else "Zu früh! Warte, bis er erschöpft ist.", 1.6)


## Pfeil von James (Phase 3): trifft die Adern und bricht ab, was der Jaguar gerade vorhat.
func arrow_hit() -> bool:
	if phase != 3 or hp <= 1 or state in [State.WAIT, State.LEAP]:
		return false
	var rest: bool = vulnerable()
	_clear_ring()
	_wound(1, global_position + Vector3.UP * 1.3)
	if not rest:
		_pause()
	return true


# ---------- Treffer ----------

func _wound(points: int, at: Vector3) -> void:
	hp = maxi(0, hp - points)
	voice(CRACK, 5.0, 0.8)
	_shatter(12 + points * 6, at)
	struck.emit(hp)
	if hp <= 0:
		_finish()
		return
	replay("Hit")
	if phase == 3:
		# Die Pause läuft weiter, er zuckt nur zusammen
		anim.queue("Stunned")
	else:
		glow(0.7)
		_go(State.HURT)


## Steinstücke und Goldsplitter platzen ab.
func _shatter(amount: int, at := Vector3.INF) -> void:
	if at == Vector3.INF:
		at = global_position + Vector3.UP * 1.2
	Hall.burst(hall, at, amount, 4.5, Color(0.2, 0.17, 0.15), 0.2)
	Hall.burst(hall, at, amount / 2, 5.0, Color(1.0, 0.72, 0.25), 0.08)


func _finish() -> void:
	var done := phase
	hold("Stunned")
	phase_done.emit(done)
