extends Node
## Das Dynamit (Autoload "Dynamite"), das Item aus Level 5. Der Kapitän gibt es dem Spieler.
## Bedienung wie die Schlinge (sling.gd):
##
## - Aktion "dynamite" (G, rechte Maustaste, R1) GEDRÜCKT HALTEN: Zielmodus mit Fadenkreuz.
##   Sprengbare Stellen in Reichweite tragen einen roten Ring, die unter dem Fadenkreuz leuchtet.
## - LOSLASSEN: Die Stange fliegt im Bogen dorthin, die Lunte brennt FUSE_TIME Sekunden,
##   dann explodiert sie. Ohne Ziel landet sie dort, wo der Zielstrahl auf den Boden oder
##   eine Wand trifft.
##
## Die Explosion ruft
##   blast()       an jedem Knoten der Gruppe "blast_target" im Umkreis (Sprengwände, blast_wall.gd)
##   blast_hit()   an jedem Knoten der Gruppe "blast_victim" im Umkreis (z. B. große Skorpione)
## Wer selbst zu nah steht, verliert ein Leben und wird weggestoßen.
## Das Dynamit verbraucht sich nicht: wer es hat, kann beliebig oft werfen (COOLDOWN dazwischen).

const ITEM := "dynamite"
const ACTION := "dynamite"
const TARGET_GROUP := "blast_target"
const VICTIM_GROUP := "blast_victim"
const RANGE := 18.0           ## m, so weit fliegt eine Stange höchstens
const DEFAULT_RADIUS := 1.6   ## m, so weit darf der Zielstrahl am Ziel vorbeigehen
const BLAST_RADIUS := 3.6     ## m, Sprengwände und Skorpione in diesem Umkreis trifft es
const HURT_RADIUS := 2.6      ## m, so nah darf der Spieler nicht stehen
const FUSE_TIME := 1.6        ## s ab der Landung
const COOLDOWN := 1.2         ## s zwischen zwei Würfen
const AIM_FOV_FACTOR := 0.8
const CAMERA_ONLY_LAYER := 1 << 9
const STICK_SCENE := "res://scenes/props/dynamite.tscn"

signal exploded(position: Vector3)

var is_aiming := false

var _cooldown := 0.0
var _pulse := 0.0
var _markers := {}
var _aim_target: Node3D
var _camera: Camera3D
var _camera_fov := 0.0
var _fov_tween: Tween
var _ui: CanvasLayer
var _crosshair: Control
var _ring_texture: Texture2D
var _boom_stream: AudioStreamWAV
var _hiss_stream: AudioStreamWAV


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_ring_texture = _make_ring_texture()
	_boom_stream = _make_boom()
	_hiss_stream = _make_hiss()
	_build_crosshair()


var _after_combo := false
var _aim_time := 0.0
## Mit Lavaschuhen (R1 + Viereck) wirft ein bloßes Antippen von R1 noch nichts.
const TAP_TIME := 0.16


## R1 gehörte zu R1 + Viereck: nicht werfen und erst nach dem Loslassen wieder zielen.
func cancel_aim() -> void:
	_after_combo = true
	_stop_aiming()



func _process(delta: float) -> void:
	_cooldown -= delta
	_pulse += delta
	var player := _player()
	var usable := player != null and GameState.has_item(ITEM) and player.is_physics_processing()
	_update_markers(player if usable else null)
	if not usable:
		_stop_aiming()
		return
	var held := Input.is_action_pressed(ACTION)
	# L1 + R1 ist am Controller Schleichen: mit gehaltenem Schild-Knopf wird nicht gezielt.
	# Bis R1 losgelassen ist, bleibt das so, auch wenn L1 zuerst losgelassen wird.
	if Input.is_action_pressed("block") or (_after_combo and held):
		_after_combo = held
		if is_aiming:
			_stop_aiming()
		return
	_after_combo = false
	var sling_busy: bool = Sling.is_aiming if is_instance_valid(Sling) else false
	if held and not is_aiming and _cooldown <= 0.0 and not sling_busy:
		_start_aiming()
	elif not held and is_aiming:
		_stop_aiming()
		if _aim_time >= TAP_TIME or not GameState.has_item(GameState.LAVA_BOOTS_ITEM):
			_throw(player)
	if is_aiming:
		_aim_time += delta
		_aim_target = _target_under_crosshair(player)
		_crosshair.modulate = Color(1.0, 0.45, 0.2) if _aim_target else Color(1, 1, 1, 0.85)
		_crosshair.scale = Vector2.ONE * (1.25 if _aim_target else 1.0)


