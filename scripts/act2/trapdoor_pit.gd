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

const CRUMBLE := 0.3
const OPEN_TIME := 0.25
const RESET := 3.0
const ROCK := preload("res://assets/cave/cave_rock.tres")
const GRIND := preload("res://assets/music/sounds/stone_hit.wav")

var _player: Node3D
var _flaps: Array[Node3D] = []
var _plain: Array[MeshInstance3D] = []
var _flap_body: StaticBody3D
var _open := false
var _busy := false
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


func _physics_process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		return
	var local := to_local(_player.global_position)
	var over := absf(local.x) < width / 2 and absf(local.z) < length / 2 - 0.1
	if active and not _busy and not _open and over and absf(local.y) < 0.4 \
			and (_player as CharacterBody3D).is_on_floor():
		spring()
	if _open and local.y < -2.5 and over:
		_fallen()


## Gibt jeder Klappe das Aussehen des Gangbodens: `dress` bekommt das Scharnier, die Mitte der
## Klappe (lokal zum Scharnier) und ihre Größe und hängt dort ein Modell an.
func dress_flaps(dress: Callable) -> void:
	for i in _flaps.size():
		var side := -1 if i == 0 else 1
		dress.call(_flaps[i], Vector3(-side * width / 4, 0, 0), Vector2(width / 2 - 0.03, length - 0.04))
		_plain[i].hide()


## Klappen öffnen (mit kurzer Warnung).
func spring() -> void:
	if _busy or _open:
		return
	_busy = true
	_sound(-4.0)
	var shake := create_tween()
	for flap in _flaps:
		shake.parallel().tween_property(flap, "position:y", -0.04, CRUMBLE)
	await get_tree().create_timer(CRUMBLE, false).timeout
	if not is_inside_tree():
		return
	_open = true
	(_flap_body.get_child(0) as CollisionShape3D).disabled = true
	for i in _flaps.size():
		var side := -1 if i == 0 else 1
		create_tween().tween_property(_flaps[i], "rotation:z", side * PI / 2 * 0.95, OPEN_TIME).set_trans(Tween.TRANS_QUAD)
	_busy = false
	# Ist der Spieler noch rechtzeitig weg (oder drübergesprungen), schließt sie sich wieder.
	await get_tree().create_timer(RESET + 1.0, false).timeout
	if is_inside_tree() and _open and not _busy:
		close()


func _fallen() -> void:
	if _busy:
		return
	_busy = true
	falls += 1
	GameState.hurt(_player, "In die Tiefe gestürzt!")
	_player.global_position = safe_spot + Vector3.UP * 0.1
	(_player as CharacterBody3D).velocity = Vector3.ZERO
	_player.reset_physics_interpolation()
	await get_tree().create_timer(RESET, false).timeout
	if is_inside_tree():
		close()
	_busy = false


func close() -> void:
	_open = false
	for flap in _flaps:
		flap.rotation.z = 0.0
		flap.position.y = 0.0
	(_flap_body.get_child(0) as CollisionShape3D).disabled = false
	_sound(-8.0)


func _sound(volume: float) -> void:
	var sound := AudioStreamPlayer3D.new()
	sound.stream = GRIND
	sound.volume_db = volume
	add_child(sound)
	sound.play()
	sound.finished.connect(sound.queue_free)
