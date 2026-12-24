extends "res://scripts/act2/james_npc.gd"
## James in Level 9: Figur für die Szenen, Helfer in der dritten Jaguarphase (shoot_at) und am Ende
## selbst der Gegner (begin). Kampf: Er zieht den Bogen, zielt (rote Linie) und schießt. Schild
## oder Rolle halten den Pfeil auf. Nach ein paar Schüssen ringt er kurz nach Luft: Dann trifft der
## Tritt. Jeder Treffer treibt ihn auf ein anderes Feld, und eines bricht weg. Vier Treffer, und mit
## jedem spannt er schneller.
##
## Nicht befreit (`angry`): schießt schneller und öfter und schlägt in der Nähe mit dem Knüppel zu.
## In der Schaltkammer verletzt (`limping`): humpelt, braucht länger.
##
## Unter der Säule ("ProneHelp") liegt er auf dem Bauch, streckt die Hand aus und stemmt sich immer
## wieder hoch, ohne freizukommen (Strain unten). `strained` meldet jeden Versuch.

signal wounded(left: int)
signal beaten
signal strained

enum Mode { SCENE, DRAW, RELOAD, MOVE, HURT, SWING, HOP }

const WarnRing := preload("res://scripts/act3/warn_ring.gd")
const Hall := preload("res://scripts/act3/guardian_hall.gd")
const BOW := preload("res://assets/village/tribal_bow.glb")
const ARROW := preload("res://scenes/props/red_arrow.tscn")
const SHOT := preload("res://assets/music/sounds/stone_whoosh.wav")
const TICK := preload("res://assets/music/sounds/tap.wav")
const THUD := preload("res://assets/music/sounds/stone_hit.wav")
const CRIES := [preload("res://assets/music/sounds/james_shout.wav"), preload("res://assets/music/sounds/james_shout_2.wav")]
const LOOPS := ["Aim", "BowBack", "BowFwd", "Breath", "ProneHelp", "Rage", "Limp", "Run"]
const HITS := 4
const ARROW_SPEED := 21.0
const FLEE_SPEED := 6.3
const FLEE_LIMP := 3.8
const HOP_SPEED := 5.8
const NOCK := 3.35             ## s, ab hier legt er in "Draw" den Pfeil auf
const RELEASE := 6.45          ## s, hier lässt er los
## Atempause (s): befreit, wütend, Zuschlag fürs Humpeln. Nur dann trifft der Tritt.
const BREATH := 1.9
const BREATH_ANGRY := 1.5
const BREATH_LIMP := 0.35
const FASTER := 0.12           ## so viel schneller spannt er nach jedem Treffer
const SPOTS := ["a0", "a2", "a4", "a6"]
const LINES := ["Du hast immer alles bekommen!", "Das Auge gehört mir!", "Bleib weg von mir!", "Fall endlich um, Leo!"]

var hall: Node3D
var level: Node3D
var mode := Mode.SCENE
var hp := HITS
var angry := false
var limping := false
var kick_reach := 0.25
var shots := 0
var _time := 0.0
var _left_shots := 0
var _fired := false
var _bow: Node3D
var _back_bow: Node3D
var _nocked: Node3D
var _hand := -1
var _elbow := -1
var _path: Array[Vector3] = []
var _spot := "a4"
var _arrows: Array[Dictionary] = []
var _line: MeshInstance3D
var _ring: Node3D
var _swing_wait := 0.0
var _line_index := 0
var _audio := AudioStreamPlayer3D.new()
var _strain: Strain
var _cries := 0
@onready var _player := get_tree().get_first_node_in_group("player") as CharacterBody3D


func _ready() -> void:
	super()
	limping = GameState.has_flag(Decisions.JAMES_WOUNDED)
	for clip in LOOPS:
		var full := "%s/%s" % [FIGHT_LIBRARY, clip]
		if anim and anim.has_animation(full):
			anim.get_animation(full).loop_mode = Animation.LOOP_LINEAR
	_audio.bus = &"Sounds"
	_audio.position.y = 1.4
	_audio.unit_size = 9.0
	add_child(_audio)
	if skeleton == null:
		return
	_strain = Strain.new()
	_strain.name = "Stemmen"
	_strain.james = self
	skeleton.add_child(_strain)
	_hand = skeleton.find_bone("LeftHand")
	_elbow = skeleton.find_bone("LeftForeArm")
	var gear := skeleton.get_node_or_null("Ruecken")
	_back_bow = gear.find_child("Bogen", true, false) if gear else null
	_bow = Node3D.new()
	_bow.name = "BogenHand"
	_bow.top_level = true
	add_child(_bow)
	var model := BOW.instantiate() as Node3D
	model.scale = Vector3.ONE * 0.72
	_bow.add_child(model)
	_nocked = ARROW.instantiate() as Node3D
	_bow.add_child(_nocked)
	_nocked.hide()
	_bow.hide()
	skeleton.skeleton_updated.connect(_place_bow)
	_line = MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 0.012
	tube.bottom_radius = 0.012
	tube.height = 1.0
	tube.radial_segments = 6
	_line.mesh = tube
	var red := StandardMaterial3D.new()
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	red.albedo_color = Color(1.0, 0.15, 0.08, 0.45)
	_line.material_override = red
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.top_level = true
	add_child(_line)
	_line.hide()


