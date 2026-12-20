extends Node3D
## GLB-Deko ohne importierte Sperren. Die Szenen behalten ihre Spielkollisionen.
var rng := RandomNumberGenerator.new()
var bounds := {}

func prop(asset: String, at: Vector3, height: float, yaw := 0.0, parent: Node3D = self) -> Node3D:
	var scene := load("res://assets/" + asset + ".glb") as PackedScene
	var model := scene.instantiate() as Node3D
	for body in model.find_children("*", "CollisionObject3D", true, false):
		body.free()
	parent.add_child(model)
	if not bounds.has(asset):
		var box := AABB()
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var local := model.global_transform.affine_inverse() * mesh.global_transform
			var part := local * mesh.get_aabb()
			box = part if not box.has_volume() else box.merge(part)
		bounds[asset] = box
	var extent: AABB = bounds[asset]
	model.scale = Vector3.ONE * height / maxf(extent.size.y, 0.01)
	model.rotation.y = yaw
	model.position = at - model.basis * Vector3(extent.get_center().x, extent.position.y, extent.get_center().z)
	return model

func light(at: Vector3, color: Color, radius: float, energy: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.omni_range = radius
	lamp.light_energy = energy
	add_child(lamp)
	return lamp

func sound(at: Vector3, clip: AudioStream, volume := -6.0) -> void:
	var audio := AudioStreamPlayer3D.new()
	audio.position = at
	audio.stream = clip
	audio.bus = &"Sounds"
	audio.volume_db = volume
	add_child(audio)
	audio.finished.connect(audio.queue_free)
	audio.play()

func tuft(at: Vector3, height: float) -> void:
	var choices := ["nature/jungle/monstera", "nature/fern_large", "nature/jungle/heliconia", "nature/bush"]
	prop(choices[rng.randi_range(0, choices.size()-1)], at, height, rng.randf() * TAU)

func cascade(at: Vector3, height: float) -> void:
	var stream := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = Vector2(2.85,height)
	plane.subdivide_width = 28
	plane.subdivide_depth = 20
	stream.mesh = plane
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/act1/cascade.gdshader")
	var noise := FastNoiseLite.new()
	noise.frequency = 0.037
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = noise
	material.set_shader_parameter("spray",tex)
	stream.material_override = material
	stream.position = at+Vector3.UP*height/2
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stream)
	var pool := MeshInstance3D.new()
	pool.mesh = SphereMesh.new()
	pool.scale = Vector3(3.9,0.11,2.4)
	pool.position = at+Vector3(0,0.012,0.55)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color("216569")
	water.roughness = 0.14
	pool.material_override = water
	add_child(pool)
	for i in 12:
		var angle := i*TAU/12
		prop("deco/river_stone",pool.position+Vector3(cos(angle)*1.8,-0.09,sin(angle)*1.02),0.18+0.12*absf(sin(i)),angle)
	var spray := GPUParticles3D.new()
	spray.position = pool.position
	spray.amount = 65
	spray.lifetime = 0.55
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(1.2,0.08,0.18)
	m.direction = Vector3.UP
	m.spread = 50
	m.initial_velocity_min = 0.7
	m.initial_velocity_max = 2.8
	m.color = Color(0.75,0.95,1,0.62)
	spray.process_material = m
	var foam := QuadMesh.new()
	foam.size = Vector2(0.45,0.45)
	foam.material = preload("res://scripts/steam_vent.gd").puff_material()
	spray.draw_pass_1 = foam
	add_child(spray)

func label_at(at: Vector3, text: String) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 40
	label.outline_size = 9
	label.modulate = Color("ffe6aa")
	label.visibility_range_end = 12.0
	add_child(label)
	return label
