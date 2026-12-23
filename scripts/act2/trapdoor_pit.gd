extends Node3D
## Falltür-Grube für den Gang der Schaltkammer. Zwei Steinklappen liegen bündig im Boden,
## nur an den Fugen zu erkennen. Tritt der Spieler darauf, knirscht es kurz, dann klappen sie
## nach unten weg und er stürzt in einen tiefen Schacht. Das kostet ein Leben, er steht danach
## wieder vor der Grube (`safe_spot`), und die Klappen schließen sich nach einer Weile wieder.
## Überspringen geht: Die Grube ist kürzer als ein normaler Sprung nach vorn.
## Lokal: Mitte der Grube im Ursprung, Gang entlang z.

@export var width := 4.8
@export var length := 2.6
@export var depth := 7.0
@export var active := true
## Wohin der Spieler nach dem Sturz kommt (Weltposition).
@export var safe_spot := Vector3.ZERO

## Kurzes Nachgeben, dann fallen die Klappen (Paul, 23.12.: schneller, damit man nicht einfach
## drüberläuft). Rennen schafft man so nicht mehr, nur ein Sprung kommt über die Grube.
const CRUMBLE := 0.09
const OPEN_TIME := 0.42      ## Fall der Klappe bis an die Schachtwand, mit Nachfedern
const RESET := 3.0           ## so lange bleibt die Grube offen, bevor sie sich wieder hebt
const CLOSE_TIME := 1.1
const FALL_DEPTH := 1.6      ## tiefer als das im Schacht = gestürzt
const FALL_COOLDOWN := 0.6
const ROCK := preload("res://assets/cave/cave_rock.tres")
const GRIND := preload("res://assets/music/sounds/stone_hit.wav")

var _player: Node3D
var _flaps: Array[Node3D] = []
var _plain: Array[MeshInstance3D] = []
var _flap_body: StaticBody3D
var _open := false
var _busy := false
var _closing: Tween
var _fall_lock := 0.0
var _dust: CPUParticles3D
var _pebbles: CPUParticles3D
## Für Tests: wie oft jemand abgestürzt ist.
var falls := 0


func _ready() -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.5, 0.43, 0.33)
	stone.roughness = 0.9
	var seam := StandardMaterial3D.new()
	seam.albedo_color = Color(0.16, 0.12, 0.08)
	# Zwei Klappen, an den Längsseiten angeschlagen (Scharnier an der Wand).
	for side in [-1, 1]:
		var hinge := Node3D.new()
		hinge.position = Vector3(side * width / 2, 0, 0)
		add_child(hinge)
		var flap := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(width / 2 - 0.03, 0.2, length - 0.04)
		mesh.material = stone
		flap.mesh = mesh
		flap.position = Vector3(-side * (width / 4), -0.1, 0)
		hinge.add_child(flap)
		_flaps.append(hinge)
		_plain.append(flap)
	# Fugen: dunkle Linien um die Klappen und in der Mitte.
	for line in [[Vector3(0, 0.004, 0), Vector3(0.025, 0.01, length)],
			[Vector3(0, 0.004, length / 2), Vector3(width, 0.01, 0.025)],
			[Vector3(0, 0.004, -length / 2), Vector3(width, 0.01, 0.025)]]:
		var mark := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = line[1]
		box.material = seam
		mark.mesh = box
		mark.position = line[0]
		add_child(mark)
	_flap_body = StaticBody3D.new()
	_flap_body.name = "Klappen"
	var shape := CollisionShape3D.new()
	var plate := BoxShape3D.new()
	plate.size = Vector3(width, 0.5, length)
	shape.shape = plate
	shape.position.y = -0.25
	_flap_body.add_child(shape)
	add_child(_flap_body)
	_build_shaft()
	_build_debris()