## Bogen in die Hand oder zurück auf den Rücken.
func bow_out(on: bool) -> void:
	if _bow:
		_bow.visible = on
		if _back_bow:
			_back_bow.visible = not on
	if not on:
		_nocked.hide()
		_line.hide()


## Der Bogen steht in der linken Faust: Sehne zu James, Wurfarme senkrecht zum Unterarm.
func _place_bow() -> void:
	if not _bow.visible or _hand < 0:
		return
	var hand := skeleton.global_transform * skeleton.get_bone_global_pose(_hand)
	var elbow := skeleton.global_transform * skeleton.get_bone_global_pose(_elbow)
	var ahead := (hand.origin - elbow.origin).normalized()
	var up := Vector3.UP
	if absf(ahead.y) > 0.85:
		up = global_basis.z
	up = (up - ahead * up.dot(ahead)).normalized()
	_bow.global_transform = Transform3D(Basis(ahead, up, ahead.cross(up)), hand.origin + ahead * 0.07)
	# Pfeil auf der Sehne: Spitze nach vorn (red_arrow.tscn: Spitze im Ursprung, Schaft nach +z)
	_nocked.transform = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(0.16, 0.02, 0.0))


## Liegt er gerade unter der Säule?
func pinned() -> bool:
	return _current.ends_with("ProneHelp")


func muzzle() -> Vector3:
	return _bow.global_position if _bow and _bow.visible else global_position + Vector3.UP * 1.4


func _voice(clip: AudioStream, volume := 0.0, pitch := 1.0) -> void:
	_audio.stream = clip
	_audio.volume_db = volume
	_audio.pitch_scale = pitch
	_audio.play()


# ---------- Kampf ----------

func begin(points := HITS) -> void:
	hp = points
	angry = not GameState.has_flag(Decisions.JAMES_FREED)
	limping = GameState.has_flag(Decisions.JAMES_WOUNDED)
	add_to_group("boss_fight")
	add_to_group("kick_target")
	bow_out(true)
	club.visible = false
	_load_quiver()
	_go(Mode.DRAW)


func stop_fight() -> void:
	mode = Mode.SCENE
	remove_from_group("boss_fight")
	remove_from_group("kick_target")
	_clear()
	anim.speed_scale = 1.0


func _clear() -> void:
	_line.hide()
	_nocked.hide()
	if is_instance_valid(_ring):
		_ring.queue_free()
	_ring = null


func _load_quiver() -> void:
	_left_shots = 5 if angry else 4


func draw_time() -> float:
	return ((0.82 if angry else 1.12) + (0.3 if limping else 0.0)) * (1.0 - FASTER * (HITS - hp))


func breath_time() -> float:
	return (BREATH_ANGRY if angry else BREATH) + (BREATH_LIMP if limping else 0.0)


func _go(next: Mode) -> void:
	mode = next
	_time = 0.0
	_fired = false
	_clear()
	anim.speed_scale = 1.0
	match next:
		Mode.DRAW:
			club.visible = false
			bow_out(true)
			play_from("Draw", NOCK)
			anim.speed_scale = (RELEASE - NOCK) / draw_time()
			_nocked.show()
			_voice(TICK, 0.0, 0.8)
		Mode.RELOAD:
			play_from("Breath", 4.6)
			if GameState.first_hint("l9_james_kick"):
				GameState.flash_event("Er ringt nach Luft! Jetzt zutreten (%s)." % GameState.action_label("kick"), 2.6)
		Mode.MOVE:
			play("Limp" if limping else "Run")
			anim.speed_scale = 1.9 if limping else 1.45
		Mode.HOP:
			play_from("BowBack")
			anim.speed_scale = 1.75
		Mode.SWING:
			bow_out(false)
			club.visible = true
			play_from("Swing", 0.55)
			anim.speed_scale = 1.15
			_ring = WarnRing.make(1.7)
			hall.add_child(_ring)
			_ring.global_position = global_position + global_basis.z * 1.1 + Vector3.UP * 0.08
			_cries += 1
			_voice(CRIES[_cries % CRIES.size()], 2.0, randf_range(0.96, 1.04))


