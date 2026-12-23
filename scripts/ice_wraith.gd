extends CharacterBody3D
## Eiswicht (Level 6): etwa 2 m großer Gegner aus Eisbrocken. Steckt in einer Eissäule
## (`column`), bis der Spieler auf `wake_radius` herankommt, dann bricht er heraus.
## Er geht langsam (`walk_speed`) auf den Spieler zu, bleibt aber in der Nähe seines
## Platzes (`leash`, sonst kehrt er um). Vor jedem Hieb bleibt er `windup_time` stehen und
## holt sichtbar aus; der Hieb trifft auf `strike_radius`, kostet ein Leben und stößt zurück.
## Steht der Spieler weiter weg (`throw_min`..`throw_max`), wirft er Eiszapfen: ein roter Ring
## zeigt vorher, wo sie einschlagen. Drei Tritte (kick_attack.gd) oder ein Pickel-Wirbel
## (spin_attack.gd) zerschlagen ihn; mit jedem Tritt bricht sichtbar Panzer ab und sein Kern
## leuchtet heller. Beim Ausholen lässt er sich nicht unterbrechen, sonst taumelt er nach
## einem Tritt. Dann fallen `coin_reward` Münzen. Schlinge und Dynamit betäuben ihn nur
## `stun_time` Sekunden. Höchstens `max_awake` Eiswichte in Spielernähe sind gleichzeitig wach.

signal defeated

const MODEL_GLB := "res://assets/level6/eiswicht.glb"
## Gehanimation aus dem Meshy-Rig (nur Skelett), wird in den AnimationPlayer des Modells kopiert.
const WALK_GLB := "res://assets/level6/eiswicht_gehen.glb"
## Meshy "Charged Ground Slam": Arme hoch bis 1,3 s, die Fäuste treffen den Boden nach 1,85 s,
## danach richtet er sich bis 3,03 s wieder auf. Beim Ausholen läuft sie so schnell, dass der
## Aufschlag genau am Ende von `windup_time` liegt, das Aufrichten danach in normaler Zeit.
## Ihr erstes Bild (aufrecht stehend) dient als Stehpose.
const SLAM_IMPACT := 1.85
## So weit vor ihm (m) schlagen die Fäuste auf; dort liegt die Mitte des Warnrings.
const IMPACT_OFFSET := 0.9
## Drehgeschwindigkeit (rad/s) beim Gehen; beim Ausholen dreht er nur in der ersten Hälfte nach.
const TURN_SPEED := 3.5
## Das Meshy-Eis ist fast weiß und metallisch, auf Schnee kaum zu sehen: dunkler, blauer Grundton.
const ICE_TINT := Color(0.42, 0.62, 0.95)
const RIM_SHADER := preload("res://assets/level6/ice_rim.gdshader")
const GROWL := preload("res://assets/music/sounds/wraith_growl.wav")
const SLAM := preload("res://assets/music/sounds/wraith_slam.wav")
## Stehen, Getroffen, Sterben, Werfen (Meshy, tools/act2/extract_wraith_anims.gd).
const ANIMS_RES := "res://assets/level6/eiswicht_anims.res"
## "Over Shoulder Throw": genutzt wird nur der Teil ab THROW_FROM (Arme hoch), losgelassen
## wird bei THROW_RELEASE, bei THROW_END steht er wieder.
const THROW_FROM := 1.9
const THROW_RELEASE := 2.6
const THROW_END := 3.05
const THROW_FLIGHT := 0.75
const HIT_TIME := 0.75
const DEATH_SPEED := 1.3
## Nach so vielen Sekunden Sterbeanimation liegt er am Boden und zerspringt.
const DEATH_SHATTER := 1.05
const WHOOSH := preload("res://assets/music/sounds/stone_whoosh.wav")
const COIN_SCENE := "res://scenes/coin.tscn"
const SHARD_COLOR := Color(0.75, 0.9, 1.0)
const CRACK := preload("res://assets/music/sounds/stone_hit.wav")
const SMASH := preload("res://assets/music/sounds/stone_hit_2.wav")

enum State { DORMANT, EMERGING, CHASE, WINDUP, STRIKE, STUNNED, DEAD, THROW, HIT, DYING }

@export var column: NodePath
@export var wake_radius := 8.0
@export var walk_speed := 1.6
@export var leash := 5.0
@export var windup_time := 1.3
## Radius des Aufschlags um IMPACT_OFFSET vor ihm (= Warnring).
@export var strike_radius := 1.4
## Nach dem Schlag richtet er sich so lange auf (s): Zeit für einen Wirbel.
@export var recover_time := 1.2
@export var knockback_force := 6.0
@export var stun_time := 3.0
@export var coin_reward := 2
@export var max_awake := 3
## Nur Eiswichte so nah am Spieler (m) zählen für max_awake.
@export var near_radius := 20.0
## Tritte bis zum Zerspringen; ein Wirbel-Treffer zählt so viel wie alle.
@export var max_health := 3
@export var throw_min := 4.0
@export var throw_max := 10.0
@export var throw_cooldown := 4.5
@export var throw_radius := 1.1
@export var height := 2.0
@export var note_id := "ice_wraith"
@export var title := "Eiswicht"

