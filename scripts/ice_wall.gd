extends Node3D
## Eiswand: Mit zwei Eispickeln klettert man Zug um Zug hoch. Jeder Druck auf die Pickel-Taste
## schwingt den unteren Pickel über den anderen, schlägt ihn ins Eis und zieht den Spieler einen
## Schritt höher. Die Hände wechseln sich ab, beide Pickel bleiben im Eis stecken, während der
## Körper nachzieht. Dazwischen hängt er an der Wand. Der letzte Schritt zieht ihn über die
## Kante auf den Absatz. Springen lässt los.
## Kein freier Kletter-Controller: Der Weg folgt den Griffen (holds), der letzte Griff liegt oben.
## Die Arme folgen den Pickelgriffen über die Arm-IK des Spielers (wie beim Krokodilmaul), die
## Füße stehen mit den Steigeisen an der Wand (eigene Bein-IK) und treten nach jedem Schlag
## höher, bevor der Körper nachzieht. Oben schlagen beide Pickel in die Oberkante, der Spieler
## zieht sich hoch, kniet auf der Kante und steht auf.

signal climbed

@export var required_item: String = "ice_axe"
@export var holds: Array[NodePath] = []
## Höchstens so viele Meter pro Schritt. Lange Abschnitte zwischen zwei Griffen werden geteilt.
@export var step_height: float = 0.6
## Dauer des Nachziehens (Sekunden).
@export var step_time: float = 0.3
## Dauer eines Pickelschwungs (Sekunden).
@export var swing_time: float = 0.24
## So weit hängt der Spieler vor der Wandmitte (lokal +z).
@export var hang_distance: float = 0.62
## Vorderseite des Eises (lokal +z). Die Haue des Pickels sitzt knapp dahinter.
@export var ice_face: float = 0.225
@export var hint: String = "%s: Eispickel einschlagen"

## Nur lesen: hängt der Spieler gerade an dieser Wand?
var is_climbing: bool:
	get:
		return _climbing

## Nur lesen: wie viele Züge noch bis oben.
var steps_left: int:
	get:
		return maxi(_path.size() - _step, 0)

const AXE_GLB := "res://assets/props/ice_axe.glb"
const AXE_FALLBACK := preload("res://scenes/props/ice_axe.tscn")
const HANG_ANIM := "Rope_Hang_Idle"   # wie an der Liane (player.gd VINE_ANIM)

## Geometrie der GLB (Modellraum, vor der Skalierung): Der Stiel läuft schräg vom Dorn unten
## rechts zum Kopf oben links, die Haue zeigt vom Kopf nach links unten.
const HAND_GRIP := preload("res://scripts/hand_grip.gd")
const AXE_SCALE := 0.368
# Schulter relativ zu den Füßen beim Hängen (lokal: seitlich, hoch, von der Wand weg), gemessen
# an der Kletteranimation; die tiefere Schulter zählt, damit beide Hände immer greifen.
const SHOULDER_SIDE := 0.15
const SHOULDER_HIGH := 1.25
const SHOULDER_OUT := 0.04
const UNPLUG_TILT := 30.0
const TOP_LEAN := 50.0   # Pickel oben auf der Kante: Stiel fast waagrecht
const AXE_SHAFT := Vector3(-0.455, 0.89, 0.0)     # Dorn -> Kopf
const AXE_PICK := Vector3(-0.855, -0.518, 0.0)    # Kopf -> Haue
const AXE_TIP := Vector3(-0.76, 0.34, 0.0)        # Spitze der Haue
const AXE_GRIP := Vector3(0.45, -0.42, 0.0)       # Faust, eine Handbreite über dem Dorn
const FIST_DEPTH := 0.06                          # Handgelenk -> Mitte der Faust (m)

## Pickel relativ zu den Füßen: Haue so hoch über den Füßen, Hände seitlich so weit auseinander.
const REACH_HIGH := 2.3
const HAND_SPREAD := 0.24
## Neigung des Stiels von der Senkrechten (oben zur Wand hin), Grad.
const SHAFT_LEAN := 22.0
## Schwung: so weit holt der Pickel nach hinten aus (Grad) und so weit kommt er von der Wand weg.
const SWING_BACK := 75.0
const SWING_OUT := 0.35
## Füße: so hoch über den Füßen des Körpers setzt ein Fuß neu an (vor dem Nachziehen), so weit
## stehen sie auseinander, und so lange dauert ein Tritt.
const FOOT_HIGH := 0.45
const FOOT_SPREAD := 0.13
const KICK_TIME := 0.14
const KICK_OUT := 0.22
const CROUCH_ANIM := "Crouch_Idle"
## Kletterbewegung des ganzen Körpers: Meshy "Climbing Up Wall", auf das Spielerskelett
## übertragen (tools/ice_climb_anim/retarget.gd). Eine Schleife = zwei Züge (links, rechts).
## Hände (Pickel) und Füße (Steigeisen) setzt danach die IK auf die echten Punkte an der Wand.
const CLIMB_ANIM := "Ice_Climb"
const CLIMB_ANIM_RES := "res://assets/character/anims/ice_climb.res"
## Seitwärts an der Wand (links/rechts, um Schneebällen auszuweichen): so weit pro Druck (m).
## Ein Schritt reicht aus dem Zielring des Geiers (snowball_bird.gd hit_radius 1,1 m).
const TRAVERSE_STEP := 1.3
const TRAVERSE_TIME := 0.4