func _physics_process(delta: float) -> void:
	_fly_arrows(delta)
	if mode == Mode.SCENE or not level.scene_free():
		return
	_time += delta
	_swing_wait = maxf(0.0, _swing_wait - delta)
	var to := (_player.global_position - global_position) * Vector3(1, 0, 1)
	match mode:
		Mode.DRAW:
			turn_toward(_player.global_position, delta, 7.0)
			if to.length() < 2.7 and not _fired:
				if angry and _swing_wait <= 0.0:
					_go(Mode.SWING)
					return
				elif not angry and _swing_wait <= 0.0:
					_hop_away(to)
					return
			_draw_step()
		Mode.RELOAD:
			if _time > breath_time():
				_load_quiver()
				_go(Mode.DRAW)
		Mode.HOP:
			_walk_path(delta, HOP_SPEED)
		Mode.MOVE:
			_walk_path(delta, FLEE_LIMP if limping else FLEE_SPEED)
		Mode.HURT:
			if _time > 0.8:
				_retreat()
		Mode.SWING:
			_swing_step(to)


func _draw_step() -> void:
	var t := draw_time()
	var aim := _player.global_position + Vector3.UP * 1.1
	if not _fired:
		# Die rote Linie zeigt den Schuss, kurz vorher steht sie still
		if _time > t * 0.35:
			_show_line(muzzle(), aim)
		if _time >= t:
			_fired = true
			_line.hide()
			_nocked.hide()
			shots += 1
			shoot(aim + _player.velocity * Vector3(1, 0, 1) * 0.12)
	# Nach dem letzten Schuss etwas länger: Der Pfeil soll da sein, bevor er nach Luft ringt
	elif _time > t + (0.6 if _left_shots <= 1 else 0.38):
		_left_shots -= 1
		if _left_shots <= 0:
			_go(Mode.RELOAD)
		else:
			_go(Mode.DRAW)


func _show_line(from: Vector3, to: Vector3) -> void:
	var way := to - from
	_line.show()
	_line.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())).scaled(Vector3(1, way.length(), 1)), (from + to) / 2)


## Zurückweichen, wenn Leo ihm beim Spannen auf die Pelle rückt.
func _hop_away(to: Vector3) -> void:
	_swing_wait = 5.0
	var goal := global_position - to.normalized() * 3.4
	if not hall.holds(goal) or Hall.radius_of(goal) > Hall.R_A - 0.8:
		goal = global_position + to.normalized().cross(Vector3.UP) * 3.0
	if not hall.holds(goal) or Hall.radius_of(goal) > Hall.R_A - 0.8:
		goal = Hall.CENTER
	_path = [goal]
	_go(Mode.HOP)


func _walk_path(delta: float, speed: float) -> void:
	if _path.is_empty():
		_go(Mode.DRAW)
		return
	var way := (_path[0] - global_position) * Vector3(1, 0, 1)
	if way.length() < speed * delta + 0.05:
		global_position = _path[0]
		_path.remove_at(0)
		return
	global_position += way.normalized() * speed * delta
	turn_toward(_player.global_position if mode == Mode.HOP else _path[0], delta, 10.0)


func _swing_step(to: Vector3) -> void:
	const HIT_AT := 0.78
	if not _fired and is_instance_valid(_ring):
		_ring.grow(_time / HIT_AT)
	if not _fired and _time >= HIT_AT:
		_fired = true
		var at: Vector3 = _ring.global_position
		_ring.queue_free()
		_ring = null
		_voice(THUD, 0.0, 0.9)
		var away := (_player.global_position - at) * Vector3(1, 0, 1)
		if away.length() < 1.9 and not _player.is_dodging():
			if not GameState.try_block(_player, global_position):
				GameState.hurt(_player, "James erwischt dich mit dem Knüppel!")
				_player.stagger(to.normalized() * 5.0, 0.4)
	if _time > 1.5:
		_swing_wait = 4.0
		_go(Mode.RELOAD if _left_shots <= 1 else Mode.DRAW)


func can_be_kicked() -> bool:
	return mode not in [Mode.SCENE, Mode.MOVE, Mode.HURT, Mode.HOP]