var state := State.DORMANT
var health := 3
var _throw_cool := 2.0
var _throw_target := Vector3.ZERO
var _throw_ring: Node3D
var _released := false
var _anim_hit := ""
var _anim_death := ""
var _anim_throw := ""
var _right_hand: BoneAttachment3D
var _chest: BoneAttachment3D
var _core: MeshInstance3D
var _core_light: OmniLight3D
var _home := Vector3.ZERO
var _timer := 0.0
var _model: Node3D
var _anim: AnimationPlayer
var _anim_walk := ""
var _anim_attack := ""
var _anim_idle := ""
var _glow: OmniLight3D
var _sound: AudioStreamPlayer3D
var _fallback := false
var _anim_len := 0.0
var _marker: Node3D
var _marker_fill: MeshInstance3D
var _fists: Array[OmniLight3D] = []
var _materials: Array[StandardMaterial3D] = []
var _rim: ShaderMaterial


func _ready() -> void:
	add_to_group("ice_wraith")
	add_to_group("spin_target")
	add_to_group("sling_target")
	add_to_group("blast_victim")
	add_to_group("kick_target")
	health = max_health
	_home = global_position
	_build_model()
	_glow = OmniLight3D.new()
	_glow.light_color = Color(0.55, 0.85, 1.0)
	_glow.light_energy = 0.0
	_glow.omni_range = 3.5
	_glow.position = Vector3(0, height * 0.6, 0)
	add_child(_glow)
	_sound = AudioStreamPlayer3D.new()
	_sound.unit_size = 8.0
	add_child(_sound)
	# Schlafend: unsichtbar und ohne Kollision in der Säule
	_model.visible = false
	collision_layer = 0


func is_awake() -> bool:
	return state != State.DORMANT and state != State.DEAD and state != State.DYING


func can_be_kicked() -> bool:
	return is_awake() and state != State.EMERGING


func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if player == null or state == State.DEAD:
		return
	var flat := player.global_position - global_position
	var dy := absf(flat.y)
	flat.y = 0.0
	var distance := flat.length()
	var dir := flat / distance if distance > 0.05 else _forward()
	_timer -= delta
	_throw_cool -= delta
	match state:
		State.DORMANT:
			if distance <= wake_radius and dy < 3.0 and _awake_count() < max_awake:
				emerge()
			return
		State.EMERGING:
			_turn(dir, delta)
			if _timer <= 0.0:
				state = State.CHASE
				collision_layer = 1
		State.CHASE:
			if _throw_cool <= 0.0 and distance >= throw_min and distance <= throw_max and dy < 3.0 and _sees(player):
				_begin_throw(player)
			else:
				_chase(dir, distance, dy, delta)
		State.THROW:
			if not _released:
				_turn(dir, delta, TURN_SPEED * 0.8)
				if _timer <= 0.0:
					_release_icicle()
			elif _timer <= 0.0:
				state = State.CHASE
				_idle(0.35)
		State.HIT:
			if _timer <= 0.0:
				state = State.CHASE
				_idle(0.3)
		State.DYING:
			if _timer <= 0.0:
				_shatter()
		State.WINDUP:
			var k := 1.0 - clampf(_timer / windup_time, 0.0, 1.0)
			# In der ersten Hälfte dreht er noch zum Spieler, danach steht die Schlagrichtung fest.
			if k < 0.5:
				_turn(dir, delta, TURN_SPEED * 0.6)
			_glow.light_energy = 0.4 + 1.6 * k
			for light in _fists:
				light.light_energy = 3.0 * k * k
			_set_rim(0.35 + 1.4 * k * k)
			_update_marker(k)
			if _fallback:
				_model.rotation.x = -0.35 * k
			if _timer <= 0.0:
				_strike(player)
		State.STRIKE:
			if _fallback:
				_model.rotation.x = lerpf(_model.rotation.x, 0.0, 0.2)
			if _timer <= 0.0:
				_glow.light_energy = 0.4
				state = State.CHASE
				_idle()
		State.STUNNED:
			if _timer <= 0.0:
				state = State.CHASE
				_set_tint(Color(1.0, 1.0, 1.0).lerp(Color(0.7, 0.85, 1.0), 1.0 - float(health) / float(maxi(max_health, 1))))
				_idle()
	if not is_on_floor():
		velocity.y += get_gravity().y * delta
	else:
		velocity.y = 0.0
	if state == State.HIT or state == State.DYING:
		# Rückstoß eines Tritts läuft aus
		velocity.x = move_toward(velocity.x, 0.0, 6.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 6.0 * delta)
	move_and_slide()
	if global_position.y < _home.y - 6.0:
		# in eine Spalte gestürzt
		state = State.DEAD
		_remove_marker()
		_cancel_throw()
		queue_free()


