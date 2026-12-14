extends Node3D
## Wetter und Schneewehen für den Pass (Level 6). Nur Optik: keine Kollision, kein Gameplay.
## - Schneefall um die Kamera (GPUParticles3D, wandert mit). Auf "Niedrig" weniger Flocken.
## - Flache Schneewehen an den Wegkanten, damit die Bänder nicht wie Kästen wirken. Sie liegen
##   auf den Kanten (Bordsteine) und ragen höchstens 0,35 m auf, nichts verdeckt Griffe oder Weg.

@export var flakes: int = 1400
@export var flake_box := Vector3(26, 14, 26)
@export var drift_seed: int = 6
## Breite Bänder (Snow-Material, BoxMesh breiter als das) bekommen Wehen an beiden Kanten.
@export var min_band_width: float = 3.5
## Bereiche unter Fels (Höhlen): steht die Kamera darin, fällt kein Schnee.
@export var shelters: Array[AABB] = []

const SNOW_SHADER := preload("res://assets/level6/snow.gdshader")

var _snow: GPUParticles3D


func _ready() -> void:
	_build_snowfall()
	_build_drifts()


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera and _snow:
		_snow.global_position = camera.global_position + Vector3(0, 4, 0)
		var inside := false
		for box in shelters:
			if box.has_point(camera.global_position):
				inside = true
				break
		_snow.visible = not inside


func _build_snowfall() -> void:
	_snow = GPUParticles3D.new()
	_snow.name = "Schneefall"
	var settings := get_node_or_null("/root/GameSettings")
	var low: bool = settings != null and settings.has_method("is_low") and settings.is_low()
	_snow.amount = flakes / 2 if low else flakes
	_snow.lifetime = 7.0
	_snow.preprocess = 7.0
	_snow.visibility_aabb = AABB(-flake_box, flake_box * 2.0)
	_snow.local_coords = false
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = flake_box * 0.5
	proc.direction = Vector3(0.3, -1, 0)
	proc.spread = 12.0
	proc.initial_velocity_min = 0.6
	proc.initial_velocity_max = 1.2
	proc.gravity = Vector3(0.4, -0.9, 0)
	proc.turbulence_enabled = true
	proc.turbulence_noise_strength = 0.6
	proc.turbulence_noise_scale = 3.0
	proc.scale_min = 0.6
	proc.scale_max = 1.3
	_snow.process_material = proc
	# Kleine, grobe Kugeln statt Quadrate: wirken auch dicht vor der Kamera wie Flocken.
	var flake := SphereMesh.new()
	flake.radius = 0.025
	flake.height = 0.05
	flake.radial_segments = 6
	flake.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.97, 0.98, 1.0)
	flake.material = mat
	_snow.draw_pass_1 = flake
	add_child(_snow)


func _build_drifts() -> void:
	var level := get_parent()
	if level == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = drift_seed
	var drift_mat := ShaderMaterial.new()
	drift_mat.shader = SNOW_SHADER
	# Wehen sind immer Schnee, auch am Stollenausgang (dort nur wenige, kleine)
	drift_mat.set_shader_parameter("frost_start_z", 1000.0)
	drift_mat.set_shader_parameter("frost_end_z", 999.0)
	var holder := Node3D.new()
	holder.name = "Schneewehen"
	add_child(holder)
	for mesh_node in level.find_children("*", "MeshInstance3D", true, false):
		var mi := mesh_node as MeshInstance3D
		var box := mi.mesh as BoxMesh
		if box == null or not (box.material is ShaderMaterial):
			continue
		if (box.material as ShaderMaterial).shader != SNOW_SHADER:
			continue
		var size := box.size
		# Nur flache, breite Bänder (keine Kanten, keine Rampen-Schrägen)
		if size.x < min_band_width or size.y > 0.6 or size.z < 3.0:
			continue
		if absf(mi.global_basis.y.normalized().dot(Vector3.UP)) < 0.99:
			continue
		var count := maxi(1, int(size.z / 3.5))
		for side in [-1.0, 1.0]:
			for i in count:
				var at := mi.to_global(Vector3(0, 0, lerpf(-size.z * 0.5, size.z * 0.5, (float(i) + 0.5) / float(count))))
				if at.z > 0.0 and rng.randf() < 0.7:
					continue   # am Stollenausgang liegt noch kaum Schnee
				var t := (float(i) + rng.randf_range(0.2, 0.8)) / float(count)
				var local := Vector3(side * (size.x * 0.5 - rng.randf_range(0.05, 0.3)), size.y * 0.5, lerpf(-size.z * 0.5, size.z * 0.5, t))
				var drift := MeshInstance3D.new()
				var sphere := SphereMesh.new()
				sphere.radius = 1.0
				sphere.height = 2.0
				sphere.radial_segments = 16
				sphere.rings = 8
				sphere.material = drift_mat
				drift.mesh = sphere
				drift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				holder.add_child(drift)
				drift.global_position = mi.to_global(local)
				drift.scale = Vector3(rng.randf_range(0.4, 0.65), rng.randf_range(0.18, 0.32), rng.randf_range(0.8, 1.5))
				drift.rotation.y = rng.randf_range(-0.25, 0.25)
