extends Node3D
## Brunnen. Steht der Spieler im Bereich (Area) und drückt "interact", wird die
## Trinkflasche im GameState wieder gefüllt (eine Ladung).
## Die Szene kann in jedem Level stehen. Der Füllstand liegt im GameState und gilt
## damit für alle Brunnen gleichzeitig.
## Springt der Spieler ins Becken, sind alle Leben wieder voll. Das geht ohne Flasche und so oft er will.

signal refilled
signal bathed

const SPLASH := preload("res://assets/music/sounds/stone_splash.wav")
const POOL_RADIUS := 0.6     # so nah an der Mitte steht er im Becken (Rand innen bei 0,71)
const RIM_RADIUS := 1.45     # wer auf dem Rand landet (Körper 0,5 breit), rutscht hinein
const CATCH_TOP := 1.4       # im Fallen ab dieser Höhe zieht es ihn zur Mitte (Rand: 0,76)
const SLIDE_SPEED := 4.0

@export var hint: String = "%s: Flasche auffüllen   Hineinspringen: Leben auffüllen"

@onready var _area: Area3D = $Area
@onready var _water: MeshInstance3D = $Model/Water

var _player_near := false
var _player: CharacterBody3D
var _in_pool := false
var _sound: AudioStreamPlayer3D
var _bob := 0.0
var _water_y := 0.0


func _ready() -> void:
	add_to_group("brunnen")
	_water_y = _water.position.y
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = SPLASH
	_sound.unit_size = 6.0
	add_child(_sound)
	_area.body_entered.connect(_on_body_entered)
	_area.body_exited.connect(_on_body_exited)
	GameState.input_device_changed.connect(func(_gamepad: bool) -> void: _show_hint())
	GameState.bottle_changed.connect(func(_full: bool) -> void: _show_hint())


func _process(delta: float) -> void:
	_bob += delta
	_water.position.y = _water_y + sin(_bob * 1.6) * 0.01


func _physics_process(delta: float) -> void:
	if not _player_near or not is_instance_valid(_player):
		return
	var feet := to_local(_player.global_position)
	var flat := Vector2(feet.x, feet.z)
	if flat.length() > RIM_RADIUS:
		_in_pool = false   # erst wer draußen war, kann wieder hineinspringen
		return
	if _in_pool or feet.y > CATCH_TOP or _player.velocity.y > 0.1:
		return
	if flat.length() < POOL_RADIUS and feet.y < _water_y:
		_in_pool = true
		_bathe()
	elif feet.y > _water_y - 0.2:
		# Über dem Becken oder auf dem Rand: ins Wasser gleiten
		var step := flat.normalized() * minf(SLIDE_SPEED * delta, flat.length())
		_player.global_position -= global_basis * Vector3(step.x, 0.0, step.y)


## Sprung ins Becken: Wasser spritzt, alle Leben sind wieder voll.
func _bathe() -> void:
	_sound.play()
	_splash()
	if GameState.lives <= 0:
		return
	if GameState.lives < GameState.max_lives:
		GameState.heal(GameState.max_lives)
		GameState.flash_event("Das Wasser tut gut. Alle Leben sind wieder voll!", 2.2)
	else:
		GameState.flash_event("Deine Leben sind schon voll.", 1.6)
	bathed.emit()


func _splash() -> void:
	var drops := CPUParticles3D.new()
	drops.one_shot = true
	drops.amount = 60
	drops.lifetime = 0.9
	drops.explosiveness = 0.95
	drops.direction = Vector3.UP
	drops.spread = 35.0
	drops.initial_velocity_min = 2.0
	drops.initial_velocity_max = 4.5
	drops.gravity = Vector3(0, -9.8, 0)
	drops.scale_amount_min = 0.5
	drops.scale_amount_max = 1.3
	drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	drops.emission_sphere_radius = 0.5
	var mesh := SphereMesh.new()
	mesh.radius = 0.035
	mesh.height = 0.07
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.7, 0.9, 1.0, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.1
	mesh.material = mat
	drops.mesh = mesh
	add_child(drops)
	drops.position = Vector3(0, _water_y, 0)
	drops.emitting = true
	get_tree().create_timer(1.4).timeout.connect(drops.queue_free)


func _unhandled_input(event: InputEvent) -> void:
	if not _player_near or not event.is_action_pressed("interact"):
		return
	get_viewport().set_input_as_handled()
	if GameState.refill_bottle():
		refilled.emit()


func _show_hint() -> void:
	if not _player_near:
		return
	if not GameState.has_bottle:
		GameState.show_message("Hineinspringen: Leben auffüllen")
		return
	var text := hint % GameState.action_label("interact") if hint.contains("%s") else hint
	GameState.show_message(text)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_near = true
		_player = body as CharacterBody3D
		_show_hint()


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_near = false
		_in_pool = false
		GameState.show_message("")
