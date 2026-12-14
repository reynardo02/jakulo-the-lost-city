extends CharacterBody3D
## Eiswicht (Level 6): etwa 2 m großer Gegner aus Eisbrocken. Steckt in einer Eissäule
## (`column`), bis der Spieler auf `wake_radius` herankommt, dann bricht er heraus.
## Er geht langsam (`walk_speed`) auf den Spieler zu, bleibt aber in der Nähe seines
## Platzes (`leash`, sonst kehrt er um). Vor jedem Hieb bleibt er `windup_time` stehen und
## holt sichtbar aus; der Hieb trifft auf `strike_radius`, kostet ein Leben und stößt zurück.
## Nur der Pickel-Wirbel (spin_attack.gd) besiegt ihn: Der erste Treffer sprengt den Panzer
## ab, der zweite zerschlägt ihn. Dann fallen `coin_reward` Münzen. Schlinge und Dynamit
## betäuben ihn nur `stun_time` Sekunden. Höchstens `max_awake` Eiswichte sind gleichzeitig wach.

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
const COIN_SCENE := "res://scenes/coin.tscn"
const SHARD_COLOR := Color(0.75, 0.9, 1.0)
const CRACK := preload("res://assets/music/sounds/stone_hit.wav")
const SMASH := preload("res://assets/music/sounds/stone_hit_2.wav")

enum State { DORMANT, EMERGING, CHASE, WINDUP, STRIKE, STUNNED, DEAD }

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
@export var height := 2.0
@export var note_id := "ice_wraith"

var state := State.DORMANT
var shell := true   # erster Wirbel-Treffer sprengt ihn ab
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
	return state != State.DORMANT and state != State.DEAD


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
			_chase(dir, distance, dy, delta)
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
				_set_tint(Color(1, 1, 1))
				_idle()
	if not is_on_floor():
		velocity.y += get_gravity().y * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	if global_position.y < _home.y - 6.0:
		# in eine Spalte gestürzt
		state = State.DEAD
		_remove_marker()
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
	_sound.play()
	_show_marker()


func _awake_count() -> int:
	var n := 0
	for node in get_tree().get_nodes_in_group("ice_wraith"):
		if node != self and node.is_awake():
			n += 1
	return n


## Bricht aus der Säule (auch für Tests).
func emerge() -> void:
	if state != State.DORMANT or _awake_count() >= max_awake:
		return
	state = State.EMERGING
	_timer = 0.9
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
	_sound.play()
	if note_id != "" and GameState.unlock_note(note_id):
		GameState.flash_message("Ein Eiswicht! Weich dem roten Ring aus, dann zerschlägt ihn ein Wirbel.", 2.6)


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
	_sound.play()
	_shockwave(at)
	_shards(at + Vector3(0, 0.2, 0), 18, 3.0)
	_snow_burst(at)
	var to_player := player.global_position - at
	var dy := absf(to_player.y)
	to_player.y = 0.0
	# Wer während des Ausholens aus dem Ring gegangen ist, wird verfehlt.
	if to_player.length() <= strike_radius + 0.35 and dy < 2.0:
		GameState.hurt(player, "Der Eiswicht schlägt zu!")
		var push := player.global_position - global_position
		push.y = 0.0
		push = push.normalized() if push.length() > 0.05 else _forward()
		if player.has_method("knockback"):
			player.knockback(push * knockback_force)


## Treffer des Pickel-Wirbels (spin_attack.gd).
func spin_hit(_from: Vector3) -> void:
	if state == State.DORMANT or state == State.DEAD:
		return
	if state == State.EMERGING:
		state = State.CHASE
		collision_layer = 1
	_cancel_attack()
	if shell:
		shell = false
		_shards(global_position + Vector3(0, height * 0.6, 0), 30, 3.0)
		_sound.stream = CRACK
		_sound.play()
		_model.scale *= 0.88
		_set_tint(Color(0.75, 0.88, 1.0))
		# kurz zurückgeworfen
		state = State.STUNNED
		_timer = 0.6
		_idle(0.2)
		GameState.flash_message("Der Panzer ist ab! Noch einmal!", 1.4)
		return
	_shatter()


func _shatter() -> void:
	state = State.DEAD
	remove_from_group("spin_target")
	remove_from_group("sling_target")
	remove_from_group("blast_victim")
	collision_layer = 0
	velocity = Vector3.ZERO
	_shards(global_position + Vector3(0, height * 0.5, 0), 60, 4.0)
	_sound.stream = SMASH
	_sound.play()
	_glow.light_energy = 3.0
	var tween := create_tween().set_parallel()
	tween.tween_property(_model, "scale", _model.scale * 0.05, 0.35).set_ease(Tween.EASE_IN)
	tween.tween_property(_glow, "light_energy", 0.0, 0.8)
	tween.chain().tween_callback(func() -> void: _model.visible = false)
	_drop_coins()
	defeated.emit()
	GameState.flash_message("Eiswicht zerschlagen!", 1.4)
	get_tree().create_timer(1.6).timeout.connect(queue_free)


func _drop_coins() -> void:
	var packed := load(COIN_SCENE) as PackedScene
	for i in coin_reward:
		var coin := packed.instantiate() as Node3D
		get_parent().add_child(coin)
		var a := TAU * float(i) / float(maxi(coin_reward, 1)) + 0.6
		coin.global_position = global_position + Vector3(cos(a) * 0.8, 0.85, sin(a) * 0.8)
		coin.scale = Vector3.ONE * 2.0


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
	_set_tint(Color(0.6, 0.75, 1.0))
	_idle(0.2)
	GameState.flash_message("Der Eiswicht ist betäubt, aber nicht besiegt.", 1.6)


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
	_marker = Node3D.new()
	_marker.name = "Warnring"
	_marker.top_level = true
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = strike_radius - 0.12
	torus.outer_radius = strike_radius
	torus.rings = 40
	torus.ring_segments = 6
	ring.mesh = torus
	ring.scale = Vector3(1, 0.25, 1)
	ring.material_override = _marker_material(Color(1.0, 0.25, 0.12, 0.85))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.add_child(ring)
	_marker_fill = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = strike_radius - 0.1
	disc.bottom_radius = strike_radius - 0.1
	disc.height = 0.01
	disc.radial_segments = 40
	_marker_fill.mesh = disc
	_marker_fill.material_override = _marker_material(Color(1.0, 0.35, 0.2, 0.3))
	_marker_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.add_child(_marker_fill)
	add_child(_marker)
	_update_marker(0.0)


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
			if _anim_walk != "":
				_anim.get_animation(_anim_walk).loop_mode = Animation.LOOP_LINEAR
			if _anim_attack != "":
				_anim.get_animation(_anim_attack).loop_mode = Animation.LOOP_NONE
				_anim_len = _anim.get_animation(_anim_attack).length
			_add_fist_lights(inner)
		_setup_materials(inner)
	else:
		_fallback = true
		_model = _fallback_model()
	_model.name = "Modell"
	add_child(_model)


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