func kick_hit(from: Vector3) -> void:
	super(from)
	if not can_be_kicked():
		return
	if mode != Mode.RELOAD:
		# Beim Spannen weicht er aus
		_voice(TICK, 0.0, 1.2)
		if mode == Mode.DRAW:
			_swing_wait = 0.0
			GameState.flash_message("Er weicht aus. Warte, bis sein Köcher leer ist.", 1.6)
			_hop_away((from - global_position) * Vector3(1, 0, 1))
		return
	hp -= 1
	_go(Mode.HURT)
	play_from("Hit")
	_voice(THUD, 3.0, 0.9)
	Hall.burst(hall, global_position + Vector3.UP, 8, 2.5, Color(0.5, 0.4, 0.3), 0.07)
	wounded.emit(hp)
	if hp <= 0:
		stop_fight()
		beaten.emit()


## Nach einem Treffer: durch die Mitte auf ein anderes Feld.
func _retreat() -> void:
	var best := ""
	var far := -1.0
	for id: String in SPOTS:
		if id == _spot or hall.fields[id].gone:
			continue
		var d: float = hall.fields[id].mid.distance_to(_player.global_position)
		if d > far:
			far = d
			best = id
	_spot = best
	var goal: Vector3 = hall.fields[best].mid
	var here := Hall.angle_of(global_position)
	_path = [Hall.ground(here, 3.6), Hall.ground(Hall.angle_of(goal), 3.6), goal]
	GameState.flash_event("James: %s" % LINES[_line_index % LINES.size()], 2.4)
	_line_index += 1
	_go(Mode.MOVE)


# ---------- Pfeile ----------

## Schuss auf `target`. `friend`: hilft Leo (nur Bild, trifft den Jaguar über `on_hit`).
func shoot(target: Vector3, friend := false, on_hit := Callable()) -> void:
	var arrow := ARROW.instantiate() as Node3D
	arrow.scale = Vector3.ONE * 1.25
	hall.add_child(arrow)
	var from := muzzle()
	var dir := (target - from).normalized()
	arrow.global_position = from + dir * 0.5
	arrow.look_at(arrow.global_position + dir)
	arrow.scale = Vector3.ONE * 1.25
	_arrows.append({"node": arrow, "dir": dir, "life": 2.2, "friend": friend, "target": target, "on_hit": on_hit, "drop": false})
	_voice(SHOT, 3.0, 1.35)


func _fly_arrows(delta: float) -> void:
	for a: Dictionary in _arrows.duplicate():
		var node := a.node as Node3D
		a.life -= delta
		if a.life <= 0.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_arrows.erase(a)
			continue
		if a.dir == Vector3.ZERO:
			continue
		if a.drop:
			a.dir += Vector3.DOWN * 14.0 * delta
			node.global_position += a.dir * delta
			node.rotate_object_local(Vector3.RIGHT, delta * 9.0)
			continue
		var before := node.global_position
		var step: Vector3 = a.dir * ARROW_SPEED * delta
		node.global_position += step
		if a.friend:
			if before.distance_to(a.target) < step.length() + 0.3:
				if a.on_hit.is_valid():
					a.on_hit.call()
				node.queue_free()
				_arrows.erase(a)
			continue
		var body := _player.global_position + Vector3.UP * 0.95
		var near := Geometry3D.get_closest_point_to_segment(body, before, node.global_position)
		var off := near - body
		if Vector2(off.x, off.z).length() < 0.42 and absf(off.y) < 0.95 and not _player.is_dodging() and level.scene_free():
			if GameState.try_block(_player, before - a.dir * 2.0):
				a.drop = true
				a.dir = -a.dir * 3.0 + Vector3.UP * 3.0
				a.life = 1.4
				Hall.burst(hall, near, 6, 2.5, Color(1.0, 0.8, 0.4), 0.05)
				continue
			GameState.hurt(_player, "James' Pfeil trifft!")
			_player.stagger(a.dir * Vector3(1, 0, 1) * 3.0, 0.3)
			node.queue_free()
			_arrows.erase(a)
			continue
		if Hall.radius_of(node.global_position) > Hall.R - 0.2:
			a.dir = Vector3.ZERO   # steckt in der Wand


## Für Szenen: legt in `seconds` einen Pfeil auf und zielt. release() lässt ihn fliegen.
func take_aim(target: Vector3, seconds: float) -> void:
	face(target)
	bow_out(true)
	play_from("Draw", NOCK, 0.3)
	anim.speed_scale = (RELEASE - NOCK) / seconds
	_nocked.show()


func release(target: Vector3) -> void:
	_nocked.hide()
	anim.speed_scale = 1.0
	shoot(target, true)


