extends Node3D
## Feuersäule in der Lava. Im Takt: Ring glüht auf (WARN), dann schießt die Säule hoch (FIRE).
## Wer hineinläuft, verliert ein Leben und taumelt. Schild hilft nicht, Rolle schon.

const WARN := 0.8
const FIRE := 0.8
const RADIUS := 1.05
const HEIGHT := 4.6
const ROAR := preload("res://assets/music/sounds/stone_whoosh.wav")

@export var beat := 2.8
@export var offset := 0.0

var hits := 0
var _clock := 0.0
var _hit := false
var _fired := false
var _player: CharacterBody3D
var _ring := MeshInstance3D.new()
var _column := CPUParticles3D.new()
var _light := OmniLight3D.new()
var _ring_mat := StandardMaterial3D.new()
var _audio := AudioStreamPlayer3D.new()


func _ready() -> void:
	_clock = offset
	var torus := TorusMesh.new()
	torus.inner_radius = RADIUS - 0.16
	torus.outer_radius = RADIUS
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.albedo_color = Color(1.0, 0.85, 0.35)
	_ring.mesh = torus
	_ring.material_override = _ring_mat
	_ring.scale.y = 0.4
	_ring.position.y = 0.04
	add_child(_ring)
	_column.emitting = false
	_column.amount = 90
	_column.lifetime = 0.55
	_column.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_column.emission_sphere_radius = RADIUS * 0.6
	_column.direction = Vector3.UP
	_column.spread = 5.0
	_column.initial_velocity_min = 7.0
	_column.initial_velocity_max = 10.0
	_column.gravity = Vector3(0, -7, 0)
	_column.scale_amount_min = 0.5
	_column.scale_amount_max = 1.3
	var ball := SphereMesh.new()
	ball.radius = 0.2
	ball.height = 0.4
	ball.radial_segments = 8
	ball.rings = 4
	var fire := StandardMaterial3D.new()
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.vertex_color_use_as_albedo = true
	fire.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fire.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ball.material = fire
	_column.mesh = ball
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.8, 0.3, 0.9))
	ramp.set_color(1, Color(0.9, 0.12, 0.0, 0.0))
	_column.color_ramp = ramp
	add_child(_column)
	_light.light_color = Color(1.0, 0.5, 0.15)
	_light.omni_range = 7.0
	_light.position.y = 1.6
	_light.light_energy = 0.0
	add_child(_light)
	_audio.max_distance = 20.0
	_audio.volume_db = -8.0
	_audio.pitch_scale = 0.6
	_audio.stream = ROAR
	add_child(_audio)


func is_firing() -> bool:
	return fposmod(_clock, beat) >= beat - FIRE


func _physics_process(delta: float) -> void:
	_clock += delta
	var t := fposmod(_clock, beat)
	var warn := clampf((t - (beat - FIRE - WARN)) / WARN, 0.0, 1.0)
	var fire := is_firing()
	_ring.visible = warn > 0.0
	_ring.scale = Vector3(1, 0.4, 1) * (0.4 + 0.6 * warn)
	_column.emitting = fire
	_light.light_energy = move_toward(_light.light_energy, 2.6 if fire else warn * 0.6, delta * 12.0)
	if not fire:
		_fired = false
		_hit = false
		return
	if not _fired:
		_fired = true
		_audio.play()
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
		return
	if _hit or not _player.is_physics_processing() or _player.is_dodging():
		return
	var to := _player.global_position - global_position
	if Vector2(to.x, to.z).length() < RADIUS + 0.2 and to.y > -0.5 and to.y < HEIGHT:
		_hit = true
		hits += 1
		_player.stagger(Vector3(signf(to.x if to.x != 0.0 else 1.0) * 3.0, 0, 0), 0.25)
		GameState.hurt(_player, "Eine Feuersäule!")
