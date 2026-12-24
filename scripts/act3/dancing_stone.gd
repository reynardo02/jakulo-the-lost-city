extends AnimatableBody3D
## Tanzender Stein (Level 8, Wasserviertel): ein runder Deckel, den eine Fontäne hebt und senkt.
## `phase` versetzt ihn gegen die Nachbarn. Solange `active` aus ist, liegt er unten im See.

const JET := "shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
void fragment() {
	float streak = sin(UV.x * 50.0 + sin(UV.y * 9.0 + TIME * 5.0) * 1.4) * 0.5 + 0.5;
	float rise = sin(UV.y * 22.0 + UV.x * 12.0 + TIME * 16.0) * 0.5 + 0.5;
	ALBEDO = mix(vec3(0.25, 0.7, 0.7), vec3(0.93, 1.0, 0.99), streak * 0.6 + rise * 0.35);
	ALPHA = 0.45 + 0.4 * streak * rise;
}"
const ROUND := 5.2          ## Sekunden für einmal hoch und runter

var low := -7.0
var high := -4.9
var phase := 0.0
var active := false
var water := -7.3           ## Wasserspiegel, bis dahin reicht die Fontäne hinunter
var _time := 0.0
var _rise := 0.0            ## 0 = liegt im See, 1 = tanzt
var _jet: MeshInstance3D
var _splash := CPUParticles3D.new()


func setup(at: Vector3, radius: float, stone: Material, gold: Material) -> void:
	sync_to_physics = false
	position = at
	var shape := CollisionShape3D.new()
	var disc := CylinderShape3D.new()
	disc.radius = radius
	disc.height = 0.4
	shape.shape = disc
	shape.position.y = -0.2
	add_child(shape)
	for k: Array in [[radius, radius * 0.86, 0.4, -0.2, stone], [radius * 0.5, radius * 0.5, 0.03, 0.012, gold], [radius * 0.36, radius * 0.36, 0.03, 0.02, stone]]:
		var mesh := CylinderMesh.new()
		mesh.top_radius = k[0]
		mesh.bottom_radius = k[1]
		mesh.height = k[2]
		mesh.radial_segments = 20
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.position.y = k[3]
		node.material_override = k[4]
		add_child(node)
	var tube := CylinderMesh.new()
	tube.top_radius = radius * 0.62
	tube.bottom_radius = radius * 0.4
	tube.height = 1.0
	tube.cap_top = false
	tube.cap_bottom = false
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = JET
	_jet = MeshInstance3D.new()
	_jet.mesh = tube
	_jet.material_override = mat
	_jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_jet)
	var drop := SphereMesh.new()
	drop.radius = 0.07
	drop.height = 0.14
	drop.radial_segments = 6
	drop.rings = 3
	var foam := StandardMaterial3D.new()
	foam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	foam.albedo_color = Color(0.88, 0.98, 0.97)
	drop.material = foam
	_splash.mesh = drop
	_splash.amount = 26
	_splash.lifetime = 0.7
	_splash.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_splash.emission_ring_axis = Vector3.UP
	_splash.emission_ring_radius = radius
	_splash.emission_ring_inner_radius = radius * 0.8
	_splash.emission_ring_height = 0.1
	_splash.direction = Vector3.UP
	_splash.spread = 70.0
	_splash.initial_velocity_min = 0.6
	_splash.initial_velocity_max = 1.6
	_splash.position.y = -0.45
	add_child(_splash)
	_place()


func _physics_process(delta: float) -> void:
	_rise = move_toward(_rise, 1.0 if active else 0.0, delta * 0.5)
	_time += delta
	_place()


func _place() -> void:
	# Oben und unten verweilt er kurz: der Kosinus wird an den Enden abgeflacht
	var swing := clampf(-cos((_time / ROUND + phase) * TAU) * 1.35, -1.0, 1.0) * 0.5 + 0.5
	position.y = lerpf(water - 0.6 if _rise < 1.0 else low, lerpf(low, high, swing), _rise)
	var long := maxf(0.05, position.y - 0.4 - water + 0.3)
	_jet.visible = _rise > 0.05
	_splash.emitting = _rise > 0.3
	_jet.scale.y = long
	_jet.position.y = -0.4 - long / 2