# ---------- Zielmodus ----------

func _start_aiming() -> void:
	is_aiming = true
	_aim_time = 0.0
	GameState.show_message("")
	_camera = get_viewport().get_camera_3d()
	_ui.visible = true
	if _camera:
		_camera_fov = _camera.fov
		_tween_fov(_camera_fov * AIM_FOV_FACTOR)


func _stop_aiming() -> void:
	if not is_aiming:
		return
	is_aiming = false
	_ui.visible = false
	if is_instance_valid(_camera):
		_tween_fov(_camera_fov)


func _tween_fov(fov: float) -> void:
	if _fov_tween:
		_fov_tween.kill()
	_fov_tween = create_tween()
	_fov_tween.tween_property(_camera, "fov", fov, 0.15)


func _aim_ray() -> Array:
	var cam := get_viewport().get_camera_3d()
	var center := get_viewport().get_visible_rect().size * 0.5
	return [cam.project_ray_origin(center), cam.project_ray_normal(center)]


func _target_under_crosshair(player: Node3D) -> Node3D:
	if get_viewport().get_camera_3d() == null:
		return null
	var ray := _aim_ray()
	var origin: Vector3 = ray[0]
	var dir: Vector3 = ray[1]
	var best: Node3D = null
	var best_t := INF
	for target in _valid_targets(player):
		var point := _aim_point(target)
		var t := (point - origin).dot(dir)
		if t <= 0.0 or t >= best_t:
			continue
		if (origin + dir * t).distance_to(point) <= _radius(target):
			best = target
			best_t = t
	return best


# ---------- Wurf ----------

func _throw(player: Node3D) -> void:
	if _cooldown > 0.0 or get_viewport().get_camera_3d() == null:
		return
	_cooldown = COOLDOWN
	var from := player.global_position + Vector3.UP * 1.5
	var target := _target_under_crosshair(player)
	var to: Vector3
	if target:
		to = _landing_at(target, player.global_position)
	else:
		to = _landing_free(player)
	throw_to(from, to)


## Wirft eine Stange von from nach to (Welt). Auch für Tests.
func throw_to(from: Vector3, to: Vector3) -> Node3D:
	var stick := (load(STICK_SCENE) as PackedScene).instantiate() as Node3D
	get_tree().current_scene.add_child(stick)
	stick.global_position = from
	var spark := _make_spark()
	stick.add_child(spark)
	spark.position = Vector3(0.03, 0.26, 0)
	var hiss := AudioStreamPlayer3D.new()
	hiss.stream = _hiss_stream
	hiss.bus = &"Sounds"
	hiss.unit_size = 3.0
	hiss.volume_db = -8.0
	stick.add_child(hiss)
	hiss.play()
	var distance := from.distance_to(to)
	var duration := clampf(distance / 13.0, 0.25, 1.3)
	var apex := 0.6 + distance * 0.12
	var tween := stick.create_tween()
	tween.tween_method(func(s: float) -> void:
		if is_instance_valid(stick):
			stick.global_position = from.lerp(to, s) + Vector3.UP * apex * sin(PI * s)
			stick.rotation = Vector3(s * 9.0, s * 3.0, 0.0), 0.0, 1.0, duration)
	tween.tween_callback(func() -> void:
		if is_instance_valid(stick):
			stick.rotation = Vector3(0, stick.rotation.y, PI * 0.5))
	tween.tween_interval(FUSE_TIME)
	tween.tween_callback(func() -> void:
		if is_instance_valid(stick):
			var at := stick.global_position
			stick.queue_free()
			explode(at))
	return stick