## Gehen, Warten am Rand seines Platzes, Heimkehren, Ausholen.
func _chase(dir: Vector3, distance: float, dy: float, delta: float) -> void:
	var from_home := global_position - _home
	from_home.y = 0.0
	if distance <= IMPACT_OFFSET + strike_radius - 0.2 and dy < 2.0:
		_begin_windup(dir)
	elif distance < wake_radius + 4.0 and dy < 3.0:
		var next := global_position + dir * maxf(walk_speed * delta, 0.05) - _home
		next.y = 0.0
		if next.length() > leash and next.length() > from_home.length():
			# Am Rand seines Platzes: stehen bleiben und den Spieler ansehen statt hin und her
			# zu zappeln.
			_stop()
			_turn(dir, delta)
		else:
			_walk(dir, delta)
	elif from_home.length() > 0.5:
		_walk(-from_home.normalized(), delta)
	else:
		_stop()


func _begin_windup(dir: Vector3) -> void:
	state = State.WINDUP
	_timer = windup_time
	velocity.x = 0.0
	velocity.z = 0.0
	if _anim_attack != "":
		_play(_anim_attack, SLAM_IMPACT / maxf(windup_time, 0.1), 0.15, 0.0)
	_turn(dir, 1.0, 0.6)
	_sound.stream = GROWL
	_sound.pitch_scale = 1.0
	_sound.play()
	_show_marker()


func _awake_count() -> int:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var n := 0
	for node in get_tree().get_nodes_in_group("ice_wraith"):
		if node == self or not node.is_awake():
			continue
		if player and (node as Node3D).global_position.distance_to(player.global_position) > near_radius:
			continue   # weit hinten zurückgelassen
		n += 1
	return n