## Schacht: Felswände ringsum, ganz unten Geröll. Fest, damit man nicht seitlich herausfällt.
func _build_shaft() -> void:
	var shaft := StaticBody3D.new()
	shaft.name = "Schacht"
	add_child(shaft)
	# Die Wände enden unter dem Boden (oben bei -0,55), sonst flimmern sie mit den Bodenplatten.
	var wall_h := depth - 0.55
	var wall_y := -(depth + 0.55) / 2
	var parts := [
		[Vector3(width / 2 + 0.25, wall_y, 0), Vector3(0.5, wall_h, length + 1.0)],
		[Vector3(-width / 2 - 0.25, wall_y, 0), Vector3(0.5, wall_h, length + 1.0)],
		[Vector3(0, wall_y, length / 2 + 0.25), Vector3(width, wall_h, 0.5)],
		[Vector3(0, wall_y, -length / 2 - 0.25), Vector3(width, wall_h, 0.5)],
		[Vector3(0, -depth - 0.25, 0), Vector3(width + 1.0, 0.5, length + 1.0)],
	]
	for part in parts:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[1]
		box.material = ROCK
		mesh.mesh = box
		mesh.position = part[0]
		shaft.add_child(mesh)
		var shape := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = part[1]
		shape.shape = b
		shape.position = part[0]
		shaft.add_child(shape)


## Staub und kleine Steine, die beim Aufklappen in den Schacht rieseln.
func _build_debris() -> void:
	_dust = CPUParticles3D.new()
	_dust.emitting = false
	_dust.one_shot = true
	_dust.amount = 40
	_dust.lifetime = 1.4
	_dust.explosiveness = 0.85
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(width / 2, 0.05, length / 2)
	_dust.direction = Vector3.UP
	_dust.spread = 60.0
	_dust.initial_velocity_min = 0.4
	_dust.initial_velocity_max = 1.4
	_dust.gravity = Vector3(0, -0.6, 0)
	_dust.damping_min = 1.0
	_dust.damping_max = 2.0
	_dust.scale_amount_min = 0.5
	_dust.scale_amount_max = 1.2
	var puff := QuadMesh.new()
	puff.size = Vector2(0.8, 0.8)
	var puff_mat := StandardMaterial3D.new()
	puff_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff_mat.vertex_color_use_as_albedo = true
	puff_mat.vertex_color_is_srgb = true
	# Weicher runder Fleck, sonst sieht man die Quadrate.
	var spot := Gradient.new()
	spot.set_color(0, Color.WHITE)
	spot.set_color(1, Color(1, 1, 1, 0))
	var soft := GradientTexture2D.new()
	soft.gradient = spot
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	soft.width = 64
	soft.height = 64
	puff_mat.albedo_texture = soft
	puff.material = puff_mat
	_dust.mesh = puff
	var fade := Gradient.new()
	fade.set_color(0, Color(0.3, 0.21, 0.13, 0.22))
	fade.set_color(1, Color(0.3, 0.21, 0.13, 0.0))
	_dust.color_ramp = fade
	add_child(_dust)
	_pebbles = CPUParticles3D.new()
	_pebbles.emitting = false
	_pebbles.one_shot = true
	_pebbles.amount = 18
	_pebbles.lifetime = 1.1
	_pebbles.explosiveness = 0.9
	_pebbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_pebbles.emission_box_extents = Vector3(width / 2 - 0.2, 0.02, length / 2 - 0.1)
	_pebbles.direction = Vector3.DOWN
	_pebbles.spread = 25.0
	_pebbles.initial_velocity_min = 0.5
	_pebbles.initial_velocity_max = 2.0
	_pebbles.gravity = Vector3(0, -9.8, 0)
	_pebbles.scale_amount_min = 0.5
	_pebbles.scale_amount_max = 1.3
	var stone := BoxMesh.new()
	stone.size = Vector3(0.07, 0.05, 0.06)
	stone.material = ROCK
	_pebbles.mesh = stone
	add_child(_pebbles)