## Landepunkt vor einer Sprengwand, auf der Seite des Spielers.
func _landing_at(target: Node3D, from: Vector3) -> Vector3:
	if target.has_method("get_landing_point"):
		return target.get_landing_point(from)
	return _aim_point(target)


## Landepunkt ohne Ziel: wo der Zielstrahl trifft, ein Stück zurück und auf den Boden.
func _landing_free(player: Node3D) -> Vector3:
	var ray := _aim_ray()
	var origin: Vector3 = ray[0]
	var dir: Vector3 = ray[1]
	var space := player.get_world_3d().direct_space_state
	var exclude := [(player as CollisionObject3D).get_rid()]
	var limit := player.global_position.distance_to(origin) + RANGE
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * limit, ~CAMERA_ONLY_LAYER)
	query.exclude = exclude
	var hit := space.intersect_ray(query)
	var point: Vector3 = origin + dir * limit
	if not hit.is_empty():
		point = (hit.position as Vector3) - dir * 0.3
	var flat := point - player.global_position
	flat.y = 0.0
	if flat.length() > RANGE:
		point = player.global_position + flat.normalized() * RANGE + Vector3.UP * (point.y - player.global_position.y)
	var down := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.3, point + Vector3.DOWN * 12.0, ~CAMERA_ONLY_LAYER)
	down.exclude = exclude
	var floor_hit := space.intersect_ray(down)
	if not floor_hit.is_empty():
		point = (floor_hit.position as Vector3) + Vector3.UP * 0.05
	return point


# ---------- Explosion ----------

## Explosion bei pos: Wirkung auf Ziele, Opfer und Spieler, dazu Blitz, Staub, Brocken, Knall.
func explode(pos: Vector3) -> void:
	for node in get_tree().get_nodes_in_group(TARGET_GROUP):
		var target := node as Node3D
		if target == null or not target.has_method("blast"):
			continue
		if target.has_method("can_be_blasted") and not target.can_be_blasted():
			continue
		if _aim_point(target).distance_to(pos) <= BLAST_RADIUS + _radius(target) * 0.5:
			target.blast()
	for node in get_tree().get_nodes_in_group(VICTIM_GROUP):
		var victim := node as Node3D
		if victim and victim.has_method("blast_hit") and victim.global_position.distance_to(pos) <= BLAST_RADIUS + 0.8:
			victim.blast_hit()
	var player := _player()
	if player and player.global_position.distance_to(pos) <= HURT_RADIUS:
		var push := player.global_position - pos
		push.y = 0.0
		GameState.hurt(player, "Zu nah an der Explosion!")
		if player.has_method("knockback"):
			player.knockback(push.normalized() * 8.0 + Vector3.UP * 3.0)
	_effects(pos)
	exploded.emit(pos)


func _effects(pos: Vector3) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var fx := Node3D.new()
	fx.name = "Explosion"
	scene.add_child(fx)
	fx.global_position = pos + Vector3.UP * 0.4
	# Blitz
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.3)
	light.light_energy = 14.0
	light.omni_range = 11.0
	light.shadow_enabled = false
	fx.add_child(light)
	# Feuerball
	var ball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.7, 0.3, 0.95)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sphere.material = mat
	ball.mesh = sphere
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.add_child(ball)
	fx.add_child(_make_smoke())
	fx.add_child(_make_debris())
	var boom := AudioStreamPlayer3D.new()
	boom.stream = _boom_stream
	boom.bus = &"Sounds"
	boom.unit_size = 14.0
	boom.volume_db = 4.0
	fx.add_child(boom)
	boom.play()
	var tween := fx.create_tween().set_parallel()
	tween.tween_property(light, "light_energy", 0.0, 0.7).set_ease(Tween.EASE_OUT)
	tween.tween_property(ball, "scale", Vector3.ONE * 4.2, 0.3).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.35)
	tween.chain().tween_interval(2.6)
	tween.chain().tween_callback(fx.queue_free)
	_shake_camera()