## Bricht aus der Säule (auch für Tests).
func emerge() -> void:
	if state != State.DORMANT or _awake_count() >= max_awake:
		return
	state = State.EMERGING
	_timer = 0.9
	_throw_cool = 2.5
	_model.visible = true
	_idle(0.0)
	var col := get_node_or_null(column) as Node3D
	if col:
		for child in col.get_children():
			if child is CollisionShape3D:
				(child as CollisionShape3D).set_deferred("disabled", true)
			elif child is Node3D:
				(child as Node3D).visible = false
		_shards(col.global_position + Vector3(0, 1.6, 0), 40, 3.5)
	var rest := _model.scale
	_model.scale = rest * 0.4
	var tween := create_tween()
	tween.tween_property(_model, "scale", rest, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_glow.light_energy = 0.4
	_sound.stream = SMASH
	_sound.pitch_scale = 1.0
	_sound.play()
	if note_id != "" and GameState.unlock_note(note_id):
		GameState.flash_message("Ein %s! Raus aus dem roten Ring, dann treten (%s)." % [title, GameState.action_label("kick")], 2.8)


func _walk(dir: Vector3, delta: float) -> void:
	velocity.x = dir.x * walk_speed
	velocity.z = dir.z * walk_speed
	_turn(dir, delta)
	if _anim_walk != "":
		_play(_anim_walk, 1.0, 0.3)
	if _fallback:
		_model.position.y = absf(sin(Time.get_ticks_msec() * 0.006)) * 0.06


func _stop() -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_idle()
	if _fallback:
		_model.position.y = 0.0


func _forward() -> Vector3:
	return Vector3(sin(_model.rotation.y), 0.0, cos(_model.rotation.y))


## Dreht das Modell gleichmäßig in Richtung `dir` (kein Umspringen von einem Bild aufs nächste).
func _turn(dir: Vector3, delta: float, speed := TURN_SPEED) -> void:
	if dir.length_squared() > 0.001:
		_model.rotation.y = rotate_toward(_model.rotation.y, atan2(dir.x, dir.z), speed * delta)


func _impact_point() -> Vector3:
	return global_position + _forward() * IMPACT_OFFSET


func _strike(player: CharacterBody3D) -> void:
	state = State.STRIKE
	_timer = recover_time
	if _anim_attack != "":
		# Rest der Animation (Aufrichten) in normaler Zeit, gestreckt auf recover_time
		_anim.speed_scale = 1.0
		_anim.play(_anim_attack, 0.0, maxf(_anim_len - SLAM_IMPACT, 0.1) / maxf(recover_time, 0.1))
		_anim.seek(SLAM_IMPACT, true)
	for light in _fists:
		light.light_energy = 0.0
	_set_rim(0.35)
	var at := _impact_point()
	_remove_marker()
	_sound.stream = SLAM
	_sound.pitch_scale = 1.0
	_sound.play()
	_shockwave(at)
	_shards(at + Vector3(0, 0.2, 0), 18, 3.0)
	_snow_burst(at)
	var to_player := player.global_position - at
	var dy := absf(to_player.y)
	to_player.y = 0.0
	# Wer während des Ausholens aus dem Ring gegangen ist, wird verfehlt.
	if to_player.length() <= strike_radius + 0.35 and dy < 2.0 and not _rolling(player) \
			and not GameState.try_block(player, global_position):
		GameState.hurt(player, "Der %s schlägt zu!" % title)
		var push := player.global_position - global_position
		push.y = 0.0
		push = push.normalized() if push.length() > 0.05 else _forward()
		if player.has_method("knockback"):
			player.knockback(push * knockback_force)


## Treffer des Pickel-Wirbels (spin_attack.gd): zerschlägt ihn auf einen Schlag.
func spin_hit(from: Vector3) -> void:
	_damage(max_health, from)


## Tritt des Spielers (kick_attack.gd): ein Drittel.
func kick_hit(from: Vector3) -> void:
	_damage(1, from)


func _damage(amount: int, from: Vector3) -> void:
	if not is_awake():
		return
	if state == State.EMERGING:
		state = State.CHASE
		collision_layer = 1
	health -= amount
	var push := global_position - from
	push.y = 0.0
	push = push.normalized() if push.length() > 0.05 else -_forward()
	_shards(global_position + Vector3(0, height * 0.6, 0) - push * 0.3, 24, 3.0)
	if health <= 0:
		_die(push)
		return
	_sound.stream = CRACK
	_sound.pitch_scale = 1.0
	_sound.play()
	_break_shell()
	if state == State.WINDUP:
		# Beim Ausholen ist er nicht aufzuhalten: der Schlag kommt trotzdem.
		return
	if state == State.THROW and _released:
		return
	_cancel_attack()
	_cancel_throw()
	state = State.HIT
	_timer = HIT_TIME
	velocity.x = push.x * 1.6
	velocity.z = push.z * 1.6
	_turn(-push, 1.0, 20.0)
	if _anim_hit != "":
		_play(_anim_hit, 1.5, 0.08, 0.0)


## Panzer bricht ab: Brocken fliegen, der Kern in der Brust leuchtet heller.
func _break_shell() -> void:
	var lost := 1.0 - float(health) / float(maxi(max_health, 1))
	_chunks(global_position + Vector3(0, height * 0.65, 0), 8 + int(10 * lost))
	_model.scale *= 0.95
	_set_tint(Color(1.0, 1.0, 1.0).lerp(Color(0.7, 0.85, 1.0), lost))
	if _core:
		_core.visible = true
		_core.scale = Vector3.ONE * (0.6 + 0.6 * lost)
		_core_light.light_energy = 1.0 + 2.5 * lost
	GameState.flash_message(_hit_text(), 1.2)


func _hit_text() -> String:
	return "Der Panzer bricht!" if health > 1 else "Noch ein Treffer!"


func _die(push: Vector3) -> void:
	_cancel_attack()
	_cancel_throw()
	state = State.DYING
	remove_from_group("spin_target")
	remove_from_group("sling_target")
	remove_from_group("blast_victim")
	remove_from_group("kick_target")
	collision_layer = 0
	velocity.x = push.x * 1.2
	velocity.z = push.z * 1.2
	_turn(-push, 1.0, 20.0)
	_sound.stream = CRACK
	_sound.pitch_scale = 1.0
	_sound.play()
	if _anim_death != "":
		_play(_anim_death, DEATH_SPEED, 0.1, 0.0)
		_timer = DEATH_SHATTER
	else:
		_timer = 0.0
	if _core:
		_core_light.light_energy = 4.0


func _shatter() -> void:
	if state == State.DEAD:
		return
	state = State.DEAD
	_cancel_throw()
	remove_from_group("kick_target")
	remove_from_group("spin_target")
	remove_from_group("sling_target")
	remove_from_group("blast_victim")
	collision_layer = 0
	velocity = Vector3.ZERO
	_shards(global_position + Vector3(0, height * 0.25, 0) + _forward() * -0.8, 60, 4.0)
	_chunks(global_position + Vector3(0, 0.4, 0) + _forward() * -0.8, 14)
	if _core:
		_core.visible = false
		_core_light.light_energy = 0.0
	_sound.stream = SMASH
	_sound.pitch_scale = 1.0
	_sound.play()
	_glow.light_energy = 3.0
	var tween := create_tween().set_parallel()
	tween.tween_property(_model, "scale", _model.scale * 0.05, 0.35).set_ease(Tween.EASE_IN)
	tween.tween_property(_glow, "light_energy", 0.0, 0.8)
	tween.chain().tween_callback(func() -> void: _model.visible = false)
	_drop_coins()
	defeated.emit()
	GameState.flash_message("%s zerschlagen!" % title, 1.4)
	get_tree().create_timer(1.6).timeout.connect(queue_free)


func _drop_coins() -> void:
	var packed := load(COIN_SCENE) as PackedScene
	for i in coin_reward:
		var coin := packed.instantiate() as Node3D
		get_parent().add_child(coin)
		var a := TAU * float(i) / float(maxi(coin_reward, 1)) + 0.6
		coin.global_position = global_position + Vector3(cos(a) * 0.8, 0.85, sin(a) * 0.8)
		coin.scale = Vector3.ONE * 2.0


# ---------- Eiszapfen werfen ----------

## Freie Sicht vom Kopf zum Spieler (keine Wand, keine Passgrenze dazwischen)?
func _sees(player: Node3D) -> bool:
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * height * 0.85, player.global_position + Vector3.UP * 1.0)
	query.exclude = [get_rid(), (player as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty()


func _begin_throw(player: Node3D) -> void:
	state = State.THROW
	_released = false
	_timer = THROW_RELEASE - THROW_FROM
	velocity.x = 0.0
	velocity.z = 0.0
	_throw_target = _ground_at(player.global_position)
	_cancel_throw()
	_throw_ring = _make_ring(throw_radius)
	get_parent().add_child(_throw_ring)
	_throw_ring.global_position = _throw_target + Vector3.UP * 0.06
	if _anim_throw != "":
		_play(_anim_throw, 1.0, 0.2, THROW_FROM)
	_sound.stream = GROWL
	_sound.pitch_scale = 1.3
	_sound.play()
	var fill := _throw_ring.get_node("Fuellung") as Node3D
	var tween := _throw_ring.create_tween()
	fill.scale = Vector3(0.08, 1.0, 0.08)
	tween.tween_property(fill, "scale", Vector3.ONE, _timer + THROW_FLIGHT)


func _cancel_throw() -> void:
	if is_instance_valid(_throw_ring) and not _released:
		_throw_ring.queue_free()
	_throw_ring = null


## Wirft den Eiszapfen von der rechten Hand im Bogen auf den Ring.
func _release_icicle() -> void:
	_released = true
	_timer = THROW_END - THROW_RELEASE
	_throw_cool = throw_cooldown
	_sound.stream = WHOOSH
	_sound.pitch_scale = 0.7
	_sound.play()
	var from := _right_hand.global_position if is_instance_valid(_right_hand) else global_position + Vector3.UP * height
	var target := _throw_target
	var ring := _throw_ring
	_throw_ring = null
	var icicle := _make_icicle()
	get_parent().add_child(icicle)
	icicle.global_position = from
	var radius := throw_radius
	var level := get_parent()
	var tween := icicle.create_tween()
	tween.tween_method(func(t: float) -> void:
		var pos := from.lerp(target, t) + Vector3.UP * (4.0 * 2.0 * t * (1.0 - t))
		var ahead := from.lerp(target, minf(t + 0.05, 1.0)) + Vector3.UP * (4.0 * 2.0 * minf(t + 0.05, 1.0) * (1.0 - minf(t + 0.05, 1.0)))
		icicle.global_position = pos
		if ahead.distance_squared_to(pos) > 0.0001:
			icicle.look_at(ahead, Vector3.UP if absf((ahead - pos).normalized().y) < 0.98 else Vector3.RIGHT)
		, 0.0, 1.0, THROW_FLIGHT)
	tween.tween_callback(func() -> void:
		_icicle_lands(level, target, radius)
		if is_instance_valid(ring):
			ring.queue_free()
		icicle.queue_free())


## Einschlag: Splitter, Krachen, und wer noch im Ring steht, verliert ein Leben.
static func _icicle_lands(level: Node, at: Vector3, radius: float) -> void:
	if not is_instance_valid(level) or not level.is_inside_tree():
		return
	var tree := level.get_tree()
	var burst := CPUParticles3D.new()
	burst.one_shot = true
	burst.amount = 30
	burst.lifetime = 0.9
	burst.explosiveness = 0.95
	burst.direction = Vector3.UP
	burst.spread = 70.0
	burst.initial_velocity_min = 1.5
	burst.initial_velocity_max = 3.5
	burst.gravity = Vector3(0, -9.8, 0)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.08, 0.08, 0.05)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = SHARD_COLOR
	mesh.material = mat
	burst.mesh = mesh
	level.add_child(burst)
	burst.global_position = at + Vector3.UP * 0.2
	burst.emitting = true
	tree.create_timer(1.3).timeout.connect(burst.queue_free)
	var sound := AudioStreamPlayer3D.new()
	sound.stream = CRACK
	sound.unit_size = 8.0
	level.add_child(sound)
	sound.global_position = at
	sound.play()
	tree.create_timer(1.0).timeout.connect(sound.queue_free)
	var player := tree.get_first_node_in_group("player") as CharacterBody3D
	if player == null:
		return
	var flat := player.global_position - at
	var dy := absf(flat.y)
	flat.y = 0.0
	if flat.length() <= radius + 0.3 and dy < 1.8 and not (player.has_method("is_dodging") and player.is_dodging()):
		GameState.hurt(player, "Ein Eiszapfen trifft dich!")
		if player.has_method("knockback"):
			var push := flat.normalized() if flat.length() > 0.05 else Vector3.FORWARD
			player.knockback(push * 4.0)


func _make_icicle() -> Node3D:
	var holder := Node3D.new()
	holder.name = "Eiszapfen"
	var mi := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.13
	cone.height = 0.8
	cone.radial_segments = 8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.6, 0.85, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.3, 0.6, 0.9)
	mat.emission_energy_multiplier = 0.6
	mat.roughness = 0.1
	cone.material = mat
	mi.mesh = cone
	mi.rotation.x = -PI / 2.0   # Spitze nach -z (Flugrichtung von look_at)
	holder.add_child(mi)
	return holder


