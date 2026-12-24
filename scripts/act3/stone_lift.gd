extends AnimatableBody3D
## Steinaufzug in Jakulo (Level 8): Platte, die zwischen `top` und `bottom` fährt. Erst wenn Leo
## ihn oben gelöst hat (`flag_name`), lässt er sich auch von unten holen.

signal arrived(at_top: bool)

const GRIND := preload("res://assets/music/sounds/rumble.wav")
const SPEED := 4.0

var top := 0.0
var bottom := 0.0
var flag_name := ""
var moving := false
var at_top := true
var _audio := AudioStreamPlayer3D.new()


func setup(at: Vector3, low: float, size: Vector2, mat: Material, flag: String) -> void:
	sync_to_physics = false
	top = at.y
	bottom = low
	flag_name = flag
	at_top = not GameState.has_flag(flag)
	position = Vector3(at.x, top if at_top else bottom, at.z)
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, 0.5, size.y)
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position.y = -0.25
	add_child(shape)
	var cube := BoxMesh.new()
	cube.size = box.size
	var node := MeshInstance3D.new()
	node.mesh = cube
	node.position.y = -0.25
	node.material_override = mat
	add_child(node)
	_audio.stream = GRIND
	_audio.bus = &"Sounds"
	_audio.volume_db = -4.0
	add_child(_audio)


func ride() -> void:
	if moving:
		return
	GameState.set_flag(flag_name)
	moving = true
	_audio.play()


func _physics_process(delta: float) -> void:
	if not moving:
		return
	var goal := bottom if at_top else top
	position.y = move_toward(position.y, goal, SPEED * delta)
	if is_equal_approx(position.y, goal):
		moving = false
		at_top = not at_top
		_audio.stop()
		arrived.emit(at_top)