func _shake_camera() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var tween := cam.create_tween()
	for i in 8:
		var amount := 0.16 * (1.0 - i / 8.0)
		tween.tween_property(cam, "h_offset", randf_range(-amount, amount), 0.04)
		tween.parallel().tween_property(cam, "v_offset", randf_range(-amount, amount), 0.04)
	tween.tween_property(cam, "h_offset", 0.0, 0.05)
	tween.parallel().tween_property(cam, "v_offset", 0.0, 0.05)


func _make_smoke() -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.name = "Staub"
	particles.amount = 26
	particles.lifetime = 2.2
	particles.one_shot = true
	particles.explosiveness = 0.92
	particles.visibility_aabb = AABB(Vector3(-6, -2, -6), Vector3(12, 8, 12))
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.6
	process.direction = Vector3.UP
	process.spread = 80.0
	process.initial_velocity_min = 1.0
	process.initial_velocity_max = 3.2
	process.gravity = Vector3(0, 0.3, 0)
	process.damping_min = 1.5
	process.damping_max = 2.5
	process.scale_min = 1.2
	process.scale_max = 2.4
	var fade := Gradient.new()
	fade.set_color(0, Color(0.55, 0.5, 0.45, 0.85))
	fade.set_color(1, Color(0.4, 0.37, 0.34, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	process.color_ramp = ramp
	particles.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2(1.2, 1.2)
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _soft_texture()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	quad.material = mat
	particles.draw_pass_1 = quad
	particles.emitting = true
	return particles


func _make_debris() -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.name = "Brocken"
	particles.amount = 30
	particles.lifetime = 1.4
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.visibility_aabb = AABB(Vector3(-8, -2, -8), Vector3(16, 8, 16))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.4
	process.direction = Vector3.UP
	process.spread = 70.0
	process.initial_velocity_min = 4.0
	process.initial_velocity_max = 9.0
	process.gravity = Vector3(0, -14.0, 0)
	process.angular_velocity_min = -400.0
	process.angular_velocity_max = 400.0
	process.scale_min = 0.5
	process.scale_max = 1.6
	process.collision_mode = ParticleProcessMaterial.COLLISION_RIGID
	process.collision_bounce = 0.2
	particles.process_material = process
	var box := BoxMesh.new()
	box.size = Vector3(0.12, 0.09, 0.1)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.27, 0.22)
	mat.roughness = 0.95
	box.material = mat
	particles.draw_pass_1 = box
	particles.emitting = true
	return particles


func _make_spark() -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.name = "Funken"
	particles.amount = 14
	particles.lifetime = 0.35
	particles.local_coords = false
	particles.visibility_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3.UP
	process.spread = 60.0
	process.initial_velocity_min = 0.6
	process.initial_velocity_max = 1.6
	process.gravity = Vector3(0, -3.0, 0)
	particles.process_material = process
	var dot := SphereMesh.new()
	dot.radius = 0.012
	dot.height = 0.024
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.8, 0.35)
	dot.material = mat
	particles.draw_pass_1 = dot
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.65, 0.3)
	glow.light_energy = 1.2
	glow.omni_range = 2.5
	particles.add_child(glow)
	return particles


func _soft_texture() -> Texture2D:
	var size := 32
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := Vector2(size, size) * 0.5
	for y in size:
		for x in size:
			var r := Vector2(x + 0.5, y + 0.5).distance_to(center) / (size * 0.5)
			image.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - r, 0.0, 1.0) ** 1.6))
	return ImageTexture.create_from_image(image)


# ---------- Klang (ohne Audiodatei) ----------

