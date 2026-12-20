extends CharacterBody3D

signal claw
const SPEED := 9.5
const JUMP := 10.5
const GRAVITY := 22.0
var swipe := 0.0
var grace := 0.0
@onready var model: Node3D = $Model
@onready var anim := model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer

func _ready() -> void:
	for clip in ["Idle", "Walk"]:
		anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	anim.play("Idle")

func _physics_process(delta: float) -> void:
	var axis := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var dir := Vector3(axis.x, 0, axis.y)
	if is_on_floor():
		grace = 0.11
	else:
		grace = maxf(0, grace - delta)
	velocity.y -= GRAVITY * delta
	if grace > 0 and Input.is_action_just_pressed("jump"):
		velocity.y = JUMP
		grace = 0
	if dir.length_squared() > 0.01:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(dir.x, dir.z), 1.0-exp(-16*delta))
	velocity.x = move_toward(velocity.x, dir.x*SPEED, 52*delta)
	velocity.z = move_toward(velocity.z, dir.z*SPEED, 52*delta)
	move_and_slide()
	swipe = maxf(0, swipe - delta)
	if swipe == 0 and Input.is_action_just_pressed("kick"):
		swipe = 0.42
		claw.emit()
	var clip := "Idle"
	var speed := 1.0
	if swipe > 0:
		clip = "Leap"
		speed = anim.get_animation(clip).length / 0.42
	elif not is_on_floor():
		clip = "Leap"
		speed = anim.get_animation(clip).length / (2 * JUMP / GRAVITY)
	elif axis.length() > 0.1:
		clip = "Walk"
		speed = clampf(axis.length()*3.0, 0.7, 3.0)
	if anim.assigned_animation != clip or swipe == 0.42:
		anim.play(clip, 0.09)
	anim.speed_scale = speed
	model.rotation.z = sin(swipe * PI / 0.42) * 0.31
	model.rotation.x = clampf(-velocity.y * 0.029, -0.32, 0.37)
