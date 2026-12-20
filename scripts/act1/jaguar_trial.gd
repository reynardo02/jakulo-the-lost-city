extends "res://scripts/act1/landscape.gd"

signal finished(won: bool)
const LEDGES := [
	Vector3.ZERO, Vector3(-3, 0.8, -12), Vector3(1, 1.4, -24),
	Vector3(4, 0.8, -37), Vector3(-1, 1.6, -49),
	Vector3(-4, 2.2, -62), Vector3(0, 3, -75)
]
const MARKS := [1, 3, 5]
var checkpoint := 0
var broken := 0
var stones: Array[Node3D] = []
var exit_light: OmniLight3D
var message := ""
var remaining := 0.0
@onready var cat: CharacterBody3D = $Jaguar
@onready var camera: Camera3D = $Camera
@onready var hint: Label = $Overlay/Hint

func _ready() -> void:
	GameState.get_node("HUD").hide()
	rng.seed = 934
	for i in LEDGES.size():
		_island(LEDGES[i], i)
	for side in [-1, 1]:
		for i in 12:
			var at := Vector3(side*rng.randf_range(14, 19), -13, 5-i*8)
			prop("schwefelklamm/sulfur_cliff", at, rng.randf_range(16, 23), -side*PI/2)
			prop("nature/jungle/giant_tree", at + Vector3.UP*13, rng.randf_range(10, 20), i)
			if i % 3 == 0:
				cascade(at + Vector3(-side*4, 0, 0), 16)
	var end: Vector3 = LEDGES.back()
	prop("schwefelklamm/jaguar_tablet", end+Vector3.FORWARD*2, 3.2)
	exit_light = light(end+Vector3.UP*2, Color("7affdf"), 6, 0)
	label_at(end+Vector3.UP*3.55, "Schrein der Heimkehr")
	$Jaguar.claw.connect(_claw)
	_respawn()
	camera.make_current()

func _exit_tree() -> void:
	var hud := GameState.get_node_or_null("HUD")
	if hud:
		hud.show()

func _island(at: Vector3, index: int) -> void:
	var body := StaticBody3D.new()
	body.position = at - Vector3.UP*0.42
	add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6, 0.84, 7)
	shape.shape = box
	body.add_child(shape)
	var slab := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box.size
	mesh.material = preload("res://assets/ruins/materials/stone_floor.tres")
	slab.mesh = mesh
	body.add_child(slab)
	var base := prop("nature/jungle_boulder", at-Vector3.UP*14.2, 14, index*PI/2)
	base.scale.x = 5.9 / bounds["nature/jungle_boulder"].size.x
	base.scale.z = 5.9 / bounds["nature/jungle_boulder"].size.z
	base.position.x = at.x
	base.position.z = at.z
	for side in [-1, 1]:
		for j in 4:
			tuft(at+Vector3(side*2.88,-0.16,2.7-j*1.8), rng.randf_range(0.75,1.35))
		prop("ruins/ruin_pillar_broken", at+Vector3(side*2.7,0,-2.8), rng.randf_range(1,2.2), index)
	if index in MARKS:
		var stone := Node3D.new()
		stone.position = at
		add_child(stone)
		stones.append(stone)
		prop("ruins/ruin_pedestal", Vector3.ZERO, 0.54, 0, stone)
		prop("level3/jewel_v2", Vector3.UP*0.58, 0.8, 0, stone)
		light(at+Vector3.UP, Color("ffac39"), 4.5, 5.0).reparent(stone)
	else:
		light(at+Vector3.UP, Color("52d5bf"), 4, 1.6)

func _claw() -> void:
	sound(cat.position, preload("res://assets/music/sounds/jaguar_growl.wav"))
	if broken >= MARKS.size():
		return
	var stone := stones[broken]
	if cat.position.distance_to(stone.position) > 2.3:
		return
	sound(stone.position, preload("res://assets/music/sounds/stone_hit.wav"))
	stone.hide()
	broken += 1
	checkpoint = MARKS[broken-1]
	exit_light.light_energy = 5 if broken == MARKS.size() else 0
	for i in 3:
		var cut := MeshInstance3D.new()
		var blade := BoxMesh.new()
		blade.size = Vector3(0.045, 1.6, 0.045)
		var gold := StandardMaterial3D.new()
		gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gold.albedo_color = Color(3, 1.5, 0.32)
		blade.material = gold
		cut.mesh = blade
		cut.position = stone.position + Vector3((i-1)*0.23,1.1,0.3)
		cut.rotation.z = -0.5
		add_child(cut)
		var tween := cut.create_tween()
		tween.tween_property(cut,"scale",Vector3.ONE*0.01,0.38)
		tween.tween_callback(cut.queue_free)

func _respawn() -> void:
	cat.position = LEDGES[checkpoint] + Vector3.UP*0.1
	cat.velocity = Vector3.ZERO
	camera.position = cat.position + Vector3(0, 4.6, 6.1)
	camera.look_at(cat.global_position + Vector3.FORWARD*3.4)

func _physics_process(delta: float) -> void:
	if broken < MARKS.size() and cat.position.z < stones[broken].position.z - 5:
		_respawn()
		remaining = 2.5
		message = "Zeichen verpasst! Zerschlage den Stein vor dem nächsten Sprung."
	elif cat.position.y < -4:
		_respawn()
		message = "Noch ein Versuch! Deine Zeichen bleiben erhalten."
		remaining = 1.6
	camera.position = camera.position.lerp(cat.position+Vector3(0,4.6,6.1),1.0-exp(-9*delta))
	var action := GameState.action_label("interact")
	var objective := "Zerschlage die leuchtenden Steine   ·   %d / 3" % broken
	if broken == MARKS.size():
		objective = "Erreiche den Schrein der Heimkehr"
	elif cat.position.distance_to(stones[broken].position) <= 2.3:
		objective = "%s   Stein mit den Krallen zerschlagen" % GameState.action_label("kick")
	if _at_exit():
		objective = "%s   Prüfung abschließen und zurückverwandeln" % action
	remaining -= delta
	hint.text = (message if remaining > 0 else objective) + "\n%s  Weitsprung     %s  Krallenhieb     %s  Abbrechen" % [
		GameState.action_label("jump"), GameState.action_label("kick"), GameState.action_label("dodge")]

func _at_exit() -> bool:
	return broken == MARKS.size() and cat.is_on_floor() and cat.position.distance_to(LEDGES.back()) < 2.9

func _unhandled_input(event: InputEvent) -> void:
	var won := event.is_action_pressed("interact") and _at_exit()
	if won or event.is_action_pressed("dodge"):
		get_viewport().set_input_as_handled()
		finished.emit(won)