func _make_boom() -> AudioStreamWAV:
	var rate := 22050
	var length := int(rate * 1.6)
	var data := PackedByteArray()
	data.resize(length * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var low := 0.0
	var mid := 0.0
	for i in length:
		var t := float(i) / rate
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.04
		mid += (noise - mid) * 0.25
		var env := exp(-t * 3.2)
		var crack := exp(-t * 28.0)
		var thump := sin(TAU * (55.0 - 25.0 * t) * t) * exp(-t * 5.0)
		var v := (low * 3.2 + mid * 0.7 * crack + thump * 0.8) * env
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = data
	return stream


func _make_hiss() -> AudioStreamWAV:
	var rate := 22050
	var length := int(rate * 0.5)
	var data := PackedByteArray()
	data.resize(length * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var prev := 0.0
	for i in length:
		var noise := rng.randf_range(-1.0, 1.0)
		var high := noise - prev
		prev = noise
		var crackle := 1.0 if rng.randf() < 0.004 else 0.0
		data.encode_s16(i * 2, int(clampf(high * 0.25 + crackle * 0.5, -1.0, 1.0) * 30000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = length
	return stream


# ---------- Ziele ----------

func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


func _valid_targets(player: Node3D) -> Array[Node3D]:
	var result: Array[Node3D] = []
	for node in get_tree().get_nodes_in_group(TARGET_GROUP):
		var target := node as Node3D
		if target == null or not target.is_visible_in_tree():
			continue
		if target.has_method("can_be_blasted") and not target.can_be_blasted():
			continue
		if _aim_point(target).distance_to(player.global_position) > RANGE:
			continue
		result.append(target)
	return result


func _aim_point(target: Node3D) -> Vector3:
	if target.has_method("get_blast_point"):
		return target.get_blast_point()
	return target.global_position


func _radius(target: Node3D) -> float:
	if target.has_method("get_blast_radius"):
		return target.get_blast_radius()
	return DEFAULT_RADIUS


# ---------- Anzeige ----------

func _update_markers(player: Node3D) -> void:
	var wanted: Array[Node3D] = _valid_targets(player) if player else ([] as Array[Node3D])
	for target in _markers.keys():
		if not is_instance_valid(target) or not (target in wanted):
			var old = _markers[target]
			if is_instance_valid(old):
				old.queue_free()
			_markers.erase(target)
	for target in wanted:
		if target.has_method("hides_blast_marker") and target.hides_blast_marker():
			continue
		var existing = _markers.get(target)
		var marker: Sprite3D = existing if is_instance_valid(existing) else null
		if marker == null:
			marker = _make_marker()
			get_tree().current_scene.add_child(marker)
			_markers[target] = marker
		var hot := is_aiming and target == _aim_target
		marker.global_position = _aim_point(target)
		marker.modulate = Color(1.0, 0.3, 0.12) if hot else Color(1.0, 0.55, 0.2, 0.8)
		var size := _radius(target) * (1.0 + 0.1 * sin(_pulse * 5.0)) * (1.3 if hot else 1.0)
		marker.pixel_size = size * 2.0 / 64.0
		# Außerhalb des Zielmodus nur schwach, damit der Gang nicht voller Ringe hängt.
		marker.visible = is_aiming or player.global_position.distance_to(marker.global_position) < 9.0


func _make_ring_texture() -> Texture2D:
	var size := 64
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := Vector2(size, size) * 0.5
	for y in size:
		for x in size:
			var r := Vector2(x + 0.5, y + 0.5).distance_to(center)
			var a := clampf(1.0 - absf(r - 28.0) / 3.0, 0.0, 1.0)
			image.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(image)


func _make_marker() -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.texture = _ring_texture
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.no_depth_test = true
	sprite.shaded = false
	sprite.render_priority = 10
	return sprite


func _build_crosshair() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 12
	_ui.visible = false
	add_child(_ui)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(center)
	_crosshair = Control.new()
	_crosshair.custom_minimum_size = Vector2(48, 48)
	_crosshair.pivot_offset = Vector2(24, 24)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.draw.connect(func() -> void:
		var c := Vector2(24, 24)
		_crosshair.draw_arc(c, 14.0, 0.0, TAU, 32, Color(0, 0, 0, 0.6), 4.0)
		_crosshair.draw_arc(c, 14.0, 0.0, TAU, 32, Color.WHITE, 2.0)
		# Bogen nach oben: die Stange fliegt im Bogen
		_crosshair.draw_arc(c + Vector2(0, 6), 9.0, PI * 1.15, PI * 1.85, 12, Color.WHITE, 2.0)
		_crosshair.draw_circle(c, 2.0, Color.WHITE))
	center.add_child(_crosshair)
