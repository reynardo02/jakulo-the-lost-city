extends Node3D
## Flutwellen in der Rinne des Aquädukts (Level 8). Alle paar Sekunden rauscht eine Welle nach
## Westen. Vorher grollt es und das Wasser schäumt an der Quelle. Wer auf einem Stein steht oder
## im richtigen Moment springt, bleibt trocken. In den Lücken stürzt die Welle hinab.

const RUMBLE := preload("res://assets/music/sounds/rumble.wav")
const SPLASH := preload("res://assets/music/sounds/stone_splash.wav")
const WATER := preload("res://assets/level8/water.gdshader")
const WARN := 1.6
const SPEED := 7.5
const HIGH := 0.72              ## bis so weit über den Boden der Rinne reißt sie Leo mit

var pause := 5.0
var active := false
var from_x := 83.0
var to_x := 50.6
var gaps: Array[Vector2] = []
var x := 0.0
var waves := 0                  ## für Tests
var _time := 0.0                ## < 0: Vorwarnung, sonst läuft die Welle oder die Pause
var _running := false
var _hit := false
var _player: CharacterBody3D
var _wave := Node3D.new()
var _spray := CPUParticles3D.new()
var _source := CPUParticles3D.new()
var _audio := AudioStreamPlayer3D.new()


## Der Ursprung liegt auf dem Boden der Rinne in ihrer Mitte (x = 0 in der Welt).
func setup(width: float) -> void:
	add_child(_wave)
	var mat := ShaderMaterial.new()
	mat.shader = WATER
	mat.set_shader_parameter("flow", Vector2(-SPEED, 0))
	mat.set_shader_parameter("foam_amount", 1.0)
	mat.set_shader_parameter("shallow", Color(0.55, 0.88, 0.85))
	var roll := CapsuleMesh.new()
	roll.radius = 0.5
	roll.height = width
	for k: Array in [[0.0, 0.34, Vector3(1.0, 1.0, 1.0)], [0.9, 0.16, Vector3(1.6, 1.0, 0.7)], [2.3, 0.05, Vector3(2.8, 1.0, 0.4)]]:
		var node := MeshInstance3D.new()
		node.mesh = roll
		node.material_override = mat
		node.position = Vector3(k[0], k[1], 0)
		node.rotation = Vector3(PI / 2, 0, 0)
		node.scale = Vector3(k[2].x, k[2].y, k[2].z)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wave.add_child(node)
	var drop := SphereMesh.new()
	drop.radius = 0.09
	drop.height = 0.18
	drop.radial_segments = 6
	drop.rings = 3
	var foam := StandardMaterial3D.new()
	foam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	foam.albedo_color = Color(0.9, 0.98, 0.97)
	drop.material = foam
	for bits: CPUParticles3D in [_spray, _source]:
		bits.mesh = drop
		bits.amount = 46
		bits.lifetime = 0.6
		bits.local_coords = false
		bits.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		bits.emission_box_extents = Vector3(0.3, 0.2, width / 2 - 0.2)
		bits.direction = Vector3(-0.6, 1, 0)
		bits.spread = 30.0
		bits.initial_velocity_min = 2.0
		bits.initial_velocity_max = 4.5
		bits.scale_amount_min = 0.4
		bits.emitting = false
	_wave.add_child(_spray)
	_spray.position.y = 0.6
	_source.position = Vector3(from_x, 0.4, 0)
	add_child(_source)
	_audio.bus = &"Sounds"
	_audio.max_distance = 60.0
	_audio.unit_size = 14.0
	add_child(_audio)
	_wave.hide()
	_time = pause * 0.5


func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	if _running:
		_run(delta)
		return
	if not active:
		_time = pause * 0.5
		_source.emitting = false
		return
	var before := _time
	_time -= delta
	if before > WARN and _time <= WARN:
		_source.emitting = true
		_audio.stream = RUMBLE
		_audio.pitch_scale = 1.4
		_audio.position = Vector3(from_x, 0, 0)
		_audio.play()
	if _time <= 0.0:
		_source.emitting = false
		_running = true
		_hit = false
		waves += 1
		x = from_x


func _run(delta: float) -> void:
	x -= SPEED * delta
	_wave.position.x = x
	var falling := false
	for gap in gaps:
		falling = falling or x > gap.x and x < gap.y
	_wave.visible = not falling
	_spray.emitting = not falling
	_audio.position.x = x
	if not falling and not _hit and _player and _player.is_physics_processing():
		var p := to_local(_player.global_position)
		if absf(p.x - x) < 0.7 and absf(p.z) < 2.1 and p.y > -0.4 and p.y < HIGH:
			_strike()
	if x < to_x:
		_running = false
		_wave.hide()
		_spray.emitting = false
		_time = pause


func _strike() -> void:
	_hit = true
	_audio.stream = SPLASH
	_audio.pitch_scale = 1.0
	_audio.play()
	_player.stagger(Vector3(-6.0, 1.5, 0), 0.5)
	GameState.hurt(_player, "Die Flutwelle reißt dich mit!\nStell dich auf einen Stein oder spring darüber.")
