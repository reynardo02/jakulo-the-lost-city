extends Node3D
## Schwefelwelle in der Schwefelklamm: eine Wand aus heißem, gelbem Schwefelrauch rollt in
## festem Takt durch den engen Gang, von diesem Knoten aus in Richtung lokal +Z, `length`
## Meter weit. Sie füllt den Gang (halbe Breite `half_width`), aber nicht die Nischen in den
## Wänden dahinter: Wer in einer Nische steht, lässt sie vorbeiziehen. Wer im Gang erwischt
## wird, wird umgeworfen und verliert ein Leben (die Maske hilft gegen die Hitze nicht).
## Vor jeder Welle grollt es am Ende des Gangs und ein gelbes Glühen zeigt, dass sie kommt.

@export var length := 60.0
@export var half_width := 3.4
@export var speed := 6.5
@export var interval := 11.0
@export var phase := 0.0
@export var warn_time := 2.0
@export var thickness := 4.0
@export var height := 4.5

const RUMBLE := preload("res://assets/music/sounds/rumble.wav")
const HISS := preload("res://assets/music/sounds/steam_hiss.wav")

var _t := 0.0
var _front := -1.0     # Lage der Welle entlang lokal +Z, < 0 = keine unterwegs
var _hit := false
var _warned := false
var _cloud: Node3D
var _smoke: GPUParticles3D
var _core: GPUParticles3D
var _glow: OmniLight3D
var _rumble: AudioStreamPlayer3D
var _hiss: AudioStreamPlayer3D


func _ready() -> void:
	add_to_group("gas_waves")
	_t = fposmod(phase, interval)
	_cloud = Node3D.new()
	_cloud.name = "Welle"
	add_child(_cloud)
	_smoke = _particles(110, 2.2, Vector2(half_width * 2.0, height), 3.4, Color(0.78, 0.8, 0.3, 0.55))
	_core = _particles(92, 0.72, Vector2(half_width * 1.75, height * 0.58), 2.1, Color(0.98, 0.71, 0.24, 0.82))
	# Die dichte Front bleibt am Trefferbereich, die hellere Wolke zieht nach.
	_core.local_coords = true
	_core.position.z = thickness * 0.22
	_core.process_material.emission_box_extents.z = 0.18
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.8, 0.3)
	_glow.omni_range = 9.0
	_glow.light_energy = 0.0
	_glow.position.y = 2.0
	_cloud.add_child(_glow)
	_rumble = AudioStreamPlayer3D.new()
	_rumble.stream = RUMBLE
	_rumble.unit_size = 28.0
	_rumble.pitch_scale = 0.76
	_rumble.max_distance = 80.0
	add_child(_rumble)
	_hiss = AudioStreamPlayer3D.new()
	_hiss.stream = HISS
	_hiss.unit_size = 8.0
	_hiss.volume_db = -2.0
	_cloud.add_child(_hiss)


func _particles(amount: int, life: float, box: Vector2, size: float, color: Color) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.emitting = false
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-half_width - 4, -1, -length - 8), Vector3(half_width * 2 + 8, height + 6, length * 2 + 16))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(box.x * 0.5, box.y * 0.5, thickness * 0.3)
	m.direction = Vector3(0, 0.3, 1)
	m.spread = 25.0
	m.initial_velocity_min = 0.5
	m.initial_velocity_max = 1.5
	m.gravity = Vector3.ZERO
	m.scale_min = 0.7
	m.scale_max = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.6))
	curve.add_point(Vector2(1, 1.0))
	var ct := CurveTexture.new()
	ct.curve = curve
	m.scale_curve = ct
	var grad := Gradient.new()
	grad.set_color(0, color)
	grad.set_color(1, Color(color.r * 0.9, color.g * 0.9, color.b * 0.8, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	m.color_ramp = gt
	p.process_material = m
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = preload("res://scripts/steam_vent.gd").puff_material()
	p.draw_pass_1 = quad
	p.position.y = box.y * 0.5
	_cloud.add_child(p)
	return p


## Lage der Welle entlang des Gangs (m ab Start), oder -1.
func front() -> float:
	return _front


func _physics_process(delta: float) -> void:
	_t += delta
	var travel := length / speed
	if _t >= interval:
		_t -= interval
	var start := warn_time
	if _t < start:
		_front = -1.0
		if not _warned:
			_warned = true
			_rumble.play()
		_glow.light_energy = 1.5 * _t / warn_time
		_cloud.position = Vector3.ZERO
		_set_emitting(false)
		return
	if _t < start + travel:
		_warned = false
		if _front < 0.0:
			_hit = false
			_hiss.play()
		_front = (_t - start) * speed
		_cloud.position = Vector3(0, 0, _front)
		_glow.light_energy = 1.8
		_set_emitting(true)
		_check_hit()
		return
	_front = -1.0
	_glow.light_energy = 0.0
	_set_emitting(false)


func _set_emitting(on: bool) -> void:
	if _smoke.emitting != on:
		_smoke.emitting = on
		_core.emitting = on


func _check_hit() -> void:
	if _hit:
		return
	for body in get_tree().get_nodes_in_group("player"):
		var local := to_local((body as Node3D).global_position)
		if absf(local.x) > half_width - 0.15 or local.y > height or local.y < -1.0:
			continue
		if absf(local.z - _front) > thickness * 0.5:
			continue
		_hit = true
		var push := global_basis.z.normalized() * 5.0 + Vector3.UP * 1.5
		if body.has_method("knock_down"):
			body.call("knock_down", push)
		GameState.hurt(body, "Heißer Schwefelrauch!")