var _near := false
var _climbing := false
var _busy := false
var _queued := false
var _path: Array[Vector3] = []   # lokale Fußpositionen, ein Eintrag pro Zug
var _step := 0
var _player: CharacterBody3D
## Je Hand (0 = links, 1 = rechts): Pickelmodell, Hauen-Punkt im Eis (lokal), Schwung 0..1
var _axes: Array[Node3D] = [null, null]
var _anchor: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _swing_from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _swing_t: Array[float] = [1.0, 1.0]
var _ik_on := false
var _feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]      # Fußpunkte an der Wand (lokal)
var _feet_from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _feet_t: Array[float] = [1.0, 1.0]
var _leg_ik: TwoBoneIK3D
var _leg_targets: Array[Marker3D] = []
var _knee_poles: Array[Marker3D] = []
var _leg_tween: Tween
var _x_offset := 0.0
var _anim_player: AnimationPlayer
var _skel: Skeleton3D
var _unplug: Array[bool] = [false, false]   # Pickel gelöst und bereitgehalten
var _lean: Array[float] = [SHAFT_LEAN, SHAFT_LEAN]  # Stielneigung zur Wand je Pickel (Grad)
var _free := -1                              # Hand mit gelöstem Pickel (-1: beide stecken)
var _reach: Array[float] = [0.0, 0.0]
var _anim_on := false
var _anim_tween: Tween
var _facade_ready := false
var _facade_mesh: TriangleMesh
var _facade_xf := Transform3D.IDENTITY
var _facade_inv := Transform3D.IDENTITY   # seitlicher Versatz des Kletterwegs (wo der Spieler die Wand greift)
var _tween: Tween

@onready var _area: Area3D = $Area


func _ready() -> void:
	add_to_group("ice_wall")
	process_priority = 100   # nach dem Spieler: Pickel und Hände folgen der neuen Lage
	_area.body_entered.connect(func(b: Node3D) -> void:
		if b.is_in_group("player"):
			_near = true
			_show()
	)
	_area.body_exited.connect(func(b: Node3D) -> void:
		if b.is_in_group("player"):
			_near = false
			if not _climbing:
				GameState.show_message("")
	)


func _unhandled_input(event: InputEvent) -> void:
	if _climbing and event.is_action_pressed("jump"):
		get_viewport().set_input_as_handled()
		let_go()
		return
	if _climbing and (event.is_action_pressed("move_left") or event.is_action_pressed("move_right")):
		get_viewport().set_input_as_handled()
		traverse(-1.0 if event.is_action_pressed("move_left") else 1.0)
		return
	if not event.is_action_pressed("ice_axe"):
		return
	if not _climbing and not _near:
		return
	# Zwei Wände übereinander (Eisfall): Während der Spieler noch über die Kante der unteren
	# zieht, steht er schon im Bereich der oberen. Ein Druck dann darf die obere nicht greifen
	# lassen, sonst gibt die untere ihn beim Aufstehen frei und die oberen Pickel bleiben in
	# der Luft hängen (Paul, 14.12.). Der Druck gehört der Wand, an der er gerade hängt.
	if not _climbing and _other_wall_busy():
		return
	get_viewport().set_input_as_handled()
	if not GameState.has_item(required_item):
		GameState.flash_message("Dafür brauchst du die Eispickel.", 1.6)
		return
	climb_step()


func _process(_delta: float) -> void:
	if _climbing:
		_pose_axes()


func _other_wall_busy() -> bool:
	for wall in get_tree().get_nodes_in_group("ice_wall"):
		if wall != self and wall.get("is_climbing"):
			return true
	return false


## Ein Zug nach oben. Beim ersten Mal greift der Spieler die Wand mit beiden Pickeln.
func climb_step() -> void:
	if _busy:
		_queued = true
		return
	if not _climbing:
		if _other_wall_busy() or not _grab():
			return
	if _step >= _path.size():
		return
	var target := _path[_step]
	_step += 1
	_busy = true
	var last := _step >= _path.size()
	var tween := create_tween()
	_tween = tween
	if last:
		_mantle(tween, target)
	else:
		# Die untere Hand schwingt ihren Pickel über den anderen, die Füße treten höher,
		# dann zieht der Körper nach (die Beine strecken sich).
		var hand := _lower_hand()
		_advance_anim(swing_time + KICK_TIME * 2.0 + step_time)
		# Eingeschlagen wird, solange der Körper noch unten hängt: nur so hoch, wie der Arm
		# von hier reicht. Danach zieht sich der Spieler an den Pickeln hoch.
		_queue_swing(tween, hand, _anchor_for(to_local(_player.global_position), hand))
		for foot in 2:
			_queue_kick(tween, foot, _foot_for(to_local(_player.global_position), foot, FOOT_HIGH - (0.12 if foot == hand else 0.0)) )
		tween.tween_property(_player, "global_position", to_global(target), step_time) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		# Beim Hochziehen käme der untere Pickel außer Reichweite: die Hand zieht ihn aus dem Eis
		# und hält ihn bereit für den nächsten Schlag.
		_queue_unplug(tween, 1 - hand, _ready_for(target, 1 - hand))
	tween.finished.connect(func() -> void:
		_busy = false
		_show()
		if last:
			_finish()
		elif _queued:
			_queued = false
			climb_step()
	)


