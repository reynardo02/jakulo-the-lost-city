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
## Meshy "Charged Ground Slam": die Fäuste treffen den Boden nach 1,85 s. Sie wird so schnell
## abgespielt, dass der Aufschlag genau am Ende des Ausholens liegt.
const SLAM_IMPACT := 1.85
const COIN_SCENE := "res://scenes/coin.tscn"
const SHARD_COLOR := Color(0.75, 0.9, 1.0)
const CRACK := preload("res://assets/music/sounds/stone_hit.wav")
const SMASH := preload("res://assets/music/sounds/stone_hit_2.wav")

enum State { DORMANT, EMERGING, CHASE, WINDUP, STRIKE, STUNNED, DEAD }

@export var column: NodePath
@export var wake_radius := 8.0
@export var walk_speed := 1.6
@export var leash := 5.0
@export var windup_time := 1.0
@export var strike_radius := 1.8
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
	_timer -= delta
	match state:
		State.DORMANT:
			if distance <= wake_radius and dy < 3.0 and _awake_count() < max_awake:
				emerge()
			return
		State.EMERGING:
			if _timer <= 0.0:
				state = State.CHASE
				collision_layer = 1
				_play(_anim_idle)
		State.CHASE:
			var dir := flat.normalized() if distance > 0.05 else Vector3.FORWARD
			var from_home := global_position - _home
			from_home.y = 0.0
			if distance <= strike_radius and dy < 2.0:
				_face(dir)
				state = State.WINDUP
				_timer = windup_time
				_play(_anim_attack)
				velocity.x = 0.0
				velocity.z = 0.0
			elif from_home.length() > leash and (global_position + dir).distance_to(_home) > from_home.length():
				# Nicht weiter weg von seinem Platz: umkehren
				var back := -from_home.normalized()
				_walk(back)
			elif distance < wake_radius + 4.0 and dy < 3.0:
				_walk(dir)
			else:
				var back := -from_home
				if back.length() > 0.5:
					_walk(back.normalized())
				else:
					_stop()
		State.WINDUP:
			# ausholen: nach hinten lehnen, leuchten
			var k := 1.0 - clampf(_timer / windup_time, 0.0, 1.0)
			_glow.light_energy = 0.4 + 1.6 * k
			if _fallback:
				_model.rotation.x = -0.35 * k
			if _timer <= 0.0:
				_strike(player, flat, dy)
		State.STRIKE:
			if _fallback:
				_model.rotation.x = lerpf(_model.rotation.x, 0.0, 0.2)
			if _timer <= 0.0:
				_glow.light_energy = 0.4
				state = State.CHASE
				_play(_anim_idle)
		State.STUNNED:
			if _timer <= 0.0:
				state = State.CHASE
				_set_tint(Color(1, 1, 1))
				_play(_anim_idle)
	if not is_on_floor():
		velocity.y += get_gravity().y * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	if global_position.y < _home.y - 6.0:
		# in eine Spalte gestürzt
		state = State.DEAD
		queue_free()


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
		GameState.flash_message("Ein Eiswicht! Nur ein Wirbel zerschlägt ihn.", 2.2)


func _walk(dir: Vector3) -> void:
	velocity.x = dir.x * walk_speed
	velocity.z = dir.z * walk_speed
	_face(dir)
	_play(_anim_walk)
	if _fallback:
		_model.position.y = absf(sin(Time.get_ticks_msec() * 0.006)) * 0.06


func _stop() -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_play(_anim_idle)


func _face(dir: Vector3) -> void:
	if dir.length_squared() > 0.001:
		_model.rotation.y = atan2(dir.x, dir.z)


func _strike(player: CharacterBody3D, flat: Vector3, dy: float) -> void:
	state = State.STRIKE
	_timer = 0.6
	_sound.stream = CRACK
	_sound.play()
	_shards(global_position + _model.basis.z * 1.0 + Vector3(0, 0.3, 0), 14, 2.0)
	var now_flat := player.global_position - global_position
	now_flat.y = 0.0
	# Wer während des Ausholens zurückgewichen ist, wird verfehlt.
	if now_flat.length() <= strike_radius + 0.3 and dy < 2.0:
		GameState.hurt(player, "Der Eiswicht schlägt zu!")
		var dir := now_flat.normalized() if now_flat.length() > 0.05 else flat.normalized()
		if player.has_method("knockback"):
			player.knockback(dir * knockback_force)


## Treffer des Pickel-Wirbels (spin_attack.gd).
func spin_hit(_from: Vector3) -> void:
	if state == State.DORMANT or state == State.DEAD:
		return
	if state == State.EMERGING:
		state = State.CHASE
		collision_layer = 1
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
	_set_tint(Color(0.6, 0.75, 1.0))
	_play(_anim_idle)
	GameState.flash_message("Der Eiswicht ist betäubt, aber nicht besiegt.", 1.6)


# ---------- Optik ----------

func _play(anim: String) -> void:
	if _anim == null:
		return
	if anim == "" or anim == _anim_idle and _anim_idle == _anim_walk:
		# kein eigenes Stehen: Gehen anhalten
		if _anim_walk != "" and (_anim.current_animation != _anim_walk or _anim.speed_scale != 0.0):
			_anim.play(_anim_walk, 0.3)
			_anim.speed_scale = 0.0
		return
	if _anim.current_animation == anim and _anim.speed_scale != 0.0:
		return
	_anim.speed_scale = 1.0
	if anim == _anim_attack:
		_anim.play(anim, 0.15, SLAM_IMPACT / maxf(windup_time, 0.1))
	else:
		_anim.play(anim, 0.25)


func _set_tint(color: Color) -> void:
	for node in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.material_overlay == null:
			var over := StandardMaterial3D.new()
			over.blend_mode = BaseMaterial3D.BLEND_MODE_MUL
			over.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mi.material_overlay = over
		(mi.material_overlay as StandardMaterial3D).albedo_color = color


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
				elif (lower.contains("punch") or lower.contains("attack") or lower.contains("hit")) and _anim_attack == "":
					_anim_attack = anim_name
				elif lower.contains("idle") and _anim_idle == "":
					_anim_idle = anim_name
			_add_walk()
			if _anim_idle == "":
				_anim_idle = _anim_walk
			if _anim_walk != "":
				_anim.get_animation(_anim_walk).loop_mode = Animation.LOOP_LINEAR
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
