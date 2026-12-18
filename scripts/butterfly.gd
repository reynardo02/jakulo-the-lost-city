extends Node3D
## Blauer Falter im Blütenpfad (Grüner Pfad). Die Prinzessin wünscht sich fünf davon.
##
## Er sitzt auf einer Blüte (`anchors`, Weltpositionen) und flattert ein wenig hin und her.
## Rennt, sprintet oder springt der Spieler in `flee_radius` heran, fliegt er auf und setzt
## sich auf eine andere Blüte. Wer langsam (geduckt) bis auf `catch_radius` herankommt,
## fängt ihn mit BENUTZEN. Gefangene Falter zählt GameState als Item "butterfly"; das Flag
## "gp_falter_<id>" merkt sich, welcher schon weg ist (auch nach einem Tod).

const ITEM := "butterfly"
const GOAL := 5
const WING_COLOR := Color(0.12, 0.45, 1.0)
const SPEED_LIMIT := 3.2   # m/s: schneller als Schleichen gilt als Rennen
## Meshy-Modell (tools/blender/split_butterfly.py): Body, WingL, WingR, Kopf nach +z
const MODEL := "res://assets/animals/blue_butterfly.glb"

@export var butterfly_id: String = "1"
@export var anchors: PackedVector3Array = PackedVector3Array()
@export var flee_radius: float = 4.5
@export var catch_radius: float = 1.6
@export var flight_time: float = 2.4

enum State { PERCH, FLEE, CAUGHT }

var state := State.PERCH
var _anchor := 0
var _flap := 0.0
var _t := 0.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _wing_l: Node3D
var _wing_r: Node3D
var _flap_sign := 1.0   # Meshy-Flügel schlagen nach oben, die alten Platten nach unten
var _in_reach := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	if GameState.has_flag(_flag()):
		queue_free()
		return
	_rng.seed = hash(butterfly_id)
	_build()
	if anchors.is_empty():
		anchors.append(global_position)
	_anchor = _closest_anchor(global_position)
	global_position = anchors[_anchor]


func _flag() -> String:
	return "gp_falter_" + butterfly_id


func _build() -> void:
	if ResourceLoader.exists(MODEL) and _build_model():
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = WING_COLOR
	mat.emission_enabled = true
	mat.emission = WING_COLOR * 0.6
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.35
	var edge := StandardMaterial3D.new()
	edge.albedo_color = Color(0.05, 0.05, 0.08)
	edge.cull_mode = BaseMaterial3D.CULL_DISABLED
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.012
	capsule.height = 0.09
	capsule.material = edge
	body.mesh = capsule
	body.rotation.x = PI * 0.5
	add_child(body)
	_wing_l = _wing(mat, edge, -1.0)
	_wing_r = _wing(mat, edge, 1.0)
	scale = Vector3.ONE * 1.6


## Meshy-Falter: die beiden Flügel kommen an je ein Scharnier auf der Körperachse.
func _build_model() -> bool:
	var model := (load(MODEL) as PackedScene).instantiate() as Node3D
	add_child(model)
	var wl := model.find_child("WingL", true, false) as Node3D
	var wr := model.find_child("WingR", true, false) as Node3D
	if wl == null or wr == null:
		model.queue_free()
		return false
	_wing_l = Node3D.new()
	_wing_r = Node3D.new()
	add_child(_wing_l)
	add_child(_wing_r)
	for pair in [[wl, _wing_l], [wr, _wing_r]]:
		var wing: Node3D = pair[0]
		# Lage relativ zum Falter (nicht global, sonst käme die Weltposition doppelt dazu)
		var xf := model.transform * wing.transform
		if wing.get_parent() != model and wing.is_inside_tree():
			xf = global_transform.affine_inverse() * wing.global_transform
		wing.get_parent().remove_child(wing)
		(pair[1] as Node3D).add_child(wing)
		wing.transform = xf
	_flap_sign = -1.0
	scale = Vector3.ONE * 2.2   # 40 cm Spannweite: im Gras gut zu sehen
	return true


## Ein Flügel: Vorder- und Hinterflügel als zwei flache Platten mit dunklem Rand.
func _wing(mat: Material, edge: Material, side: float) -> Node3D:
	var hinge := Node3D.new()
	add_child(hinge)
	for part in [[Vector2(0.08, 0.06), Vector3(0.045, 0, 0.02)], [Vector2(0.06, 0.05), Vector3(0.035, 0, -0.03)]]:
		var size: Vector2 = part[0]
		var pos: Vector3 = part[1]
		var rim := MeshInstance3D.new()
		var rim_mesh := PlaneMesh.new()
		rim_mesh.size = size * 1.12
		rim_mesh.material = edge
		rim.mesh = rim_mesh
		rim.position = Vector3(pos.x * side, -0.001, pos.z)
		hinge.add_child(rim)
		var wing := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = size
		plane.material = mat
		wing.mesh = plane
		wing.position = Vector3(pos.x * side, 0.0, pos.z)
		hinge.add_child(wing)
	hinge.set_meta("side", side)
	return hinge


