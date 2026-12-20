extends "res://scripts/act1/landscape.gd"

const REWARD := "temple_jaguar_trial"
const COINS := 15
var busy := false
var previous_mode: ProcessMode
var previous_camera: Camera3D
var prompt: Label3D
var spirit: Node3D
var glow: OmniLight3D
var trial: Node3D
@onready var fog := get_node_or_null("../../EdgeFog") as Node3D
@onready var player: CharacterBody3D = $"../../Player"

func _ready() -> void:
	prop("ruins/ruin_pedestal", Vector3.ZERO, 0.75)
	var statue := preload("res://assets/animals/jaguar.glb").instantiate() as Node3D
	add_child(statue)
	statue.position.y = 1.16
	statue.scale *= 0.78
	statue.rotation.y = 0.62
	for mesh: MeshInstance3D in statue.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = preload("res://assets/ruins/materials/portal_stone.tres")
	prompt = label_at(Vector3.UP*2.35, "")
	glow = light(Vector3.UP*1.65, Color("ffbe51"), 4, 2.8)
	var body := StaticBody3D.new()
	add_child(body)
	var shape := CollisionShape3D.new()
	var base := CylinderShape3D.new()
	base.radius = 0.65
	base.height = 1.45
	shape.shape = base
	shape.position.y = 0.725
	body.add_child(shape)

func _near() -> bool:
	return player.global_position.distance_to(global_position) < 2.8 and player.is_on_floor()

func _process(_delta: float) -> void:
	if busy:
		return
	if GameState.has_flag(REWARD):
		prompt.text = "Jaguarprüfung bestanden"
		glow.light_color = Color("63ead3")
	elif _near():
		prompt.text = "%s   In einen Jaguar verwandeln\nBonusprüfung  ·  %d Münzen" % [GameState.action_label("interact"), COINS]
	else:
		prompt.text = "Jaguarprüfung  ·  freiwillig"

func _unhandled_input(event: InputEvent) -> void:
	if busy or GameState.has_flag(REWARD) or not event.is_action_pressed("interact"):
		return
	if not _near() or not player.is_physics_processing() or GameState.ui_just_closed():
		return
	get_viewport().set_input_as_handled()
	busy = true
	prompt.hide()
	previous_mode = player.process_mode
	previous_camera = get_viewport().get_camera_3d()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.velocity = Vector3.ZERO
	spirit = preload("res://assets/animals/jaguar.glb").instantiate()
	add_child(spirit)
	spirit.global_position = player.global_position + Vector3.UP*0.735
	spirit.scale *= 1.4
	spirit.rotation.y = PI
	spirit.hide()
	var anim := spirit.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	anim.play("Idle")
	await _transform(true)
	trial = preload("res://scenes/jaguar_trial.tscn").instantiate()
	trial.position = Vector3(500, 0, 0)
	trial.finished.connect(_return_to_temple, CONNECT_ONE_SHOT)
	if fog:
		fog.hide()
	add_child(trial)

func _transform(into_cat: bool) -> void:
	sound(Vector3.UP, preload("res://assets/music/sounds/jaguar_roar.wav"))
	var flash := light(to_local(player.global_position)+Vector3.UP, Color("ffce66"), 4, 0)
	var tween := create_tween()
	tween.tween_property(flash, "light_energy", 14.0, 0.32)
	tween.tween_callback(func():
		player.visible = not into_cat
		spirit.visible = into_cat
	)
	tween.tween_property(flash, "light_energy", 0.0, 0.58)
	await tween.finished
	flash.queue_free()

func _return_to_temple(won: bool) -> void:
	trial.process_mode = Node.PROCESS_MODE_DISABLED
	trial.queue_free()
	if fog:
		fog.show()
	previous_camera.make_current()
	if won and not GameState.has_flag(REWARD):
		GameState.set_flag(REWARD)
		GameState.add_coin(COINS)
		GameState.flash_message("Jaguarprüfung bestanden!  +%d Münzen" % COINS, 3.5)
	await _transform(false)
	spirit.queue_free()
	player.process_mode = previous_mode
	prompt.show()
	busy = false