## Größere Eisbrocken, die vom Panzer fallen.
func _chunks(at: Vector3, amount: int) -> void:
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.amount = amount
	particles.lifetime = 1.4
	particles.explosiveness = 0.9
	particles.direction = Vector3.UP
	particles.spread = 80.0
	particles.initial_velocity_min = 1.5
	particles.initial_velocity_max = 3.2
	particles.gravity = Vector3(0, -9.8, 0)
	particles.angular_velocity_min = -360.0
	particles.angular_velocity_max = 360.0
	particles.scale_amount_min = 0.6
	particles.scale_amount_max = 1.3
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.35
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.24, 0.18, 0.16)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = ICE_TINT
	mat.roughness = 0.2
	mesh.material = mat
	particles.mesh = mesh
	particles.top_level = true
	add_child(particles)
	particles.global_position = at
	particles.emitting = true
	get_tree().create_timer(1.8).timeout.connect(particles.queue_free)


# ---------- Schlinge und Dynamit: nur betäuben ----------

func can_be_hit() -> bool:
	return is_awake()


func get_sling_point() -> Vector3:
	return global_position + Vector3.UP * height * 0.7


func get_sling_radius() -> float:
	return 1.2


func sling_hit() -> void:
	stun()


func blast_hit() -> void:
	stun()