func _physics_process(delta: float) -> void:
	_flap += delta * (22.0 if state == State.FLEE else 7.0)
	var open := (sin(_flap) * 0.5 + 0.5) * (1.3 if state == State.FLEE else 0.9)
	if _wing_l:
		_wing_l.rotation.z = open * _flap_sign
		_wing_r.rotation.z = -open * _flap_sign
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	match state:
		State.PERCH:
			_t += delta
			var anchor := anchors[_anchor]
			global_position = anchor + Vector3(sin(_t * 1.3) * 0.12, 0.08 + absf(sin(_t * 2.1)) * 0.1, cos(_t * 0.9) * 0.12)
			rotation.y = _t * 0.4
			if player:
				_check_player(player)
		State.FLEE:
			_t += delta / flight_time
			var k := clampf(_t, 0.0, 1.0)
			var pos := _from.lerp(_to, k)
			pos.y += sin(k * PI) * 3.0 + sin(_t * 30.0) * 0.08
			var dir := _to - _from
			if dir.length() > 0.01:
				rotation.y = atan2(dir.x, dir.z)
			global_position = pos
			if k >= 1.0:
				state = State.PERCH
				_t = 0.0


func _check_player(player: CharacterBody3D) -> void:
	var flat := player.global_position - global_position
	flat.y = 0.0
	var dist := flat.length()
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	if dist < flee_radius and (speed > SPEED_LIMIT or not player.is_on_floor()):
		_set_reach(false)
		flee()
		return
	_set_reach(dist < catch_radius and player.is_physics_processing())


func _set_reach(value: bool) -> void:
	if value == _in_reach:
		return
	_in_reach = value
	if value:
		GameState.show_message("%s: Falter fangen" % GameState.action_label("interact"))
	else:
		GameState.show_message("")


func _unhandled_input(event: InputEvent) -> void:
	if state != State.PERCH or not _in_reach or not event.is_action_pressed("interact"):
		return
	get_viewport().set_input_as_handled()
	catch()


## Aufscheuchen: zu einer anderen Blüte, mindestens 6 m weit weg.
func flee() -> void:
	if state != State.PERCH:
		return
	var options: Array[int] = []
	for i in anchors.size():
		if i != _anchor and anchors[i].distance_to(anchors[_anchor]) > 6.0:
			options.append(i)
	if options.is_empty():
		for i in anchors.size():
			if i != _anchor:
				options.append(i)
	if options.is_empty():
		return
	_anchor = options[_rng.randi_range(0, options.size() - 1)]
	_from = global_position
	_to = anchors[_anchor]
	_t = 0.0
	state = State.FLEE


## Nur zum Ansehen (Schild-Szene): fliegt nach `to` und verschwindet dort.
func fly_away(to: Vector3) -> void:
	_from = global_position
	_to = to
	_t = 0.0
	state = State.FLEE
	set_physics_process(true)
	get_tree().create_timer(flight_time + 0.1).timeout.connect(queue_free)


func catch() -> void:
	if state == State.CAUGHT:
		return
	state = State.CAUGHT
	_set_reach(false)
	GameState.set_flag(_flag())
	GameState.add_item(ITEM)
	var count := GameState.get_item_count(ITEM)
	if count >= GOAL:
		GameState.flash_message("Fünf blaue Falter! Zurück zur Prinzessin.", 3.0)
	else:
		GameState.flash_message("Blauer Falter gefangen (%d/%d)" % [count, GOAL], 2.0)
	# Der Spieler greift zu; im Moment des Zugreifens fliegt der Falter in die Hand.
	var player := get_tree().get_first_node_in_group("player")
	var grab := player.get_node_or_null("Greifen") if player else null
	if grab and grab.start_grab(global_position):
		set_physics_process(false)
		await grab.grabbed
		# in der Hand mitgehen, bis der Spieler ihn wegsteckt
		var follow := func(_f: float): global_position = grab.hand_position()
		var in_hand := create_tween()
		in_hand.tween_method(follow, 0.0, 1.0, maxf(grab.STASH_AT - grab.GRAB_AT, 0.05))
		in_hand.tween_property(self, "scale", Vector3.ONE * 0.05, 0.2)
		in_hand.parallel().tween_method(follow, 0.0, 1.0, 0.2)
		in_hand.tween_callback(queue_free)
		return
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3.ONE * 0.05, 0.35)
	tween.tween_callback(queue_free)


func _closest_anchor(pos: Vector3) -> int:
	var best := 0
	for i in anchors.size():
		if anchors[i].distance_to(pos) < anchors[best].distance_to(pos):
			best = i
	return best