func _queue_swing(tween: Tween, hand: int, to: Vector3, lean := SHAFT_LEAN) -> void:
	tween.tween_callback(func() -> void:
		_lean[hand] = lean
		_unplug[hand] = false
		if _free == hand:
			_free = -1
		_swing_from[hand] = _anchor[hand]
		_anchor[hand] = to
		_swing_t[hand] = 0.0)
	tween.tween_method(func(t: float) -> void: _swing_t[hand] = t, 0.0, 1.0, swing_time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void: _impact(hand))


## Pickel lösen und vor der Schulter bereithalten, parallel zum vorigen Schritt im Tween.
func _queue_unplug(tween: Tween, hand: int, to: Vector3) -> void:
	tween.parallel().tween_method(func(t: float) -> void:
		if not _unplug[hand]:
			_unplug[hand] = true
			_free = hand
			_swing_from[hand] = _anchor[hand]
			_anchor[hand] = to
		_swing_t[hand] = t, 0.0, 1.0, step_time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Bereitschaftslage (lokal) eines gelösten Pickels: Spitze knapp vor dem Eis, Hand vor der Schulter.
func _ready_for(feet: Vector3, hand: int) -> Vector3:
	var side := -1.0 if hand == 0 else 1.0
	var x := feet.x + side * HAND_SPREAD
	var y := feet.y + SHOULDER_HIGH + 0.3
	return Vector3(x, y, _face_z(x, y) + 0.12)


func _queue_kick(tween: Tween, foot: int, to: Vector3) -> void:
	tween.tween_callback(func() -> void:
		_feet_from[foot] = _feet[foot]
		_feet[foot] = to
		_feet_t[foot] = 0.0)
	tween.tween_method(func(t: float) -> void: _feet_t[foot] = t, 0.0, 1.0, KICK_TIME) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Oben: beide Pickel in die Oberkante, hochziehen, Füße nach, auf die Kante knien, aufstehen.
func _mantle(tween: Tween, target: Vector3) -> void:
	var top := _wall_top()
	var feet := to_local(_player.global_position)
	for hand in [_lower_hand(), 1 - _lower_hand()]:
		var side := -1.0 if hand == 0 else 1.0
		var hx: float = feet.x + side * HAND_SPREAD
		# knapp hinter der Kante in die Oberseite, damit die Hand am Griff bleibt
		# Von oben auf die Kante geschlagen: der Stiel liegt flach zum Spieler hin
		_queue_swing(tween, hand, Vector3(hx, _top_y(hx, ice_face - 0.1) - 0.05, ice_face - 0.1), TOP_LEAN)
	# Brust an die Kante: nur so weit, wie die Arme an den Pickeln reichen
	var chest := Vector3(feet.x, maxf(feet.y, top - 1.4), hang_distance - 0.08)
	tween.tween_property(_player, "global_position", to_global(chest), step_time * 1.2) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for foot in 2:
		_queue_kick(tween, foot, _foot_for(chest, foot, 0.55 + 0.1 * foot))
	# Hüfte über die Kante, die Pickel lösen, auf die Kante knien
	var hips := Vector3(feet.x, top - 0.35, ice_face + 0.05)
	tween.tween_property(_player, "global_position", to_global(hips), step_time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# Über der Kante stützen die Hände kurz, dann kommen beide Pickel aus dem Eis
	for hand in 2:
		_queue_unplug(tween, hand, _ready_for(hips, hand) + Vector3(0, -0.5, 0.25))
	tween.tween_callback(func() -> void:
		_stow_axes()
		_climb_anim(false)
		_play(CROUCH_ANIM))
	var kneel := Vector3(feet.x, top, ice_face - 0.45)
	tween.tween_property(_player, "global_position", to_global(kneel), step_time * 1.1) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Aufstehen und einen Schritt weg von der Kante
	tween.tween_callback(func() -> void: _play("Idle_9"))
	tween.tween_interval(0.15)
	var stand := Vector3(feet.x, target.y, target.z)
	tween.tween_property(_player, "global_position", to_global(stand), step_time * 1.3) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _play(anim: String) -> void:
	var playback = _player.get("playback")
	var tree := _player.get("animation_tree") as AnimationTree
	if playback == null or tree == null or not tree.active:
		return
	if (tree.tree_root as AnimationNodeStateMachine).has_node(anim):
		playback.travel(anim)


## Fußpunkt (lokal) an der Eisfläche für die Körperfüße bei "body", "high" Meter darüber.
func _foot_for(body: Vector3, foot: int, high: float) -> Vector3:
	var side := -1.0 if foot == 0 else 1.0
	var x := body.x + side * FOOT_SPREAD
	var y := maxf(body.y + high, 0.08)
	return Vector3(x, y, _face_z(x, y) + 0.02)


## Loslassen: Der Spieler fällt von der Wand ein Stück nach hinten weg.
func let_go() -> void:
	if not _climbing or _busy:
		return
	_release()
	if is_instance_valid(_player):
		_player.velocity = global_basis.z.normalized() * 1.5
	_show()


## Ein Schneeball trifft den Kletterer: Er fällt von der Wand, verliert aber kein Leben
## (Paul, 14.12.). `push` = Stoß in Weltkoordinaten. Gibt true zurück, wenn er abfällt.
func snowball_hit(push: Vector3) -> bool:
	if not _climbing:
		return false
	_throw_off(push)
	return true


## Seitwärts an der Wand umgreifen (dir -1 = links, +1 = rechts, vom Spieler aus gesehen):
## erst ein Pickel, dann der andere, der Körper schwingt mit. Nur zwischen zwei Zügen.
func traverse(dir: float) -> bool:
	if not _climbing or _busy or _step >= _path.size():
		return false
	var limit := _half_width() - 0.6
	var target := clampf(_x_offset + dir * TRAVERSE_STEP, -limit, limit)
	var delta := target - _x_offset
	if absf(delta) < 0.05:
		return false
	_x_offset = target
	for i in _path.size():
		_path[i].x += delta
	var feet := to_local(_player.global_position) + Vector3(delta, 0.0, 0.0)
	_busy = true
	var tween := create_tween()
	_tween = tween
	# Der Pickel in Laufrichtung greift zuerst um, der Körper schwingt hinüber, dann der andere.
	var lead := 1 if dir > 0.0 else 0
	var high := _anchor_for(feet, lead)
	var low := _anchor_for(feet, 1 - lead) + Vector3(0, -step_height * 0.5, 0)
	low.z = _face_z(low.x, low.y) - 0.06
	_queue_swing(tween, lead, high)
	tween.parallel().tween_property(_player, "global_position", to_global(feet), TRAVERSE_TIME) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for foot in 2:
		_queue_kick(tween, foot, _foot_for(feet, foot, 0.12 + 0.1 * foot))
	_queue_swing(tween, 1 - lead, low)
	tween.finished.connect(func() -> void:
		_busy = false
		if _queued:
			_queued = false
			climb_step()
	)
	return true


func _throw_off(push: Vector3) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_release()
	if is_instance_valid(_player):
		var out := global_basis.z.normalized() * 2.0
		if _player.has_method("stagger"):
			_player.stagger(push + out, 0.8)
		elif _player.has_method("knockback"):
			_player.knockback(push + out)
		else:
			_player.velocity = push + out
	GameState.flash_message("Vom Schneeball abgeworfen!", 1.5)


func _grab() -> bool:
	_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	if _player == null or holds.is_empty():
		return false
	_build_path()
	if _path.is_empty():
		return false
	_climbing = true
	_queued = false
	_step = 0
	_unplug = [false, false]
	_lean = [SHAFT_LEAN, SHAFT_LEAN]
	_free = -1
	_player.velocity = Vector3.ZERO
	_player.set_physics_process(false)
	# An die Wand: Füße auf den Startpunkt des Wegs
	var start := Vector3(_path[0].x, clampf(to_local(_player.global_position).y, 0.0, _path[0].y), hang_distance)
	_player.global_position = to_global(start)
	if _player.has_method("set_visual_orientation"):
		_player.set_visual_orientation(Vector3.UP, -global_basis.z.normalized())
	if not _climb_anim(true):
		_hang_pose(true)
	# Beide Pickel stecken schon: rechts höher, links etwas tiefer
	_anchor[1] = _anchor_for(start, 1)
	_anchor[0] = _anchor_for(start, 0) + Vector3(0, -step_height * 0.5, 0)
	for hand in 2:
		_swing_from[hand] = _anchor[hand]
		_swing_t[hand] = 1.0
	for foot in 2:
		_feet[foot] = _foot_for(start, foot, 0.12 + 0.1 * foot)
		_feet_from[foot] = _feet[foot]
		_feet_t[foot] = 1.0
	_show_axes(true)
	_set_ik(true)
	_set_leg_ik(true)
	_pose_axes()
	_show()
	return true


## Fußpositionen (lokal) für jeden Zug: von unten an der Wand über die Griffe, Abschnitte
## länger als step_height geteilt. Der Weg zum letzten Griff (oben) ist ein einziger Zug.
func _build_path() -> void:
	_path.clear()
	var points: Array[Vector3] = []
	for path in holds:
		var mark := get_node_or_null(path) as Node3D
		if mark:
			points.append(mark.position)
	if points.is_empty():
		return
	var start := to_local(_player.global_position)
	# Dort hochklettern, wo der Spieler steht (innerhalb der Wandbreite), nicht seitlich springen
	_x_offset = clampf(start.x - points[0].x, -_half_width() + 0.6, _half_width() - 0.6)
	for k in points.size():
		points[k].x += _x_offset
	var from := Vector3(points[0].x, clampf(start.y, 0.0, points[0].y), hang_distance)
	for i in points.size():
		var to := points[i]
		if i == points.size() - 1:
			_path.append(to)
			break
		to.z = hang_distance
		var rise := to.y - from.y
		var count := maxi(1, ceili(rise / step_height - 0.001))
		for k in count:
			_path.append(from.lerp(to, float(k + 1) / float(count)))
		from = to


## Hauen-Punkt (lokal) für die Füße bei "feet". Hand 0 = links von der Figur aus gesehen.
## Die Figur schaut zur Wand (-z), ihre linke Hand liegt also bei -x der Wand.
func _anchor_for(feet: Vector3, hand: int) -> Vector3:
	var side := -1.0 if hand == 0 else 1.0
	var top := _wall_top() - 0.25
	var x := feet.x + side * HAND_SPREAD
	var y := minf(feet.y + REACH_HIGH, top)
	# Die Spitze steckt 6 cm tief in der echten Eisoberfläche (Meshy-Fassade mit Zapfen und
	# Rinnen), nicht in der flachen Kiste dahinter: sonst schwebt der Pickel vor dem Eis.
	# Nur so hoch, dass die Hand am Griff bleibt (Schulter bei "feet", Armlänge).
	var reach := _arm_reach(hand)
	var shoulder := feet + Vector3(side * SHOULDER_SIDE, SHOULDER_HIGH, SHOULDER_OUT)
	var grip_off := global_basis.inverse() * (_planted_basis() * (AXE_GRIP - AXE_TIP))
	var tip := Vector3(x, y, _face_z(x, y) - 0.06)
	for i in 20:
		if reach <= 0.0 or (tip + grip_off).distance_to(shoulder) <= reach:
			break
		tip.y -= 0.05
		tip.z = _face_z(x, tip.y) - 0.06
	return tip


## Vorderseite des sichtbaren Eises (lokales z) an der Stelle x, y. Liest die Meshy-Fassade
## "Fassade<Wandname>" (MeshyDeko). Ohne Fassade (LFS fehlt) gilt die flache Eiskiste.
func _face_z(x: float, y: float) -> float:
	if not _facade_ready:
		_load_facade()
	if _facade_mesh == null:
		return ice_face
	var from := _facade_inv * to_global(Vector3(x, y, ice_face + 2.0))
	var dir := (_facade_inv.basis * global_basis * Vector3(0, 0, -1)).normalized()
	var hit: Dictionary = _facade_mesh.intersect_ray(from, dir)
	if hit.is_empty():
		return ice_face
	var z := to_local(_facade_xf * (hit["position"] as Vector3)).z
	return clampf(z, ice_face - 0.25, ice_face + 0.35)


## Oberkante des sichtbaren Eises (lokales y) bei x, z.
func _top_y(x: float, z: float) -> float:
	var top := _wall_top()
	if not _facade_ready:
		_load_facade()
	if _facade_mesh == null:
		return top
	var from := _facade_inv * to_global(Vector3(x, top + 2.0, z))
	var dir := (_facade_inv.basis * global_basis * Vector3(0, -1, 0)).normalized()
	var hit: Dictionary = _facade_mesh.intersect_ray(from, dir)
	if hit.is_empty():
		return top
	return clampf(to_local(_facade_xf * (hit["position"] as Vector3)).y, top - 0.1, top + 0.4)


func _load_facade() -> void:
	_facade_ready = true
	var scene := get_tree().current_scene if is_inside_tree() else null
	var root: Node = scene if scene else get_parent()
	if root == null:
		return
	var facade := root.find_child("Fassade" + String(name), true, false)
	if facade == null:
		return
	var meshes := facade.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty() or (meshes[0] as MeshInstance3D).mesh == null:
		return
	var mi := meshes[0] as MeshInstance3D
	_facade_mesh = mi.mesh.generate_triangle_mesh()
	_facade_xf = mi.global_transform
	_facade_inv = _facade_xf.affine_inverse()


func _lower_hand() -> int:
	if _free >= 0:
		return _free
	return 0 if _anchor[0].y <= _anchor[1].y else 1


func _half_width() -> float:
	for child in get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh is BoxMesh:
			return ((child as MeshInstance3D).mesh as BoxMesh).size.x * 0.5
	return 1.5


func _wall_top() -> float:
	var top := 0.0
	for child in get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh is BoxMesh:
			var mi := child as MeshInstance3D
			top = maxf(top, mi.position.y + (mi.mesh as BoxMesh).size.y * 0.5)
	return top if top > 0.0 else 3.0


func _finish() -> void:
	_release()
	climbed.emit()
	if not GameState.has_note("ice_axe"):
		GameState.unlock_note("ice_axe")


func _release() -> void:
	_climbing = false
	_busy = false
	_queued = false
	_step = 0
	_stow_axes()
	if is_instance_valid(_player):
		_climb_anim(false)
		_hang_pose(false)
		_player.set_physics_process(true)
	if not _near:
		GameState.show_message("")
	else:
		_show()


func _stow_axes() -> void:
	_show_axes(false)
	_set_ik(false)
	_set_leg_ik(false)


## Bein-IK (Steigeisen an der Wand). Wird einmal am Skelett des Spielers angelegt.
func _set_leg_ik(on: bool) -> void:
	if not is_instance_valid(_player):
		return
	if on and not is_instance_valid(_leg_ik):
		_build_leg_ik()
	if not is_instance_valid(_leg_ik):
		return
	if _leg_tween:
		_leg_tween.kill()
	if on:
		_leg_ik.active = true
	_leg_tween = create_tween()
	_leg_tween.tween_property(_leg_ik, "influence", 1.0 if on else 0.0, 0.15)
	if not on:
		_leg_tween.tween_callback(func() -> void: _leg_ik.active = false)


func _build_leg_ik() -> void:
	var skeletons := _player.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	var skeleton := skeletons[0] as Skeleton3D
	if skeleton.find_bone("mixamorig_LeftUpLeg") < 0:
		return
	_leg_ik = skeleton.get_node_or_null("SteigeisenIK") as TwoBoneIK3D
	_leg_targets.clear()
	_knee_poles.clear()
	if _leg_ik == null:
		_leg_ik = TwoBoneIK3D.new()
		_leg_ik.name = "SteigeisenIK"
		_leg_ik.active = false
		_leg_ik.influence = 0.0
		skeleton.add_child(_leg_ik)
		_leg_ik.setting_count = 2
		for i in 2:
			var side: String = ["Left", "Right"][i]
			var target := Marker3D.new()
			var pole := Marker3D.new()
			target.name = "Fuss%s" % side
			pole.name = "Knie%s" % side
			target.top_level = true
			pole.top_level = true
			_leg_ik.add_child(target)
			_leg_ik.add_child(pole)
			_leg_ik.set_root_bone_name(i, "mixamorig_%sUpLeg" % side)
			_leg_ik.set_middle_bone_name(i, "mixamorig_%sLeg" % side)
			_leg_ik.set_end_bone_name(i, "mixamorig_%sFoot" % side)
			_leg_ik.set_target_node(i, _leg_ik.get_path_to(target))
			_leg_ik.set_pole_node(i, _leg_ik.get_path_to(pole))
	for side in ["Left", "Right"]:
		_leg_targets.append(_leg_ik.get_node("Fuss%s" % side) as Marker3D)
		_knee_poles.append(_leg_ik.get_node("Knie%s" % side) as Marker3D)


## Arme über dem Kopf wie an der Liane, solange er hängt. Die IK legt die Hände an die Griffe.
## Kletteranimation an/aus. Solange sie läuft, ist der AnimationTree des Spielers aus und
## _process stellt den AnimationPlayer auf _anim_t (jeder Zug spielt eine halbe Schleife).
func _climb_anim(on: bool) -> bool:
	if not is_instance_valid(_player):
		return false
	var tree := _player.get("animation_tree") as AnimationTree
	if tree == null:
		return false
	var anim_player := tree.get_node_or_null(tree.anim_player) as AnimationPlayer
	if anim_player == null:
		return false
	if not on:
		if _anim_on:
			_anim_on = false
			if _anim_tween:
				_anim_tween.kill()
			anim_player.speed_scale = 1.0
			anim_player.stop()
			tree.active = true
		return true
	if not ResourceLoader.exists(CLIMB_ANIM_RES):
		return false
	var library := anim_player.get_animation_library(&"extra")
	if library == null:
		library = AnimationLibrary.new()
		anim_player.add_animation_library(&"extra", library)
	if not library.has_animation(CLIMB_ANIM):
		library.add_animation(CLIMB_ANIM, load(CLIMB_ANIM_RES))
	_anim_player = anim_player
	tree.active = false
	anim_player.play("extra/" + CLIMB_ANIM)
	anim_player.seek(0.0, true)
	anim_player.pause()
	_anim_on = true
	return true


## Spielt eine halbe Kletterschleife über "duration" Sekunden. Der AnimationPlayer läuft dafür
## selbst (Tempo angepasst) und hält danach an. Kein seek() aus _process: das überschrieb die
## Arm-IK, und die Hände blieben neben den Pickeln stehen.
func _advance_anim(duration: float) -> void:
	if not _anim_on or not is_instance_valid(_anim_player):
		return
	var anim := _anim_player.get_animation("extra/" + CLIMB_ANIM)
	if anim == null:
		return
	if _anim_tween:
		_anim_tween.kill()
	_anim_player.speed_scale = anim.length * 0.5 / maxf(duration, 0.05)
	_anim_player.play()
	_anim_tween = create_tween()
	_anim_tween.tween_interval(duration)
	_anim_tween.tween_callback(func() -> void:
		if _anim_on and is_instance_valid(_anim_player):
			_anim_player.pause())


func _hang_pose(on: bool) -> void:
	var playback = _player.get("playback")
	if playback == null:
		return
	var tree := _player.get("animation_tree") as AnimationTree
	if tree == null or not tree.active:
		return
	var anim := HANG_ANIM
	if on:
		if not (tree.tree_root as AnimationNodeStateMachine).has_node(anim):
			anim = "Jump_with_Arms_Open"
		playback.travel(anim)
	else:
		playback.travel("Idle_9")


func _set_ik(on: bool) -> void:
	if not is_instance_valid(_player) or _ik_on == on:
		return
	if _player.get("arm_ik") == null or not _player.has_method("blend_arm_ik"):
		return
	_ik_on = on
	_set_fist(on)
	# Einschalten sofort: die Pickel erscheinen in den Händen, die Hände dürfen nicht erst hinwandern
	_player.blend_arm_ik(on, on)


## Finger um den Stiel schließen (HandGrip-Modifier am Skelett des Spielers).
func _set_fist(on: bool) -> void:
	var sk := _skeleton()
	if sk == null:
		return
	var grip := sk.get_node_or_null("PickelFaust") as SkeletonModifier3D
	if grip == null:
		if not on:
			return
		grip = HAND_GRIP.new()
		grip.name = "PickelFaust"
		sk.add_child(grip)
	grip.active = on


func _set_hand_basis(hand: int, basis) -> void:
	var sk := _skeleton()
	var grip := sk.get_node_or_null("PickelFaust") if sk else null
	if grip:
		grip.set_hand_basis(hand, basis)


func _show_axes(on: bool) -> void:
	for hand in 2:
		if on and not is_instance_valid(_axes[hand]):
			_axes[hand] = _make_axe(hand)
		if is_instance_valid(_axes[hand]):
			_axes[hand].visible = on


func _make_axe(hand: int) -> Node3D:
	var holder := Node3D.new()
	holder.name = "PickelLinks" if hand == 0 else "PickelRechts"
	holder.top_level = true
	add_child(holder)
	var model: Node3D
	var prop = load("res://scripts/prop_mesh.gd")
	if prop.is_real_glb(AXE_GLB):
		model = (load(AXE_GLB) as PackedScene).instantiate() as Node3D
	else:
		# Platzhalter (Kasten mit Stiel entlang y): so drehen, dass er wie die GLB liegt.
		model = AXE_FALLBACK.instantiate() as Node3D
		model.basis = Basis(Vector3.BACK, deg_to_rad(27.0))
	holder.add_child(model)
	return holder


## Basis (Welt, mit Maßstab) eines Pickels, der im Eis steckt.
func _planted_basis(lean_deg := SHAFT_LEAN) -> Basis:
	var normal := global_basis.z.normalized()
	var lean := deg_to_rad(lean_deg)
	var shaft := (Vector3.UP * cos(lean) - normal * sin(lean)).normalized()
	var pick := (-normal * cos(lean) - Vector3.UP * sin(lean)).normalized()
	var world := Basis(shaft, pick, shaft.cross(pick).normalized())
	var local := Basis(AXE_SHAFT.normalized(), AXE_PICK.normalized(), Vector3.BACK)
	return (world * local.inverse()).orthonormalized().scaled(Vector3.ONE * AXE_SCALE)


## Lage beider Pickel und der Hände aus den Hauen-Punkten und dem Schwung.
func _pose_axes() -> void:
	if not is_instance_valid(_player):
		return
	var normal := global_basis.z.normalized()      # aus dem Eis heraus
	var across := global_basis.x.normalized()      # entlang der Wand
	var feet := _player.global_position
	var forward := -normal
	var local := Basis(AXE_SHAFT.normalized(), AXE_PICK.normalized(), Vector3.BACK)
	for hand in 2:
		var axe := _axes[hand]
		if not is_instance_valid(axe):
			continue
		var t := _swing_t[hand]
		var tip := to_global(_swing_from[hand].lerp(_anchor[hand], t))
		var lean := deg_to_rad(_lean[hand])
		if _unplug[hand]:
			# Herausziehen: der Kopf kippt von der Wand weg, die Haue kommt aus dem Eis
			lean -= deg_to_rad(UNPLUG_TILT) * t
		elif t < 1.0:
			# Ausholen und Einschlagen: der Kopf geht nach hinten weg und kommt im Bogen ins Eis
			var arc := sin(t * PI)
			tip += normal * arc * SWING_OUT
			lean -= deg_to_rad(SWING_BACK) * arc
		# Stiel: von der Hand zum Kopf, oben zur Wand geneigt; Haue zeigt ins Eis
		var shaft := (Vector3.UP * cos(lean) - normal * sin(lean)).normalized()
		var pick := (-normal * cos(lean) - Vector3.UP * sin(lean)).normalized()
		var z_axis := shaft.cross(pick).normalized()
		var world := Basis(shaft, pick, z_axis)
		var b := (world * local.inverse()).orthonormalized().scaled(Vector3.ONE * AXE_SCALE)
		var origin := tip - b * AXE_TIP
		# Die Hand hält den Pickel immer: liegt der Griff außer Reichweite der Schulter (Ausholen,
		# Hochziehen, Animation), rückt der ganze Pickel zur Hand hin, statt frei zu schweben.
		var reach := _arm_reach(hand)
		if _ik_on and reach > 0.0:
			var shoulder_pos := _shoulder_pos(hand)
			var grip_try := b * AXE_GRIP + origin
			var off := grip_try - shoulder_pos
			if off.length() > reach:
				origin -= off - off.normalized() * reach
		axe.global_transform = Transform3D(b, origin)
		if not _ik_on:
			continue
		var grip := axe.global_transform * AXE_GRIP
		var targets: Array = _player.get("hand_targets")
		var poles: Array = _player.get("elbow_poles")
		if targets.size() == 2 and poles.size() == 2:
			# Faust um den Stiel: die Handlängsachse steht quer zum Stiel (von der Schulter her),
			# der Daumen zeigt zum Kopf des Pickels; das Handgelenk liegt eine Handbreite davor.
			var up_shaft := (axe.global_basis * AXE_SHAFT).normalized()
			var long := grip - _shoulder_pos(hand)
			long = (long - up_shaft * long.dot(up_shaft)).normalized()
			var thumb := (up_shaft - long * long.dot(up_shaft)).normalized()
			var x_axis := thumb if hand == 0 else -thumb
			_set_hand_basis(hand, Basis(x_axis, long, x_axis.cross(long).normalized()))
			(targets[hand] as Node3D).global_position = grip - long * FIST_DEPTH
			var side := -1.0 if hand == 0 else 1.0
			var shoulder := feet + Vector3.UP * 1.35 + across * side * 0.18
			(poles[hand] as Node3D).global_position = shoulder + across * side * 0.55 + Vector3.DOWN * 0.35 - forward * 0.25
	_pose_feet(normal, across)


## Länge Oberarm + Unterarm (Weltmaß) mit etwas Reserve, 0 ohne Skelett.
func _arm_reach(hand: int) -> float:
	var sk := _skeleton()
	if sk == null:
		return 0.0
	if _reach[hand] <= 0.0:
		var side: String = ["Left", "Right"][hand]
		var a := sk.get_bone_global_rest(sk.find_bone("mixamorig_%sArm" % side)).origin
		var f := sk.get_bone_global_rest(sk.find_bone("mixamorig_%sForeArm" % side)).origin
		var h := sk.get_bone_global_rest(sk.find_bone("mixamorig_%sHand" % side)).origin
		var s := sk.global_basis.get_scale().x
		_reach[hand] = ((f - a).length() + (h - f).length()) * s * 0.97
	return _reach[hand]


## Schulter (Oberarm-Wurzel) in Weltkoordinaten, aus der aktuellen Animationspose.
func _shoulder_pos(hand: int) -> Vector3:
	var sk := _skeleton()
	var side: String = ["Left", "Right"][hand]
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_%sArm" % side)).origin


func _skeleton() -> Skeleton3D:
	if not is_instance_valid(_player):
		return null
	if not is_instance_valid(_skel):
		var found := _player.find_children("*", "Skeleton3D", true, false)
		_skel = found[0] if not found.is_empty() else null
		_reach = [0.0, 0.0]
	return _skel


func _pose_feet(normal: Vector3, across: Vector3) -> void:
	if not is_instance_valid(_leg_ik) or _leg_targets.size() != 2:
		return
	var feet := _player.global_position
	for foot in 2:
		var t := _feet_t[foot]
		var point := to_global(_feet_from[foot].lerp(_feet[foot], t))
		if t < 1.0:
			point += normal * sin(t * PI) * KICK_OUT   # Fuß kurz von der Wand weg, dann eintreten
		_leg_targets[foot].global_position = point
		var side := -1.0 if foot == 0 else 1.0
		# Knie zeigen zur Wand und leicht nach außen
		_knee_poles[foot].global_position = feet + Vector3.UP * 0.6 - normal * 0.8 + across * side * 0.25


## Einschlag: ein paar Eissplitter am Hauen-Punkt.
func _impact(hand: int) -> void:
	var chips := CPUParticles3D.new()
	chips.one_shot = true
	chips.amount = 14
	chips.lifetime = 0.6
	chips.explosiveness = 0.95
	chips.direction = Vector3(0, 0.4, 1)
	chips.spread = 55.0
	chips.initial_velocity_min = 1.2
	chips.initial_velocity_max = 2.6
	chips.gravity = Vector3(0, -9.0, 0)
	chips.scale_amount_min = 0.5
	chips.scale_amount_max = 1.2
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.03, 0.03, 0.03)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.95, 1.0)
	mat.roughness = 0.2
	mesh.material = mat
	chips.mesh = mesh
	add_child(chips)
	chips.position = _anchor[hand] + Vector3(0, 0, 0.05)
	chips.emitting = true
	get_tree().create_timer(1.2).timeout.connect(chips.queue_free)


func _exit_tree() -> void:
	for axe in _axes:
		if is_instance_valid(axe):
			axe.queue_free()


func _show() -> void:
	var key := GameState.action_label("ice_axe")
	if _climbing:
		# Nach dem ersten Zug kennt man die Tasten: Hinweis weg, damit er den Kletterer nicht verdeckt.
		if _step > 1:
			GameState.show_message("")
			return
		GameState.show_message("%s: weiter hoch\n%s: loslassen" % [key, GameState.action_label("jump")])
		return
	var text := hint % key if hint.contains("%s") else hint
	GameState.show_message(text)
