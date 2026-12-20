extends Node3D
## Dampfgeysir in der Schwefelklamm. Bricht im Takt aus: erst brodelt und zischt es
## (WARN_TIME, kleine Dampfstöße, oranges Glühen), dann schießt eine heiße Dampfsäule hoch
## (blast_time). Wer dann darüber oder direkt daneben steht, wird umgeworfen und verliert ein
## Leben (GameState.hurt). Die Gasmaske hilft gegen heißen Dampf nicht.
## Mehrere Geysire mit versetzter `phase` bilden eine Welle, der man im Takt folgt.
## Das Modell (Meshy-Fumarole) setzt der Builder als Kind "Model" ein.

@export var period := 4.0
@export var phase := 0.0
@export var warn_time := 1.1
@export var blast_time := 1.6
@export var radius := 1.1
@export var height := 7.0
@export var push_speed := 5.5

const HISS := preload("res://assets/music/sounds/steam_hiss.wav")
const BUBBLE := preload("res://assets/music/sounds/sulfur_bubble.wav")

var _t := 0.0
var _hit_this_blast := false
var _state := 0   # 0 ruhig, 1 Warnung, 2 Ausbruch
var _jet: GPUParticles3D
var _puffs: GPUParticles3D
var _glow: OmniLight3D
var _hiss: AudioStreamPlayer3D
var _bubble: AudioStreamPlayer3D


func _ready() -> void:
	add_to_group("steam_vents")
	_t = fposmod(phase, period)
	_jet = _particles(90, 1.3, Vector3(0, 1, 0), 9.0, 2.6, Color(1, 0.98, 0.9, 0.55), 1.6)
	_puffs = _particles(14, 1.1, Vector3(0, 1, 0), 1.6, 1.2, Color(0.95, 0.9, 0.7, 0.4), 0.7)
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.55, 0.15)
	_glow.omni_range = 4.0
	_glow.light_energy = 0.0
	_glow.position.y = 0.6
	add_child(_glow)
	_hiss = AudioStreamPlayer3D.new()
	_hiss.stream = HISS
	_hiss.max_distance = 30.0
	_hiss.unit_size = 6.0
	add_child(_hiss)
	_bubble = AudioStreamPlayer3D.new()
	_bubble.stream = BUBBLE
	_bubble.max_distance = 18.0
	_bubble.unit_size = 4.0
	_bubble.volume_db = -4.0
	add_child(_bubble)


func _particles(amount: int, life: float, dir: Vector3, speed: float, size: float, color: Color, emit_radius: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.emitting = false
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, height + 4.0, 8))
	var m := ParticleProcessMaterial.new()
	m.direction = dir
	m.spread = 9.0
	m.initial_velocity_min = speed * 0.75
	m.initial_velocity_max = speed
	m.gravity = Vector3(0, -0.6, 0)
	m.damping_min = 1.0
	m.damping_max = 2.0
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = emit_radius * 0.35
	m.scale_min = 0.6
	m.scale_max = 1.0
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.35))
	curve.add_point(Vector2(1, 1.0))
	var ct := CurveTexture.new()
	ct.curve = curve
	m.scale_curve = ct
	var grad := Gradient.new()
	grad.set_color(0, color)
	grad.set_color(1, Color(color.r, color.g, color.b, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	m.color_ramp = gt
	p.process_material = m
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = puff_material()
	p.draw_pass_1 = quad
	p.position.y = 0.3
	add_child(p)
	return p


## Weiches, rundes Dampfwölkchen (auch für Schwefelgas und Wellen).
static func puff_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.proximity_fade_enabled = true
	mat.proximity_fade_distance = 0.8
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 64
	tex.height = 64
	mat.albedo_texture = tex
	return mat


func state() -> int:
	return _state


func _physics_process(delta: float) -> void:
	_t = fmod(_t + delta, period)
	var start_warn := period - blast_time - warn_time
	var new_state := 0
	if _t >= period - blast_time:
		new_state = 2
	elif _t >= start_warn:
		new_state = 1
	if new_state != _state:
		_state = new_state
		_puffs.emitting = _state == 1
		_jet.emitting = _state == 2
		if _state == 1:
			_bubble.play()
		elif _state == 2:
			_hit_this_blast = false
			_hiss.play()
	match _state:
		1:
			var k := (_t - start_warn) / warn_time
			_glow.light_energy = 0.4 + 1.2 * k + 0.3 * sin(_t * 30.0)
		2:
			_glow.light_energy = 2.2
			_check_hit()
		_:
			_glow.light_energy = move_toward(_glow.light_energy, 0.0, delta * 3.0)


func _check_hit() -> void:
	if _hit_this_blast:
		return
	for body in get_tree().get_nodes_in_group("player"):
		var p := (body as Node3D).global_position
		var d := Vector2(p.x - global_position.x, p.z - global_position.z)
		var dy := p.y - global_position.y
		if d.length() > radius + 0.35 or dy < -0.5 or dy > height:
			continue
		if body.has_method("is_dodging") and body.call("is_dodging"):
			continue
		_hit_this_blast = true
		var out := Vector3(d.x, 0, d.y)
		if out.length() < 0.05:
			out = Vector3.BACK
		var push := out.normalized() * push_speed + Vector3.UP * 2.0
		if body.has_method("knock_down"):
			body.call("knock_down", push)
		GameState.hurt(body, "Heißer Dampf!")