func stun() -> void:
	if not is_awake():
		return
	state = State.STUNNED
	_timer = stun_time
	velocity = Vector3.ZERO
	_cancel_attack()
	_cancel_throw()
	_set_tint(Color(0.6, 0.75, 1.0))
	_idle(0.2)
	GameState.flash_message("Der %s ist betäubt, aber nicht besiegt." % title, 1.6)


# ---------- Optik ----------

## Spielt `anim` mit `speed` (0 = steht auf `from`). Läuft sie schon so, passiert nichts.
func _play(anim: String, speed := 1.0, blend := 0.25, from := -1.0) -> void:
	if _anim == null or anim == "":
		return
	_anim.speed_scale = 1.0
	if from < 0.0 and _anim.current_animation == anim and is_equal_approx(_anim.get_playing_speed(), speed):
		return
	_anim.play(anim, blend, speed)
	if from >= 0.0:
		_anim.seek(from, false)


## Stehpose: eigene Idle-Animation, sonst das erste Bild des Bodenschlags (aufrecht).
func _idle(blend := 0.3) -> void:
	if _anim_idle != "":
		_play(_anim_idle, 1.0, blend)
	elif _anim_attack != "":
		if _anim.current_animation == _anim_attack and _anim.get_playing_speed() == 0.0:
			return
		_play(_anim_attack, 0.0, blend, 0.0)
	elif _anim_walk != "":
		_play(_anim_walk, 0.0, blend, 0.0)


## Bricht ein Ausholen ab (Betäubung, Wirbel-Treffer, Tod).
func _cancel_attack() -> void:
	_remove_marker()
	_set_rim(0.35)
	for light in _fists:
		light.light_energy = 0.0
	if _fallback:
		_model.rotation.x = 0.0


## Kleine kalte Lichter an beiden Fäusten, die beim Ausholen aufleuchten.
func _add_fist_lights(inner: Node3D) -> void:
	var skeletons := inner.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	var skeleton := skeletons[0] as Skeleton3D
	for bone in ["LeftHand", "RightHand"]:
		if skeleton.find_bone(bone) < 0:
			continue
		var attach := BoneAttachment3D.new()
		attach.bone_name = bone
		skeleton.add_child(attach)
		var light := OmniLight3D.new()
		light.light_color = Color(0.5, 0.85, 1.0)
		light.light_energy = 0.0
		light.omni_range = 2.2
		light.shadow_enabled = false
		attach.add_child(light)
		_fists.append(light)


## Roter Warnring wie beim Schneegeier: dort schlagen die Fäuste auf. Die Füllung wächst beim
## Ausholen von der Mitte bis zum Rand; ist sie voll, kommt der Schlag.
func _show_marker() -> void:
	_remove_marker()
	_marker = _make_ring(strike_radius)
	_marker.name = "Warnring"
	_marker.top_level = true
	_marker_fill = _marker.get_node("Fuellung") as MeshInstance3D
	add_child(_marker)
	_update_marker(0.0)


## Roter Ring mit Füllung (Kind "Fuellung"), Radius `radius`.
func _make_ring(radius: float) -> Node3D:
	var marker := Node3D.new()
	marker.name = "Zielring"
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.12
	torus.outer_radius = radius
	torus.rings = 40
	torus.ring_segments = 6
	ring.mesh = torus
	ring.scale = Vector3(1, 0.25, 1)
	ring.material_override = _marker_material(Color(1.0, 0.25, 0.12, 0.85))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.add_child(ring)
	var fill := MeshInstance3D.new()
	fill.name = "Fuellung"
	var disc := CylinderMesh.new()
	disc.top_radius = radius - 0.1
	disc.bottom_radius = radius - 0.1
	disc.height = 0.01
	disc.radial_segments = 40
	fill.mesh = disc
	fill.material_override = _marker_material(Color(1.0, 0.35, 0.2, 0.35))
	fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.add_child(fill)
	return marker


func _update_marker(k: float) -> void:
	if _marker == null:
		return
	_marker.global_position = _ground_at(_impact_point()) + Vector3.UP * 0.06
	var grow := lerpf(0.08, 1.0, k)
	_marker_fill.scale = Vector3(grow, 1.0, grow)
	(_marker_fill.material_override as StandardMaterial3D).albedo_color.a = 0.18 + 0.3 * k