## Hilfe gegen den Jaguar: zielen, schießen, der Pfeil steckt in den Adern.
func help(target: Node3D) -> void:
	face(target.global_position)
	bow_out(true)
	play_from("Draw", NOCK)
	_nocked.show()
	anim.speed_scale = 2.2
	await get_tree().create_timer((RELEASE - NOCK) / 2.2, false).timeout
	if not is_inside_tree() or mode != Mode.SCENE:
		return
	_nocked.hide()
	anim.speed_scale = 1.0
	face(target.global_position)
	shoot(target.global_position + Vector3.UP * 1.3, true, func() -> void:
		if target.arrow_hit():
			GameState.flash_message("James' Pfeil sitzt in den Adern! Jetzt!", 1.6))
	await get_tree().create_timer(0.8, false).timeout
	if is_inside_tree() and mode == Mode.SCENE:
		play("Aim")


## Eingeklemmt: Alle paar Sekunden stemmt er den Oberkörper hoch, zittert und sackt zusammen. Die
## Füße scharren mit, die Beine bleiben unter dem Stein. Ist Leo in der Nähe, dreht er den Kopf zu ihm.
class Strain extends SkeletonModifier3D:
	const CYCLE := 5.4
	const LIFT := {"Spine02": 7.0, "Spine01": 8.0, "Spine": 8.0, "neck": 9.0, "Head": 8.0}
	const LOOK_UP := {"neck": 14.0, "Head": 20.0}   ## Grad, wenn Leo vor ihm steht
	const ARMS := ["LeftArm", "RightArm"]
	const FEET := ["LeftFoot", "RightFoot"]
	var james: Node3D
	var weight := 0.0
	var _t := 1.0
	var _effort := 0.0
	var _look := 0.0
	var _near := 0.0

	func _process(delta: float) -> void:
		weight = move_toward(weight, 1.0 if james.pinned() else 0.0, delta * 3.0)
		if weight <= 0.0:
			_t = 1.0
			return
		var before := _t
		_t = fmod(_t + delta, CYCLE)
		if _t < before:
			james.strained.emit()
		# hochstemmen, halten, zusammensacken
		_effort = smoothstep(0.0, 0.55, _t) * (1.0 - smoothstep(1.7, 2.05, _t))
		var want := 0.0
		var leo: Node3D = james._player
		if leo:
			var way := (leo.global_position - james.global_position) * Vector3(1, 0, 1)
			if way.length() < 14.0:
				want = clampf(james.global_basis.z.signed_angle_to(way, Vector3.UP), -0.75, 0.75)
			_near = move_toward(_near, 1.0 if way.length() < 5.5 else 0.0, delta * 1.2)
		_look = lerpf(_look, want, 1.0 - exp(-3.0 * delta))

	func _process_modification() -> void:
		if weight <= 0.001:
			return
		var sk := get_skeleton()
		var to_skeleton := (sk.global_basis.inverse() * james.global_basis).orthonormalized()
		var back := to_skeleton * Vector3.LEFT
		var up := to_skeleton * Vector3.UP
		var shake := sin(_t * 47.0) * 0.6 + sin(_t * 31.0) * 0.4
		var lift := weight * _effort * (1.0 + 0.05 * shake)
		var total := 0.0
		for bone: String in LIFT:
			_turn(sk, bone, back, deg_to_rad(LIFT[bone]) * lift)
			if bone.begins_with("Spine"):
				total += deg_to_rad(LIFT[bone]) * lift
		# Die Arme stemmen sich in den Boden, statt mit hochzugehen
		for bone: String in ARMS:
			_turn(sk, bone, back, -total * 1.15)
		for bone: String in LOOK_UP:
			_turn(sk, bone, back, deg_to_rad(LOOK_UP[bone]) * _near * weight)
			_turn(sk, bone, up, _look * 0.5 * weight)
		for i in 2:
			_turn(sk, FEET[i], back, deg_to_rad(14.0) * lift * sin(_t * 11.0 + i * 2.4))

	func _turn(sk: Skeleton3D, title: String, axis: Vector3, angle: float) -> void:
		var bone := sk.find_bone(title)
		if bone < 0 or absf(angle) < 0.0001:
			return
		var parent := sk.get_bone_global_pose(sk.get_bone_parent(bone))
		var turned := Basis(axis.normalized(), angle) * sk.get_bone_global_pose(bone).basis
		sk.set_bone_pose_rotation(bone, (parent.basis.inverse() * turned).get_rotation_quaternion())
