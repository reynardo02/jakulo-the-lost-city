extends Node
## Kiste schieben (Schaltkammer): Der Spieler packt die Kiste von einer Seite und schiebt sie
## nur auf dieser Achse, vor und zurück (Ziehen geht auch, damit sie nirgends festsitzt).
## Er läuft dabei nicht selbst: Dieses Skript bewegt Kiste und Spieler gemeinsam, langsam,
## und prüft vorher per Formabfrage, ob Kiste und Spieler dort Platz haben.
## Animation: Meshy "Push and Walk Forward", aufs Spielerskelett übertragen
## (assets/character/anims/push.res), als Schleife "Schieben" und Standbild "Schieben_Halten".

signal moved

const ANIM_RES := "res://assets/character/anims/push.res"
const STATE := "Schieben"
const HOLD_STATE := "Schieben_Halten"
## Schleife aus der Originalanimation (s): zwei Schritte, Anfang und Ende passen zusammen.
const LOOP_START := 3.7
const LOOP_END := 5.37
## Die Originalanimation schiebt mit 0,6 m/s; hier geht es etwas schneller.
const ANIM_SPEED := 1.5
const PUSH_SPEED := 0.9
## Abstand Kistenkante -> Spielermitte (m): Luft für die Arme.
const REACH := 0.47

var player: CharacterBody3D
var crate: StaticBody3D
var active := false
var axis := Vector3.FORWARD
var _ready_anim := false


func setup(p: CharacterBody3D, c: StaticBody3D) -> void:
	player = p
	crate = c
	_setup_states.call_deferred()


func _setup_states() -> void:
	var tree := player.get("animation_tree") as AnimationTree
	if tree == null or not ResourceLoader.exists(ANIM_RES):
		return
	var anim_player := tree.get_node_or_null(tree.anim_player) as AnimationPlayer
	var machine := tree.tree_root as AnimationNodeStateMachine
	if anim_player == null or machine == null:
		return
	var library := anim_player.get_animation_library(&"extra")
	if library == null:
		library = AnimationLibrary.new()
		anim_player.add_animation_library(&"extra", library)
	var source := load(ANIM_RES) as Animation
	if not library.has_animation(STATE):
		library.add_animation(STATE, _cut(source, LOOP_START, LOOP_END, true))
	if not library.has_animation(HOLD_STATE):
		library.add_animation(HOLD_STATE, _cut(source, LOOP_START, LOOP_START + 0.05, true))
	for state in [STATE, HOLD_STATE]:
		if machine.has_node(state):
			continue
		var node := AnimationNodeAnimation.new()
		node.animation = "extra/" + state
		machine.add_node(state, node)
	for a in [STATE, HOLD_STATE, "Idle_9", "Walking"]:
		for b in [STATE, HOLD_STATE, "Idle_9", "Walking"]:
			if a == b or not machine.has_node(a) or not machine.has_node(b) or machine.has_transition(a, b):
				continue
			var transition := AnimationNodeStateMachineTransition.new()
			transition.xfade_time = 0.2
			machine.add_transition(a, b, transition)
	_ready_anim = true


## Ausschnitt von `from` bis `to`, ANIM_SPEED-fach schneller.
func _cut(source: Animation, from: float, to: float, loop: bool) -> Animation:
	var out := Animation.new()
	out.length = (to - from) / ANIM_SPEED
	out.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	for t in source.get_track_count():
		var track := out.add_track(source.track_get_type(t))
		out.track_set_path(track, source.track_get_path(t))
		var type := source.track_get_type(t)
		# Anfang und Ende genau auf die Schnittpunkte legen, damit die Schleife nicht springt.
		for time in [from, to]:
			var value: Variant
			match type:
				Animation.TYPE_ROTATION_3D:
					value = source.rotation_track_interpolate(t, time)
				Animation.TYPE_POSITION_3D:
					value = source.position_track_interpolate(t, time)
				Animation.TYPE_SCALE_3D:
					value = source.scale_track_interpolate(t, time)
				_:
					continue
			out.track_insert_key(track, (time - from) / ANIM_SPEED, value)
		for k in source.track_get_key_count(t):
			var key_time := source.track_get_key_time(t, k)
			if key_time > from + 0.001 and key_time < to - 0.001:
				out.track_insert_key(track, (key_time - from) / ANIM_SPEED, source.track_get_key_value(t, k))
	return out


## Packt die Kiste von der Seite, auf der der Spieler steht. false, wenn er zu weit weg ist.
func grab() -> bool:
	var flat := crate.global_position - player.global_position
	flat.y = 0.0
	if flat.length() > 2.0:
		return false
	axis = Vector3(signf(flat.x), 0, 0) if absf(flat.x) > absf(flat.z) else Vector3(0, 0, signf(flat.z))
	if axis == Vector3.ZERO:
		axis = Vector3.FORWARD
	var spot := crate.global_position - axis * (_half().dot(axis.abs()) + REACH)
	spot.y = player.global_position.y
	player.global_position = spot
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	player.visuals.global_rotation.y = atan2(axis.x, axis.z)
	player.set_physics_process(false)
	active = true
	_anim(HOLD_STATE)
	return true


func release() -> void:
	if not active:
		return
	active = false
	player.set("action_anim", "")
	player.set_physics_process(true)


func _anim(state: String) -> void:
	if not _ready_anim:
		return
	player.set("action_anim", state)
	var playback = player.get("playback")
	if playback and playback.get_current_node() != state:
		playback.travel(state)


func _physics_process(delta: float) -> void:
	if not active:
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var pivot := player.get_node("CameraPivot") as Node3D
	var basis := pivot.global_transform.basis
	var direction := -(basis.x * input.x + basis.z * input.y)
	direction.y = 0.0
	push(direction.dot(axis) * PUSH_SPEED * delta)


## Schiebt (positiv) oder zieht (negativ) um `step` Meter, soweit Platz ist.
func push(step: float) -> void:
	if absf(step) < 0.0005:
		_anim(HOLD_STATE)
		return
	var move := axis * step
	if not _free(crate.global_position + move, player.global_position + move):
		_anim(HOLD_STATE)
		return
	crate.global_position += move
	player.global_position += move
	player.visuals.global_rotation.y = atan2(axis.x, axis.z)
	_anim(STATE)
	moved.emit()


## Halbe Kistengröße aus ihrer Kollisionsform (CollisionShape3D "Form").
func _half() -> Vector3:
	var form := crate.get_node_or_null("Form") as CollisionShape3D
	if form and form.shape is BoxShape3D:
		return (form.shape as BoxShape3D).size / 2
	return Vector3.ONE * 0.475


func _free(crate_pos: Vector3, player_pos: Vector3) -> bool:
	var space := crate.get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	var half := _half()
	box.size = Vector3(half.x * 2 - 0.06, 0.8, half.z * 2 - 0.06)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = Transform3D(Basis(), crate_pos + Vector3.UP * 0.55)
	query.exclude = [crate.get_rid(), player.get_rid()]
	if not space.intersect_shape(query, 1).is_empty():
		return false
	var body := CapsuleShape3D.new()
	body.radius = 0.3
	body.height = 1.4
	query.shape = body
	query.transform = Transform3D(Basis(), player_pos + Vector3.UP * 0.95)
	return space.intersect_shape(query, 1).is_empty()