func _remove_marker() -> void:
	if _marker != null:
		_marker.queue_free()
		_marker = null
		_marker_fill = null


## Bodenhöhe unter `point` (für Ring und Schockwelle auf Hängen).
func _ground_at(point: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 1.0, point + Vector3.DOWN * 2.0)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position if not hit.is_empty() else Vector3(point.x, global_position.y, point.z)


func _marker_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


## Weiße Druckwelle über den Boden, wo die Fäuste aufschlagen.
func _shockwave(at: Vector3) -> void:
	var wave := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.85
	torus.outer_radius = 1.0
	torus.rings = 40
	torus.ring_segments = 6
	wave.mesh = torus
	var mat := _marker_material(Color(0.4, 0.78, 1.0, 0.95))
	wave.material_override = mat
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wave.top_level = true
	add_child(wave)
	wave.global_position = _ground_at(at) + Vector3.UP * 0.1
	wave.scale = Vector3(0.3, 0.3, 0.3)
	var reach := strike_radius + 0.6
	var tween := wave.create_tween().set_parallel()
	tween.tween_property(wave, "scale", Vector3(reach, 0.6, reach), 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.45)
	tween.chain().tween_callback(wave.queue_free)


## Aufgewirbelter Schnee am Aufschlag.
func _snow_burst(at: Vector3) -> void:
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.amount = 40
	particles.lifetime = 1.1
	particles.explosiveness = 0.95
	particles.direction = Vector3.UP
	particles.spread = 85.0
	particles.initial_velocity_min = 1.0
	particles.initial_velocity_max = 3.0
	particles.gravity = Vector3(0, -2.5, 0)
	particles.damping_min = 1.5
	particles.damping_max = 2.5
	particles.scale_amount_min = 0.6
	particles.scale_amount_max = 1.6
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.6
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.35, 0.35)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_color = Color(0.95, 0.97, 1.0, 0.75)
	mat.albedo_texture = _puff_texture()
	mesh.material = mat
	particles.mesh = mesh
	particles.top_level = true
	add_child(particles)
	particles.global_position = _ground_at(at) + Vector3.UP * 0.2
	particles.emitting = true
	get_tree().create_timer(1.6).timeout.connect(particles.queue_free)


func _puff_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 32
	tex.height = 32
	return tex


func _set_tint(color: Color) -> void:
	for mat in _materials:
		mat.albedo_color = ICE_TINT * color


## Eigene Kopie der Modellmaterialien (bläulicher, weniger spiegelnd) und der Randschein.
func _setup_materials(inner: Node3D) -> void:
	_rim = ShaderMaterial.new()
	_rim.shader = RIM_SHADER
	for node in inner.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var base := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if base == null:
				continue
			var mat := base.duplicate() as StandardMaterial3D
			mat.albedo_color = ICE_TINT
			mat.metallic = 0.15
			mat.metallic_texture = null
			mat.roughness = 0.35
			mi.set_surface_override_material(i, mat)
			_materials.append(mat)
		mi.material_overlay = _rim


func _set_rim(strength: float) -> void:
	if _rim != null:
		_rim.set_shader_parameter("strength", strength)


func _shards(at: Vector3, amount: int, speed: float) -> void:
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.amount = amount
	particles.lifetime = 1.0
	particles.explosiveness = 0.95
	particles.direction = Vector3.UP
	particles.spread = 75.0
	particles.initial_velocity_min = speed * 0.5
	particles.initial_velocity_max = speed
	particles.gravity = Vector3(0, -9.8, 0)
	particles.scale_amount_min = 0.5
	particles.scale_amount_max = 1.5
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.1, 0.1, 0.06)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = SHARD_COLOR
	mat.roughness = 0.15
	mesh.material = mat
	particles.mesh = mesh
	particles.top_level = true
	add_child(particles)
	particles.global_position = at
	particles.emitting = true
	get_tree().create_timer(1.5).timeout.connect(particles.queue_free)


func _build_model() -> void:
	var packed: PackedScene = load(MODEL_GLB) if ResourceLoader.exists(MODEL_GLB) else null
	if packed:
		var inner := packed.instantiate() as Node3D
		_model = Node3D.new()
		_model.add_child(inner)
		var top := 0.0
		for node in inner.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			top = maxf(top, mi.get_aabb().end.y)
		if top > 0.05:
			inner.scale = Vector3.ONE * (height / top)
		var players := inner.find_children("*", "AnimationPlayer", true, false)
		if not players.is_empty():
			_anim = players[0]
			for anim_name in _anim.get_animation_list():
				var lower := String(anim_name).to_lower()
				if lower.contains("walk") and _anim_walk == "":
					_anim_walk = anim_name
				elif (lower.contains("slam") or lower.contains("punch") or lower.contains("attack") or lower.contains("hit")) and _anim_attack == "":
					_anim_attack = anim_name
				elif lower.contains("idle") and _anim_idle == "":
					_anim_idle = anim_name
			_add_walk()
			_add_extra_anims()
			if _anim_walk != "":
				_anim.get_animation(_anim_walk).loop_mode = Animation.LOOP_LINEAR
			if _anim_attack != "":
				_anim.get_animation(_anim_attack).loop_mode = Animation.LOOP_NONE
				_anim_len = _anim.get_animation(_anim_attack).length
			_add_fist_lights(inner)
			_add_core(inner)
		_setup_materials(inner)
	else:
		_fallback = true
		_model = _fallback_model()
	_model.name = "Modell"
	add_child(_model)