func _physics_process(delta: float) -> void:
	_fall_lock = maxf(_fall_lock - delta, 0.0)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		return
	var local := to_local(_player.global_position)
	var over := absf(local.x) < width / 2 and absf(local.z) < length / 2 - 0.05
	if active and not _busy and not _open and over and absf(local.y) < 0.4 \
			and (_player as CharacterBody3D).is_on_floor():
		spring()
	# Im Schacht: immer zurückholen, auch wenn die Klappen gerade zugehen oder man kurz nach
	# einem Sturz gleich wieder hineinfällt (früher blieb man dann unten gefangen).
	var in_shaft := absf(local.x) < width / 2 + 0.6 and absf(local.z) < length / 2 + 0.6
	if in_shaft and local.y < -FALL_DEPTH and _fall_lock <= 0.0:
		_fallen()


## Gibt jeder Klappe das Aussehen des Gangbodens: `dress` bekommt das Scharnier, die Mitte der
## Klappe (lokal zum Scharnier) und ihre Größe und hängt dort ein Modell an.
func dress_flaps(dress: Callable) -> void:
	for i in _flaps.size():
		var side := -1 if i == 0 else 1
		dress.call(_flaps[i], Vector3(-side * width / 4, 0, 0), Vector2(width / 2 - 0.03, length - 0.04))
		_plain[i].hide()


## Klappen öffnen (mit sehr kurzer Warnung): Es knackt, die Platten sacken ein Stück ab, dann
## fallen sie an ihren Scharnieren nach unten, schlagen gegen die Schachtwand und federn nach.
func spring() -> void:
	if _busy or _open:
		return
	_busy = true
	if _closing:
		_closing.kill()
	_sound(-2.0)
	var shake := create_tween()
	for i in _flaps.size():
		shake.parallel().tween_property(_flaps[i], "position:y", -0.05, CRUMBLE)
		shake.parallel().tween_property(_flaps[i], "rotation:z", (-1 if i == 0 else 1) * 0.04, CRUMBLE)
	await get_tree().create_timer(CRUMBLE, false).timeout
	if not is_inside_tree():
		return
	_open = true
	(_flap_body.get_child(0) as CollisionShape3D).disabled = true
	_dust.restart()
	_pebbles.restart()
	for i in _flaps.size():
		var side := -1 if i == 0 else 1
		var swing := create_tween()
		swing.tween_property(_flaps[i], "rotation:z", side * PI / 2 * 0.97, OPEN_TIME) \
				.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	get_tree().create_timer(OPEN_TIME * 0.45, false).timeout.connect(_sound.bind(-6.0))
	_busy = false
	# Ist der Spieler rechtzeitig weg (oder drübergesprungen), hebt sie sich wieder.
	await get_tree().create_timer(RESET + 1.0, false).timeout
	if is_inside_tree() and _open and not _busy:
		close()


func _fallen() -> void:
	_fall_lock = FALL_COOLDOWN
	falls += 1
	GameState.hurt(_player, "In die Tiefe gestürzt!")
	_player.global_position = safe_spot + Vector3.UP * 0.1
	(_player as CharacterBody3D).velocity = Vector3.ZERO
	_player.reset_physics_interpolation()
	if _busy:
		return
	_busy = true
	await get_tree().create_timer(RESET, false).timeout
	_busy = false
	if is_inside_tree() and _open:
		close()


## Die Klappen heben sich langsam wieder (Gegengewicht), erst dann ist der Boden wieder fest.
func close() -> void:
	if _closing:
		_closing.kill()
	_sound(-8.0)
	_closing = create_tween().set_parallel()
	for flap in _flaps:
		_closing.tween_property(flap, "rotation:z", 0.0, CLOSE_TIME).set_trans(Tween.TRANS_SINE)
		_closing.tween_property(flap, "position:y", 0.0, CLOSE_TIME)
	_closing.chain().tween_callback(func() -> void:
		_open = false
		(_flap_body.get_child(0) as CollisionShape3D).disabled = false)


func _sound(volume: float) -> void:
	var sound := AudioStreamPlayer3D.new()
	sound.stream = GRIND
	sound.volume_db = volume
	add_child(sound)
	sound.play()
	sound.finished.connect(sound.queue_free)