## Stehen, Getroffen, Sterben und Werfen aus ANIMS_RES.
func _add_extra_anims() -> void:
	if not ResourceLoader.exists(ANIMS_RES):
		return
	var lib := load(ANIMS_RES) as AnimationLibrary
	_anim.add_animation_library(&"eiswicht_extra", lib)
	if lib.has_animation(&"idle"):
		_anim_idle = "eiswicht_extra/idle"
		lib.get_animation(&"idle").loop_mode = Animation.LOOP_LINEAR
	for pair in [["hit", "_anim_hit"], ["death", "_anim_death"], ["throw", "_anim_throw"]]:
		if lib.has_animation(StringName(pair[0])):
			set(pair[1], "eiswicht_extra/" + pair[0])
			lib.get_animation(StringName(pair[0])).loop_mode = Animation.LOOP_NONE


## Leuchtender Kern in der Brust; sichtbar, sobald der Panzer bricht. Dazu ein Halter an der
## rechten Hand, aus der die Eiszapfen fliegen.
func _add_core(inner: Node3D) -> void:
	var skeletons := inner.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	var skeleton := skeletons[0] as Skeleton3D
	if skeleton.find_bone("RightHand") >= 0:
		_right_hand = BoneAttachment3D.new()
		_right_hand.bone_name = "RightHand"
		skeleton.add_child(_right_hand)
	if skeleton.find_bone("Spine") < 0:
		return
	_chest = BoneAttachment3D.new()
	_chest.bone_name = "Spine"
	skeleton.add_child(_chest)
	_core = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.16
	sphere.height = 0.32
	sphere.radial_segments = 16
	sphere.rings = 8
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.75, 0.97, 1.0)
	sphere.material = mat
	_core.mesh = sphere
	_core.top_level = true
	_core.visible = false
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core)
	_core_light = OmniLight3D.new()
	_core_light.light_color = Color(0.45, 0.85, 1.0)
	_core_light.light_energy = 0.0
	_core_light.omni_range = 3.0
	_core.add_child(_core_light)


func _process(_delta: float) -> void:
	if _core and _core.visible and is_instance_valid(_chest):
		# vorn auf der Brust, wo der Panzer weg ist
		_core.global_position = _chest.global_position + _forward() * 0.28 * _model.scale.x


## Holt die Gehanimation aus WALK_GLB (gleiches Rig, gleiche Spurpfade).
func _add_walk() -> void:
	if _anim_walk != "" or not ResourceLoader.exists(WALK_GLB):
		return
	var walk_scene := (load(WALK_GLB) as PackedScene).instantiate()
	var players := walk_scene.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		var src := players[0] as AnimationPlayer
		var names := src.get_animation_list()
		if not names.is_empty():
			var lib := AnimationLibrary.new()
			lib.add_animation(&"walk", src.get_animation(names[0]).duplicate())
			_anim.add_animation_library(&"eiswicht", lib)
			_anim_walk = "eiswicht/walk"
	walk_scene.free()


## Eisbrocken-Figur aus Grundformen, solange das Meshy-Modell fehlt.
func _fallback_model() -> Node3D:
	var root := Node3D.new()
	var ice := StandardMaterial3D.new()
	ice.albedo_color = Color(0.62, 0.82, 0.95)
	ice.roughness = 0.12
	ice.metallic_specular = 0.8
	for part in [
			[Vector3(0, 1.15, 0), Vector3(0.9, 0.9, 0.6)],      # Rumpf
			[Vector3(0, 1.8, 0.05), Vector3(0.45, 0.4, 0.4)],   # Kopf
			[Vector3(-0.62, 1.2, 0), Vector3(0.3, 0.8, 0.3)],   # Arme
			[Vector3(0.62, 1.2, 0), Vector3(0.3, 0.8, 0.3)],
			[Vector3(-0.25, 0.35, 0), Vector3(0.32, 0.7, 0.32)],  # Beine
			[Vector3(0.25, 0.35, 0), Vector3(0.32, 0.7, 0.32)]]:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[1]
		box.material = ice
		mi.mesh = box
		mi.position = part[0]
		root.add_child(mi)
	var core := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.14
	sphere.height = 0.28
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.7, 0.95, 1.0)
	glow.emission_enabled = true
	glow.emission = Color(0.5, 0.9, 1.0)
	glow.emission_energy_multiplier = 3.0
	sphere.material = glow
	core.mesh = sphere
	core.position = Vector3(0, 1.25, 0.3)
	root.add_child(core)
	return root


## Der Spieler rollt gerade unter dem Schlag weg.
func _rolling(player: Node) -> bool:
	return player.has_method("is_dodging") and player.is_dodging()
